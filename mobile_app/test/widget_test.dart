import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_app/models/food_guide.dart';
import 'package:mobile_app/models/pantry_item.dart';
import 'package:mobile_app/screens/calendar_screen.dart';
import 'package:mobile_app/screens/detected_foods_screen.dart';
import 'package:mobile_app/screens/food_detail_screen.dart';
import 'package:mobile_app/services/food_api_service.dart';
import 'package:mobile_app/widgets/scan_action_sheet.dart';
import 'package:mobile_app/widgets/storage_triage_sheet.dart';

class _FakeFoodApiService extends Fake implements FoodApiService {}

class _ChecklistFakeApiService extends Fake implements FoodApiService {
  @override
  Future<Map<String, dynamic>> completeTask({
    required int foodId,
    required int methodId,
    required List<int> completedStepNumbers,
  }) async {
    return {'already_completed': false, 'xp_awarded': 5, 'total_xp': 5};
  }
}

class _CalendarFakeApiService extends Fake implements FoodApiService {
  _CalendarFakeApiService(this.items);

  final List<PantryItem> items;

  @override
  List<PantryItem> get activePantryItems => items;
}

class _BatchExpiryFakeApiService extends Fake implements FoodApiService {
  List<DetectedFoodItem>? submittedItems;

  @override
  List<PantryItem> get allPantryItems => const [];

  @override
  Future<List<PantryAddResult>> addMultipleDetectedToPantry(
    List<DetectedFoodItem> detectedItems, {
    required InitialFoodCondition initialCondition,
  }) async {
    submittedItems = detectedItems
        .where((item) => item.selectedForPantry)
        .toList();
    return [];
  }
}

class _ManualAddFakeApiService extends Fake implements FoodApiService {
  @override
  List<FoodGuide> get allCachedFoods => const [];
}

