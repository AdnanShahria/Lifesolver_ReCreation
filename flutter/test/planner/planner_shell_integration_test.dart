import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lifesolver/home/app_shell.dart';
import 'package:lifesolver/planner/models/planner_enums.dart';
import 'package:lifesolver/planner/models/task.dart';
import 'package:lifesolver/planner/models/task_list.dart';
import 'package:lifesolver/planner/providers/planner_providers.dart';
import 'package:lifesolver/planner/screens/planner_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class _FakeTasksNotifier extends TasksNotifier {
  @override
  Future<List<Task>> build() async => [
        const Task(
          id: 't1',
          title: 'Test-2',
          dueDate: '2026-12-17',
          priority: PriorityLevel.none,
        ),
      ];

  @override
  Future<Task> createTask(CreateTaskInput input) async {
    final created = Task(
      id: 't-new',
      title: input.title,
      priority: input.priority,
      kind: input.kind,
      dueDate: input.dueDate,
      tags: input.tags,
      notes: input.notes ?? '',
    );
    state = AsyncValue.data([created, ...(state.valueOrNull ?? const [])]);
    return created;
  }
}

class _FakeListsNotifier extends PlannerListsNotifier {
  @override
  Future<PlannerListsBundle> build() async => const PlannerListsBundle(
        inboxId: 'inbox-1',
        lists: [
          TaskList(id: 'inbox-1', name: 'Inbox', color: '#4D6BFE', isInbox: true),
          TaskList(id: 'work-1', name: 'Work', color: '#10B981'),
        ],
      );
}

void main() {
  testWidgets('full QuickAddTaskSheet interactions inside GoRouter StatefulShellRoute', (tester) async {
    final router = GoRouter(
      initialLocation: '/planner',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              AppShell(navigationShell: navigationShell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/home', builder: (_, __) => const SizedBox()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/planner', builder: (_, __) => const PlannerScreen()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/me', builder: (_, __) => const SizedBox()),
              ],
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tasksProvider.overrideWith(_FakeTasksNotifier.new),
          plannerListsProvider.overrideWith(_FakeListsNotifier.new),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    // Tap New Task button in PlannerActionDock to open QuickAddTaskSheet
    await tester.tap(find.byTooltip('New Task'));
    await tester.pumpAndSettle();

    // Verify Planner Action Dock & Top Nav are mounted
    // Type text (Send button appears)
    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.pumpAndSettle();

    // Verify title FocusNode stays focused when Priority anchored popover opens
    final titleEditable = tester.widget<EditableText>(find.byType(EditableText).first);
    expect(titleEditable.focusNode.hasFocus, isTrue);

    // Tap Priority -> High Priority (OverlayEntry does NOT steal keyboard focus!)
    await tester.tap(find.byIcon(LucideIcons.flag));
    await tester.pumpAndSettle();
    expect(titleEditable.focusNode.hasFocus, isTrue);
    await tester.tap(find.text('High Priority'));
    await tester.pumpAndSettle();
    expect(titleEditable.focusNode.hasFocus, isTrue);

    // Tap More -> Settings -> Back
    await tester.tap(find.byIcon(LucideIcons.ellipsis));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(LucideIcons.arrowLeft));
    await tester.pumpAndSettle();

    // Tap More -> Image -> Cancel
    await tester.tap(find.byIcon(LucideIcons.ellipsis));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Image'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Tap More -> Image -> Attach valid URL
    await tester.tap(find.byIcon(LucideIcons.ellipsis));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Image'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'https://example.com/a.png');
    await tester.tap(find.text('Attach'));
    await tester.pumpAndSettle();

    // Tap More -> Template -> dismiss
    await tester.tap(find.byIcon(LucideIcons.ellipsis));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Template'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Tap Tag -> add tag -> dismiss
    await tester.tap(find.byIcon(LucideIcons.tag));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'urgent-tag');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Tap List -> Work
    await tester.tap(find.byIcon(LucideIcons.inbox).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();

    // Tap Date -> Tomorrow
    await tester.tap(find.byIcon(LucideIcons.calendar).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tomorrow').last);
    await tester.pumpAndSettle();

    // Tap More -> Full-Screen -> Close
    await tester.tap(find.byIcon(LucideIcons.ellipsis));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Full-Screen'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(LucideIcons.x).first);
    await tester.pumpAndSettle();

    // Submit via Send button
    await tester.tap(find.byIcon(LucideIcons.sendHorizontal));
    await tester.pumpAndSettle();

    expect(find.text('Hello'), findsOneWidget);

    // Verify Push-Canvas Lists & Folders Sidebar opens from PlannerActionDock
    await tester.tap(find.byTooltip('Lists & Folders'));
    await tester.pumpAndSettle();
    expect(find.text('PLANNER VIEWS'), findsOneWidget);
    expect(find.text('LISTS & FOLDERS'), findsOneWidget);
    expect(find.text('Work'), findsOneWidget);
  });
}
