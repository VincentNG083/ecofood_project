import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/food_guide.dart';
import '../models/pantry_item.dart';

class PantryAddResult {
  final PantryItem? item;
  final bool requiresSensoryCheck;
  final List<String> spoilageSigns;

  const PantryAddResult({
    this.item,
    this.requiresSensoryCheck = false,
    this.spoilageSigns = const [],
  });
}

class FoodApiService extends ChangeNotifier {
  static const String _kDeviceIdKey = 'ecofood_guest_device_id';
  static const String _kBaseUrlKey = 'ecofood_server_base_url';
  static const String _kDefaultBaseUrl = 'https://ecofood-project.onrender.com';
  static const String _kPantryItemsKey = 'ecofood_pantry_items_v2';
  static const String _kTotalXpKey = 'ecofood_cached_total_xp';
  static const String _kCompletedMethodsKey = 'ecofood_completed_methods';

  String _baseUrl = _kDefaultBaseUrl;
  String get baseUrl => _baseUrl;

  ThemeMode _themeMode = ThemeMode.light;
  ThemeMode get themeMode => _themeMode;

  List<FoodGuide> _foods = [];
  List<FoodGuide> _allCachedFoods = [];
  List<PantryItem> _pantryItems = [];
  final Set<String> _completedMethodKeys = {};

  bool _isLoading = false;
  bool _isConnected = false;
  bool _isDemoFallback = false;
  bool _isSyncingStorage = false;
  String? _errorMessage;
  int _totalXp = 0;

  List<FoodGuide> get foods => _foods;
  List<FoodGuide> get allCachedFoods => _allCachedFoods;
  List<PantryItem> get allPantryItems => List.unmodifiable(_pantryItems);
  List<PantryItem> get activePantryItems {
    final list = _pantryItems.where((i) => i.status.isActive).toList()
      ..sort((a, b) {
        final urgency = _urgencyRank(a).compareTo(_urgencyRank(b));
        return urgency != 0 ? urgency : a.expiresAt.compareTo(b.expiresAt);
      });
    return list;
  }

  List<PantryItem> get consumedPantryItems =>
      _pantryItems.where((i) => i.status == PantryItemStatus.consumed).toList();

  List<PantryItem> get discardedPantryItems => _pantryItems
      .where((i) => i.status == PantryItemStatus.discarded)
      .toList();

  bool get isLoading => _isLoading;
  bool get isConnected => _isConnected;
  bool get isDemoFallback => _isDemoFallback;
  String? get errorMessage => _errorMessage;
  int get totalXp => _totalXp;
  int get completedGuidesCount => _completedMethodKeys.length;

  int _urgencyRank(PantryItem item) {
    if (item.status == PantryItemStatus.expired) return 0;
    if (item.status == PantryItemStatus.useSoon || item.priorityAlert) return 1;
    return 2;
  }

  int get totalMoneySavedVnd => consumedPantryItems.fold<int>(
    0,
    (sum, item) => sum + item.estimatedValueVnd,
  );

  String get userLevelTitle {
    if (_totalXp >= 50) return 'Bậc thầy bảo quản';
    if (_totalXp >= 25) return 'Chiến binh chống lãng phí';
    if (_totalXp >= 10) return 'Người nội trợ thông thái';
    return 'Tân binh bếp xanh';
  }

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  FoodApiService() {
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    final savedUrl = await _preferences.getString(_kBaseUrlKey);
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      _baseUrl = _normalizeBaseUrl(savedUrl);
      if (_baseUrl != savedUrl.trim()) {
        await _preferences.setString(_kBaseUrlKey, _baseUrl);
      }
    }

    _totalXp = (await _preferences.getInt(_kTotalXpKey)) ?? 0;

    final savedCompleted = await _preferences.getStringList(
      _kCompletedMethodsKey,
    );
    if (savedCompleted != null) {
      _completedMethodKeys
        ..clear()
        ..addAll(savedCompleted);
    }

