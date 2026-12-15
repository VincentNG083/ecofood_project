import 'food_guide.dart';

enum StorageZoneType {
  fridge,
  freezer,
  pantry;

  String get label {
    switch (this) {
      case StorageZoneType.fridge:
        return 'Ngăn mát';
      case StorageZoneType.freezer:
        return 'Ngăn đông';
      case StorageZoneType.pantry:
        return 'Tủ khô';
    }
  }

  static StorageZoneType fromStorageZoneText(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('ngăn đông') && !lower.contains('đông mềm')) {
      return StorageZoneType.freezer;
    }
    if (lower.contains('tủ khô') ||
        lower.contains('nhiệt độ phòng') ||
        lower.contains('khô ráo')) {
      return StorageZoneType.pantry;
    }
    return StorageZoneType.fridge;
  }

  static StorageZoneType fromName(String raw) {
    for (final z in StorageZoneType.values) {
      if (z.name == raw) return z;
    }
    return StorageZoneType.fridge;
  }
}

enum PantryItemStatus {
  active,
  safe,
  useSoon,
  expired,
  consumed,
  discarded;

  bool get isActive =>
      this == PantryItemStatus.active ||
      this == PantryItemStatus.safe ||
      this == PantryItemStatus.useSoon ||
      this == PantryItemStatus.expired;

  static PantryItemStatus fromName(String raw) {
    if (raw == 'use_soon') return PantryItemStatus.useSoon;
    for (final s in PantryItemStatus.values) {
      if (s.name == raw) return s;
    }
    return PantryItemStatus.active;
  }
}

enum InitialFoodCondition {
  fresh,
  roomTempFewHours,
  overnightOut;

  String get apiValue {
    switch (this) {
      case InitialFoodCondition.fresh:
        return 'fresh';
      case InitialFoodCondition.roomTempFewHours:
        return 'room_temp_few_hours';
      case InitialFoodCondition.overnightOut:
        return 'overnight_out';
    }
  }
}

enum FreshnessLevel {
  fresh, // > 3 ngày
  soon, // 1 - 3 ngày
  urgent, // <= 0 ngày hoặc hôm nay
}

/// Phân tích chuỗi thời hạn tiếng Việt từ database (VD: "1 - 2 ngày", "2 - 3 tuần", "3 - 6 tháng")
int parseShelfLifeDays(String shelfLifeText) {
  final lower = shelfLifeText.toLowerCase();
  final matches = RegExp(r'\d+').allMatches(lower).toList();
  if (matches.isEmpty) return 3;

  // Lấy số lớn nhất trong khoảng (VD: "1 - 2 ngày" -> 2, "30 - 45 ngày" -> 45)
  final numbers = matches
      .map((m) => int.tryParse(m.group(0) ?? '') ?? 0)
      .where((n) => n > 0)
      .toList();
  if (numbers.isEmpty) return 3;
  final baseValue = numbers.last;

  if (lower.contains('tháng')) return baseValue * 30;
  if (lower.contains('tuần')) return baseValue * 7;
  if (lower.contains('năm')) return baseValue * 365;
  return baseValue;
}

int estimateFoodValueVnd(String category) {
  switch (category) {
    case 'Thịt cá':
      return 65000;
    case 'Sữa & Trứng':
      return 38000;
    case 'Rau củ':
      return 22000;
    case 'Đồ khô':
      return 35000;
    default:
      return 30000;
  }
}

class PantryItem {
  final String uid;
  final int foodId;
  final String foodName;
  final String category;
  final String? thumbnailUrl;
  final int methodId;
  final String methodLabel;
  final String storageZoneText;
  final StorageZoneType zoneType;
  final String shelfLifeText;
  final int totalShelfLifeDays;
  final DateTime addedAt;
  final DateTime expiresAt;
  final PantryItemStatus status;
  final InitialFoodCondition initialCondition;
  final DateTime? packageExpiry;
  final bool priorityAlert;
  final int? storageId;
  final int estimatedValueVnd;
  final String quantityNote;

  const PantryItem({
    required this.uid,
    required this.foodId,
    required this.foodName,
    required this.category,
    this.thumbnailUrl,
    required this.methodId,
    required this.methodLabel,
    required this.storageZoneText,
    required this.zoneType,
    required this.shelfLifeText,
    required this.totalShelfLifeDays,
    required this.addedAt,
    required this.expiresAt,
    this.status = PantryItemStatus.active,
    this.initialCondition = InitialFoodCondition.fresh,
    this.packageExpiry,
    this.priorityAlert = false,
    this.storageId,
    this.estimatedValueVnd = 35000,
    this.quantityNote = '1 phần',
  });

  int get daysRemaining {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final exp = DateTime(expiresAt.year, expiresAt.month, expiresAt.day);
    return exp.difference(today).inDays;
  }

  /// Tỷ lệ độ tươi còn lại (0.0 -> 1.0) cho thanh tiến trình phong cách NoWaste
  double get freshnessProgress {
    if (totalShelfLifeDays <= 0) return 0.0;
    if (daysRemaining <= 0) return 0.08;
    final ratio = daysRemaining / totalShelfLifeDays;
    return ratio.clamp(0.1, 1.0);
  }

