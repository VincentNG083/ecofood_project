import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/food_guide.dart';
import '../models/pantry_item.dart';
import '../services/food_api_service.dart';
import '../screens/food_scanner_screen.dart';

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
  final messenger = ScaffoldMessenger.of(context);
  final nameCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1 phần');
  StorageZoneType selectedZone = StorageZoneType.fridge;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) {
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final quickFoods = apiService.allCachedFoods;
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Thêm thực phẩm vào Kho tủ',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (quickFoods.isNotEmpty) ...[
                      Text(
                        'Chọn nhanh từ dữ liệu ECOFOOD:',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.subtextOf(ctx),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: quickFoods.map((FoodGuide f) {
                          return ActionChip(
                            label: Text(f.name),
                            onPressed: () {
                              nameCtrl.text = f.name;
                              setModalState(() {});
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tên thực phẩm',
                        hintText: 'VD: Thịt ba chỉ heo, Rau muống...',
                        prefixIcon: Icon(Icons.restaurant_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: qtyCtrl,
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
                        color: AppTokens.subtextOf(ctx),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: StorageZoneType.values.map((zone) {
                        final selected = selectedZone == zone;
                        return ChoiceChip(
                          label: Text(zone.label),
                          selected: selected,
                          onSelected: (_) =>
                              setModalState(() => selectedZone = zone),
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
                            borderRadius:
                                BorderRadius.circular(AppTokens.radiusMd),
                          ),
                        ),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text(
                          'Lưu vào Kho tủ',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        onPressed: () async {
                          final rawName = nameCtrl.text.trim();
                          if (rawName.isEmpty) return;
                          final guide =
                              await apiService.resolveFoodGuide(rawName);
                          final matchedMethod = selectedZone ==
                                  StorageZoneType.freezer
                              ? (guide.freezerMethod ?? guide.defaultMethod)
                              : guide.defaultMethod;

                          await apiService.addFoodToPantry(
                            guide,
                            method: matchedMethod,
                            overrideZone: selectedZone,
                            quantityNote: qtyCtrl.text.trim().isEmpty
                                ? '1 phần'
                                : qtyCtrl.text.trim(),
                          );
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                'Đã thêm "${guide.name}" vào ${selectedZone.label}',
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  ).whenComplete(() {
    nameCtrl.dispose();
    qtyCtrl.dispose();
  });
}
