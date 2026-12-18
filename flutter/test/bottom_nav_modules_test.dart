import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lifesolver/finance/theme/finance_theme.dart';
import 'package:lifesolver/home/app_shell.dart';
import 'package:lifesolver/mind/widgets/mind_bottom_nav_dock.dart';
import 'package:lifesolver/planner/widgets/planner_bottom_nav_dock.dart';

Widget _wrapDock(Widget dock) {
  return ProviderScope(
    child: MaterialApp(
      theme: FinanceTheme.build(Brightness.dark),
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: dock,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'MindBottomNavDock displays Modules instead of Profile and opens LifeSolver Modules sheet',
    (tester) async {
      await tester.pumpWidget(_wrapDock(const MindBottomNavDock()));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Modules'), findsOneWidget);
      expect(find.text('Profile'), findsNothing);
      expect(find.text('Me'), findsNothing);

      await tester.tap(find.text('Modules'));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('LifeSolver Modules'), findsOneWidget);
      expect(find.text('Focus'), findsOneWidget);
      expect(find.text('Planner'), findsWidgets);
      expect(find.text('Finance'), findsWidgets);
      expect(find.text('Mind'), findsWidgets);
      expect(find.text('Home Hub'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
    },
  );

  testWidgets(
    'PlannerBottomNavDock displays Modules instead of Me or Apps',
    (tester) async {
      await tester.pumpWidget(_wrapDock(const PlannerBottomNavDock()));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Modules'), findsOneWidget);
      expect(find.text('Profile'), findsNothing);
      expect(find.text('Me'), findsNothing);
      expect(find.text('Apps'), findsNothing);
    },
  );

  testWidgets(
    'AppShell on /home displays Modules in the rightmost slot without Profile or Me',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, navigationShell) =>
                AppShell(navigationShell: navigationShell),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/home',
                    builder: (_, __) => const SizedBox.expand(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/planner',
                    builder: (_, __) => const SizedBox.expand(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/me',
                    builder: (_, __) => const SizedBox.expand(),
                  ),
                ],
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Modules'), findsOneWidget);
      expect(find.text('Profile'), findsNothing);
      expect(find.text('Me'), findsNothing);
    },
  );
}