  FreshnessLevel get freshnessLevel {
    if (status == PantryItemStatus.expired || daysRemaining < 0) {
      return FreshnessLevel.urgent;
    }
    if (priorityAlert || status == PantryItemStatus.useSoon) {
      return FreshnessLevel.urgent;
    }
    if (daysRemaining <= 1) return FreshnessLevel.urgent;
    if (daysRemaining <= 3) return FreshnessLevel.soon;
    return FreshnessLevel.fresh;
  }

  String get remainingBadgeText {
    final d = daysRemaining;
    if (initialCondition == InitialFoodCondition.overnightOut &&
        priorityAlert) {
      return 'Dùng trong hôm nay';
    }
    if (d < 0) return 'Quá hạn ${-d} ngày';
    if (d == 0) return 'Dùng trong hôm nay';
    if (d == 1) return 'Còn 1 ngày';
    if (d >= 30) {
      final months = (d / 30).floor();
      return 'Còn ~$months tháng';
    }
    return 'Còn $d ngày';
  }

  PantryItem copyWith({
    int? methodId,
    String? methodLabel,
    String? storageZoneText,
    StorageZoneType? zoneType,
    String? shelfLifeText,
    int? totalShelfLifeDays,
    DateTime? addedAt,
    DateTime? expiresAt,
    PantryItemStatus? status,
    InitialFoodCondition? initialCondition,
    DateTime? packageExpiry,
    bool? priorityAlert,
    String? quantityNote,
  }) {
    return PantryItem(
      uid: uid,
      foodId: foodId,
      foodName: foodName,
      category: category,
      thumbnailUrl: thumbnailUrl,
      methodId: methodId ?? this.methodId,
      methodLabel: methodLabel ?? this.methodLabel,
      storageZoneText: storageZoneText ?? this.storageZoneText,
      zoneType: zoneType ?? this.zoneType,
      shelfLifeText: shelfLifeText ?? this.shelfLifeText,
      totalShelfLifeDays: totalShelfLifeDays ?? this.totalShelfLifeDays,
      addedAt: addedAt ?? this.addedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      status: status ?? this.status,
      initialCondition: initialCondition ?? this.initialCondition,
      packageExpiry: packageExpiry ?? this.packageExpiry,
      priorityAlert: priorityAlert ?? this.priorityAlert,
      storageId: storageId,
      estimatedValueVnd: estimatedValueVnd,
      quantityNote: quantityNote ?? this.quantityNote,
    );
  }

  factory PantryItem.fromFoodGuide(
    FoodGuide guide, {
    PreservationMethod? method,
    StorageZoneType? overrideZone,
    DateTime? addedAt,
    InitialFoodCondition initialCondition = InitialFoodCondition.fresh,
    DateTime? packageExpiry,
    String quantityNote = '1 phần',
  }) {
    final selectedMethod = method ?? guide.defaultMethod;
    final zoneText = selectedMethod?.storageZone ?? 'Ngăn mát (2°C - 4°C)';
    final zoneType =
        overrideZone ?? StorageZoneType.fromStorageZoneText(zoneText);
    final shelfText = selectedMethod?.shelfLifeText ?? '3 - 5 ngày';
    final totalDays = parseShelfLifeDays(shelfText);
    final start = addedAt ?? DateTime.now();
    final conditionDays = switch (initialCondition) {
      InitialFoodCondition.fresh => totalDays,
      InitialFoodCondition.roomTempFewHours => (totalDays / 2).ceil(),
      InitialFoodCondition.overnightOut => 1,
    };
    final storageDeadline = start.add(Duration(days: conditionDays));
    final packageDeadline = packageExpiry == null
        ? null
        : DateTime(
            packageExpiry.year,
            packageExpiry.month,
            packageExpiry.day,
            23,
            59,
            59,
          );
    final estimatedExpiry =
        packageDeadline == null || storageDeadline.isBefore(packageDeadline)
        ? storageDeadline
        : packageDeadline;

    return PantryItem(
      uid: '${guide.id}_${DateTime.now().microsecondsSinceEpoch}',
      foodId: guide.id,
      foodName: guide.name,
      category: guide.category,
      thumbnailUrl: guide.thumbnailUrl,
      methodId: selectedMethod?.id ?? 0,
      methodLabel: selectedMethod?.methodLabel ?? 'Bảo quản tiêu chuẩn',
      storageZoneText: zoneText,
      zoneType: zoneType,
      shelfLifeText: shelfText,
      totalShelfLifeDays: totalDays,
      addedAt: start,
      expiresAt: estimatedExpiry,
      status: initialCondition == InitialFoodCondition.overnightOut
          ? PantryItemStatus.useSoon
          : PantryItemStatus.active,
      initialCondition: initialCondition,
      packageExpiry: packageExpiry,
      priorityAlert: initialCondition != InitialFoodCondition.fresh,
      estimatedValueVnd: estimateFoodValueVnd(guide.category),
      quantityNote: quantityNote,
    );
  }

