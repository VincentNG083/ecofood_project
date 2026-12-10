import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/pantry_item.dart';
import '../services/food_api_service.dart';
import '../widgets/food_illustration.dart';
import '../widgets/storage_triage_sheet.dart';
import 'food_detail_screen.dart';

/// Tab 1: Kho tủ (NoWaste Inventory) - 4 thẻ phân vùng, thanh tiến trình độ tươi,
/// nút 1 chạm Cấp đông & Đã dùng.
class PantryScreen extends StatefulWidget {
  final FoodApiService apiService;
  final VoidCallback onOpenServerSettings;

  const PantryScreen({
    super.key,
    required this.apiService,
    required this.onOpenServerSettings,
  });

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  StorageZoneType? _selectedZone;
  final Set<String> _promptedSensoryChecks = {};
  final List<PantryItem> _pendingSensoryChecks = [];
  bool _isShowingSensoryCheck = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final items = widget.apiService.activePantryItems.where((item) {
      if (_selectedZone == null) return true;
      return item.zoneType == _selectedZone;
    }).toList();
    final expiredItems = items
        .where(
          (item) =>
              item.status == PantryItemStatus.expired || item.daysRemaining < 0,
        )
        .toList();
    final urgentItems = items
        .where(
          (item) =>
              item.status == PantryItemStatus.useSoon ||
              item.priorityAlert ||
              item.daysRemaining <= 0,
        )
        .where((item) => !expiredItems.contains(item))
        .toList();
    final freshItems = items
        .where(
          (item) => !expiredItems.contains(item) && !urgentItems.contains(item),
        )
        .toList();
    _scheduleSensoryChecks(urgentItems);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppTokens.tint(AppTokens.primary, 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.eco_rounded,
                color: AppTokens.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 9),
            const Text('ECOFOOD'),
          ],
        ),
        actions: [
          // Huy hiệu XP
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTokens.tint(AppTokens.pantryAmber, 0.16),
              borderRadius: BorderRadius.circular(AppTokens.radiusPill),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.bolt_rounded,
                  size: 15,
                  color: AppTokens.pantryAmber,
                ),
                const SizedBox(width: 2),
                Text(
                  '${widget.apiService.totalXp} XP',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppTokens.soonAmber,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Cấu hình Server Backend',
            onPressed: widget.onOpenServerSettings,
            icon: Icon(
              widget.apiService.isConnected
                  ? Icons.cloud_done_rounded
                  : Icons.cloud_off_rounded,
              color: widget.apiService.isConnected
                  ? AppTokens.primary
                  : AppTokens.warning,
            ),
          ),
          IconButton(
            tooltip: 'Đổi Sáng / Tối',
            onPressed: widget.apiService.toggleDarkMode,
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_outlined,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => widget.apiService.fetchFoods(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 96),
          children: [
            // Banner trạng thái kết nối backend
            _ConnectionBanner(
              apiService: widget.apiService,
              onConfigure: widget.onOpenServerSettings,
            ),
            const SizedBox(height: 14),

            // Dải 4 thẻ đếm theo phân vùng (NoWaste signature)
            SizedBox(
              height: 92,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _ZoneCountCard(
                    title: 'Tất cả',
                    count: widget.apiService.countActiveByZone(null),
                    icon: Icons.inventory_2_rounded,
                    color: AppTokens.primary,
                    selected: _selectedZone == null,
                    onTap: () => setState(() => _selectedZone = null),
                  ),
                  const SizedBox(width: 10),
                  _ZoneCountCard(
                    title: 'Ngăn mát',
                    count: widget.apiService.countActiveByZone(
                      StorageZoneType.fridge,
                    ),
                    icon: Icons.kitchen_rounded,
                    color: AppTokens.fridgeMint,
                    selected: _selectedZone == StorageZoneType.fridge,
                    onTap: () =>
                        setState(() => _selectedZone = StorageZoneType.fridge),
                  ),
                  const SizedBox(width: 10),
                  _ZoneCountCard(
                    title: 'Ngăn đông',
                    count: widget.apiService.countActiveByZone(
                      StorageZoneType.freezer,
                    ),
                    icon: Icons.ac_unit_rounded,
                    color: AppTokens.secondary,
                    selected: _selectedZone == StorageZoneType.freezer,
                    onTap: () =>
                        setState(() => _selectedZone = StorageZoneType.freezer),
                  ),
                  const SizedBox(width: 10),
                  _ZoneCountCard(
                    title: 'Tủ khô',
                    count: widget.apiService.countActiveByZone(
                      StorageZoneType.pantry,
                    ),
                    icon: Icons.wb_sunny_outlined,
                    color: AppTokens.pantryAmber,
                    selected: _selectedZone == StorageZoneType.pantry,
                    onTap: () =>
                        setState(() => _selectedZone = StorageZoneType.pantry),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Tiêu đề danh sách
            Row(
              children: [
                Expanded(
                  child: Text(
                    _selectedZone == null
                        ? 'Thực phẩm đang bảo quản (${items.length})'
                        : '${_selectedZone!.label} (${items.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Ưu tiên sắp hết hạn',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTokens.subtextOf(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (items.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: AppTokens.cardOf(context),
                  borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                  border: Border.all(color: AppTokens.borderOf(context)),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.eco_outlined,
                      size: 46,
                      color: AppTokens.tint(AppTokens.primary, 0.55),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Chưa có thực phẩm nào trong ngăn này',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bấm nút dấu "+" ở giữa thanh dưới để chụp bàn thực phẩm, quét hóa đơn hoặc thêm món thủ công.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTokens.subtextOf(context),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              if (expiredItems.isNotEmpty) ...[
                const _InventorySectionHeader(
                  title: 'Quá hạn — kiểm tra và loại bỏ',
                  color: AppTokens.danger,
                  icon: Icons.error_outline_rounded,
                ),
                ...expiredItems.map(_buildFoodCard),
              ],
              if (urgentItems.isNotEmpty) ...[
                const _InventorySectionHeader(
                  title: 'Dùng ngay hôm nay',
                  color: AppTokens.warning,
                  icon: Icons.priority_high_rounded,
                ),
                ...urgentItems.map(_buildFoodCard),
              ],
              if (freshItems.isNotEmpty) ...[
                const _InventorySectionHeader(
                  title: 'Còn tươi',
                  color: AppTokens.freshGreen,
                  icon: Icons.eco_rounded,
                ),
                ...freshItems.map(_buildFoodCard),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFoodCard(PantryItem item) {
    return _PantryFoodCard(
      item: item,
      onTap: () => _openGuide(item),
      onFreeze: item.zoneType == StorageZoneType.freezer
          ? null
          : () => _handleFreeze(item),
      onConsumed: () => _handleConsumed(item),
      onDiscard: () => _handleDiscard(item),
    );
  }

  void _scheduleSensoryChecks(List<PantryItem> items) {
    for (final item in items) {
      if (item.initialCondition == InitialFoodCondition.overnightOut) {
        continue;
      }
      if (_promptedSensoryChecks.add(item.uid)) {
        _pendingSensoryChecks.add(item);
      }
    }
    if (_isShowingSensoryCheck || _pendingSensoryChecks.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showNextSensoryCheck();
    });
  }

  Future<void> _showNextSensoryCheck() async {
    if (!mounted || _isShowingSensoryCheck || _pendingSensoryChecks.isEmpty) {
      return;
    }
    _isShowingSensoryCheck = true;
    final item = _pendingSensoryChecks.removeAt(0);
    try {
      final guide = await widget.apiService.resolveGuideForPantryItem(item);
      if (mounted) {
        await showSensoryCheckDialog(
          context,
          food: guide,
          apiService: widget.apiService,
          initialCondition: item.initialCondition,
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không mở được kiểm tra cảm quan: $error')),
        );
      }
    } finally {
      _isShowingSensoryCheck = false;
      if (mounted && _pendingSensoryChecks.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _showNextSensoryCheck();
        });
      }
    }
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

  Future<void> _handleFreeze(PantryItem item) async {
    try {
      final updated = await widget.apiService.moveItemToFreezer(item.uid);
      if (!mounted || updated == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã chuyển "${updated.foodName}" lên Ngăn đông '
            '(hạn mới: ${updated.shelfLifeText})',
          ),
        ),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không chuyển được vào ngăn đông: $error')),
      );
    }
  }

  Future<void> _handleConsumed(PantryItem item) async {
    try {
      await widget.apiService.updatePantryItemStatus(
        item.uid,
        PantryItemStatus.consumed,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không cập nhật được món: $error')),
      );
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('✓ Tuyệt vời! Đã dùng hết "${item.foodName}" đúng hạn.'),
        action: widget.apiService.isConnected
            ? null
            : SnackBarAction(
                label: 'Hoàn tác',
                onPressed: () {
                  widget.apiService.updatePantryItemStatus(
                    item.uid,
                    PantryItemStatus.active,
                  );
                },
              ),
      ),
    );
  }

  Future<void> _handleDiscard(PantryItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Loại bỏ thực phẩm?'),
        content: Text('Xác nhận loại bỏ "${item.foodName}" khỏi kho.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Loại bỏ'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.apiService.updatePantryItemStatus(
        item.uid,
        PantryItemStatus.discarded,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Không loại bỏ được món: $error')));
    }
  }
}

class _InventorySectionHeader extends StatelessWidget {
  final String title;
  final Color color;
  final IconData icon;

  const _InventorySectionHeader({
    required this.title,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 7),
          Text(
            title,
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectionBanner extends StatelessWidget {
  final FoodApiService apiService;
  final VoidCallback onConfigure;

  const _ConnectionBanner({
    required this.apiService,
    required this.onConfigure,
  });

  @override
  Widget build(BuildContext context) {
    final connected = apiService.isConnected;
    final demo = apiService.isDemoFallback;

    final color = connected
        ? AppTokens.primary
        : (demo ? AppTokens.secondary : AppTokens.warning);
    final text = connected
        ? 'FastAPI Live • ${apiService.allCachedFoods.length} cẩm nang từ SQLite'
        : (demo
              ? 'Chế độ Demo Offline (5 thực phẩm chuẩn từ seed.py)'
              : 'Chưa nối được FastAPI (${apiService.baseUrl})');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppTokens.tint(color, 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTokens.tint(color, 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, size: 9, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (!connected && !demo)
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: apiService.enableOfflineDemoMode,
              child: const Text(
                'Bật Demo',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            )
          else
            InkWell(
              onTap: onConfigure,
              child: Text(
                'Cài đặt',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: color,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ZoneCountCard extends StatelessWidget {
  final String title;
  final int count;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _ZoneCountCard({
    required this.title,
    required this.count,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = selected ? color : AppTokens.cardOf(context);
    final fg = selected ? Colors.white : AppTokens.textOf(context);
    final subFg = selected ? Colors.white70 : AppTokens.subtextOf(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 108,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(
            color: selected ? color : AppTokens.borderOf(context),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, size: 20, color: selected ? Colors.white : color),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: fg,
                  ),
                ),
              ],
            ),
            Text(
              title,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: subFg,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _PantryFoodCard extends StatelessWidget {
  final PantryItem item;
  final VoidCallback onTap;
  final VoidCallback? onFreeze;
  final VoidCallback onConsumed;
  final VoidCallback onDiscard;

  const _PantryFoodCard({
    required this.item,
    required this.onTap,
    required this.onFreeze,
    required this.onConsumed,
    required this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final freshnessColor = _colorForFreshness(item.freshnessLevel);
    final badgeBg = isDark
        ? AppTokens.tint(freshnessColor, 0.22)
        : _bgForFreshness(item.freshnessLevel);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTokens.cardOf(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppTokens.borderOf(context)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  FoodArtworkAvatar(
                    foodName: item.foodName,
                    category: item.category,
                    thumbnailUrl: item.thumbnailUrl,
                    size: 54,
                    borderRadius: 15,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.foodName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15.5,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                item.remainingBadgeText,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: freshnessColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${item.zoneType.label} • ${item.quantityNote} • ${item.methodLabel}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTokens.subtextOf(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Thanh tiến trình độ tươi trực quan (NoWaste signature)
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: item.freshnessProgress,
                  minHeight: 7,
                  backgroundColor: AppTokens.tint(freshnessColor, 0.14),
                  valueColor: AlwaysStoppedAnimation<Color>(freshnessColor),
                ),
              ),
              const SizedBox(height: 12),

              // Hàng hành động 1 chạm
              Row(
                children: [
                  if (onFreeze != null) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTokens.secondary,
                          side: BorderSide(
                            color: AppTokens.tint(AppTokens.secondary, 0.4),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: onFreeze,
                        icon: const Icon(Icons.ac_unit_rounded, size: 16),
                        label: const Text(
                          'Cấp đông',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTokens.tint(
                          AppTokens.primary,
                          0.14,
                        ),
                        foregroundColor: AppTokens.primary,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: onConsumed,
                      icon: const Icon(Icons.check_rounded, size: 17),
                      label: const Text(
                        'Đã dùng',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Xem cẩm nang bảo quản',
                    onPressed: onTap,
                    icon: Icon(
                      Icons.menu_book_rounded,
                      size: 20,
                      color: AppTokens.subtextOf(context),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Loại bỏ',
                    onPressed: onDiscard,
                    color: AppTokens.danger,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _colorForFreshness(FreshnessLevel level) {
    switch (level) {
      case FreshnessLevel.fresh:
        return AppTokens.freshGreen;
      case FreshnessLevel.soon:
        return AppTokens.soonAmber;
      case FreshnessLevel.urgent:
        return AppTokens.danger;
    }
  }

  Color _bgForFreshness(FreshnessLevel level) {
    switch (level) {
      case FreshnessLevel.fresh:
        return AppTokens.freshGreenBg;
      case FreshnessLevel.soon:
        return AppTokens.soonAmberBg;
      case FreshnessLevel.urgent:
        return AppTokens.dangerBg;
    }
  }
}
