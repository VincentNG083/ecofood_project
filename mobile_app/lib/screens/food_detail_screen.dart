import 'package:flutter/material.dart';

import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart';
import '../models/food_guide.dart';

import '../services/food_api_service.dart';

class FoodDetailScreen extends StatefulWidget {
  final FoodGuide food;

  final FoodApiService apiService;

  const FoodDetailScreen({
    super.key,
    required this.food,
    required this.apiService,
  });

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  late int _selectedMethodIndex;

  //Checkbox và lưu trạng thái tạm thời vào màn hình
  final Set<String> _completedStepKeys = {};

  final SharedPreferencesAsync _checklist = SharedPreferencesAsync();

  Future<void> _loadChecklist() async {
    final savedKeys = <String>{};

    for (final method in widget.food.methods) {
      for (final step in method.steps) {
        final key = _stepKey(method, step);
        if ((await _checklist.getBool(key)) ?? false) {
          savedKeys.add(key);
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _completedStepKeys
        ..clear()
        ..addAll(savedKeys);
    });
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
      completedStepNumbers: method.steps.map((step) => step.stepNumber).toList(),
    );

    if (!mounted) return;

    final alreadyCompleted = result['already_completed'] == true;
    final xpAwarded = (result['xp_awarded'] as num?)?.toInt() ?? 0;
    final totalXp = (result['total_xp'] as num?)?.toInt() ?? 0;

    final message = alreadyCompleted
        ? 'Task này đã nhận điểm trước đó. Tổng XP: $totalXp'
        : 'Hoàn thành! +$xpAwarded XP • Tổng: $totalXp XP';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  } on Exception catch (error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Không gửi được kết quả: $error')),
    );
  }
}

  // Build the instruction text with clickable substitutes
  Widget _buildInstruction(PreservationStep step) {
    final substitutes =
        step.substitutes
            .where((item) => item.material.trim().isNotEmpty)
            .toList()
          ..sort((a, b) => b.material.length.compareTo(a.material.length));

    if (substitutes.isEmpty) {
      return Text(
        step.instruction,
        style: const TextStyle(fontSize: 14, height: 1.5),
      );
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
            child: Text(
              matchedText,
              style: const TextStyle(
                fontSize: 14,
                color: AppTokens.primary,
                decoration: TextDecoration.underline,
                decorationStyle: TextDecorationStyle.dashed,
              ),
            ),
          ),
        ),
      );

      cursor = match.end;
    }

    spans.add(TextSpan(text: step.instruction.substring(cursor)));

    return Text.rich(
      TextSpan(children: spans),
      style: const TextStyle(fontSize: 14, height: 1.5),
    );
  }

  void _showSubstitutes(MaterialSubstitute substitute) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Có thể thay "${substitute.material}" bằng:',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              ...substitute.alternatives.map(
                (item) => ListTile(
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text(item),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    final defaultIdx = widget.food.methods.indexWhere((m) => m.isDefault);
    _selectedMethodIndex = defaultIdx >= 0 ? defaultIdx : 0;
    unawaited(_loadChecklist());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppTokens.darkSurface : AppTokens.lightSurface;
    final border = isDark ? AppTokens.darkBorder : AppTokens.lightBorder;
    final subtext = isDark ? AppTokens.darkSubtext : AppTokens.lightSubtext;

    final hasMethods = widget.food.methods.isNotEmpty;
    final activeMethod = hasMethods
        ? widget.food.methods[_selectedMethodIndex]
        : null;

    return Scaffold(
      appBar: AppBar(title: Text(widget.food.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          if (widget.food.thumbnailUrl != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(AppTokens.radiusLg),
              child: SizedBox(
                height: 185,
                width: double.infinity,
                child: Image.network(
                  widget.food.thumbnailUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: AppTokens.tint(AppTokens.primary, 0.15),
                    child: const Icon(
                      Icons.restaurant_rounded,
                      size: 56,
                      color: AppTokens.primary,
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.food.name,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTokens.tint(AppTokens.primary, 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  widget.food.category,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: AppTokens.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          if (widget.food.aliases != null &&
              widget.food.aliases!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Tên gọi khác: ${widget.food.aliases}',
              style: TextStyle(fontSize: 13, color: subtext),
            ),
          ],
          const SizedBox(height: 20),

          // CHỌN HÌNH THỨC BẢO QUẢN KHÁC (Ngăn mát / Ngăn đông...)
          if (widget.food.methods.length > 1) ...[
            const Text(
              'Chọn hình thức bảo quản:',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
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
                  onSelected: (_) => setState(() => _selectedMethodIndex = idx),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
          ],

          // THÔNG TIN SỐ NGÀY BẢO QUẢN & MÔI TRƯỜNG LƯU TRỮ
          if (activeMethod != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppTokens.tint(AppTokens.secondary, 0.14),
                    AppTokens.tint(AppTokens.primary, 0.12),
                  ],
                ),
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(
                  color: AppTokens.tint(AppTokens.secondary, 0.4),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTokens.secondary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.timer_outlined,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'THỜI GIAN BẢO QUẢN TỐI ĐA',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: AppTokens.secondary,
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
                          style: TextStyle(fontSize: 13, color: subtext),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 24),

          // CÁC BƯỚC HƯỚNG DẪN BẢO QUẢN KÈM HÌNH ẢNH / VIDEO
          const Text(
            '📋 Các bước thực hiện bảo quản',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),

          if (activeMethod != null) ...[
            Text(
              '${_completedCount(activeMethod)} / ${activeMethod.steps.length} bước hoàn thành',
            ),
            LinearProgressIndicator(
              value: activeMethod.steps.isEmpty
                  ? 0
                  : _completedCount(activeMethod) / activeMethod.steps.length,
            ),
            const SizedBox(height: 12),
          ],

          if (activeMethod == null || activeMethod.steps.isEmpty)
            const Text('Chưa có bước hướng dẫn chi tiết cho phương pháp này.')
          else
            ...activeMethod.steps.map((step) {
              final key = _stepKey(activeMethod, step);

              return _buildStepCard(
                step,
                surface,
                border,
                isCompleted: _completedStepKeys.contains(key),
                onChecked: (checked) {
                  final isCompleted = checked ?? false;
                  final wasComplete = _isMethodComplete(activeMethod);

                  setState(() {
                    if (isCompleted) {
                      _completedStepKeys.add(key);
                    } else {
                      _completedStepKeys.remove(key);
                    }
                  });

                  unawaited(_checklist.setBool(key, isCompleted));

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
    PreservationStep step,
    Color surface,
    Color border, {
    required bool isCompleted,
    required ValueChanged<bool?> onChecked,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: AppTokens.primary,
                child: Text(
                  '${step.stepNumber}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Bước ${step.stepNumber}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: AppTokens.primaryDark,
                ),
              ),
              const Spacer(),
              if (step.videoUrl != null && step.videoUrl!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTokens.tint(AppTokens.danger, 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.play_circle_fill_rounded,
                        size: 15,
                        color: AppTokens.danger,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Có video',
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
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(value: isCompleted, onChanged: onChecked),
              const SizedBox(width: 8),
              Expanded(child: _buildInstruction(step)),
            ],
          ),
          if (step.imageUrl != null && step.imageUrl!.isNotEmpty) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                step.imageUrl!,
                height: 165,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
