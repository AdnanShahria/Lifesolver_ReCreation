import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../_core/home_widget_sync.dart';
import '../_core/responsive.dart';
import '../_core/tutorial/tutorial_overlay.dart';
import '../_core/tutorial/tutorial_provider.dart';
import '../finance/providers/finance_providers.dart';
import '../finance/theme/finance_theme.dart';
import '../finance/widgets/finance_top_nav.dart';
import '../focus/providers/focus_providers.dart';
import '../mind/providers/mind_providers.dart';
import 'widgets/desktop_sidebar.dart';
import 'widgets/modules_switcher_sheet.dart';

/// Root tab shell hosting Home, Planner, and Me (Profile).
class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(financeThemeModeProvider);
    final platform = MediaQuery.platformBrightnessOf(context);
    final brightness = switch (themeMode) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => platform,
    };
    final theme = FinanceTheme.build(brightness);
    final isDark = brightness == Brightness.dark;
    final index = navigationShell.currentIndex;
    final useDesktopShell = isTabletOrDesktop(context);
    final isMindFocusMode = ref.watch(mindFocusModeActiveProvider);
    final isFocusZen = ref.watch(
      focusEngineProvider.select((s) => s.isZenFullscreen),
    );
    final showTutorial = ref.watch(
      appTutorialProvider.select((t) => t.isVisible),
    );
    final isImmersive = isMindFocusMode || isFocusZen;
    // Planner, Finance, Mind, Focus & Copilot host their own floating pill nav on phones.
    final hideShellBottomBar = useDesktopShell ||
        isImmersive ||
        index == 1 ||
        index == 3 ||
        index == 4 ||
        index == 5 ||
        index == 6;
    final currentVertical = switch (index) {
      0 => 'home',
      1 => 'planner',
      2 => 'profile',
      3 => 'finance',
      4 => 'mind',
      5 => 'focus',
      6 => 'copilot',
      _ => 'home',
    };

    return HomeWidgetSyncBridge(
      child: Theme(
        data: theme,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
          child: PopScope(
            // Home exits the app; Planner handles its own back; Me returns Home.
            canPop: index == 0 || index == 1,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) return;
              navigationShell.goBranch(0);
            },
            child: Scaffold(
              backgroundColor: theme.scaffoldBackgroundColor,
              body: Stack(
                children: [
                  Positioned.fill(
                    child: useDesktopShell
                        ? Row(
                            children: [
                              if (!isImmersive)
                                DesktopSidebar(currentVertical: currentVertical),
                              Expanded(child: navigationShell),
                            ],
                          )
                        : Stack(
                            children: [
                              Positioned.fill(child: navigationShell),
                              if (!hideShellBottomBar)
                                Positioned(
                                  left: 12,
                                  right: 12,
                                  bottom: MediaQuery.paddingOf(context).bottom > 0
                                      ? MediaQuery.paddingOf(context).bottom + 4
                                      : 10,
                                  child: _ShellDock(navigationShell: navigationShell),
                                ),
                            ],
                          ),
                  ),
                  if (showTutorial)
                    const Positioned.fill(
                      child: TutorialOverlayHost(),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShellDock extends ConsumerWidget {
  const _ShellDock({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final index = navigationShell.currentIndex;

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          height: 58,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          decoration: BoxDecoration(
            gradient: c.pillSurfaceGradient,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: c.isDark
                  ? c.glassCardBorder
                  : Colors.white.withValues(alpha: 0.78),
            ),
            boxShadow: [
              BoxShadow(
                color: c.isDark
                    ? Colors.black.withValues(alpha: 0.65)
                    : const Color(0x240F172A),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: _Slot(
                  icon: LucideIcons.layoutGrid,
                  label: 'Home',
                  isActive: index == 0,
                  onTap: () => navigationShell.goBranch(
                    0,
                    initialLocation: index == 0,
                  ),
                ),
              ),
              Expanded(
                child: _Slot(
                  icon: LucideIcons.calendarClock,
                  label: 'Planner',
                  isActive: false,
                  onTap: () => navigationShell.goBranch(1),
                ),
              ),
              Expanded(
                child: _Slot(
                  icon: LucideIcons.walletCards,
                  label: 'Finance',
                  isActive: index == 3,
                  onTap: () => navigationShell.goBranch(3),
                ),
              ),
              Expanded(
                child: _Slot(
                  icon: LucideIcons.brain,
                  label: 'Mind',
                  isActive: index == 4,
                  onTap: () => navigationShell.goBranch(4),
                ),
              ),
              Expanded(
                child: _Slot(
                  icon: LucideIcons.chevronsUpDown,
                  label: 'Modules',
                  isActive: false,
                  onTap: () => showModulesSwitcherSheet(
                    context,
                    ref,
                    currentModuleKey: index == 2 ? 'profile' : 'home',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final activeColor = c.accent;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color:
              isActive ? activeColor.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedFinanceTabIcon(
              icon: icon,
              size: 16,
              color: isActive ? activeColor : c.textSecondary,
              isActive: isActive,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: isActive ? activeColor : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
