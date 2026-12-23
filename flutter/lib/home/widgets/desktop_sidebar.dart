import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../_core/offline/session_state_store.dart';
import '../../_core/responsive.dart';
import '../../_core/tutorial/tutorial_models.dart';
import '../../_core/tutorial/tutorial_overlay.dart';
import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';

/// Persistent left desktop/laptop navigation rail shared across all LifeSolver
/// verticals on tablets (portrait + landscape) and desktop screens.
///
/// Matches `frontend/src/_core/Sidebar.tsx`.
class DesktopSidebar extends ConsumerStatefulWidget {
  const DesktopSidebar({
    super.key,
    required this.currentVertical,
  });

  /// 'home' | 'planner' | 'finance' | 'mind' | 'focus' | 'profile'
  final String currentVertical;

  @override
  ConsumerState<DesktopSidebar> createState() => _DesktopSidebarState();
}

class _DesktopSidebarState extends ConsumerState<DesktopSidebar> {
  bool? _userExpanded;

  void _navigate(BuildContext context, String route) {
    HapticFeedback.selectionClick();
    SessionStateStore.update(lastRoute: route, clearOpenNote: true);
    context.go(route);
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final expanded = _userExpanded ?? isWideDesktop(context);
    final isDark = c.isDark;

    final navItems = <({
      String key,
      String label,
      String route,
      IconData icon,
      Color accent,
    })>[
      (
        key: 'home',
        label: 'Dashboard',
        route: '/home',
        icon: LucideIcons.layoutGrid,
        accent: c.accent,
      ),
      (
        key: 'planner',
        label: 'Planner',
        route: '/planner',
        icon: LucideIcons.calendarClock,
        accent: c.accent,
      ),
      (
        key: 'finance',
        label: 'Finance',
        route: '/finance',
        icon: LucideIcons.walletCards,
        accent: c.emerald,
      ),
      (
        key: 'mind',
        label: 'Mind',
        route: '/mind',
        icon: LucideIcons.brain,
        accent: c.indigo,
      ),
      (
        key: 'focus',
        label: 'Focus',
        route: '/focus',
        icon: LucideIcons.timer,
        accent: c.amber,
      ),
      (
        key: 'copilot',
        label: 'Orbit AI',
        route: '/copilot',
        icon: LucideIcons.sparkles,
        accent: c.indigo,
      ),
    ];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: const Cubic(0.16, 1, 0.3, 1),
      width: expanded ? 176 : 58,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0A0D14) : Colors.white,
        border: Border(
          right: BorderSide(color: c.separator),
        ),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            // Brand header
            Padding(
              padding: EdgeInsets.fromLTRB(
                expanded ? 14 : 10,
                14,
                expanded ? 10 : 10,
                12,
              ),
              child: Row(
                mainAxisAlignment: expanded
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 30,
                      height: 30,
                      errorBuilder: (_, __, ___) => Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          LucideIcons.orbit,
                          size: 17,
                          color: c.accent,
                        ),
                      ),
                    ),
                  ),
                  if (expanded) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'LifeSolver',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FinanceTypography.display(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            Divider(height: 1, color: c.separator),
            const SizedBox(height: 10),

            // Primary verticals
            Expanded(
              child: ListView(
                padding: EdgeInsets.symmetric(horizontal: expanded ? 10 : 8),
                children: [
                  for (final item in navItems) ...[
                    _SidebarTile(
                      icon: item.icon,
                      label: item.label,
                      accent: item.accent,
                      expanded: expanded,
                      isActive: widget.currentVertical == item.key,
                      onTap: () => _navigate(context, item.route),
                    ),
                    const SizedBox(height: 4),
                  ],
                ],
              ),
            ),

            Divider(height: 1, color: c.separator),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: expanded ? 10 : 8,
                vertical: 10,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SidebarTile(
                    icon: LucideIcons.circleHelp,
                    label: 'Guide',
                    accent: c.accent,
                    expanded: expanded,
                    isActive: false,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      final preferred = switch (widget.currentVertical) {
                        'planner' => TutorialModule.planner,
                        'finance' => TutorialModule.finance,
                        'mind' => TutorialModule.mind,
                        'focus' => TutorialModule.focus,
                        'copilot' => TutorialModule.copilot,
                        'profile' => TutorialModule.profile,
                        _ => TutorialModule.overview,
                      };
                      showModuleTutorialSheet(
                        context,
                        ref,
                        preferredModule: preferred,
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                  _SidebarTile(
                    icon: isDark ? LucideIcons.sun : LucideIcons.moon,
                    label: isDark ? 'Light Mode' : 'Dark Mode',
                    accent: isDark ? c.amber : c.indigo,
                    expanded: expanded,
                    isActive: false,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(financeThemeModeProvider.notifier).toggle();
                    },
                  ),
                  const SizedBox(height: 4),
                  _SidebarTile(
                    icon: LucideIcons.user,
                    label: 'Profile',
                    accent: c.accent,
                    expanded: expanded,
                    isActive: widget.currentVertical == 'profile',
                    onTap: () => _navigate(context, '/me'),
                  ),
                  const SizedBox(height: 4),
                  _SidebarTile(
                    icon: expanded
                        ? LucideIcons.panelLeftClose
                        : LucideIcons.panelLeftOpen,
                    label: 'Collapse',
                    accent: c.textSecondary,
                    expanded: expanded,
                    isActive: false,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _userExpanded = !expanded);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.icon,
    required this.label,
    required this.accent,
    required this.expanded,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final bool expanded;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final fg = isActive ? accent : c.textSecondary;

    final tile = Material(
      color: isActive ? accent.withValues(alpha: 0.14) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 40,
          padding: EdgeInsets.symmetric(horizontal: expanded ? 12 : 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: isActive
                ? Border.all(color: accent.withValues(alpha: 0.28))
                : null,
          ),
          child: Row(
            mainAxisAlignment:
                expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              if (expanded) ...[
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                      color: isActive ? c.textPrimary : c.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (expanded) return tile;
    return Tooltip(
      message: label,
      preferBelow: false,
      child: tile,
    );
  }
}
