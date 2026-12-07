import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/pantry_item.dart';
import '../services/food_api_service.dart';
import '../widgets/food_illustration.dart';

/// Tab 4: Thống kê tác động (Donut Chart, XP Gamification, Tiết kiệm & Server)
class StatsScreen extends StatelessWidget {
  final FoodApiService apiService;
  final VoidCallback onOpenServerSettings;

  const StatsScreen({
    super.key,
    required this.apiService,
    required this.onOpenServerSettings,
  });

  @override
  Widget build(BuildContext context) {
    final active = apiService.activePantryItems;
    final freshCount =
        active.where((i) => i.freshnessLevel == FreshnessLevel.fresh).length;
    final soonCount =
        active.where((i) => i.freshnessLevel == FreshnessLevel.soon).length;
    final urgentCount =
        active.where((i) => i.freshnessLevel == FreshnessLevel.urgent).length;
    final savedCount = apiService.consumedPantryItems.length;

    final moneyText = _formatVnd(apiService.totalMoneySavedVnd);

    return Scaffold(
      appBar: AppBar(title: const Text('Thống kê & Thành tích')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 96),
        children: [
          // Thẻ cấp độ & XP Gamification
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTokens.primary, AppTokens.primaryDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(AppTokens.radiusLg),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(35),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            apiService.userLevelTitle,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Hoàn thành checklist bảo quản để nhận +5 XP mỗi món',
                            style: TextStyle(
                              color: Colors.white.withAlpha(205),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _HeroMetric(
                      value: '${apiService.totalXp} XP',
                      label: 'Điểm tích lũy',
                    ),
                    _HeroMetric(
                      value: '$savedCount món',
                      label: 'Đã dùng đúng hạn',
                    ),
                    _HeroMetric(
                      value: moneyText,
                      label: 'Ước tính tiết kiệm',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Thẻ biểu đồ vòng tròn (Donut Chart)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTokens.cardOf(context),
              borderRadius: BorderRadius.circular(AppTokens.radiusLg),
              border: Border.all(color: AppTokens.borderOf(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tình trạng thực phẩm trong tủ',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    PantryDonutChart(
                      freshCount: freshCount,
                      soonCount: soonCount,
                      urgentCount: urgentCount,
                      savedCount: savedCount,
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _LegendRow(
                            color: AppTokens.primary,
                            label: 'Đã dùng hết',
                            count: savedCount,
                          ),
                          const SizedBox(height: 10),
                          _LegendRow(
                            color: AppTokens.fridgeMint,
                            label: 'Đang tươi mới',
                            count: freshCount,
                          ),
                          const SizedBox(height: 10),
                          _LegendRow(
                            color: AppTokens.warning,
                            label: 'Nên dùng sớm',
                            count: soonCount,
                          ),
                          const SizedBox(height: 10),
                          _LegendRow(
                            color: AppTokens.danger,
                            label: 'Khẩn cấp / Hạn gần',
                            count: urgentCount,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Thẻ kết nối Backend FastAPI
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTokens.cardOf(context),
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(color: AppTokens.borderOf(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Kết nối Backend & Database',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Địa chỉ hiện tại: ${apiService.baseUrl}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTokens.subtextOf(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  apiService.isConnected
                      ? 'Trạng thái: Đã kết nối FastAPI + SQLite (ecofood.db)'
                      : (apiService.isDemoFallback
                          ? 'Trạng thái: Đang chạy dữ liệu Demo Offline'
                          : 'Trạng thái: Chưa kết nối được tới server'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: apiService.isConnected
                        ? AppTokens.primary
                        : AppTokens.warning,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onOpenServerSettings,
                        icon: const Icon(Icons.settings_ethernet_rounded, size: 18),
                        label: const Text('Đổi Server URL'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTokens.primary,
                        ),
                        onPressed: () async {
                          await apiService.fetchFoods();
                          await apiService.syncUserXpFromBackend();
                        },
                        icon: const Icon(Icons.sync_rounded, size: 18),
                        label: const Text('Đồng bộ ngay'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatVnd(int amount) {
    if (amount == 0) return '0đ';
    if (amount >= 1000) {
      return '${(amount / 1000).round()}k đ';
    }
    return '$amountđ';
  }
}

class _HeroMetric extends StatelessWidget {
  final String value;
  final String label;

  const _HeroMetric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withAlpha(200),
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  final Color color;
  final String label;
  final int count;

  const _LegendRow({
    required this.color,
    required this.label,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: AppTokens.subtextOf(context),
            ),
          ),
        ),
        Text(
          '$count',
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}