  factory PantryItem.fromStorageApiJson(
    Map<String, dynamic> json, {
    FoodGuide? guide,
  }) {
    final added =
        DateTime.tryParse((json['stored_at'] ?? '').toString()) ??
        DateTime.now();
    final expires =
        DateTime.tryParse((json['estimated_expiry'] ?? '').toString()) ??
        added.add(const Duration(days: 3));
    final packageExpiry = DateTime.tryParse(
      (json['package_expiry'] ?? '').toString(),
    );
    final rawCondition = (json['initial_condition'] ?? 'fresh').toString();
    final condition = InitialFoodCondition.values.firstWhere(
      (value) => value.apiValue == rawCondition,
      orElse: () => InitialFoodCondition.fresh,
    );
    final category = (json['category'] ?? guide?.category ?? 'Rau củ')
        .toString();
    final id = (json['id'] as num?)?.toInt();
    return PantryItem(
      uid: id == null ? '' : 'storage_$id',
      storageId: id,
      foodId: (json['food_id'] as num?)?.toInt() ?? guide?.id ?? 0,
      foodName: (json['food_name'] ?? guide?.name ?? '').toString(),
      category: category,
      thumbnailUrl: guide?.thumbnailUrl,
      methodId: (json['method_id'] as num?)?.toInt() ?? 0,
      methodLabel: (json['method_label'] ?? 'Bảo quản tiêu chuẩn').toString(),
      storageZoneText: (json['storage_zone'] ?? 'Ngăn mát').toString(),
      zoneType: StorageZoneType.fromStorageZoneText(
        (json['storage_zone'] ?? 'Ngăn mát').toString(),
      ),
      shelfLifeText: (json['shelf_life_text'] ?? '3 ngày').toString(),
      totalShelfLifeDays: parseShelfLifeDays(
        (json['shelf_life_text'] ?? '3 ngày').toString(),
      ),
      addedAt: added,
      expiresAt: expires,
      status: PantryItemStatus.fromName((json['status'] ?? 'safe').toString()),
      initialCondition: condition,
      packageExpiry: packageExpiry,
      priorityAlert: json['priority_alert'] == true,
      estimatedValueVnd: estimateFoodValueVnd(category),
    );
  }

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'food_id': foodId,
    'food_name': foodName,
    'category': category,
    'thumbnail_url': thumbnailUrl,
    'method_id': methodId,
    'method_label': methodLabel,
    'storage_zone_text': storageZoneText,
    'zone_type': zoneType.name,
    'shelf_life_text': shelfLifeText,
    'total_shelf_life_days': totalShelfLifeDays,
    'added_at': addedAt.toIso8601String(),
    'expires_at': expiresAt.toIso8601String(),
    'status': status.name,
    'initial_condition': initialCondition.apiValue,
    'package_expiry': packageExpiry?.toIso8601String(),
    'priority_alert': priorityAlert,
    'storage_id': storageId,
    'estimated_value_vnd': estimatedValueVnd,
    'quantity_note': quantityNote,
  };

  factory PantryItem.fromJson(Map<String, dynamic> json) {
    final added =
        DateTime.tryParse((json['added_at'] ?? '').toString()) ??
        DateTime.now();
    final expires =
        DateTime.tryParse((json['expires_at'] ?? '').toString()) ??
        added.add(const Duration(days: 3));
    return PantryItem(
      uid: (json['uid'] ?? '').toString(),
      foodId: (json['food_id'] as num?)?.toInt() ?? 0,
      foodName: (json['food_name'] ?? '').toString(),
      category: (json['category'] ?? 'Rau củ').toString(),
      thumbnailUrl: json['thumbnail_url']?.toString(),
      methodId: (json['method_id'] as num?)?.toInt() ?? 0,
      methodLabel: (json['method_label'] ?? 'Bảo quản tiêu chuẩn').toString(),
      storageZoneText: (json['storage_zone_text'] ?? 'Ngăn mát').toString(),
      zoneType: StorageZoneType.fromName(
        (json['zone_type'] ?? 'fridge').toString(),
      ),
      shelfLifeText: (json['shelf_life_text'] ?? '3 ngày').toString(),
      totalShelfLifeDays: (json['total_shelf_life_days'] as num?)?.toInt() ?? 3,
      addedAt: added,
      expiresAt: expires,
      status: PantryItemStatus.fromName(
        (json['status'] ?? 'active').toString(),
      ),
      initialCondition: InitialFoodCondition.values.firstWhere(
        (value) =>
            value.apiValue == (json['initial_condition'] ?? 'fresh').toString(),
        orElse: () => InitialFoodCondition.fresh,
      ),
      packageExpiry: DateTime.tryParse(
        (json['package_expiry'] ?? '').toString(),
      ),
      priorityAlert: json['priority_alert'] == true,
      storageId: (json['storage_id'] as num?)?.toInt(),
      estimatedValueVnd:
          (json['estimated_value_vnd'] as num?)?.toInt() ?? 35000,
      quantityNote: (json['quantity_note'] ?? '1 phần').toString(),
    );
  }
}
