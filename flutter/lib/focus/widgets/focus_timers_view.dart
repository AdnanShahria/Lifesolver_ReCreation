import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/focus_enums.dart';
import '../models/focus_timer.dart';
import '../providers/focus_providers.dart';
import '../services/focus_sfx.dart';
import '../sheets/timer_detail_sheet.dart';
import 'focus_micro_motion.dart';

/// Custom Timers grid/list view matching Web `CustomTimersView.tsx`.
class FocusTimersView extends ConsumerWidget {
  const FocusTimersView({
    super.key,
    required this.onNewTimer,
    required this.onEditTimer,
    required this.onOpenAddRecord,
    required this.onStartTimerOnStage,
  });

  final VoidCallback onNewTimer;
  final ValueChanged<FocusTimer> onEditTimer;
  final ValueChanged<String?> onOpenAddRecord;
  final ValueChanged<FocusTimer> onStartTimerOnStage;

  void _openDetail(BuildContext context, FocusTimer timer) {
    FocusSfx.instance.playSwoosh();
    TimerDetailSheet.show(
      context,
      timer: timer,
      onEditTimer: onEditTimer,
      onAddRecord: (t) => onOpenAddRecord(t.id),
      onStartFocus: onStartTimerOnStage,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final timersAsync = ref.watch(focusTimersProvider);
    final timers = timersAsync.valueOrNull ?? const <FocusTimer>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My Focus Timers',
                    style: FinanceTypography.display(
                      fontSize: 19,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tap any timer to inspect Week/Month/Year insights, or start immediately.',
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            BoardButton(
              label: 'Add Timer',
              leadingIcon: LucideIcons.plus,
              height: 38,
              onPressed: onNewTimer,
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (timersAsync.isLoading && timers.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (timers.isEmpty)
          FocusGlassCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(LucideIcons.flame, size: 30, color: c.amber),
                const SizedBox(height: 10),
                Text(
                  'No custom timers yet',
                  style: FinanceTypography.display(
                    fontSize: 15.5,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Create custom Pomodoro, Stopwatch, or Flowtime profiles for every subject or project.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                ),
                const SizedBox(height: 14),
                BoardButton(
                  label: 'Create Your First Timer',
                  leadingIcon: LucideIcons.plus,
                  onPressed: onNewTimer,
                ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 860
                  ? 3
                  : (constraints.maxWidth >= 460 ? 2 : 1);
              final cardWidth = cols > 1
                  ? (constraints.maxWidth - (12.0 * (cols - 1))) / cols
                  : constraints.maxWidth;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: timers.map((timer) {
                  final timerColor = parseFocusHexColor(timer.color, c.accent);
                  return SizedBox(
                    width: cardWidth,
                    child: FocusGlassCard(
                      borderRadius: 18,
                      padding: const EdgeInsets.all(14),
                      tintGradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          timerColor.withValues(alpha: 0.08),
                          Colors.transparent,
                        ],
                      ),
                      onTap: () => _openDetail(context, timer),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              FocusTimerAvatar(
                                icon: timer.icon,
                                monogram: timer.monogram,
                                colorHex: timer.color,
                                size: 42,
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      timer.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      timer.mode == FocusMode.stopwatch
                                          ? 'Stopwatch'
                                          : '${timer.defaultMinutes}m ${timer.mode.shortLabel}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: c.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              FocusTactileButton(
                                onTap: () => onStartTimerOnStage(timer),
                                child: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: c.accent,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: c.accent.withValues(alpha: 0.35),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    LucideIcons.play,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Divider(height: 1, color: c.separator),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    text: 'Today: ',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: c.textSecondary,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: formatFocusDurationHuman(
                                          timer.todayMinutes,
                                        ),
                                        style: FinanceTypography.mono(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    text: 'Total: ',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: c.textSecondary,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: formatFocusDurationHuman(
                                          timer.totalMinutes,
                                        ),
                                        style: FinanceTypography.mono(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Text(
                                'Details',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: c.accent,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
      ],
    );
  }
}
