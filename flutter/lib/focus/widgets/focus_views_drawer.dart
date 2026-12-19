import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/focus_enums.dart';
import '../models/focus_settings.dart';
import '../models/focus_timer.dart';
import '../providers/focus_providers.dart';
import '../services/focus_sfx.dart';
import 'focus_micro_motion.dart';

/// Slide-over drawer matching `FinanceViewsDrawer.show` on mobile (`<900px`)
/// and embedded desktop/tablet rail (`isEmbeddedSidebar: true`).
class FocusViewsDrawer extends ConsumerWidget {
  const FocusViewsDrawer({
    super.key,
    required this.activeTab,
    required this.onSelectTab,
    required this.todayMinutes,
    required this.streakDays,
    required this.onNewTimer,
    required this.onLaunchTimer,
    this.isEmbeddedSidebar = false,
    this.onClose,
  });

  final FocusViewTab activeTab;
  final ValueChanged<FocusViewTab> onSelectTab;
  final int todayMinutes;
  final int streakDays;
  final VoidCallback onNewTimer;
  final ValueChanged<FocusTimer> onLaunchTimer;
  final bool isEmbeddedSidebar;
  final VoidCallback? onClose;

  static Future<void> show(
    BuildContext context, {
    required FocusViewTab activeTab,
    required ValueChanged<FocusViewTab> onSelectTab,
    required int todayMinutes,
    required int streakDays,
    required VoidCallback onNewTimer,
    required ValueChanged<FocusTimer> onLaunchTimer,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Focus Views',
      barrierColor: Colors.black.withValues(alpha: 0.42),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, anim, _) => Theme(
        data: Theme.of(context),
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: (MediaQuery.sizeOf(ctx).width * 0.84).clamp(240.0, 320.0),
            height: double.infinity,
            child: Material(
              color: Colors.transparent,
              child: FocusViewsDrawer(
                activeTab: activeTab,
                todayMinutes: todayMinutes,
                streakDays: streakDays,
                onSelectTab: (tab) {
                  Navigator.of(ctx).pop();
                  onSelectTab(tab);
                },
                onNewTimer: () {
                  Navigator.of(ctx).pop();
                  onNewTimer();
                },
                onLaunchTimer: (timer) {
                  Navigator.of(ctx).pop();
                  onLaunchTimer(timer);
                },
                onClose: () => Navigator.of(ctx).pop(),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (ctx, anim, _, child) {
        final offset = Tween<Offset>(
          begin: const Offset(-1, 0),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(parent: anim, curve: const Cubic(0.16, 1, 0.3, 1)),
        );
        return SlideTransition(position: offset, child: child);
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final themeMode = ref.watch(financeThemeModeProvider);
    final isDark = c.isDark;

    final timers =
        ref.watch(focusTimersProvider).valueOrNull ?? const <FocusTimer>[];
    final settings =
        ref.watch(focusSettingsProvider).valueOrNull ?? const FocusSettings();
    final selectedTimerId = ref.watch(
      focusEngineProvider.select((s) => s.selectedTimerId),
    );

    final pinnedTimers = timers.where((t) => t.isPinned).toList();
    final quickTimers =
        (pinnedTimers.isNotEmpty ? pinnedTimers : timers).take(6).toList();

    final goalDenominator = settings.dailyGoalMinutes > 0
        ? settings.dailyGoalMinutes
        : 120;
    final goalPct = ((todayMinutes / goalDenominator) * 100).round().clamp(0, 100);
    final goalFrac = (todayMinutes / goalDenominator).clamp(0.0, 1.0);

    return Container(
      decoration: BoxDecoration(
        color: c.bgPrimary,
        border: Border(right: BorderSide(color: c.separator)),
      ),
      child: SafeArea(
        right: !isEmbeddedSidebar,
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: c.accent.withValues(alpha: 0.32)),
                    ),
                    child: Icon(LucideIcons.target, size: 14, color: c.accent),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'FOCUS VIEWS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.85,
                        color: c.textTertiary,
                      ),
                    ),
                  ),
                  if (!isEmbeddedSidebar)
                    IconButton(
                      onPressed: onClose ?? () => Navigator.of(context).pop(),
                      icon: Icon(LucideIcons.x, size: 18, color: c.textSecondary),
                    ),
                ],
              ),
            ),
            Divider(height: 1, color: c.separator),

            // Body
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(10),
                children: [
                  // 6 Focus Views
                  ...FocusViewTab.values.map((tab) {
                    final isActive = tab == activeTab;
                    final tabAccent = tab.accentColor(isDark);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: FocusTactileButton(
                        onTap: () => onSelectTab(tab),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isActive ? tab.pillBgColor(isDark) : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isActive
                                  ? tabAccent.withValues(alpha: 0.35)
                                  : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                tab.icon,
                                size: 16,
                                color: isActive ? tabAccent : c.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  tab.label,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight:
                                        isActive ? FontWeight.w600 : FontWeight.w500,
                                    color: isActive ? c.textPrimary : c.textSecondary,
                                  ),
                                ),
                              ),
                              if (tab == FocusViewTab.shield && settings.strictMode)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.roseSoft,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: c.rose.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Text(
                                    'STRICT',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: c.rose,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),

                  const SizedBox(height: 10),
                  Divider(height: 1, color: c.separator),
                  const SizedBox(height: 10),

                  // Pinned / Quick Timers with 1-tap Play
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'QUICK TIMERS',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: c.textTertiary,
                          ),
                        ),
                        FocusTactileButton(
                          onTap: onNewTimer,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: c.bgSecondary,
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(color: c.borderButton),
                            ),
                            child: Icon(
                              LucideIcons.plus,
                              size: 13,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  if (quickTimers.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      child: Text(
                        'No custom timers yet',
                        style: TextStyle(fontSize: 12, color: c.textTertiary),
                      ),
                    )
                  else
                    ...quickTimers.map((timer) {
                      final isSelected = selectedTimerId == timer.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? c.bgSecondary
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? c.borderButton
                                  : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => onSelectTab(FocusViewTab.timers),
                                  child: Row(
                                    children: [
                                      FocusTimerAvatar(
                                        icon: timer.icon,
                                        monogram: timer.monogram,
                                        colorHex: timer.color,
                                        size: 30,
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              timer.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: c.textPrimary,
                                              ),
                                            ),
                                            Text(
                                              timer.mode == FocusMode.stopwatch
                                                  ? 'Stopwatch'
                                                  : '${timer.defaultMinutes}m ${timer.mode.shortLabel}',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                color: c.textTertiary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              FocusTactileButton(
                                onTap: () => onLaunchTimer(timer),
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: c.accentSoft,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    LucideIcons.play,
                                    size: 13,
                                    color: c.accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),

                  const SizedBox(height: 10),
                  Divider(height: 1, color: c.separator),
                  const SizedBox(height: 12),

                  // Daily Focus Goal Progress Bar
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.bgSecondary,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.separator),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Daily Goal',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: c.textSecondary,
                              ),
                            ),
                            Text(
                              '${formatFocusDurationHuman(todayMinutes)} / ${formatFocusDurationHuman(settings.dailyGoalMinutes)}',
                              style: FinanceTypography.mono(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: goalFrac,
                            minHeight: 7,
                            backgroundColor: c.bgTertiary,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              goalPct >= 100 ? c.emerald : c.accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 7),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${streakDays}d streak',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: c.textTertiary,
                              ),
                            ),
                            Text(
                              '$goalPct%',
                              style: FinanceTypography.mono(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: goalPct >= 100 ? c.emerald : c.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // UI SFX & Haptics Toggle
                  FocusTactileButton(
                    onTap: () {
                      final next = !settings.uiSfxEnabled;
                      FocusSfx.instance.setEnabled(next);
                      if (next) FocusSfx.instance.playPop(positive: true);
                      ref.read(focusSettingsProvider.notifier).updatePartial({
                        'uiSfxEnabled': next,
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: c.bgSecondary,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.separator),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            settings.uiSfxEnabled
                                ? LucideIcons.volume2
                                : LucideIcons.volumeX,
                            size: 15,
                            color: settings.uiSfxEnabled
                                ? c.accent
                                : c.textTertiary,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'UI SFX & Haptics',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            settings.uiSfxEnabled ? 'ON' : 'MUTED',
                            style: FinanceTypography.mono(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: settings.uiSfxEnabled
                                  ? c.accent
                                  : c.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (!isEmbeddedSidebar) ...[
                    // Light/Dark Appearance Switcher (phone drawer only)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'APPEARANCE',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.8,
                              color: c.textTertiary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          BoardSegmentedControl<ThemeMode>(
                            value: themeMode == ThemeMode.dark
                                ? ThemeMode.dark
                                : ThemeMode.light,
                            items: const [
                              (
                                value: ThemeMode.light,
                                label: 'Light',
                                icon: LucideIcons.sun,
                                activeColor: null,
                              ),
                              (
                                value: ThemeMode.dark,
                                label: 'Dark',
                                icon: LucideIcons.moon,
                                activeColor: null,
                              ),
                            ],
                            onChanged: (m) => ref
                                .read(financeThemeModeProvider.notifier)
                                .setMode(m),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Footer: Back to LifeSolver Hub (phone drawer only; tablet uses DesktopSidebar)
            if (!isEmbeddedSidebar) ...[
              Divider(height: 1, color: c.separator),
              Padding(
                padding: const EdgeInsets.all(12),
                child: FocusTactileButton(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onClose?.call();
                    context.go('/home');
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: c.bgSecondary,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.borderButton),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isDark ? LucideIcons.layoutGrid : LucideIcons.arrowLeft,
                          size: 15,
                          color: c.textPrimary,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Back to LifeSolver Hub',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
