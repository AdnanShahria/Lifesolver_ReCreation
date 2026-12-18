import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_top_nav.dart';
import '../../home/widgets/modules_switcher_sheet.dart';

/// Floating pill bottom navigation dock matching `PlannerBottomNavDock` 1:1.
class MindBottomNavDock extends ConsumerWidget {
  const MindBottomNavDock({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: ClipRRect(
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
                  child: _MindNavSlot(
                    icon: LucideIcons.layoutGrid,
                    label: 'Home',
                    isActive: false,
                    onTap: () => context.go('/home'),
                  ),
                ),
                Expanded(
                  child: _MindNavSlot(
                    icon: LucideIcons.calendarClock,
                    label: 'Planner',
                    isActive: false,
                    onTap: () => context.go('/planner'),
                  ),
                ),
                Expanded(
                  child: _MindNavSlot(
                    icon: LucideIcons.walletCards,
                    label: 'Finance',
                    isActive: false,
                    onTap: () => context.go('/finance'),
                  ),
                ),
                const Expanded(
                  child: _MindNavSlot(
                    icon: LucideIcons.brain,
                    label: 'Mind',
                    isActive: true,
                  ),
                ),
                Expanded(
                  child: _MindNavSlot(
                    icon: LucideIcons.chevronsUpDown,
                    label: 'Modules',
                    isActive: false,
                    onTap: () => showModulesSwitcherSheet(
                      context,
                      ref,
                      currentModuleKey: 'mind',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MindNavSlot extends StatelessWidget {
  const _MindNavSlot({
    required this.icon,
    required this.label,
    required this.isActive,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final activeColor = c.accent;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: isActive ? activeColor.withValues(alpha: 0.16) : Colors.transparent,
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
