import 'dart:async';
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../models/food_guide.dart';
import '../services/food_api_service.dart';
import '../widgets/food_illustration.dart';
import 'food_detail_screen.dart';

/// Tab 3: Cẩm nang bảo quản (Tra cứu trực tiếp từ SQLite qua GET /foods/)
class LibraryScreen extends StatefulWidget {
  final FoodApiService apiService;
  final VoidCallback onOpenServerSettings;

  const LibraryScreen({
    super.key,
    required this.apiService,
    required this.onOpenServerSettings,
  });

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  String _selectedCategory = 'Tất cả';

  final List<String> _categories = const [
    'Tất cả',
    'Rau củ',
    'Thịt cá',
    'Sữa & Trứng',
    'Đồ khô',
  ];

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _triggerSearch({bool immediate = false}) {
    _debounce?.cancel();
    if (immediate) {
      widget.apiService.fetchFoods(
        query: _searchCtrl.text,
        category: _selectedCategory,
      );
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () {
      widget.apiService.fetchFoods(
        query: _searchCtrl.text,
        category: _selectedCategory,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final foods = widget.apiService.foods;
    final subtext = AppTokens.subtextOf(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cẩm nang bảo quản'),
        actions: [
          IconButton(
            tooltip: 'Tải lại từ Server',
            onPressed: () => _triggerSearch(immediate: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          // Ô tìm kiếm có debounce
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) {
                setState(() {});
                _triggerSearch();
              },
              decoration: InputDecoration(
                hintText: 'Tìm thực phẩm (VD: ba chỉ, rau muống, salmon...)',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppTokens.primary,
                ),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 20),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                          _triggerSearch(immediate: true);
                        },
                      )
                    : null,
              ),
            ),
          ),

          // Bộ lọc danh mục
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              itemCount: _categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final cat = _categories[idx];
                final selected = _selectedCategory == cat;
                return ChoiceChip(
                  label: Text(cat),
                  selected: selected,
                  onSelected: (_) {
                    setState(() => _selectedCategory = cat);
                    _triggerSearch(immediate: true);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          // Danh sách cẩm nang từ database
          Expanded(
            child: widget.apiService.isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: AppTokens.primary),
                  )
                : foods.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.apiService.isConnected ||
                                        widget.apiService.isDemoFallback
                                    ? 'Không tìm thấy thực phẩm phù hợp.'
                                    : 'Chưa kết nối được tới FastAPI Server.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: subtext),
                              ),
                              if (!widget.apiService.isConnected &&
                                  !widget.apiService.isDemoFallback) ...[
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    OutlinedButton(
                                      onPressed: widget.onOpenServerSettings,
                                      child: const Text('Cấu hình IP'),
                                    ),
                                    FilledButton(
                                      onPressed: widget
                                          .apiService.enableOfflineDemoMode,
                                      child: const Text('Mở dữ liệu Demo'),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () => widget.apiService.fetchFoods(
                          query: _searchCtrl.text,
                          category: _selectedCategory,
                        ),
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(18, 2, 18, 96),
                          itemCount: foods.length,
                          itemBuilder: (context, idx) =>
                              _buildGuideCard(context, foods[idx]),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuideCard(BuildContext context, FoodGuide food) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTokens.cardOf(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppTokens.borderOf(context)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FoodDetailScreen(
                food: food,
                apiService: widget.apiService,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  FoodArtworkAvatar(
                    foodName: food.name,
                    category: food.category,
                    thumbnailUrl: food.thumbnailUrl,
                    size: 56,
                    borderRadius: 15,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          food.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          food.category,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTokens.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () async {
                      await widget.apiService.addFoodToPantry(food);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Đã thêm "${food.name}" vào Kho tủ'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text(
                      'Vào tủ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (food.methods.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: food.methods.map((m) {
                    final color = m.isFreezer
                        ? AppTokens.secondary
                        : AppTokens.fridgeMint;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppTokens.tint(color, 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${m.isFreezer ? '❄️' : '🥬'} ${m.methodLabel}: ${m.shelfLifeText}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
