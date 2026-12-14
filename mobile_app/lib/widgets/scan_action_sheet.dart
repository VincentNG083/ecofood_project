import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/food_guide.dart';
import '../models/pantry_item.dart';
import '../services/food_api_service.dart';
import '../screens/food_scanner_screen.dart';
import 'storage_triage_sheet.dart';

/// Bottom Sheet từ nút '+' giữa thanh điều hướng (NoWaste pattern)
Future<void> showAddFoodActionSheet(
  BuildContext context, {
  required FoodApiService apiService,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final subtext = AppTokens.subtextOf(sheetCtx);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTokens.borderOf(sheetCtx),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Thêm thực phẩm nhanh',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Quét AI nhiều món cùng lúc hoặc chọn nhanh từ cẩm nang bảo quản.',
                style: TextStyle(fontSize: 13, color: subtext),
              ),
              const SizedBox(height: 18),
              _ActionOptionTile(
                icon: Icons.camera_alt_rounded,
                color: AppTokens.primary,
                title: 'Chụp bàn thực phẩm (AI Vision)',
                subtitle: 'Nhận diện cùng lúc nhiều món tươi vừa đi chợ về',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FoodScannerScreen(
                        apiService: apiService,
                        isReceiptMode: false,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              _ActionOptionTile(
                icon: Icons.receipt_long_rounded,
                color: AppTokens.secondary,
                title: 'Quét hóa đơn siêu thị (OCR)',
                subtitle: 'Tự động lọc nguyên liệu nấu ăn từ hóa đơn giấy',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FoodScannerScreen(
                        apiService: apiService,
                        isReceiptMode: true,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              _ActionOptionTile(
                icon: Icons.playlist_add_rounded,
                color: AppTokens.pantryAmber,
                title: 'Thêm thủ công vào Kho tủ',
                subtitle: 'Chọn thực phẩm có sẵn trong DB hoặc nhập tên mới',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  showManualAddPantryDialog(context, apiService: apiService);
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _ActionOptionTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionOptionTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTokens.cardOf(context),
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(color: AppTokens.borderOf(context)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppTokens.tint(color, 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTokens.subtextOf(context),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: AppTokens.subtextOf(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showManualAddPantryDialog(
  BuildContext context, {
  required FoodApiService apiService,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) =>
        _ManualAddPantrySheet(apiService: apiService, parentContext: context),
  );
}

class _ManualAddPantrySheet extends StatefulWidget {
  const _ManualAddPantrySheet({
    required this.apiService,
    required this.parentContext,
  });

  final FoodApiService apiService;
  final BuildContext parentContext;

  @override
  State<_ManualAddPantrySheet> createState() => _ManualAddPantrySheetState();
}

class _ManualAddPantrySheetState extends State<_ManualAddPantrySheet> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _quantityController = TextEditingController(
    text: '1 phần',
  );
  StorageZoneType _selectedZone = StorageZoneType.fridge;

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  Future<void> _saveFood() async {
    final rawName = _nameController.text.trim();
    if (rawName.isEmpty) return;

    final guide = await widget.apiService.resolveFoodGuide(rawName);
    if (!mounted || !widget.parentContext.mounted) return;

    final selectedZone = _selectedZone;
    final quantityNote = _quantityController.text.trim().isEmpty
        ? '1 phần'
        : _quantityController.text.trim();
    Navigator.pop(context);

    final matchedMethod = selectedZone == StorageZoneType.freezer
        ? (guide.freezerMethod ?? guide.defaultMethod)
        : guide.defaultMethod;
    await triageAndSaveFood(
      widget.parentContext,
      apiService: widget.apiService,
      food: guide,
      method: matchedMethod,
      overrideZone: selectedZone,
      quantityNote: quantityNote,
    );
  }

  @override
  Widget build(BuildContext context) {
    final quickFoods = widget.apiService.allCachedFoods;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Thêm thực phẩm vào Kho tủ',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              if (quickFoods.isNotEmpty) ...[
                Text(
                  'Chọn nhanh từ dữ liệu ECOFOOD:',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTokens.subtextOf(context),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: quickFoods.map((FoodGuide food) {
                    return ActionChip(
                      label: Text(food.name),
                      onPressed: () {
                        _nameController.text = food.name;
                        setState(() {});
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Tên thực phẩm',
                  hintText: 'VD: Thịt ba chỉ heo, Rau muống...',
                  prefixIcon: Icon(Icons.restaurant_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _quantityController,
                decoration: const InputDecoration(
                  labelText: 'Số lượng / ghi chú',
                  hintText: 'VD: 500g, 1 bó, 10 quả...',
                  prefixIcon: Icon(Icons.scale_outlined),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Vị trí cất trữ:',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTokens.subtextOf(context),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: StorageZoneType.values.map((zone) {
                  return ChoiceChip(
                    label: Text(zone.label),
                    selected: _selectedZone == zone,
                    onSelected: (_) => setState(() => _selectedZone = zone),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTokens.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text(
                    'Lưu vào Kho tủ',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  onPressed: _saveFood,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
