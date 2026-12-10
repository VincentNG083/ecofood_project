import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/pantry_item.dart';
import '../services/food_api_service.dart';
import '../widgets/food_illustration.dart';
import 'food_detail_screen.dart';

/// Tab 2: Lịch hạn dùng 7 ngày (NoWaste Expiry Calendar)
class CalendarScreen extends StatefulWidget {
  final FoodApiService apiService;

  const CalendarScreen({super.key, required this.apiService});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  int? _selectedDayOffset; // null = Xem tất cả các nhóm mốc thời gian

  static const _weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final activeItems = widget.apiService.activePantryItems;

    final filtered = _selectedDayOffset == null
        ? activeItems
        : activeItems.where((i) => i.daysRemaining == _selectedDayOffset).toList();

    final urgent = filtered.where((i) => i.daysRemaining <= 2).toList();
    final thisWeek =
        filtered.where((i) => i.daysRemaining > 2 && i.daysRemaining <= 7).toList();
    final longTerm = filtered.where((i) => i.daysRemaining > 7).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch hạn dùng'),
        actions: [
          if (_selectedDayOffset != null)
            TextButton(
              onPressed: () => setState(() => _selectedDayOffset = null),
              child: const Text('Xem tất cả'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 96),
        children: [
          // Thanh lịch 7 ngày tương tác
          SizedBox(
            height: 86,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 7,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, offset) {
                final day = today.add(Duration(days: offset));
                final count = activeItems
                    .where((i) => i.daysRemaining == offset)
                    .length;
                final selected = _selectedDayOffset == offset;

                return InkWell(
                  onTap: () => setState(() {
                    _selectedDayOffset = selected ? null : offset;
                  }),
                  borderRadius: BorderRadius.circular(16),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 62,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppTokens.primary
                          : AppTokens.cardOf(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected
                            ? AppTokens.primary
                            : AppTokens.borderOf(context),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          offset == 0
                              ? 'H.nay'
                              : _weekdays[day.weekday - 1],
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? Colors.white70
                                : AppTokens.subtextOf(context),
                          ),
                        ),
                        Text(
                          '${day.day}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: selected
                                ? Colors.white
                                : AppTokens.textOf(context),
                          ),
                        ),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: count > 0
                                ? (selected
                                    ? Colors.white
                                    : (offset <= 2
                                        ? AppTokens.danger
                                        : AppTokens.warning))
                                : Colors.transparent,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),

          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppTokens.cardOf(context),
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: AppTokens.borderOf(context)),
              ),
              child: Text(
                _selectedDayOffset == null
                    ? 'Kho tủ của bạn đang trống.'
                    : 'Không có thực phẩm nào hết hạn vào ngày này.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTokens.subtextOf(context)),
              ),
            )
          else ...[
            if (urgent.isNotEmpty) ...[
              _SectionHeader(
                title: 'Cần xử lý gấp (≤ 2 ngày)',
                color: AppTokens.danger,
                count: urgent.length,
              ),
              const SizedBox(height: 8),
              ...urgent.map((i) => _CalendarItemTile(
                    item: i,
                    accentColor: AppTokens.danger,
                    onTap: () => _openGuide(i),
                  )),
              const SizedBox(height: 16),
            ],
            if (thisWeek.isNotEmpty) ...[
              _SectionHeader(
                title: 'Dùng trong tuần (3 – 7 ngày)',
                color: AppTokens.warning,
                count: thisWeek.length,
              ),
              const SizedBox(height: 8),
              ...thisWeek.map((i) => _CalendarItemTile(
                    item: i,
                    accentColor: AppTokens.warning,
                    onTap: () => _openGuide(i),
                  )),
              const SizedBox(height: 16),
            ],
            if (longTerm.isNotEmpty) ...[
              _SectionHeader(
                title: 'Bảo quản dài hạn (> 7 ngày)',
                color: AppTokens.freshGreen,
                count: longTerm.length,
              ),
              const SizedBox(height: 8),
              ...longTerm.map((i) => _CalendarItemTile(
                    item: i,
                    accentColor: AppTokens.freshGreen,
                    onTap: () => _openGuide(i),
                  )),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _openGuide(PantryItem item) async {
    final guide = await widget.apiService.resolveGuideForPantryItem(item);
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FoodDetailScreen(
          food: guide,
          apiService: widget.apiService,
          initialMethodId: item.methodId,
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Color color;
  final int count;

  const _SectionHeader({
    required this.title,
    required this.color,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
        Text(
          '$count món',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _CalendarItemTile extends StatelessWidget {
  final PantryItem item;
  final Color accentColor;
  final VoidCallback onTap;

  const _CalendarItemTile({
    required this.item,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final exp = item.expiresAt;
    final dateStr =
        '${exp.day.toString().padLeft(2, '0')}/${exp.month.toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppTokens.cardOf(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppTokens.borderOf(context)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 6,
          ),
          leading: FoodArtworkAvatar(
            foodName: item.foodName,
            category: item.category,
            size: 46,
            borderRadius: 13,
          ),
          title: Text(
            item.foodName,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          subtitle: Text(
            '${item.zoneType.label} • Hạn dự kiến: $dateStr',
            style: TextStyle(
              fontSize: 12.5,
              color: AppTokens.subtextOf(context),
            ),
          ),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppTokens.tint(accentColor, 0.14),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              item.remainingBadgeText,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: accentColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
