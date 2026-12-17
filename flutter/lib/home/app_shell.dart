import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../_core/theme.dart';

/// Root tab shell hosting Home, Planner, and Me (Profile).
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    // Planner hosts its own Finance-parity floating pill nav + secondary action dock.
    final hideShellBottomBar = navigationShell.currentIndex == 1;
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: hideShellBottomBar
          ? null
          : Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: CyberNoirTheme.borderSubtle),
          ),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: (index) {
            navigationShell.goBranch(
              index,
              initialLocation: index == navigationShell.currentIndex,
            );
          },
          backgroundColor: CyberNoirTheme.surfaceCard,
          surfaceTintColor: Colors.transparent,
          indicatorColor: CyberNoirTheme.violetSurface,
          destinations: const [
            NavigationDestination(
              icon: Icon(LucideIcons.home, size: 20),
              selectedIcon: Icon(
                LucideIcons.home,
                size: 20,
                color: CyberNoirTheme.primaryViolet,
              ),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.checkSquare, size: 20),
              selectedIcon: Icon(
                LucideIcons.checkSquare,
                size: 20,
                color: CyberNoirTheme.primaryViolet,
              ),
              label: 'Planner',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.user, size: 20),
              selectedIcon: Icon(
                LucideIcons.user,
                size: 20,
                color: CyberNoirTheme.primaryViolet,
              ),
              label: 'Me',
            ),
          ],
        ),
      ),
    );
  }
}