    await _loadPantryItems();
    await fetchFoods();
    await syncUserXpFromBackend();
  }

  Future<String> getOrCreateDeviceId() async {
    final saved = await _preferences.getString(_kDeviceIdKey);
    if (saved != null && saved.length >= 16) return saved;

    final bytes = List<int>.generate(
      16,
      (_) => math.Random.secure().nextInt(256),
    );
    final deviceId = base64UrlEncode(bytes).replaceAll('=', '');
    await _preferences.setString(_kDeviceIdKey, deviceId);
    return deviceId;
  }

  void toggleDarkMode() {
    _themeMode = _themeMode == ThemeMode.light
        ? ThemeMode.dark
        : ThemeMode.light;
    notifyListeners();
  }

  Future<void> updateBaseUrl(String newUrl) async {
    _baseUrl = _normalizeBaseUrl(newUrl);
    if (_baseUrl.isEmpty) return;
    await _preferences.setString(_kBaseUrlKey, _baseUrl);
    await fetchFoods();
    await syncUserXpFromBackend();
  }

  String _normalizeBaseUrl(String value) {
    final cleaned = value.trim().replaceAll(RegExp(r'/+$'), '');
    if (cleaned.isEmpty) return '';

    final url = cleaned.startsWith('http') ? cleaned : 'http://$cleaned';
    final uri = Uri.parse(url);
    if (uri.host.endsWith('.onrender.com') && uri.scheme == 'http') {
      return uri.replace(scheme: 'https').toString();
    }
    return url;
  }

  /// Kích hoạt dữ liệu mẫu giống hệt seed.py nếu người dùng muốn chạy demo khi chưa bật Server
  void enableOfflineDemoMode() {
    _isDemoFallback = true;
    _isConnected = false;
    _errorMessage = null;
    _allCachedFoods = _buildSeedDemoFoods();
    _foods = List.from(_allCachedFoods);
    if (_pantryItems.isEmpty) {
      _seedInitialPantryFromGuides(_allCachedFoods);
    }
    notifyListeners();
  }

  /// Lấy danh sách thực phẩm thật từ GET /foods/?q=...&category=...
  Future<void> fetchFoods({String? query, String? category}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final params = <String, String>{};
      if (query != null && query.trim().isNotEmpty) {
        params['q'] = query.trim();
      }
      if (category != null && category != 'Tất cả') {
        params['category'] = category;
      }

      final uri = Uri.parse('$_baseUrl/foods/')
          .replace(queryParameters: params);
      final res = await http.get(uri).timeout(const Duration(seconds: 5));

      if (res.statusCode == 200) {
        final List<dynamic> data = jsonDecode(utf8.decode(res.bodyBytes));
        _foods = data
            .map((e) => FoodGuide.fromJson(e as Map<String, dynamic>))
            .toList();
        if (params.isEmpty) {
          _allCachedFoods = List.from(_foods);
        }
        _isConnected = true;
        _isDemoFallback = false;
        _errorMessage = null;
        if (params.isEmpty) {
          await _syncStorageFromBackend();
        }
      } else {
        _isConnected = false;
        _errorMessage = 'Server phản hồi mã lỗi ${res.statusCode}';
      }
    } catch (_) {
      _isConnected = false;
      if (_isDemoFallback) {
        _applyLocalDemoFilter(query: query, category: category);
      } else {
        _foods = [];
        _errorMessage = 'Không kết nối được tới $_baseUrl';
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _applyLocalDemoFilter({String? query, String? category}) {
    final q = (query ?? '').trim().toLowerCase();
    _foods = _allCachedFoods.where((f) {
      final matchCat =
          category == null || category == 'Tất cả' || f.category == category;
      if (!matchCat) return false;
      if (q.isEmpty) return true;
      return f.name.toLowerCase().contains(q) ||
          (f.aliases?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  /// Đồng bộ XP từ backend nếu server có hỗ trợ GET /users/xp/{device_id}
  Future<void> syncUserXpFromBackend() async {
    if (!_isConnected) return;
    try {
      final deviceId = await getOrCreateDeviceId();
      final res = await http
          .get(Uri.parse('$_baseUrl/users/xp/$deviceId'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map<String, dynamic>) {
          final backendXp = (decoded['total_xp'] as num?)?.toInt();
          if (backendXp != null) {
            _totalXp = backendXp;
            await _preferences.setInt(_kTotalXpKey, _totalXp);
            notifyListeners();
          }
        }
      }
    } catch (_) {
      // Giữ nguyên XP đã lưu cục bộ nếu backend cũ chưa bật endpoint này
    }
  }

  Future<Map<String, dynamic>> completeTask({
    required int foodId,
    required int methodId,
    required List<int> completedStepNumbers,
  }) async {
    final key = '$foodId:$methodId';

    if (!_isConnected && _isDemoFallback) {
      final already = _completedMethodKeys.contains(key);
      if (!already) {
        _completedMethodKeys.add(key);
        _totalXp += 5;
        await _preferences.setInt(_kTotalXpKey, _totalXp);
        await _preferences.setStringList(
          _kCompletedMethodsKey,
          _completedMethodKeys.toList(),
        );
        notifyListeners();
      }
      return {
        'xp_awarded': already ? 0 : 5,
        'total_xp': _totalXp,
        'already_completed': already,
      };
    }

    final deviceId = await getOrCreateDeviceId();
    final response = await http
        .post(
          Uri.parse('$_baseUrl/users/complete-task'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'device_id': deviceId,
            'food_id': foodId,
            'method_id': methodId,
            'completed_step_numbers': completedStepNumbers,
          }),
        )
        .timeout(const Duration(seconds: 10));

    final body = utf8.decode(response.bodyBytes);
    if (response.statusCode != 200) {
      throw Exception('Lỗi hoàn thành task (${response.statusCode}): $body');
    }

    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Response hoàn thành task không hợp lệ');
    }

    _completedMethodKeys.add(key);
    _totalXp = (decoded['total_xp'] as num?)?.toInt() ?? _totalXp;
    await _preferences.setInt(_kTotalXpKey, _totalXp);
    await _preferences.setStringList(
      _kCompletedMethodsKey,
      _completedMethodKeys.toList(),
    );
    notifyListeners();
    return decoded;
  }

  /// Tra cứu thông tin bảo quản thật từ SQLite theo tên món
  Future<FoodGuide> resolveFoodGuide(String name) async {
    final lower = name.trim().toLowerCase();

    for (final f in _allCachedFoods) {
      if (f.name.toLowerCase().contains(lower) ||
          lower.contains(f.name.toLowerCase()) ||
          (f.aliases?.toLowerCase().contains(lower) ?? false)) {
        return f;
      }
    }

    if (_isConnected) {
      try {
        final uri = Uri.parse('$_baseUrl/foods/')
            .replace(queryParameters: {'q': name.trim()});
        final res = await http.get(uri).timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final List<dynamic> data = jsonDecode(utf8.decode(res.bodyBytes));
          if (data.isNotEmpty) {
            return FoodGuide.fromJson(data.first as Map<String, dynamic>);
          }
        }
      } catch (_) {}
    }

    // Fallback tối thiểu nếu thực phẩm chưa có trong SQLite
    return FoodGuide(
      id: 0,
      name: name,
      category: 'Chưa phân loại',
      methods: const [
        PreservationMethod(
          id: 0,
          foodId: 0,
          methodLabel: 'Ngăn mát tiêu chuẩn',
          storageZone: 'Ngăn mát (2°C - 4°C)',
          shelfLifeText: '3 - 5 ngày',
          isDefault: true,
          steps: [
            PreservationStep(
              stepNumber: 1,
              instruction:
                  'Làm sạch sơ bộ và thấm khô bề mặt thực phẩm bằng khăn giấy.',
              whyNote:
                  'Bề mặt khô hạn chế vi khuẩn phát triển và giúp thực phẩm giữ tươi lâu hơn.',
            ),
            PreservationStep(
              stepNumber: 2,
              instruction: 'Cho vào hộp kín hoặc túi zip ép bớt không khí trước khi đặt vào ngăn mát.',
              whyNote:
                  'Bao kín ngăn oxy, hơi ẩm và nhiễm khuẩn chéo làm thực phẩm hỏng.',
            ),
          ],
        ),
      ],
    );
  }

  /// Tìm FoodGuide tương ứng với một PantryItem để mở màn hình hướng dẫn
  Future<FoodGuide> resolveGuideForPantryItem(PantryItem item) async {
    if (item.foodId > 0) {
      for (final f in _allCachedFoods) {
        if (f.id == item.foodId) return f;
      }
      if (_isConnected) {
        try {
          final res = await http
              .get(Uri.parse('$_baseUrl/foods/${item.foodId}'))
              .timeout(const Duration(seconds: 4));
          if (res.statusCode == 200) {
            return FoodGuide.fromJson(
              jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>,
            );
          }
        } catch (_) {}
      }
    }
    return resolveFoodGuide(item.foodName);
  }

  /// Gửi ảnh chụp thật lên AI Vision trên FastAPI (/detect-table hoặc /ocr/scan)
  Future<List<DetectedFoodItem>> detectFoodsFromImage({
    required Uint8List imageBytes,
    required bool isReceiptMode,
  }) async {
    if (!_isConnected && _isDemoFallback) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      final demoNames = isReceiptMode
          ? ['Thịt ba chỉ heo', 'Rau muống', 'Trứng gà ta']
          : ['Cá hồi phi lê', 'Cà rốt', 'Rau muống'];
      final results = <DetectedFoodItem>[];
      for (final n in demoNames) {
        final guide = await resolveFoodGuide(n);
        results.add(DetectedFoodItem(detectedName: n, matchedGuide: guide));
      }
      return results;
    }

    final endpoint = isReceiptMode ? '/ocr/scan' : '/detect-table';
    final req = http.MultipartRequest('POST', Uri.parse('$_baseUrl$endpoint'));
    req.files.add(
      http.MultipartFile.fromBytes('file', imageBytes, filename: 'capture.jpg'),
    );

    final streamed = await req.send().timeout(const Duration(seconds: 90));
    final body = await streamed.stream.bytesToString();

    if (streamed.statusCode == 200) {
      final decoded = jsonDecode(body);
      final List<dynamic> names = decoded['items'] ?? const [];
      final results = <DetectedFoodItem>[];
      for (final n in names) {
        final foodName = n.toString();
        final guide = await resolveFoodGuide(foodName);
        results.add(
          DetectedFoodItem(detectedName: foodName, matchedGuide: guide),
        );
      }
      return results;
    } else {
      throw Exception('Lỗi từ Server (${streamed.statusCode}): $body');
    }
  }

  // ===========================================================================
  // QUẢN LÝ KHO TỦ LẠNH (NOWASTE INVENTORY) LƯU CỤC BỘ BỀN VỮNG
  // ===========================================================================

  Future<void> _loadPantryItems() async {
    final raw = await _preferences.getString(_kPantryItemsKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      _pantryItems = decoded
          .map((e) => PantryItem.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _savePantryItems() async {
    final encoded = jsonEncode(_pantryItems.map((e) => e.toJson()).toList());
    await _preferences.setString(_kPantryItemsKey, encoded);
  }

  Future<void> _syncStorageFromBackend() async {
    if (!_isConnected || _isSyncingStorage) return;
    _isSyncingStorage = true;
    try {
      final deviceId = await getOrCreateDeviceId();
      final migrationKey =
          'ecofood_storage_imported_${base64UrlEncode(utf8.encode('$_baseUrl|$deviceId'))}';
      final imported = await _preferences.getBool(migrationKey) ?? false;
      if (!imported) {
        final legacyItems = _pantryItems
            .where(
              (item) =>
                  item.storageId == null &&
                  item.status.isActive &&
                  item.foodId > 0 &&
                  item.methodId > 0,
            )
            .toList();
        for (final item in legacyItems) {
          final response = await http
              .post(
                Uri.parse('$_baseUrl/storage/items'),
                headers: const {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'device_id': deviceId,
                  'food_id': item.foodId,
                  'method_id': item.methodId,
                  'initial_condition': item.initialCondition.apiValue,
                  'package_expiry':
                      '${item.expiresAt.year.toString().padLeft(4, '0')}-'
                      '${item.expiresAt.month.toString().padLeft(2, '0')}-'
                      '${item.expiresAt.day.toString().padLeft(2, '0')}',
                }),
              )
              .timeout(const Duration(seconds: 10));
          final body = utf8.decode(response.bodyBytes);
          if (response.statusCode != 201) {
            throw Exception(
              'Không nhập được món cũ "${item.foodName}" '
              '(${response.statusCode}): $body',
            );
          }
          final decoded = jsonDecode(body) as Map<String, dynamic>;
          final itemJson = decoded['item'];
          if (itemJson is Map<String, dynamic>) {
            final index = _pantryItems.indexWhere((old) => old.uid == item.uid);
            if (index >= 0) {
              _pantryItems[index] = PantryItem.fromStorageApiJson(
                itemJson,
                guide: _guideForId(item.foodId),
              );
              await _savePantryItems();
            }
          }
        }
        await _preferences.setBool(migrationKey, true);
      }

      final response = await http
          .get(
            Uri.parse('$_baseUrl/storage/items')
                .replace(queryParameters: {'device_id': deviceId}),
          )
          .timeout(const Duration(seconds: 10));
      final body = utf8.decode(response.bodyBytes);
      if (response.statusCode != 200) {
        throw Exception(
          'Không tải được kho thực phẩm (${response.statusCode}): $body',
        );
      }
      final decoded = jsonDecode(body);
      if (decoded is! List<dynamic>) {
        throw const FormatException('Danh sách kho từ server không hợp lệ');
      }
      final remoteItems = decoded
          .map(
            (entry) => PantryItem.fromStorageApiJson(
              entry as Map<String, dynamic>,
              guide: _guideForId((entry['food_id'] as num?)?.toInt() ?? 0),
            ),
          )
          .toList();
      final localItems = _pantryItems.where((item) {
        return (item.storageId == null &&
                (!item.status.isActive ||
                    item.foodId <= 0 ||
                    item.methodId <= 0)) ||
            (item.storageId != null && !item.status.isActive);
      });
      _pantryItems = [...remoteItems, ...localItems];
      await _savePantryItems();
      notifyListeners();
    } on Exception catch (error) {
      _errorMessage = 'Không đồng bộ được Kho thực phẩm: $error';
      notifyListeners();
    } finally {
      _isSyncingStorage = false;
    }
  }

  FoodGuide? _guideForId(int foodId) {
    for (final guide in _allCachedFoods) {
      if (guide.id == foodId) return guide;
    }
    return null;
  }

  void _seedInitialPantryFromGuides(List<FoodGuide> guides) {
    final now = DateTime.now();
    final seeded = <PantryItem>[];
    for (int i = 0; i < guides.length && i < 4; i++) {
      final g = guides[i];
      final item = PantryItem.fromFoodGuide(
        g,
        addedAt: now.subtract(Duration(days: i == 0 ? 1 : 0)),
      );
      seeded.add(item);
    }
    _pantryItems = seeded;
    unawaited(_savePantryItems());
  }

  Future<PantryAddResult> addFoodToPantry(
    FoodGuide guide, {
    PreservationMethod? method,
    StorageZoneType? overrideZone,
    InitialFoodCondition initialCondition = InitialFoodCondition.fresh,
    DateTime? packageExpiry,
    String quantityNote = '1 phần',
  }) async {
    if (method == null && guide.defaultMethod != null) {
      method = guide.defaultMethod;
    }
    if (_isConnected && guide.id > 0 && method != null && method.id > 0) {
      final deviceId = await getOrCreateDeviceId();
      final response = await http
          .post(
            Uri.parse('$_baseUrl/storage/items'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'device_id': deviceId,
              'food_id': guide.id,
              'method_id': method.id,
              'initial_condition': initialCondition.apiValue,
              if (packageExpiry != null)
                'package_expiry':
                    '${packageExpiry.year.toString().padLeft(4, '0')}-'
                    '${packageExpiry.month.toString().padLeft(2, '0')}-'
                    '${packageExpiry.day.toString().padLeft(2, '0')}',
            }),
          )
          .timeout(const Duration(seconds: 10));
      final body = utf8.decode(response.bodyBytes);
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception(
          'Không lưu được thực phẩm (${response.statusCode}): $body',
        );
      }
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      if (decoded['requires_sensory_check'] == true) {
        return PantryAddResult(
          requiresSensoryCheck: true,
          spoilageSigns: List<String>.from(
            decoded['spoilage_signs'] ?? const [],
          ),
        );
      }
      final itemJson = decoded['item'];
      if (itemJson is! Map<String, dynamic>) {
        throw const FormatException('Phản hồi lưu thực phẩm không hợp lệ');
      }
      final item = PantryItem.fromStorageApiJson(itemJson, guide: guide);
      _pantryItems.insert(0, item);
      notifyListeners();
      await _savePantryItems();
      return PantryAddResult(item: item);
    }

    if (initialCondition == InitialFoodCondition.overnightOut) {
      return PantryAddResult(
        requiresSensoryCheck: true,
        spoilageSigns: guide.spoilageSigns,
      );
    }
    final item = PantryItem.fromFoodGuide(
      guide,
      method: method,
      overrideZone: overrideZone,
      initialCondition: initialCondition,
      packageExpiry: packageExpiry,
      quantityNote: quantityNote,
    );
    _pantryItems.insert(0, item);
    notifyListeners();
    await _savePantryItems();
    return PantryAddResult(item: item);
  }

  Future<List<PantryAddResult>> addMultipleDetectedToPantry(
    List<DetectedFoodItem> detectedItems, {
    required InitialFoodCondition initialCondition,
  }) async {
    final results = <PantryAddResult>[];
    for (final d in detectedItems) {
      if (!d.selectedForPantry) continue;
      final guide = d.matchedGuide ?? await resolveFoodGuide(d.detectedName);
      d.matchedGuide = guide;
      results.add(
        await addFoodToPantry(
          guide,
          initialCondition: initialCondition,
          packageExpiry: d.packageExpiry,
        ),
      );
    }
    notifyListeners();
    return results;
  }

  /// Nút 1 chạm "Cấp đông" phong cách NoWaste: chuyển sang phương pháp ngăn đông & gia hạn ngày dùng
  Future<PantryItem?> moveItemToFreezer(String uid) async {
    final idx = _pantryItems.indexWhere((i) => i.uid == uid);
    if (idx < 0) return null;

    final current = _pantryItems[idx];
    final guide = await resolveGuideForPantryItem(current);
    final freezerMethod = guide.freezerMethod;
    if (freezerMethod == null) {
      throw StateError('Không có phương pháp cấp đông cho ${guide.name}');
    }

    if (_isConnected && current.storageId != null) {
      final deviceId = await getOrCreateDeviceId();
      final response = await http
          .patch(
            Uri.parse('$_baseUrl/storage/items/${current.storageId}')
                .replace(queryParameters: {'device_id': deviceId}),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'method_id': freezerMethod.id}),
          )
          .timeout(const Duration(seconds: 10));
      final body = utf8.decode(response.bodyBytes);
      if (response.statusCode != 200) {
        throw Exception('Không chuyển được món vào ngăn đông: $body');
      }
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final itemJson = decoded['item'] as Map<String, dynamic>;
      final updated = PantryItem.fromStorageApiJson(itemJson, guide: guide);
      _pantryItems[idx] = updated;
      _totalXp = (decoded['total_xp'] as num?)?.toInt() ?? _totalXp;
      await _preferences.setInt(_kTotalXpKey, _totalXp);
      notifyListeners();
      await _savePantryItems();
      return updated;
    }

    final newShelfText = freezerMethod.shelfLifeText;
    final newDays = parseShelfLifeDays(newShelfText);
    final now = DateTime.now();

    final updated = current.copyWith(
      methodId: freezerMethod.id,
      methodLabel: freezerMethod.methodLabel,
      storageZoneText: freezerMethod.storageZone,
      shelfLifeText: newShelfText,
      totalShelfLifeDays: newDays,
      addedAt: now,
      expiresAt: now.add(Duration(days: newDays)),
    );

    _pantryItems[idx] = updated;
    notifyListeners();
    await _savePantryItems();
    return updated;
  }

  Future<void> updatePantryItemStatus(
    String uid,
    PantryItemStatus newStatus,
  ) async {
    final idx = _pantryItems.indexWhere((i) => i.uid == uid);
    if (idx < 0) return;
    final current = _pantryItems[idx];
    if (_isConnected && current.storageId != null) {
      if (newStatus == PantryItemStatus.active ||
          newStatus == PantryItemStatus.safe ||
          newStatus == PantryItemStatus.useSoon ||
          newStatus == PantryItemStatus.expired) {
        throw StateError('Không thể đặt lại trạng thái kho qua ứng dụng');
      }
      final deviceId = await getOrCreateDeviceId();
      final response = await http
          .patch(
            Uri.parse('$_baseUrl/storage/items/${current.storageId}')
                .replace(queryParameters: {'device_id': deviceId}),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'status': newStatus.name}),
          )
          .timeout(const Duration(seconds: 10));
      final body = utf8.decode(response.bodyBytes);
      if (response.statusCode != 200) {
        throw Exception('Không cập nhật được món trong kho: $body');
      }
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final itemJson = decoded['item'] as Map<String, dynamic>;
      _pantryItems[idx] = PantryItem.fromStorageApiJson(
        itemJson,
        guide: _guideForId(current.foodId),
      );
      _totalXp = (decoded['total_xp'] as num?)?.toInt() ?? _totalXp;
      await _preferences.setInt(_kTotalXpKey, _totalXp);
      notifyListeners();
      await _savePantryItems();
      return;
    }
    _pantryItems[idx] = _pantryItems[idx].copyWith(status: newStatus);
    notifyListeners();
    await _savePantryItems();
  }

  Future<Map<String, dynamic>> checkSensorySigns({
    required FoodGuide food,
    required Map<String, bool> answers,
    required InitialFoodCondition initialCondition,
    PreservationMethod? method,
    DateTime? packageExpiry,
    bool? isIntact,
    String? storageContext,
  }) async {
    final selectedMethod = method ?? food.defaultMethod;
    if (_isConnected && food.id > 0) {
      final deviceId = await getOrCreateDeviceId();
      final response = await http
          .post(
            Uri.parse('$_baseUrl/storage/items/sensory-check'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'device_id': deviceId,
              'food_id': food.id,
              'answers': answers,
              'initial_condition': initialCondition.apiValue,
              'is_intact': isIntact,
              'storage_context': storageContext,
              'method_id': selectedMethod?.id,
              'package_expiry': packageExpiry == null
                  ? null
                  : '${packageExpiry.year.toString().padLeft(4, '0')}-'
                        '${packageExpiry.month.toString().padLeft(2, '0')}-'
                        '${packageExpiry.day.toString().padLeft(2, '0')}',
            }),
          )
          .timeout(const Duration(seconds: 10));
      final body = utf8.decode(response.bodyBytes);
      if (response.statusCode != 200) {
        throw Exception(
          'Không kiểm tra được dấu hiệu (${response.statusCode}): $body',
        );
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Phản hồi kiểm tra cảm quan không hợp lệ');
      }
      final itemJson = decoded['item'];
      if (itemJson is Map<String, dynamic>) {
        final item = PantryItem.fromStorageApiJson(itemJson, guide: food);
        final existingIndex = _pantryItems.indexWhere(
          (existing) => existing.storageId == item.storageId,
        );
        if (existingIndex < 0) {
          _pantryItems.insert(0, item);
        } else {
          _pantryItems[existingIndex] = item;
        }
        notifyListeners();
        await _savePantryItems();
      }
      return decoded;
    }

    final hasSigns = answers.values.any((answer) => answer);
    late String action;
    late String message;
    PantryItem? storedItem;
    if (hasSigns) {
      action = 'discard';
      message = 'Có dấu hiệu hư hỏng. Cảnh báo loại bỏ thực phẩm.';
    } else if (initialCondition != InitialFoodCondition.overnightOut) {
      action = 'cook_today';
      message =
          'Không thấy dấu hiệu hư hỏng rõ ràng. Hãy chế biến chín kỹ '
          'ngay trong hôm nay; cảm quan không thể chứng minh thực phẩm an toàn.';
    } else if (food.overnightOutPolicy == 'discard') {
      action = 'discard';
      message =
          'Thực phẩm thuộc nhóm dễ hỏng đã để ngoài qua đêm. Cảm quan '
          'không thể xác nhận an toàn; khuyến nghị loại bỏ.';
    } else if (food.overnightOutPolicy == 'intact_produce' &&
        isIntact == true) {
      action = 'use_today';
      message =
          'Món rau củ còn nguyên, chưa cắt. Không cần tự động loại bỏ '
          'chỉ vì để ngoài qua đêm; hãy làm lạnh và dùng trong hôm nay. Cảm quan '
          'không bảo đảm an toàn.';
    } else if (food.overnightOutPolicy == 'intact_produce' &&
        isIntact == false) {
      action = 'discard';
      message =
          'Rau củ đã cắt, dập hoặc không còn nguyên vẹn và để ngoài '
          'qua đêm. Khuyến nghị loại bỏ.';
    } else if (food.overnightOutPolicy == 'check_storage' &&
        storageContext == 'chilled_or_label_requires') {
      action = 'discard';
      message =
          'Thực phẩm đã được giữ lạnh hoặc bao bì yêu cầu bảo quản lạnh '
          'nhưng đã để ngoài qua đêm. Khuyến nghị loại bỏ.';
    } else {
      action = 'check_storage';
      message =
          'Hãy kiểm tra hướng dẫn bảo quản trên bao bì hoặc nguồn an '
          'toàn thực phẩm phù hợp; nếu không xác minh được, hãy loại bỏ. Cảm '
          'quan không thể chứng minh thực phẩm an toàn.';
    }
    if (action == 'use_today' && packageExpiry != null) {
      final today = DateTime.now();
      final expiryDate = DateTime(
        packageExpiry.year,
        packageExpiry.month,
        packageExpiry.day,
      );
      if (expiryDate.isBefore(DateTime(today.year, today.month, today.day))) {
        action = 'discard';
        message = 'HSD trên bao bì đã qua. Không lưu món này vào kho.';
      }
    }
    if (action == 'use_today' && selectedMethod != null) {
      storedItem = PantryItem.fromFoodGuide(
        food,
        method: selectedMethod,
        initialCondition: initialCondition,
        packageExpiry: packageExpiry,
      );
      _pantryItems.insert(0, storedItem);
      notifyListeners();
      await _savePantryItems();
    }
    return {
      'action': action,
      'has_spoilage_signs': hasSigns,
      'message': message,
      'item': storedItem?.toJson(),
    };
  }

  Future<void> removePantryItem(String uid) async {
    _pantryItems.removeWhere((i) => i.uid == uid);
    notifyListeners();
    await _savePantryItems();
  }

  int countActiveByZone(StorageZoneType? zone) {
    if (zone == null) return activePantryItems.length;
    return activePantryItems.where((i) => i.zoneType == zone).length;
  }

  /// Bản sao dữ liệu chuẩn từ seed.py dùng khi chạy Demo ngoại tuyến
  List<FoodGuide> _buildSeedDemoFoods() {
    return const [
      FoodGuide(
        id: 1,
        name: 'Thịt ba chỉ heo',
        aliases: 'thịt ba rọi, thịt lợn, pork belly',
        category: 'Thịt cá',
        thumbnailUrl: 'https://images.unsplash.com/photo-1607623814075-e51df1bdc82f?w=500',
        overnightOutPolicy: 'discard',
        methods: [
          PreservationMethod(
            id: 1,
            foodId: 1,
            methodLabel: 'Ngăn mát (ngắn ngày)',
            storageZone: 'Ngăn mát (0°C - 4°C)',
            shelfLifeText: '1 - 2 ngày',
            isDefault: true,
            steps: [
              PreservationStep(
                stepNumber: 1,
                instruction: 'Dùng khăn giấy sạch thấm khô hoàn toàn nước và máu thừa trên bề mặt miếng thịt (không rửa lại bằng nước lã nếu chưa nấu ngay).',
                whyNote: 'Nước và máu thừa tạo môi trường ẩm, làm vi khuẩn phát triển nhanh hơn.',
                substitutes: [
                  MaterialSubstitute(
                    material: 'khăn giấy sạch',
                    alternatives: [
                      'khăn vải xô sạch vắt kiệt nước',
                      'để thịt trên rổ thưa cho ráo tự nhiên 5–10 phút',
                    ],
                  ),
                ],
              ),
              PreservationStep(
                stepNumber: 2,
                instruction: 'Quấn kín miếng thịt bằng 2 lớp màng bọc thực phẩm hoặc đặt vào hộp thủy tinh có nắp đậy kín khí.',
                whyNote: 'Bao kín hạn chế oxy, hút ẩm và ngăn nhiễm khuẩn chéo trong tủ lạnh.',
                substitutes: [
                  MaterialSubstitute(
                    material: 'màng bọc thực phẩm',
                    alternatives: [
                      'túi zip khóa kéo ép hết khí',
                      'túi nilon sạch buộc chặt miệng',
                    ],
                  ),
                  MaterialSubstitute(
                    material: 'hộp thủy tinh',
                    alternatives: [
                      'hộp nhựa thực phẩm PP5 có gioăng kín',
                      'bát sứ bọc kín miệng bằng túi nilon và dây thun',
                    ],
                  ),
                ],
              ),
              PreservationStep(
                stepNumber: 3,
                instruction: 'Đặt ở ngăn dưới cùng của ngăn mát (nơi có nhiệt độ lạnh sâu nhất) và tách riêng khỏi rau ăn sống.',
                whyNote: 'Ngăn dưới cùng tránh nước thịt rơi xuống rau và mức nhiệt thường ổn định.',
              ),
            ],
          ),
          PreservationMethod(
            id: 2,
            foodId: 1,
            methodLabel: 'Ngăn đông (dài ngày)',
            storageZone: 'Ngăn đông (-18°C)',
            shelfLifeText: '30 - 45 ngày',
            isDefault: false,
            steps: [
              PreservationStep(
                stepNumber: 1,
                instruction: 'Cắt thịt thành từng phần vừa đủ cho 1 bữa ăn để tránh phải rã đông nhiều lần làm mất chất.',
              ),
              PreservationStep(
                stepNumber: 2,
                instruction: 'Bọc kín bằng màng bọc thực phẩm, cho vào túi zip ép hết không khí ra ngoài và ghi chú ngày cấp đông.',
                substitutes: [
                  MaterialSubstitute(
                    material: 'túi zip',
                    alternatives: [
                      'túi nilon loại dày (dùng ống hút hút bớt khí trước khi buộc)',
                      'hộp nhựa chịu lạnh có nắp kín',
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      FoodGuide(
        id: 2,
        name: 'Rau muống',
        aliases: 'rau muống nước, rau muống hạt, water spinach',
        category: 'Rau củ',
        thumbnailUrl: 'https://images.unsplash.com/photo-1540420773420-3366772f4999?w=500',
        overnightOutPolicy: 'intact_produce',
        methods: [
          PreservationMethod(
            id: 3,
            foodId: 2,
            methodLabel: 'Ngăn mát bọc giấy hút ẩm',
            storageZone: 'Ngăn mát rau củ (5°C - 8°C)',
            shelfLifeText: '3 - 4 ngày',
            isDefault: true,
            steps: [
              PreservationStep(
                stepNumber: 1,
                instruction: 'Nhặt bỏ lá vàng, lá sâu nhưng tuyệt đối KHÔNG rửa rau trước khi cho vào tủ lạnh để tránh đọng nước gây úng.',
              ),
              PreservationStep(
                stepNumber: 2,
                instruction: 'Dùng giấy báo hoặc khăn giấy khô quấn quanh bó rau để hút ẩm dư thừa, sau đó cho vào túi nilon đục vài lỗ thoáng khí.',
                substitutes: [
                  MaterialSubstitute(
                    material: 'giấy báo',
                    alternatives: [
                      'giấy A4 trắng không mực',
                      'túi giấy kraft đựng bánh mì',
                      'khăn vải cotton khô sạch',
                    ],
                  ),
                ],
              ),
              PreservationStep(
                stepNumber: 3,
                instruction: 'Đặt nhẹ nhàng vào hộc đựng rau củ ở đáy tủ lạnh, tránh để vật nặng đè lên làm dập lá.',
              ),
            ],
          ),
        ],
      ),
      FoodGuide(
        id: 3,
        name: 'Cà rốt',
        aliases: 'củ cải đỏ, carrot',
        category: 'Rau củ',
        thumbnailUrl: 'https://images.unsplash.com/photo-1598170845058-32b9d6a5da37?w=500',
        overnightOutPolicy: 'intact_produce',
        methods: [
          PreservationMethod(
            id: 4,
            foodId: 3,
            methodLabel: 'Ngăn mát (cắt cuống)',
            storageZone: 'Ngăn mát (2°C - 5°C)',
            shelfLifeText: '2 - 3 tuần',
            isDefault: true,
            steps: [
              PreservationStep(
                stepNumber: 1,
                instruction: 'Cắt bỏ phần cuống lá xanh sát đầu củ vì phần cuống sẽ hút ngược độ ẩm làm củ nhanh mềm héo.',
              ),
              PreservationStep(
                stepNumber: 2,
                instruction: 'Lau sạch đất bám bằng khăn khô (không rửa nước), bọc từng củ bằng giấy ăn rồi cho vào túi zip để ngăn mát.',
                substitutes: [
                  MaterialSubstitute(
                    material: 'giấy ăn',
                    alternatives: ['giấy báo sạch', 'khăn xô mỏng khô'],
                  ),
                ],
              ),
            ],
          ),
          PreservationMethod(
            id: 5,
            foodId: 3,
            methodLabel: 'Ngăn đông (chần sơ)',
            storageZone: 'Ngăn đông (-18°C)',
            shelfLifeText: '3 - 6 tháng',
            isDefault: false,
            steps: [
              PreservationStep(
                stepNumber: 1,
                instruction: 'Gọt vỏ, thái hạt lựu hoặc khoanh tròn rồi chần qua nước sôi 2 phút, vớt ngay vào tô nước đá lạnh.',
              ),
              PreservationStep(
                stepNumber: 2,
                instruction: 'Để thật ráo nước, dàn đều vào túi zip ép hết khí và bảo quản trong ngăn đông.',
              ),
            ],
          ),
        ],
      ),
      FoodGuide(
        id: 4,
        name: 'Trứng gà ta',
        aliases: 'trứng gà, trứng vịt, egg',
        category: 'Sữa & Trứng',
        thumbnailUrl: 'https://images.unsplash.com/photo-1582722872445-44dc5f7e3c8f?w=500',
        overnightOutPolicy: 'check_storage',
        methods: [
          PreservationMethod(
            id: 6,
            foodId: 4,
            methodLabel: 'Ngăn mát (đầu to hướng lên)',
            storageZone: 'Ngăn mát (3°C - 5°C)',
            shelfLifeText: '3 - 4 tuần',
            isDefault: true,
            steps: [
              PreservationStep(
                stepNumber: 1,
                instruction: 'Không rửa trứng bằng nước trước khi cất vì sẽ làm mất lớp màng bảo vệ tự nhiên chống vi khuẩn trên vỏ trứng.',
              ),
              PreservationStep(
                stepNumber: 2,
                instruction: 'Xếp trứng vào khay sao cho ĐẦU TO HƯỚNG LÊN TRÊN, đầu nhọn hướng xuống dưới để giữ túi khí ổn định.',
                substitutes: [
                  MaterialSubstitute(
                    material: 'khay',
                    alternatives: [
                      'vỉ giấy hoặc vỉ nhựa đi kèm lúc mua trứng',
                      'hộp nhựa sâu lòng lót khăn mềm ở đáy',
                    ],
                  ),
                ],
              ),
              PreservationStep(
                stepNumber: 3,
                instruction: 'Đặt khay trứng ở kệ giữa bên trong ngăn mát thay vì cánh cửa tủ để tránh sốc nhiệt khi đóng mở.',
              ),
            ],
          ),
        ],
      ),
      FoodGuide(
        id: 5,
        name: 'Cá hồi phi lê',
        aliases: 'cá hồi, salmon',
        category: 'Thịt cá',
        thumbnailUrl: 'https://images.unsplash.com/photo-1599084993091-1cb5c0721cc6?w=500',
        overnightOutPolicy: 'discard',
        methods: [
          PreservationMethod(
            id: 7,
            foodId: 5,
            methodLabel: 'Ngăn mát (dùng trong ngày)',
            storageZone: 'Ngăn đông mềm / Ngăn mát sâu (0°C - 2°C)',
            shelfLifeText: '1 - 2 ngày',
            isDefault: true,
            steps: [
              PreservationStep(
                stepNumber: 1,
                instruction: 'Dùng khăn giấy thấm khô bề mặt miếng cá, bọc kín bằng màng bọc thực phẩm để tránh ám mùi sang thực phẩm khác.',
              ),
              PreservationStep(
                stepNumber: 2,
                instruction: 'Đặt hộp cá lên trên một khay đá viên nhỏ bên trong ngăn mát để giữ nhiệt độ luôn sát 0°C.',
              ),
            ],
          ),
          PreservationMethod(
            id: 8,
            foodId: 5,
            methodLabel: 'Ngăn đông (hút chân không)',
            storageZone: 'Ngăn đông (-18°C)',
            shelfLifeText: '2 - 3 tháng',
            isDefault: false,
            steps: [
              PreservationStep(
                stepNumber: 1,
                instruction: 'Bọc chặt từng lát cá bằng màng bọc thực phẩm, sau đó cho vào túi zip hút chân không.',
              ),
              PreservationStep(
                stepNumber: 2,
                instruction: 'Khi dùng, chuyển cá xuống ngăn mát rã đông từ từ qua đêm trước khi chế biến.',
              ),
            ],
          ),
        ],
      ),
    ];
  }
}
