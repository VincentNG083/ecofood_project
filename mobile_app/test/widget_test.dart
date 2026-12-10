import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_app/models/pantry_item.dart';
import 'package:mobile_app/widgets/storage_triage_sheet.dart';

void main() {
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
}
