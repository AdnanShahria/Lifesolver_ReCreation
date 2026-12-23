import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_top_nav.dart';
import '../../home/widgets/modules_switcher_sheet.dart';
import '../models/focus_enums.dart';
import '../models/focus_timer.dart';
import '../providers/focus_providers.dart';
import 'focus_micro_motion.dart';

/// Glass pill bottom navigation dock matching `MindBottomNavDock` / `PlannerBottomNavDock`,
/// plus a floating running mini-bar when outside Stage (`activeTab != FocusViewTab.stage`).
class FocusBottomNavDock extends ConsumerWidget {
  const FocusBottomNavDock({
    super.key,
    required this.activeTab,
    required this.onJumpToStage,
    this.showMiniBar = true,
  });

  final FocusViewTab activeTab;
  final VoidCallback onJumpToStage;
  final bool showMiniBar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final engineState = ref.watch(focusEngineProvider);
    final timers =
        ref.watch(focusTimersProvider).valueOrNull ?? const <FocusTimer>[];
    final engine = ref.read(focusEngineProvider.notifier);

    final shouldShowMiniBar = showMiniBar &&
        engineState.phase != EnginePhase.idle &&
        activeTab != FocusViewTab.stage;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (shouldShowMiniBar) ...[
            FloatingFocusMiniBar(
              phase: engineState.phase,
              label: engine.resolveActiveLabel(timers),
              accentColor: parseFocusHexColor(
                engine.resolveActiveColor(timers),
                c.accent,
              ),
              displaySeconds: engineState.remainingSeconds,
              onJumpToStage: onJumpToStage,
              onPause: engine.pauseSession,
              onResume: engine.resumeSession,
              onSkipBreak: engine.skipBreak,
              onStop: () => engine.stopSession(markAbandoned: false),
            ),
            const SizedBox(height: 8),
          ],
          ClipRRect(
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
                      child: _FocusDockSlot(
                        icon: LucideIcons.layoutGrid,
                        label: 'Home',
                        isActive: false,
                        onTap: () => context.go('/home'),
                      ),
                    ),
                    Expanded(
                      child: _FocusDockSlot(
                        icon: LucideIcons.calendarClock,
                        label: 'Planner',
                        isActive: false,
                        onTap: () => context.go('/planner'),
                      ),
                    ),
                    const Expanded(
                      child: _FocusDockSlot(
                        icon: LucideIcons.target,
                        label: 'Focus',
                        isActive: true,
                      ),
                    ),
                    Expanded(
                      child: _FocusDockSlot(
                        icon: LucideIcons.brain,
                        label: 'Mind',
                        isActive: false,
                        onTap: () => context.go('/mind'),
                      ),
                    ),
                    Expanded(
                      child: _FocusDockSlot(
                        icon: LucideIcons.chevronsUpDown,
                        label: 'Modules',
                        isActive: false,
                        onTap: () => showModulesSwitcherSheet(
                          context,
                          ref,
                          currentModuleKey: 'focus',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Floating running focus timer mini-bar displayed whenever a timer is active
/// and the user navigates away from the Focus Stage (works on phones & all tablets).
class FloatingFocusMiniBar extends StatelessWidget {
  const FloatingFocusMiniBar({
    super.key,
    required this.phase,
    required this.label,
    required this.accentColor,
    required this.displaySeconds,
    required this.onJumpToStage,
    required this.onPause,
    required this.onResume,
    required this.onSkipBreak,
    required this.onStop,
  });

  final EnginePhase phase;
  final String label;
  final Color accentColor;
  final int displaySeconds;
  final VoidCallback onJumpToStage;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onSkipBreak;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final phaseText = switch (phase) {
      EnginePhase.running => 'Focusing',
      EnginePhase.paused => 'Paused',
      EnginePhase.breakPhase => 'Break',
      EnginePhase.idle => 'Idle',
    };

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onJumpToStage,
          child: Container(
            height: 48,
            padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
            decoration: BoxDecoration(
              gradient: c.pillSurfaceGradient,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: accentColor.withValues(alpha: 0.45)),
              boxShadow: [
                BoxShadow(
                  color: accentColor.withValues(alpha: 0.22),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        phaseText,
                        style: TextStyle(
                          fontSize: 10,
                          color: accentColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                FocusFlipDigit(
                  value: formatFocusClock(displaySeconds),
                  style: FinanceTypography.mono(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(width: 10),
                if (phase == EnginePhase.breakPhase)
                  FocusTactileButton(
                    onTap: onSkipBreak,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.emeraldSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Skip',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: c.emerald,
                        ),
                      ),
                    ),
                  )
                else ...[
                  FocusTactileButton(
                    onTap: phase == EnginePhase.paused ? onResume : onPause,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        phase == EnginePhase.paused
                            ? LucideIcons.play
                            : LucideIcons.pause,
                        size: 14,
                        color: accentColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FocusTactileButton(
                    onTap: onStop,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: c.roseSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        LucideIcons.square,
                        size: 13,
                        color: c.rose,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FocusDockSlot extends StatelessWidget {
  const _FocusDockSlot({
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
