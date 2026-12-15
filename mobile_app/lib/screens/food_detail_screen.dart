import 'dart:async';
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/food_guide.dart';
import '../services/food_api_service.dart';
import '../widgets/food_illustration.dart';
import '../widgets/storage_triage_sheet.dart';

class FoodDetailScreen extends StatefulWidget {
  final FoodGuide food;
  final FoodApiService apiService;
  final int? initialMethodId;

  const FoodDetailScreen({
    super.key,
    required this.food,
    required this.apiService,
    this.initialMethodId,
  });

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  late int _selectedMethodIndex;
  final Set<String> _completedStepKeys = {};

  @override
  void initState() {
    super.initState();
    int idx = -1;
    if (widget.initialMethodId != null && widget.initialMethodId! > 0) {
      idx = widget.food.methods
          .indexWhere((m) => m.id == widget.initialMethodId);
    }
    if (idx < 0) {
      idx = widget.food.methods.indexWhere((m) => m.isDefault);
    }
    _selectedMethodIndex = idx >= 0 ? idx : 0;
  }

  String _stepKey(PreservationMethod method, PreservationStep step) =>
      '${widget.food.id}:${method.id}:${step.stepNumber}';

  int _completedCount(PreservationMethod method) {
    return method.steps
        .where((step) => _completedStepKeys.contains(_stepKey(method, step)))
        .length;
  }

  bool _isMethodComplete(PreservationMethod method) {
    return method.steps.isNotEmpty &&
        _completedCount(method) == method.steps.length;
  }

