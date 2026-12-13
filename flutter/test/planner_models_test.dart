import 'package:flutter_test/flutter_test.dart';
import 'package:lifesolver/planner/models/planner_enums.dart';
import 'package:lifesolver/planner/models/smart_counts.dart';
import 'package:lifesolver/planner/models/subtask.dart';
import 'package:lifesolver/planner/models/task.dart';
import 'package:lifesolver/planner/models/task_list.dart';

void main() {
  group('Subtask.fromJson defensive parsing', () {
    test('parses integer isCompleted and timestamp dueDate', () {
      final sub = Subtask.fromJson(
        {
          'id': 'st_1',
          'title': 'Review PR',
          'isCompleted': 1,
          'dueDate': '2026-12-13T14:25:00.000Z',
          'orderIndex': '2',
        },
        fallbackTaskId: 'task_99',
      );

      expect(sub.id, 'st_1');
      expect(sub.taskId, 'task_99');
      expect(sub.title, 'Review PR');
      expect(sub.completed, isTrue);
      expect(sub.dueDate, '2026-12-13');
      expect(sub.orderIndex, 2);
    });

    test('handles null/bool fields cleanly', () {
      final sub = Subtask.fromJson({
        'id': 'st_2',
        'taskId': 'task_1',
        'title': 'Draft spec',
        'completed': false,
        'isCompleted': null,
        'dueDate': null,
      });

      expect(sub.completed, isFalse);
      expect(sub.dueDate, isNull);
      expect(sub.orderIndex, 0);
    });
  });

  group('Task.fromJson defensive parsing', () {
    test('handles int/bool flags, timestamp dueDate, and list tags', () {
      final task = Task.fromJson({
        'id': 't_1',
        'title': 'Ship mobile build',
        'description': 'Prepare release checklist',
        'status': 'in_progress',
        'priority': 'urgent',
        'dueDate': '2026-12-15T23:59:59Z',
        'startTime': '09:30',
        'isAllDay': 1,
        'isPinned': true,
        'isFloating': 0,
        'tags': <dynamic>['release', 'mobile'],
        'orderIndex': 3,
        'progress': 50,
        'subtasks': [
          {'id': 'st_a', 'title': 'Verify env', 'isCompleted': 1},
          {'id': 'st_b', 'title': 'Run tests', 'isCompleted': 0},
        ],
      });

      expect(task.id, 't_1');
      expect(task.notes, 'Prepare release checklist');
      expect(task.status, TaskStatus.inProgress);
      expect(task.priority, PriorityLevel.urgent);
      expect(task.completed, isFalse);
      expect(task.wontDo, isFalse);
      expect(task.dueDate, '2026-12-15');
      expect(task.dueTime, '09:30');
      expect(task.isAllDay, isTrue);
      expect(task.isPinned, isTrue);
      expect(task.isFloating, isFalse);
      expect(task.tags, ['release', 'mobile']);
      expect(task.subtasks.length, 2);
      expect(task.subtasks[0].completed, isTrue);
      expect(task.subtasks[1].completed, isFalse);
    });

    test('handles null optional fields and JSON-encoded labels string', () {
      final task = Task.fromJson({
        'id': 't_2',
        'title': 'Pay invoice',
        'completed': null,
        'status': 'done',
        'priority': null,
        'dueDate': '2026-12-20',
        'isAllDay': null,
        'isPinned': null,
        'tags': null,
        'labels': '["finance","bills"]',
        'subtasks': null,
      });

      expect(task.completed, isTrue);
      expect(task.status, TaskStatus.done);
      expect(task.priority, PriorityLevel.medium);
      expect(task.dueDate, '2026-12-20');
      expect(task.isAllDay, isFalse);
      expect(task.isPinned, isFalse);
      expect(task.tags, ['finance', 'bills']);
      expect(task.subtasks, isEmpty);
    });
  });

  group('TaskList & SmartCounts defensive parsing', () {
    test('parses PlannerListsBundle with int/bool isInbox and SmartCounts', () {
      final bundle = PlannerListsBundle.fromJson({
        'inboxId': 'list_inbox',
        'lists': [
          {
            'id': 'list_inbox',
            'name': 'Inbox',
            'isInbox': 1,
            'activeCount': 4,
            'totalCount': 7,
            'columns': [
              {'id': 'col_1', 'name': 'Backlog', 'orderIndex': 0},
            ],
          },
          {
            'id': 'list_work',
            'name': 'Work',
            'color': '#06B6D4',
            'isInbox': false,
            'viewMode': 'kanban',
            'activeCount': null,
          },
        ],
        'folders': [
          {'id': 'fld_1', 'name': 'Personal', 'isCollapsed': 1},
        ],
        'smartCounts': {
          'inbox': 4,
          'today': 3,
          'todayOnly': 2,
          'overdue': 1,
          'tomorrow': 5,
          'next7Days': 8,
          'all': 12,
          'inProgress': 2,
          'completed': 9,
          'completedToday': 1,
          'wontDo': 1,
          'trashed': 2,
          'orbitmail': 0,
          'eisenhower': {'q1': 2, 'q2': 4, 'q3': 3, 'q4': 3},
        },
      });

      expect(bundle.inboxId, 'list_inbox');
      expect(bundle.lists.length, 2);
      expect(bundle.lists[0].isInbox, isTrue);
      expect(bundle.lists[0].columns.single.listId, 'list_inbox');
      expect(bundle.lists[1].isInbox, isFalse);
      expect(bundle.lists[1].viewMode, PlannerViewMode.kanban);
      expect(bundle.lists[1].activeCount, 0);
      expect(bundle.folders.single.isCollapsed, isTrue);
      expect(bundle.smartCounts.today, 3);
      expect(bundle.smartCounts.overdue, 1);
      expect(bundle.smartCounts.eisenhower.q1, 2);
      expect(bundle.smartCounts.eisenhower.total, 12);
      expect(bundle.smartCounts.countForView(SmartView.next7Days), 8);
    });

    test('SmartCounts.fromJson handles null cleanly', () {
      final counts = SmartCounts.fromJson(null);
      expect(counts.inbox, 0);
      expect(counts.today, 0);
      expect(counts.eisenhower.total, 0);
    });
  });
}
