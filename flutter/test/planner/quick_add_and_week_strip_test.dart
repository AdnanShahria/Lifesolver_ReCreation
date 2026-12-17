import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesolver/planner/models/quick_add_option.dart';
import 'package:lifesolver/planner/providers/quick_add_options_provider.dart';
import 'package:lifesolver/planner/screens/quick_add_settings_screen.dart';
import 'package:lifesolver/planner/sheets/quick_add_task_sheet.dart';
import 'package:lifesolver/planner/widgets/minimal_week_strip.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  group('QuickAddOptionId & QuickAddOptionsState', () {
    test('date is locked and serialization round-trips cleanly', () {
      expect(QuickAddOptionId.date.isLocked, isTrue);
      expect(QuickAddOptionId.priority.isLocked, isFalse);

      final encoded = QuickAddOptionId.toJsonList([
        QuickAddOptionId.date,
        QuickAddOptionId.tag,
        QuickAddOptionId.image,
      ]);
      expect(encoded, ['date', 'tag', 'image']);

      final decoded = QuickAddOptionId.fromJsonList([
        'date',
        'tag',
        'tag',
        'unknown_key',
        'image',
      ]);
      expect(decoded, [
        QuickAddOptionId.date,
        QuickAddOptionId.tag,
        QuickAddOptionId.image,
      ]);
    });

    test('normalized state always keeps date in active and partitions all options', () {
      final state = QuickAddOptionsState.normalized(
        active: [QuickAddOptionId.tag],
        more: [QuickAddOptionId.date, QuickAddOptionId.image],
      );

      expect(state.activeOptions.first, QuickAddOptionId.date);
      expect(state.moreOptions.contains(QuickAddOptionId.date), isFalse);

      final combined = {...state.activeOptions, ...state.moreOptions};
      expect(combined.length, QuickAddOptionId.values.length);
    });
  });

  group('QuickAddOptionsNotifier', () {
    test('supports moveToMore, moveToActive, reorderActive, reorderMore, and resetDefaults', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(quickAddOptionsProvider.notifier);

      // Date is locked and cannot be moved to More.
      await notifier.moveToMore(QuickAddOptionId.date);
      expect(
        container.read(quickAddOptionsProvider).activeOptions,
        QuickAddOptionId.defaultActive,
      );

      // Move priority to More.
      await notifier.moveToMore(QuickAddOptionId.priority);
      expect(
        container.read(quickAddOptionsProvider).activeOptions,
        [QuickAddOptionId.date, QuickAddOptionId.tag, QuickAddOptionId.list],
      );
      expect(
        container.read(quickAddOptionsProvider).moreOptions.last,
        QuickAddOptionId.priority,
      );

      // Promote image to Active.
      await notifier.moveToActive(QuickAddOptionId.image);
      expect(
        container.read(quickAddOptionsProvider).activeOptions,
        [
          QuickAddOptionId.date,
          QuickAddOptionId.tag,
          QuickAddOptionId.list,
          QuickAddOptionId.image,
        ],
      );

      // Reorder active: move tag (index 1) after list (newIndex 3 -> index 2).
      await notifier.reorderActive(1, 3);
      expect(
        container.read(quickAddOptionsProvider).activeOptions,
        [
          QuickAddOptionId.date,
          QuickAddOptionId.list,
          QuickAddOptionId.tag,
          QuickAddOptionId.image,
        ],
      );

      // Reorder more: move first item down to index 2.
      final beforeMore = container.read(quickAddOptionsProvider).moreOptions;
      await notifier.reorderMore(0, 2);
      final afterMore = container.read(quickAddOptionsProvider).moreOptions;
      expect(afterMore[0], beforeMore[1]);
      expect(afterMore[1], beforeMore[0]);

      // Reset defaults.
      await notifier.resetDefaults();
      expect(
        container.read(quickAddOptionsProvider),
        QuickAddOptionsState.defaults(),
      );
    });
  });

  group('MinimalWeekStrip date math & widget', () {
    test('sundayOfWeek and daysInWeek return Sun..Sat', () {
      // Wednesday 2026-12-16 -> Sunday 2026-12-13 .. Saturday 2026-12-19
      final wednesday = DateTime(2026, 12, 16);
      final sunday = MinimalWeekStrip.sundayOfWeek(wednesday);
      expect(sunday, DateTime(2026, 12, 13));

      final days = MinimalWeekStrip.daysInWeek(sunday);
      expect(days.length, 7);
      expect(days.first, DateTime(2026, 12, 13));
      expect(days.last, DateTime(2026, 12, 19));
    });

    testWidgets('renders 7 days and invokes onDateSelected when tapped', (tester) async {
      String? tappedIso;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MinimalWeekStrip(
              selectedIsoDate: '2026-12-16',
              datesWithTasks: const {'2026-12-17'},
              onDateSelected: (iso) => tappedIso = iso,
            ),
          ),
        ),
      );

      expect(find.text('Sun'), findsOneWidget);
      expect(find.text('Sat'), findsOneWidget);
      expect(find.text('17'), findsOneWidget);

      await tester.tap(find.text('17'));
      expect(tappedIso, '2026-12-17');
    });
  });

  group('QuickAddSettingsScreen & QuickAddTaskSheet widgets', () {
    testWidgets('QuickAddSettingsScreen promotes More option into live preview', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: QuickAddSettingsScreen(),
          ),
        ),
      );

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('What would you like to do?'), findsOneWidget);
      expect(find.text('Edit Options'), findsOneWidget);
      expect(find.text('More'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -320));
      await tester.pumpAndSettle();

      final addImageFinder = find.bySemanticsLabel('Add Image to toolbar');
      expect(addImageFinder, findsOneWidget);
      await tester.tap(addImageFinder);
      await tester.pumpAndSettle();

      // Verify Image now appears in active options (has remove button).
      await tester.drag(find.byType(ListView), const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Remove Image from toolbar'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('QuickAddTaskSheet shows Priority (4 rows) and More (5 rows) popovers', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: QuickAddTaskSheet(),
            ),
          ),
        ),
      );

      expect(find.text('What would you like to do?'), findsOneWidget);

      // Open Priority popover.
      await tester.tap(find.byIcon(LucideIcons.flag));
      await tester.pumpAndSettle();

      expect(find.text('High Priority'), findsOneWidget);
      expect(find.text('Medium Priority'), findsOneWidget);
      expect(find.text('Low Priority'), findsOneWidget);
      expect(find.text('No Priority'), findsOneWidget);

      await tester.tap(find.text('High Priority'));
      await tester.pumpAndSettle();

      // Open More popover.
      await tester.tap(find.byIcon(LucideIcons.ellipsis));
      await tester.pumpAndSettle();

      expect(find.text('Image'), findsOneWidget);
      expect(find.text('Template'), findsOneWidget);
      expect(find.text('Convert to Note'), findsOneWidget);
      expect(find.text('Full-Screen'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });
  });
}