  Future<void> _submitCompletion(PreservationMethod method) async {
    if (widget.food.id <= 0 || method.id <= 0) return;

    try {
      final result = await widget.apiService.completeTask(
        foodId: widget.food.id,
        methodId: method.id,
        completedStepNumbers:
            method.steps.map((step) => step.stepNumber).toList(),
      );
      if (!mounted) return;

      final alreadyCompleted = result['already_completed'] == true;
      final xpAwarded = (result['xp_awarded'] as num?)?.toInt() ?? 0;
      final totalXp = (result['total_xp'] as num?)?.toInt() ?? 0;

      final message = alreadyCompleted
          ? 'Bạn đã nhận XP cho hướng dẫn này rồi • Tổng: $totalXp XP'
          : '🎉 Hoàn thành xuất sắc! +$xpAwarded XP • Tổng: $totalXp XP';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTokens.primary,
          content: Text(message),
        ),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không gửi được kết quả XP: $error')),
      );
    }
  }

  Widget _buildInstruction(PreservationStep step, bool isCompleted) {
    final baseStyle = TextStyle(
      fontSize: 14.5,
      height: 1.55,
      color: isCompleted
          ? AppTokens.subtextOf(context)
          : AppTokens.textOf(context),
      decoration: isCompleted ? TextDecoration.lineThrough : null,
    );

    final substitutes = step.substitutes
        .where((item) => item.material.trim().isNotEmpty)
        .toList()
      ..sort((a, b) => b.material.length.compareTo(a.material.length));

    if (substitutes.isEmpty) {
      return Text(step.instruction, style: baseStyle);
    }

    final pattern = RegExp(
      substitutes.map((item) => RegExp.escape(item.material)).join('|'),
      caseSensitive: false,
    );
    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final match in pattern.allMatches(step.instruction)) {
      if (match.start > cursor) {
        spans.add(
          TextSpan(text: step.instruction.substring(cursor, match.start)),
        );
      }

      final matchedText = match.group(0)!;
      final substitute = substitutes.firstWhere(
        (item) => item.material.toLowerCase() == matchedText.toLowerCase(),
      );

      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: GestureDetector(
            onTap: () => _showSubstitutes(substitute),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: AppTokens.tint(AppTokens.primary, 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                matchedText,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTokens.primary,
                  decoration: TextDecoration.underline,
                  decorationStyle: TextDecorationStyle.dashed,
                ),
              ),
            ),
          ),
        ),
      );
      cursor = match.end;
    }

    spans.add(TextSpan(text: step.instruction.substring(cursor)));

    return Text.rich(TextSpan(children: spans), style: baseStyle);
  }

  void _showSubstitutes(MaterialSubstitute substitute) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTokens.borderOf(sheetCtx),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(
                    Icons.swap_horiz_rounded,
                    color: AppTokens.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Thay thế cho "${substitute.material}"',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...substitute.alternatives.map(
                (item) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.check_circle_rounded,
                    color: AppTokens.primary,
                  ),
                  title: Text(item, style: const TextStyle(fontSize: 14.5)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasMethods = widget.food.methods.isNotEmpty;
    final activeMethod =
        hasMethods ? widget.food.methods[_selectedMethodIndex] : null;
    final zoneColor = activeMethod?.isFreezer == true
        ? AppTokens.secondary
        : (activeMethod?.isPantry == true
            ? AppTokens.pantryAmber
            : AppTokens.fridgeMint);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.food.name),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                backgroundColor: AppTokens.tint(AppTokens.primary, 0.14),
                foregroundColor: AppTokens.primary,
              ),
              onPressed: () => triageAndSaveFood(
                context,
                apiService: widget.apiService,
                food: widget.food,
                method: activeMethod,
              ),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text(
                'Lưu tủ',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
        children: [
          // Header card với minh họa + ảnh thực tế
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTokens.cardOf(context),
              borderRadius: BorderRadius.circular(AppTokens.radiusLg),
              border: Border.all(color: AppTokens.borderOf(context)),
            ),
            child: Row(
              children: [
                FoodArtworkAvatar(
                  foodName: widget.food.name,
                  category: widget.food.category,
                  thumbnailUrl: widget.food.thumbnailUrl,
                  size: 72,
                  borderRadius: 18,
                  preferVector: false,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppTokens.tint(AppTokens.primary, 0.14),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          widget.food.category,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppTokens.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.food.name,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (widget.food.aliases != null &&
                          widget.food.aliases!.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Tên khác: ${widget.food.aliases}',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppTokens.subtextOf(context),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (widget.food.id <= 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTokens.tint(AppTokens.warning, 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Lưu ý: Món này chưa có hướng dẫn chuyên sâu trong SQLite nên đang hiển thị quy chuẩn bảo quản dự phòng.',
                style: TextStyle(fontSize: 12, color: AppTokens.soonAmber),
              ),
            ),
          ],
          const SizedBox(height: 18),

          // Bộ chọn phương pháp bảo quản
          if (widget.food.methods.length > 1) ...[
            const Text(
              'Chọn phương pháp bảo quản:',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.food.methods.asMap().entries.map((entry) {
                final idx = entry.key;
                final m = entry.value;
                final selected = idx == _selectedMethodIndex;
                return ChoiceChip(
                  label: Text(m.methodLabel),
                  selected: selected,
                  selectedColor: AppTokens.primary,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : null,
                  ),
                  onSelected: (_) =>
                      setState(() => _selectedMethodIndex = idx),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
          ],

          // Thẻ Thời hạn & Môi trường lưu trữ theo màu phân vùng
          if (activeMethod != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTokens.tint(zoneColor, 0.12),
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: AppTokens.tint(zoneColor, 0.35)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: zoneColor,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      activeMethod.isFreezer
                          ? Icons.ac_unit_rounded
                          : Icons.timer_outlined,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'THỜI HẠN BẢO QUẢN TỐI ĐA',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: zoneColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          activeMethod.shelfLifeText,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'Vị trí: ${activeMethod.storageZone}',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTokens.subtextOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 22),

          // Checklist tiến trình
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Các bước thực hiện',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              if (activeMethod != null)
                Text(
                  '${_completedCount(activeMethod)}/${activeMethod.steps.length} bước',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTokens.primary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (activeMethod != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                minHeight: 8,
                value: activeMethod.steps.isEmpty
                    ? 0
                    : _completedCount(activeMethod) / activeMethod.steps.length,
                backgroundColor: AppTokens.tint(AppTokens.primary, 0.14),
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppTokens.primary),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Mẹo: Chạm vào các vật dụng gạch chân nét đứt để xem đồ thay thế có sẵn trong bếp.',
              style: TextStyle(
                fontSize: 12,
                color: AppTokens.subtextOf(context),
              ),
            ),
            const SizedBox(height: 14),
          ],

          if (activeMethod == null || activeMethod.steps.isEmpty)
            const Text('Chưa có bước hướng dẫn chi tiết cho phương pháp này.')
          else
            ...activeMethod.steps.map((step) {
              final key = _stepKey(activeMethod, step);
              final isCompleted = _completedStepKeys.contains(key);
              return _buildStepCard(
                step,
                isCompleted: isCompleted,
                onChecked: (checked) {
                  final nextState = checked ?? false;
                  final wasComplete = _isMethodComplete(activeMethod);
                  setState(() {
                    if (nextState) {
                      _completedStepKeys.add(key);
                    } else {
                      _completedStepKeys.remove(key);
                    }
                  });
                  if (!wasComplete && _isMethodComplete(activeMethod)) {
                    unawaited(_submitCompletion(activeMethod));
                  }
                },
              );
            }),
        ],
      ),
    );
  }

  Widget _buildStepCard(
    PreservationStep step, {
    required bool isCompleted,
    required ValueChanged<bool?> onChecked,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppTokens.cardOf(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(
          color: isCompleted
              ? AppTokens.tint(AppTokens.primary, 0.45)
              : AppTokens.borderOf(context),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: isCompleted
                    ? AppTokens.primary
                    : AppTokens.tint(AppTokens.primary, 0.16),
                child: isCompleted
                    ? const Icon(Icons.check, size: 15, color: Colors.white)
                    : Text(
                        '${step.stepNumber}',
                        style: const TextStyle(
                          color: AppTokens.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
              ),
              const SizedBox(width: 10),
              Text(
                'Bước ${step.stepNumber}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const Spacer(),
              if (step.videoUrl != null && step.videoUrl!.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTokens.tint(AppTokens.danger, 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.play_circle_fill_rounded,
                        size: 14,
                        color: AppTokens.danger,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Video',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.danger,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: isCompleted,
                activeColor: AppTokens.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
                onChanged: onChecked,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _buildInstruction(step, isCompleted),
                ),
              ),
            ],
          ),
          if (step.whyNote != null && step.whyNote!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTokens.tint(AppTokens.primary, 0.08),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lightbulb_outline_rounded,
                    size: 16,
                    color: AppTokens.primary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      step.whyNote!,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: isCompleted
                            ? AppTokens.subtextOf(context)
                            : AppTokens.textOf(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (step.imageUrl != null && step.imageUrl!.isNotEmpty) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                step.imageUrl!,
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
