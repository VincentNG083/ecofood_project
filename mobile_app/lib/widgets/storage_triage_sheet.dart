import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/food_guide.dart';
import '../models/pantry_item.dart';
import '../services/food_api_service.dart';

class QuickConditionSelection {
  final InitialFoodCondition condition;
  final DateTime? packageExpiry;

  const QuickConditionSelection({required this.condition, this.packageExpiry});
}

Future<PantryAddResult?> triageAndSaveFood(
  BuildContext context, {
  required FoodApiService apiService,
  required FoodGuide food,
  PreservationMethod? method,
  StorageZoneType? overrideZone,
  String quantityNote = '1 phần',
}) async {
  final selection = await showQuickConditionTriage(context);
  if (selection == null || !context.mounted) return null;

  try {
    final result = await apiService.addFoodToPantry(
      food,
      method: method,
      overrideZone: overrideZone,
      initialCondition: selection.condition,
      packageExpiry: selection.packageExpiry,
      quantityNote: quantityNote,
    );
    if (!context.mounted) return result;
    if (result.requiresSensoryCheck) {
      await showSensoryCheckDialog(
        context,
        food: food,
        apiService: apiService,
        method: method ?? food.defaultMethod,
        packageExpiry: selection.packageExpiry,
        spoilageSigns: result.spoilageSigns,
        initialCondition: selection.condition,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã lưu "${food.name}" vào Kho thực phẩm')),
      );
    }
    return result;
  } on Exception catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không lưu được thực phẩm: $error')),
      );
    }
    return null;
  }
}

Future<bool> triageAndSaveDetectedFoods(
  BuildContext context, {
  required FoodApiService apiService,
  required List<DetectedFoodItem> detectedItems,
}) async {
  final selection = await showQuickConditionTriage(
    context,
    includePackageExpiry: false,
  );
  if (selection == null || !context.mounted) return false;

  try {
    final existingItemUids = apiService.allPantryItems
        .map((item) => item.uid)
        .toSet();
    final results = await apiService.addMultipleDetectedToPantry(
      detectedItems,
      initialCondition: selection.condition,
    );
    if (!context.mounted) return false;
    final selectedItems = detectedItems
        .where((item) => item.selectedForPantry)
        .toList();
    for (var index = 0; index < results.length; index++) {
      final result = results[index];
      if (!result.requiresSensoryCheck) continue;
      final food = selectedItems[index].matchedGuide;
      if (food != null) {
        await showSensoryCheckDialog(
          context,
          food: food,
          apiService: apiService,
          method: food.defaultMethod,
          packageExpiry: selectedItems[index].packageExpiry,
          spoilageSigns: result.spoilageSigns,
          initialCondition: selection.condition,
        );
        if (!context.mounted) return false;
      }
    }
    final savedCount = apiService.allPantryItems
        .where((item) => !existingItemUids.contains(item.uid))
        .length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã lưu $savedCount món vào Kho thực phẩm')),
    );
    return true;
  } on Exception catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không lưu được giỏ thực phẩm: $error')),
      );
    }
    return false;
  }
}