void main() {
  testWidgets('Detected food uses its database thumbnail when available', (
    WidgetTester tester,
  ) async {
    const food = FoodGuide(
      id: 11,
      name: 'Rau muống',
      category: 'Rau củ',
      thumbnailUrl: 'https://example.test/rau-muong.jpg',
      methods: [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DetectedFoodsScreen(
          apiService: _FakeFoodApiService(),
          isReceiptMode: false,
          detectedItems: [
            DetectedFoodItem(detectedName: food.name, matchedGuide: food),
          ],
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image).first);
    expect(
      image.image,
      isA<NetworkImage>().having(
        (provider) => provider.url,
        'url',
        food.thumbnailUrl,
      ),
    );
  });

  testWidgets('Detected food without database match uses carrot artwork', (
    WidgetTester tester,
  ) async {
    const fallbackGuide = FoodGuide(
      id: 0,
      name: 'Thực phẩm lạ',
      category: 'Chưa phân loại',
      methods: [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DetectedFoodsScreen(
          apiService: _FakeFoodApiService(),
          isReceiptMode: false,
          detectedItems: [
            DetectedFoodItem(
              detectedName: fallbackGuide.name,
              matchedGuide: fallbackGuide,
            ),
          ],
        ),
      ),
    );

    expect(find.byType(Image), findsNothing);
    expect(find.byType(CustomPaint), findsAtLeastNWidgets(1));
  });

  testWidgets('Dismiss manual add sheet while editing note', (
    WidgetTester tester,
  ) async {
    final apiService = _ManualAddFakeApiService();

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showManualAddPantryDialog(context, apiService: apiService),
            child: const Text('Open manual add'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open manual add'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).last);
    await tester.enterText(find.byType(TextField).last, '500g');
    await tester.pump();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('Checklist starts unchecked after reopening food detail', (
    WidgetTester tester,
  ) async {
    const method = PreservationMethod(
      id: 10,
      foodId: 1,
      methodLabel: 'Ngăn mát',
      storageZone: 'Ngăn mát',
      shelfLifeText: '2 - 3 ngày',
      isDefault: true,
      steps: [
        PreservationStep(
          stepNumber: 1,
          instruction: 'Cho vào hộp sạch',
          whyNote: 'Bao kín hạn chế oxy và vi khuẩn làm thực phẩm hỏng.',
        ),
      ],
    );
    const food = FoodGuide(
      id: 1,
      name: 'Rau mẫu',
      category: 'Rau củ',
      methods: [method],
    );
    final apiService = _ChecklistFakeApiService();

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      FoodDetailScreen(food: food, apiService: apiService),
                ),
              );
            },
            child: const Text('Mở món'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Mở món'));
    await tester.pumpAndSettle();

    expect(find.text('Bao kín hạn chế oxy và vi khuẩn làm thực phẩm hỏng.'), findsOneWidget);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);

    Navigator.of(tester.element(find.byType(FoodDetailScreen))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mở món'));
    await tester.pumpAndSettle();

    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
  });

  testWidgets('Scanned foods keep separate package expiry dates', (
    WidgetTester tester,
  ) async {
    final apiService = _BatchExpiryFakeApiService();
    final firstExpiry = DateTime(2026, 12, 21);
    final secondExpiry = DateTime(2027, 1, 5);
    final detectedItems = [
      DetectedFoodItem(detectedName: 'Thịt heo', packageExpiry: firstExpiry),
      DetectedFoodItem(detectedName: 'Sữa tươi', packageExpiry: secondExpiry),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => DetectedFoodsScreen(
                    apiService: apiService,
                    isReceiptMode: true,
                    detectedItems: detectedItems,
                  ),
                ),
              ),
              child: const Text('Open detected foods'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open detected foods'));
    await tester.pumpAndSettle();
    expect(find.text('HSD bao bì: 21/12/2026'), findsOneWidget);
    expect(find.text('HSD bao bì: 05/01/2027'), findsOneWidget);

    await tester.tap(find.text('Lưu 2 món vào Kho tủ'));
    await tester.pumpAndSettle();
    expect(find.text('Quét/Nhập HSD trên bao bì'), findsNothing);
    await tester.tap(find.text('Mới mua / Còn lạnh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();

    expect(
      apiService.submittedItems!.map((item) => item.packageExpiry).toList(),
      [firstExpiry, secondExpiry],
    );
  });

  testWidgets('Calendar item tile has a Material ink surface', (
    WidgetTester tester,
  ) async {
    const food = FoodGuide(
      id: 8,
      name: 'Thực phẩm lịch',
      category: 'Rau củ',
      methods: [],
    );
    final item = PantryItem.fromFoodGuide(food);
    await tester.pumpWidget(
      MaterialApp(
        home: CalendarScreen(apiService: _CalendarFakeApiService([item])),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Thực phẩm lịch'), findsOneWidget);
  });

  testWidgets('Quick triage returns the selected initial condition', (
    WidgetTester tester,
  ) async {
    QuickConditionSelection? selection;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selection = await showQuickConditionTriage(context);
              },
              child: const Text('Open triage'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open triage'));
    await tester.pumpAndSettle();
    expect(find.text('Mới mua / Còn lạnh'), findsOneWidget);
    expect(find.text('Đã để ngoài vài tiếng'), findsOneWidget);
    expect(find.text('Đã để ngoài qua đêm / Không rõ'), findsOneWidget);

    await tester.tap(find.text('Đã để ngoài vài tiếng'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Tiếp tục'))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();

    expect(selection?.condition, InitialFoodCondition.roomTempFewHours);
  });

  testWidgets('Sensory check allows unanswered questions initially', (
    WidgetTester tester,
  ) async {
    const food = FoodGuide(
      id: 1,
      name: 'Thực phẩm mẫu',
      category: 'Rau củ',
      spoilageSigns: ['Mùi lạ'],
      overnightOutPolicy: 'discard',
      methods: [],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showSensoryCheckDialog(
                context,
                food: food,
                apiService: _FakeFoodApiService(),
              ),
              child: const Text('Open sensory check'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open sensory check'));
    await tester.pumpAndSettle();

    final answerButton = tester.widget<SegmentedButton<bool>>(
      find.byType(SegmentedButton<bool>),
    );
    expect(answerButton.selected, isEmpty);
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Xem khuyến nghị'),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.text('Có'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>))
          .selected,
      {true},
    );
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Xem khuyến nghị'),
          )
          .onPressed,
      isNotNull,
    );

    await tester.tap(find.text('Có'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>))
          .selected,
      isEmpty,
    );
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Xem khuyến nghị'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('Intact produce needs a whole-or-cut confirmation', (
    WidgetTester tester,
  ) async {
    const food = FoodGuide(
      id: 2,
      name: 'Rau củ mẫu',
      category: 'Rau củ',
      spoilageSigns: ['Mùi lạ'],
      overnightOutPolicy: 'intact_produce',
      methods: [],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showSensoryCheckDialog(
                context,
                food: food,
                apiService: _FakeFoodApiService(),
              ),
              child: const Text('Open produce check'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open produce check'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<bool>).first,
        matching: find.text('Không'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Xem khuyến nghị'),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.text('Còn nguyên'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Xem khuyến nghị'),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('Egg storage context must be checked before recommendation', (
    WidgetTester tester,
  ) async {
    const food = FoodGuide(
      id: 3,
      name: 'Trứng mẫu',
      category: 'Sữa & Trứng',
      spoilageSigns: ['Vỏ nứt'],
      overnightOutPolicy: 'check_storage',
      methods: [],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showSensoryCheckDialog(
                context,
                food: food,
                apiService: _FakeFoodApiService(),
              ),
              child: const Text('Open egg check'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open egg check'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<bool>).first,
        matching: find.text('Không'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Xem khuyến nghị'),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.text('Không rõ'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Xem khuyến nghị'),
          )
          .onPressed,
      isNotNull,
    );
  });

  test('Pantry parses backend urgency and overnight conditions', () {
    final item = PantryItem.fromStorageApiJson({
      'id': 42,
      'food_id': 3,
      'method_id': 8,
      'food_name': 'Cà rốt',
      'category': 'Rau củ',
      'method_label': 'Ngăn mát',
      'storage_zone': 'Ngăn mát',
      'shelf_life_text': '2 - 3 tuần',
      'initial_condition': 'room_temp_few_hours',
      'stored_at': '2026-12-10T10:00:00+00:00',
      'estimated_expiry': '2026-12-10T22:00:00+00:00',
      'status': 'use_soon',
      'priority_alert': true,
    });

    expect(item.storageId, 42);
    expect(item.status, PantryItemStatus.useSoon);
    expect(item.initialCondition, InitialFoodCondition.roomTempFewHours);
    expect(item.priorityAlert, isTrue);
    expect(item.freshnessLevel, FreshnessLevel.urgent);
  });

  test('Verified overnight produce is stored as urgent', () {
    const food = FoodGuide(
      id: 2,
      name: 'Rau củ mẫu',
      category: 'Rau củ',
      overnightOutPolicy: 'intact_produce',
      methods: [],
    );

    final item = PantryItem.fromFoodGuide(
      food,
      initialCondition: InitialFoodCondition.overnightOut,
    );

    expect(item.status, PantryItemStatus.useSoon);
    expect(item.initialCondition, InitialFoodCondition.overnightOut);
    expect(item.priorityAlert, isTrue);
    expect(item.expiresAt.difference(item.addedAt), const Duration(days: 1));
    expect(item.remainingBadgeText, 'Dùng trong hôm nay');
  });
}
