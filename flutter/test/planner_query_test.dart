import 'package:flutter_test/flutter_test.dart';
import 'package:lifesolver/planner/models/planner_enums.dart';
import 'package:lifesolver/planner/services/planner_api_service.dart';

void main() {
  const today = '2026-12-13';

  group('PlannerApiService.buildTaskQueryParams', () {
    test('maps SmartView.inbox to inboxId when provided, else "inbox"', () {
      final withId = PlannerApiService.buildTaskQueryParams(
        view: SmartView.inbox,
        inboxId: 'list_inbox_uuid',
        todayIso: today,
      );
      expect(withId['listId'], 'list_inbox_uuid');
      expect(withId['today'], today);
      expect(withId.containsKey('dueDate'), isFalse);
      expect(withId.containsKey('status'), isFalse);

      final withoutId = PlannerApiService.buildTaskQueryParams(
        view: SmartView.inbox,
        inboxId: null,
        todayIso: today,
      );
      expect(withoutId['listId'], 'inbox');
    });

    test('maps date-based smart views', () {
      expect(
        PlannerApiService.buildTaskQueryParams(
          view: SmartView.today,
          todayIso: today,
        )['dueDate'],
        'today',
      );
      expect(
        PlannerApiService.buildTaskQueryParams(
          view: SmartView.tomorrow,
          todayIso: today,
        )['dueDate'],
        'tomorrow',
      );
      expect(
        PlannerApiService.buildTaskQueryParams(
          view: SmartView.next7Days,
          todayIso: today,
        )['dueDate'],
        '7days',
      );
    });

    test('maps status-based smart views', () {
      expect(
        PlannerApiService.buildTaskQueryParams(
          view: SmartView.completed,
          todayIso: today,
        )['status'],
        'done',
      );
      expect(
        PlannerApiService.buildTaskQueryParams(
          view: SmartView.wontDo,
          todayIso: today,
        )['status'],
        'wont_do',
      );
      expect(
        PlannerApiService.buildTaskQueryParams(
          view: SmartView.trash,
          todayIso: today,
        )['status'],
        'trashed',
      );
    });

    test('maps all and matrix smart views without status/dueDate/listId', () {
      for (final view in [SmartView.all, SmartView.matrix]) {
        final params = PlannerApiService.buildTaskQueryParams(
          view: view,
          todayIso: today,
        );
        expect(params['today'], today);
        expect(params.containsKey('listId'), isFalse);
        expect(params.containsKey('dueDate'), isFalse);
        expect(params.containsKey('status'), isFalse);
      }
    });

    test('custom selectedListId overrides SmartView filter', () {
      final params = PlannerApiService.buildTaskQueryParams(
        view: SmartView.today,
        selectedListId: 'list_custom_42',
        search: '  quarterly review  ',
        todayIso: today,
      );

      expect(params['listId'], 'list_custom_42');
      expect(params['search'], 'quarterly review');
      expect(params.containsKey('dueDate'), isFalse);
      expect(params.containsKey('status'), isFalse);
    });

    test('omits search when blank or whitespace', () {
      final params = PlannerApiService.buildTaskQueryParams(
        view: SmartView.today,
        search: '   ',
        todayIso: today,
      );

      expect(params.containsKey('search'), isFalse);
    });
  });
}
