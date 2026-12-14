import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../services/food_api_service.dart';
import '../widgets/scan_action_sheet.dart';
import 'pantry_screen.dart';
import 'calendar_screen.dart';
import 'library_screen.dart';
import 'stats_screen.dart';

/// Khung điều hướng chính 4 Tab + Nút '+' nổi bật ở giữa theo template NoWaste
class MainShellScreen extends StatefulWidget {
  final FoodApiService apiService;

  const MainShellScreen({super.key, required this.apiService});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _currentIndex = 2; //mở cẩm nang đầu tiên, vì nó là tab chính.

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.apiService,
      builder: (context, _) {
        final screens = [
          PantryScreen(
            apiService: widget.apiService,
            onOpenServerSettings: () => _showServerSettingsDialog(context),
          ),
          CalendarScreen(apiService: widget.apiService),
          LibraryScreen(
            apiService: widget.apiService,
            onOpenServerSettings: () => _showServerSettingsDialog(context),
          ),
          StatsScreen(
            apiService: widget.apiService,
            onOpenServerSettings: () => _showServerSettingsDialog(context),
          ),
        ];

        return Scaffold(
          body: IndexedStack(index: _currentIndex, children: screens),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerDocked,
          floatingActionButton: SizedBox(
            width: 60,
            height: 60,
            child: FloatingActionButton(
              elevation: 4,
              backgroundColor: AppTokens.primary,
              foregroundColor: Colors.white,
              shape: const CircleBorder(),
              tooltip: 'Quét AI / Thêm thực phẩm',
              onPressed: () => showAddFoodActionSheet(
                context,
                apiService: widget.apiService,
              ),
              child: const Icon(Icons.add_rounded, size: 32),
            ),
          ),
          bottomNavigationBar: BottomAppBar(
            height: 70,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            color: AppTokens.surfaceOf(context),
            surfaceTintColor: Colors.transparent,
            shape: const CircularNotchedRectangle(),
            notchMargin: 8,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavTabItem(
                  icon: Icons.kitchen_rounded,
                  label: 'Kho tủ',
                  selected: _currentIndex == 0,
                  onTap: () => setState(() => _currentIndex = 0),
                ),
                _NavTabItem(
                  icon: Icons.calendar_month_rounded,
                  label: 'Lịch hạn',
                  selected: _currentIndex == 1,
                  onTap: () => setState(() => _currentIndex = 1),
                ),
                const SizedBox(width: 56), // Khoảng trống cho nút '+' giữa
                _NavTabItem(
                  icon: Icons.menu_book_rounded,
                  label: 'Cẩm nang',
                  selected: _currentIndex == 2,
                  onTap: () => setState(() => _currentIndex = 2),
                ),
                _NavTabItem(
                  icon: Icons.donut_large_rounded,
                  label: 'Thống kê',
                  selected: _currentIndex == 3,
                  onTap: () => setState(() => _currentIndex = 3),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showServerSettingsDialog(BuildContext context) {
    final ctrl = TextEditingController(text: widget.apiService.baseUrl);
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        scrollable: true,
        title: const Text(
          'Kết nối Backend FastAPI',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chọn nhanh địa chỉ hoặc nhập IP LAN máy tính chạy FastAPI:',
              style: TextStyle(
                fontSize: 12.5,
                color: AppTokens.subtextOf(dialogCtx),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('Cloud (Render)'),
                  onPressed: () =>
                      ctrl.text = 'https://ecofood-project.onrender.com',
                ),
                ActionChip(
                  label: const Text('Localhost'),
                  onPressed: () => ctrl.text = 'http://127.0.0.1:8000',
                ),
                ActionChip(
                  label: const Text('Android Emulator'),
                  onPressed: () => ctrl.text = 'http://10.0.2.2:8000',
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'Server URL',
                hintText: 'http://192.168.1.15:8000',
                prefixIcon: Icon(Icons.dns_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              widget.apiService.enableOfflineDemoMode();
              Navigator.pop(dialogCtx);
            },
            child: const Text('Dùng Demo Offline'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTokens.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              widget.apiService.updateBaseUrl(ctrl.text);
              Navigator.pop(dialogCtx);
            },
            child: const Text('Kết nối'),
          ),
        ],
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavTabItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = Theme.of(context).brightness == Brightness.dark
        ? AppTokens.primaryLight
        : AppTokens.primary;
    final color = selected ? activeColor : AppTokens.subtextOf(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