Future<QuickConditionSelection?> showQuickConditionTriage(
  BuildContext context, {
  bool includePackageExpiry = true,
}) {
  InitialFoodCondition? selectedCondition;
  DateTime? packageExpiry;

  return showModalBottomSheet<QuickConditionSelection>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setState) {
        final options = [
          (
            InitialFoodCondition.fresh,
            'Mới mua / Còn lạnh',
            Icons.ac_unit_rounded,
            AppTokens.primary,
          ),
          (
            InitialFoodCondition.roomTempFewHours,
            'Đã để ngoài vài tiếng',
            Icons.wb_sunny_outlined,
            AppTokens.warning,
          ),
          (
            InitialFoodCondition.overnightOut,
            'Đã để ngoài qua đêm / Không rõ',
            Icons.warning_amber_rounded,
            AppTokens.danger,
          ),
        ];

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              16,
              18,
              MediaQuery.of(context).viewInsets.bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTokens.borderOf(context),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Nhập kho nhanh',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Chọn tình trạng thực phẩm lúc này',
                    style: TextStyle(color: AppTokens.subtextOf(context)),
                  ),
                  const SizedBox(height: 12),
                  for (final option in options)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _ConditionCard(
                        title: option.$2,
                        icon: option.$3,
                        color: option.$4,
                        selected: selectedCondition == option.$1,
                        onTap: () =>
                            setState(() => selectedCondition = option.$1),
                      ),
                    ),
                  if (includePackageExpiry) ...[
                    OutlinedButton.icon(
                      onPressed: () async {
                        final today = DateTime.now();
                        final selected = await showDatePicker(
                          context: context,
                          initialDate: packageExpiry ?? today,
                          firstDate: DateTime(today.year - 2),
                          lastDate: DateTime(today.year + 10),
                          helpText: 'HSD in trên bao bì',
                        );
                        if (selected != null) {
                          setState(() => packageExpiry = selected);
                        }
                      },
                      icon: const Icon(Icons.event_outlined),
                      label: Text(
                        packageExpiry == null
                            ? 'Quét/Nhập HSD trên bao bì'
                            : 'HSD: ${_formatDate(packageExpiry!)}',
                      ),
                    ),
                    if (packageExpiry != null)
                      TextButton(
                        onPressed: () => setState(() => packageExpiry = null),
                        child: const Text('Xóa HSD đã chọn'),
                      ),
                  ],
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: selectedCondition == null
                          ? null
                          : () => Navigator.pop(
                              sheetContext,
                              QuickConditionSelection(
                                condition: selectedCondition!,
                                packageExpiry: packageExpiry,
                              ),
                            ),
                      child: const Text('Tiếp tục'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _ConditionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _ConditionCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTokens.tint(color, 0.12) : AppTokens.cardOf(context),
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(
              color: selected ? color : AppTokens.borderOf(context),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (selected) Icon(Icons.check_circle_rounded, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showSensoryCheckDialog(
  BuildContext context, {
  required FoodGuide food,
  required FoodApiService apiService,
  PreservationMethod? method,
  DateTime? packageExpiry,
  InitialFoodCondition initialCondition = InitialFoodCondition.overnightOut,
  List<String>? spoilageSigns,
}) {
  final signs = spoilageSigns ?? food.spoilageSigns;
  final answers = <String, bool?>{for (final sign in signs) sign: null};
  bool? isIntact;
  String? storageContext;
  bool isSubmitting = false;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        final completed = answers.values.every((answer) => answer != null);
        final needsIntactCheck =
            initialCondition == InitialFoodCondition.overnightOut &&
            food.overnightOutPolicy == 'intact_produce';
        final needsStorageCheck =
            initialCondition == InitialFoodCondition.overnightOut &&
            food.overnightOutPolicy == 'check_storage';
        final contextCompleted =
            (!needsIntactCheck || isIntact != null) &&
            (!needsStorageCheck || storageContext != null);
        return AlertDialog(
          title: Text('Kiểm tra cảm quan: ${food.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  signs.isEmpty
                      ? 'Không có danh sách dấu hiệu cho món này. Cảm quan '
                            'không thể chứng minh thực phẩm an toàn.'
                      : 'Có dấu hiệu nào sau đây không? Cảm quan không thể '
                            'chứng minh thực phẩm an toàn.',
                ),
                if (signs.isNotEmpty) const SizedBox(height: 10),
                for (final sign in signs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sign),
                        const SizedBox(height: 4),
                        SegmentedButton<bool>(
                          emptySelectionAllowed: true,
                          segments: const [
                            ButtonSegment<bool>(value: true, label: Text('Có')),
                            ButtonSegment<bool>(
                              value: false,
                              label: Text('Không'),
                            ),
                          ],
                          selected: answers[sign] == null
                              ? const <bool>{}
                              : <bool>{answers[sign]!},
                          onSelectionChanged: (selection) {
                            setState(
                              () => answers[sign] = selection.isEmpty
                                  ? null
                                  : selection.single,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                if (needsIntactCheck) ...[
                  const SizedBox(height: 8),
                  const Text('Món này còn nguyên, chưa cắt hoặc dập không?'),
                  const SizedBox(height: 4),
                  SegmentedButton<bool>(
                    emptySelectionAllowed: true,
                    segments: const [
                      ButtonSegment<bool>(
                        value: true,
                        label: Text('Còn nguyên'),
                      ),
                      ButtonSegment<bool>(
                        value: false,
                        label: Text('Đã cắt / dập'),
                      ),
                    ],
                    selected: isIntact == null
                        ? const <bool>{}
                        : <bool>{isIntact!},
                    onSelectionChanged: (selection) {
                      setState(
                        () => isIntact = selection.isEmpty
                            ? null
                            : selection.single,
                      );
                    },
                  ),
                ],
                if (needsStorageCheck) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Món này đã được giữ lạnh hoặc bao bì yêu cầu bảo quản lạnh không?',
                  ),
                  const SizedBox(height: 4),
                  SegmentedButton<String>(
                    emptySelectionAllowed: true,
                    segments: const [
                      ButtonSegment<String>(
                        value: 'chilled_or_label_requires',
                        label: Text('Có'),
                      ),
                      ButtonSegment<String>(
                        value: 'no_cold_requirement',
                        label: Text('Không'),
                      ),
                      ButtonSegment<String>(
                        value: 'unknown',
                        label: Text('Không rõ'),
                      ),
                    ],
                    selected: storageContext == null
                        ? const <String>{}
                        : <String>{storageContext!},
                    onSelectionChanged: (selection) {
                      setState(
                        () => storageContext = selection.isEmpty
                            ? null
                            : selection.single,
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: completed && contextCompleted && !isSubmitting
                  ? () async {
                      setState(() => isSubmitting = true);
                      try {
                        final result = await apiService.checkSensorySigns(
                          food: food,
                          initialCondition: initialCondition,
                          method: method,
                          packageExpiry: packageExpiry,
                          isIntact: isIntact,
                          storageContext: storageContext,
                          answers: answers.map(
                            (key, value) => MapEntry(key, value!),
                          ),
                        );
                        if (!dialogContext.mounted) return;
                        Navigator.pop(dialogContext);
                        await _showSensoryRecommendation(context, result);
                      } on Exception catch (error) {
                        if (!dialogContext.mounted) return;
                        setState(() => isSubmitting = false);
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          SnackBar(
                            content: Text('Không gửi được kết quả: $error'),
                          ),
                        );
                      }
                    }
                  : null,
              child: const Text('Xem khuyến nghị'),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> _showSensoryRecommendation(
  BuildContext context,
  Map<String, dynamic> result,
) {
  final itemWasSaved =
      result['item'] is Map || result['saved_to_pantry'] == true;
  final message = (result['message'] ?? '').toString();
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.health_and_safety_outlined),
      title: const Text('Khuyến nghị an toàn'),
      content: Text(
        itemWasSaved
            ? '$message\n\nĐã thêm vào Kho thực phẩm với mức ưu tiên dùng ngay.'
            : message,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Đã hiểu'),
        ),
      ],
    ),
  );
}

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
