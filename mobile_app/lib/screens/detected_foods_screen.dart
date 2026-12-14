import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/food_guide.dart';
import '../services/food_api_service.dart';
import '../widgets/storage_triage_sheet.dart';
import '../widgets/food_illustration.dart';
import 'food_detail_screen.dart';

class DetectedFoodsScreen extends StatefulWidget {
  final FoodApiService apiService;
  final Uint8List? capturedImage;
  final bool isReceiptMode;
  final List<DetectedFoodItem> detectedItems;

  const DetectedFoodsScreen({
    super.key,
    required this.apiService,
    this.capturedImage,
    required this.isReceiptMode,
    required this.detectedItems,
  });

  @override
  State<DetectedFoodsScreen> createState() => _DetectedFoodsScreenState();
}

class _DetectedFoodsScreenState extends State<DetectedFoodsScreen> {
  late List<DetectedFoodItem> _items;

  @override
  void initState() {
    super.initState();
    _items = List.from(widget.detectedItems);
  }

  int get _selectedCount => _items.where((i) => i.selectedForPantry).length;

  Future<void> _selectPackageExpiry(int index) async {
    final today = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _items[index].packageExpiry ?? today,
      firstDate: DateTime(today.year - 2),
      lastDate: DateTime(today.year + 10),
      helpText: 'HSD in trên bao bì',
    );
    if (selected != null && mounted) {
      setState(() => _items[index].packageExpiry = selected);
    }
  }

  void _editItemDialog(int index) {
    final current = _items[index];
    final ctrl = TextEditingController(text: current.detectedName);

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text(
          'Chỉnh sửa tên thực phẩm',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Tên thực phẩm đúng',
            prefixIcon: Icon(Icons.edit_outlined),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTokens.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final newName = ctrl.text.trim();
              Navigator.pop(dialogCtx);
              if (newName.isNotEmpty) {
                final resolved = await widget.apiService.resolveFoodGuide(
                  newName,
                );
                if (!mounted) return;
                setState(() {
                  _items[index].detectedName = newName;
                  _items[index].matchedGuide = resolved;
                });
              }
            },
            child: const Text('Cập nhật'),
          ),
        ],
      ),
    );
  }

  void _addManualItemDialog() {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text(
          'Thêm món bị nhận diện sót',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Tên thực phẩm',
            hintText: 'VD: Trứng gà ta',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTokens.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final name = ctrl.text.trim();
              Navigator.pop(dialogCtx);
              if (name.isNotEmpty) {
                final resolved = await widget.apiService.resolveFoodGuide(name);
                if (!mounted) return;
                setState(() {
                  _items.add(
                    DetectedFoodItem(
                      detectedName: name,
                      matchedGuide: resolved,
                    ),
                  );
                });
              }
            },
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveSelectedToPantry() async {
    if (_selectedCount == 0) return;
    final saved = await triageAndSaveDetectedFoods(
      context,
      apiService: widget.apiService,
      detectedItems: _items,
    );
    if (mounted && saved) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Nhận diện (${_items.length} món)'),
        actions: [
          IconButton(
            tooltip: 'Thêm món bị sót',
            onPressed: _addManualItemDialog,
            icon: const Icon(
              Icons.add_circle_outline_rounded,
              color: AppTokens.primary,
            ),
          ),
        ],
      ),
      bottomNavigationBar: _items.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTokens.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    ),
                  ),
                  onPressed: _selectedCount == 0 ? null : _saveSelectedToPantry,
                  icon: const Icon(Icons.kitchen_rounded),
                  label: Text(
                    'Lưu $_selectedCount món vào Kho tủ',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (widget.capturedImage != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              child: SizedBox(
                height: 150,
                width: double.infinity,
                child: Image.memory(widget.capturedImage!, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTokens.tint(AppTokens.secondary, 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.touch_app_rounded,
                  color: AppTokens.secondary,
                  size: 20,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Chạm vào món để xem cách bảo quản ngay, hoặc bấm "Lưu vào Kho tủ" để theo dõi hạn dùng.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_items.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'AI không tìm thấy thực phẩm nào trong ảnh. Hãy thử chụp lại rõ nét hơn.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            ..._items.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              final guide = item.matchedGuide;
              final defaultMethod = guide?.defaultMethod;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppTokens.cardOf(context),
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  border: Border.all(color: AppTokens.borderOf(context)),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  onTap: guide == null
                      ? null
                      : () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => FoodDetailScreen(
                                food: guide,
                                apiService: widget.apiService,
                              ),
                            ),
                          );
                        },
                  child: Padding(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Checkbox(
                              value: item.selectedForPantry,
                              activeColor: AppTokens.primary,
                              onChanged: (val) {
                                setState(() {
                                  item.selectedForPantry = val ?? true;
                                });
                              },
                            ),
                            _buildDetectedFoodImage(item, guide),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.detectedName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15.5,
                                    ),
                                  ),
                                  Text(
                                    guide?.category ?? 'Thực phẩm',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTokens.subtextOf(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Sửa tên',
                              icon: const Icon(
                                Icons.edit_outlined,
                                color: AppTokens.warning,
                                size: 20,
                              ),
                              onPressed: () => _editItemDialog(idx),
                            ),
                            IconButton(
                              tooltip: 'Xóa',
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                color: AppTokens.subtextOf(context),
                                size: 20,
                              ),
                              onPressed: () =>
                                  setState(() => _items.removeAt(idx)),
                            ),
                          ],
                        ),
                        if (defaultMethod != null) ...[
                          const Divider(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '⏱ ${defaultMethod.storageZone}: ${defaultMethod.shelfLifeText}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppTokens.primary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const Text(
                                'Xem chi tiết →',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppTokens.primary,
                                ),
                              ),
                            ],
                          ),
                        ],
                        const Divider(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.packageExpiry == null
                                    ? 'HSD bao bì: Chưa nhập'
                                    : 'HSD bao bì: ${_formatPackageExpiry(item.packageExpiry!)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTokens.subtextOf(context),
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _selectPackageExpiry(idx),
                              icon: const Icon(Icons.event_outlined, size: 17),
                              label: Text(
                                item.packageExpiry == null
                                    ? 'Nhập HSD'
                                    : 'Sửa HSD',
                              ),
                            ),
                            if (item.packageExpiry != null)
                              IconButton(
                                tooltip: 'Xóa HSD',
                                onPressed: () =>
                                    setState(() => item.packageExpiry = null),
                                icon: const Icon(Icons.close_rounded, size: 18),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildDetectedFoodImage(DetectedFoodItem item, FoodGuide? guide) {
    final thumbnailUrl = guide?.thumbnailUrl;
    final hasDatabaseImage =
        guide != null &&
        guide.id > 0 &&
        thumbnailUrl != null &&
        thumbnailUrl.trim().isNotEmpty;

    return FoodArtworkAvatar(
      foodName: hasDatabaseImage ? item.detectedName : 'Cà rốt',
      category: hasDatabaseImage ? guide.category : 'Rau củ',
      thumbnailUrl: hasDatabaseImage ? thumbnailUrl : null,
      size: 44,
      borderRadius: 12,
      preferVector: !hasDatabaseImage,
    );
  }
}

String _formatPackageExpiry(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
