import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/focus_enums.dart';
import '../models/focus_settings.dart';
import '../models/focus_timer.dart';
import '../providers/focus_providers.dart';
import '../services/focus_sfx.dart';
import '../sheets/sound_mixer_sheet.dart';
import '../sheets/task_picker_sheet.dart';
import 'focus_dial_painter.dart';
import 'focus_micro_motion.dart';

/// Main Stage view mirroring Web `FocusTimerStage.tsx`:
/// Mode Switcher, Task/Timer/Mind Linker, CustomPainter Dial + Quick Presets,
/// Tactile Controls, Distraction Parking Lot, Today's Momentum, and Quick Timers.
class FocusTimerStage extends ConsumerStatefulWidget {
  const FocusTimerStage({
    super.key,
    required this.todayMinutes,
    required this.streakDays,
    required this.onOpenNewTimer,
    required this.onNavigateTab,
  });

  final int todayMinutes;
  final int streakDays;
  final VoidCallback onOpenNewTimer;
  final ValueChanged<FocusViewTab> onNavigateTab;

  @override
  ConsumerState<FocusTimerStage> createState() => _FocusTimerStageState();
}

class _FocusTimerStageState extends ConsumerState<FocusTimerStage>
    with SingleTickerProviderStateMixin {
  bool _noteOpen = false;
  final TextEditingController _noteCtrl = TextEditingController();
  late final AnimationController _flowBreathCtrl;

  @override
  void initState() {
    super.initState();
    _flowBreathCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _flowBreathCtrl.dispose();
    super.dispose();
  }

  Future<void> _openQuickPresetSheet(
    BuildContext context,
    FocusSettings settings,
    int currentPlanned,
  ) async {
    final c = FinanceColors.of(context);
    final engine = ref.read(focusEngineProvider.notifier);
    final settingsNotifier = ref.read(focusSettingsProvider.notifier);

    final customCtrl = TextEditingController(text: '$currentPlanned');
    bool editingCustom = false;
    int customVal = currentPlanned;

    await FinanceModalSheet.show<void>(
      context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sbCtx, setSheetState) {
          return FinanceModalSheet(
            title: 'Quick Duration',
            titleLeading: Icon(LucideIcons.timer, size: 18, color: c.accent),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!editingCustom) ...[
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 2.8,
                    children: settings.quickPresets.map((mins) {
                      final selected = currentPlanned == mins;
                      return FocusTactileButton(
                        onTap: () {
                          engine.setPlannedMinutes(mins);
                          Navigator.of(sheetCtx).pop();
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: selected ? c.accentSoft : c.bgSecondary,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected ? c.accent : c.borderButton,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${mins.toString().padLeft(2, '0')}:00',
                            style: FinanceTypography.mono(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: selected ? c.accent : c.textPrimary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  FocusTactileButton(
                    onTap: () {
                      FocusSfx.instance.playPop(positive: true);
                      setSheetState(() => editingCustom = true);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: c.bgSecondary,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.borderButton),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(LucideIcons.plus, size: 15, color: c.textSecondary),
                          const SizedBox(width: 6),
                          Text(
                            'Custom Duration',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else ...[
                  const FieldLabel('Custom Minutes (1 - 360)'),
                  Row(
                    children: [
                      FocusTactileButton(
                        onTap: () {
                          FocusSfx.instance.playTick();
                          setSheetState(() {
                            customVal = (customVal - 5).clamp(1, 360);
                            customCtrl.text = '$customVal';
                          });
                        },
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: c.bgSecondary,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.borderButton),
                          ),
                          child: Icon(LucideIcons.minus, size: 16, color: c.textPrimary),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: customCtrl,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          autofocus: true,
                          style: FinanceTypography.mono(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                          onChanged: (v) {
                            final p = int.tryParse(v.trim());
                            if (p != null) customVal = p.clamp(1, 360);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      FocusTactileButton(
                        onTap: () {
                          FocusSfx.instance.playTick();
                          setSheetState(() {
                            customVal = (customVal + 5).clamp(1, 360);
                            customCtrl.text = '$customVal';
                          });
                        },
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: c.bgSecondary,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.borderButton),
                          ),
                          child: Icon(LucideIcons.plus, size: 16, color: c.textPrimary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: BoardButton(
                          label: 'Back',
                          variant: 'secondary',
                          onPressed: () => setSheetState(() => editingCustom = false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: BoardButton(
                          label: 'Apply',
                          leadingIcon: LucideIcons.check,
                          onPressed: () {
                            final parsed = int.tryParse(customCtrl.text.trim()) ?? customVal;
                            final safe = parsed.clamp(1, 360);
                            engine.setPlannedMinutes(safe);
                            if (!settings.quickPresets.contains(safe) &&
                                settings.quickPresets.length < 6) {
                              final next = [...settings.quickPresets, safe]..sort();
                              settingsNotifier.updatePartial({'quickPresets': next});
                            }
                            Navigator.of(sheetCtx).pop();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
    customCtrl.dispose();
  }

  Future<void> _convertNoteToTask(int idx, String text) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await ref.read(focusEngineProvider.notifier).parkNoteToTask(idx, text);
      messenger?.showSnackBar(
        SnackBar(content: Text('Converted to Planner task: "$text"')),
      );
    } catch (err) {
      messenger?.showSnackBar(
        SnackBar(content: Text('Failed to convert note: $err')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final engineState = ref.watch(focusEngineProvider);
    final engine = ref.read(focusEngineProvider.notifier);
    final settings =
        ref.watch(focusSettingsProvider).valueOrNull ?? const FocusSettings();
    final timers =
        ref.watch(focusTimersProvider).valueOrNull ?? const <FocusTimer>[];

    final activeColor = parseFocusHexColor(
      engine.resolveActiveColor(timers),
      c.accent,
    );
    final activeLabel = engine.resolveActiveLabel(timers);
    final isIdle = engineState.phase == EnginePhase.idle;
    final isBreak = engineState.phase == EnginePhase.breakPhase;
    final isStopwatch = !isBreak && engineState.mode == FocusMode.stopwatch;
    final isFlowtime = !isBreak && engineState.mode == FocusMode.flowtime;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (engineState.strictViolationMessage != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: c.roseSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.rose.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.shieldAlert, size: 16, color: c.rose),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    engineState.strictViolationMessage!,
                    style: TextStyle(fontSize: 12, color: c.rose, fontWeight: FontWeight.w600),
                  ),
                ),
                GestureDetector(
                  onTap: engine.clearStrictViolationMessage,
                  child: Icon(LucideIcons.x, size: 15, color: c.rose),
                ),
              ],
            ),
          ),
        ],

        // Hero Focus Stage Card
        FocusGlassCard(
          borderRadius: 26,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
          tintGradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              activeColor.withValues(alpha: c.isDark ? 0.12 : 0.08),
              Colors.transparent,
            ],
          ),
          child: Column(
            children: [
              // Mode Switcher + Strict Badge / Zen Toggle
              Row(
                children: [
                  Expanded(
                    child: IgnorePointer(
                      ignoring: !isIdle,
                      child: Opacity(
                        opacity: isIdle ? 1.0 : 0.55,
                        child: BoardSegmentedControl<FocusMode>(
                          value: engineState.mode,
                          height: 36,
                          items: const [
                            (
                              value: FocusMode.pomodoro,
                              label: 'Pomo',
                              icon: null,
                              activeColor: null,
                            ),
                            (
                              value: FocusMode.stopwatch,
                              label: 'Stopwatch',
                              icon: null,
                              activeColor: null,
                            ),
                            (
                              value: FocusMode.flowtime,
                              label: 'Flowtime',
                              icon: null,
                              activeColor: null,
                            ),
                          ],
                          onChanged: engine.setMode,
                        ),
                      ),
                    ),
                  ),
                  if (settings.strictMode) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.roseSoft,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: c.rose.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.shieldAlert, size: 12, color: c.rose),
                          const SizedBox(width: 4),
                          Text(
                            'Strict',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: c.rose,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),

              // "Focus >" Task / Timer / Mind Linker Pill
              FocusTactileButton(
                onTap: () => TaskPickerSheet.show(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: activeColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 210),
                        child: Text(
                          activeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Icon(
                        LucideIcons.chevronRight,
                        size: 14,
                        color: c.textTertiary,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Dial + Ambient Aura + Center Flip Counter
              SizedBox(
                width: 264,
                height: 264,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    FocusAmbientAura(
                      color: activeColor,
                      active: engineState.phase == EnginePhase.running || isBreak,
                      size: 264,
                    ),
                    AnimatedBuilder(
                      animation: _flowBreathCtrl,
                      builder: (_, __) => CustomPaint(
                        size: const Size(260, 260),
                        painter: FocusDialPainter(
                          phase: engineState.phase,
                          mode: engineState.mode,
                          progressFraction: engineState.progressFraction,
                          elapsedSeconds: engineState.elapsedSeconds,
                          activeColor: activeColor,
                          trackColor: c.textTertiary,
                          breathPulse: Curves.easeInOut.transform(
                            _flowBreathCtrl.value,
                          ),
                        ),
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: isIdle && engineState.mode == FocusMode.pomodoro
                          ? () {
                              FocusSfx.instance.playPop(positive: true);
                              _openQuickPresetSheet(
                                context,
                                settings,
                                engineState.plannedMinutes,
                              );
                            }
                          : null,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FocusFlipDigit(
                            value: formatFocusClock(engineState.remainingSeconds),
                            style: FinanceTypography.mono(
                              fontSize: 44,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                              letterSpacing: -1.0,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (isIdle && engineState.mode == FocusMode.pomodoro)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.pencil,
                                  size: 11,
                                  color: c.textTertiary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Tap to adjust preset',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: c.textTertiary,
                                  ),
                                ),
                              ],
                            )
                          else if (isBreak)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: c.emeraldSoft,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: c.emerald.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Text(
                                'Recovery Break',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: c.emerald,
                                ),
                              ),
                            )
                          else if (isFlowtime)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: c.emeraldSoft,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: c.emerald.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.sparkles,
                                    size: 11,
                                    color: c.emerald,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '+${engineState.flowtimeEarnedBreakMinutes}m break earned',
                                    style: FinanceTypography.mono(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: c.emerald,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else if (isStopwatch)
                            Text(
                              'Open-ended Stopwatch',
                              style: TextStyle(
                                fontSize: 11,
                                color: c.textTertiary,
                              ),
                            )
                          else
                            Text(
                              'Target ${engineState.plannedMinutes}m',
                              style: FinanceTypography.mono(
                                fontSize: 11,
                                color: c.textTertiary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // Primary Controls Row
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // Soundscape Mixer Button
                  FocusTactileButton(
                    onTap: () => SoundMixerSheet.show(context),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: engineState.activeSoundCount > 0 &&
                                    !engineState.isSoundMuted
                                ? c.accentSoft
                                : c.bgSecondary,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: engineState.activeSoundCount > 0 &&
                                      !engineState.isSoundMuted
                                  ? c.accent.withValues(alpha: 0.45)
                                  : c.borderButton,
                            ),
                          ),
                          child: Icon(
                            LucideIcons.music,
                            size: 17,
                            color: engineState.activeSoundCount > 0 &&
                                    !engineState.isSoundMuted
                                ? c.accent
                                : c.textSecondary,
                          ),
                        ),
                        if (engineState.activeSoundCount > 0 &&
                            !engineState.isSoundMuted)
                          Positioned(
                            top: -2,
                            right: -2,
                            child: Container(
                              width: 17,
                              height: 17,
                              decoration: BoxDecoration(
                                color: c.accent,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${engineState.activeSoundCount}',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Main Start / Pause / Resume / Skip Break Pill
                  if (isIdle)
                    FocusTactileButton(
                      onTap: () => engine.startSession(),
                      child: _StagePrimaryButton(
                        gradient: LinearGradient(
                          colors: [c.accent, c.indigo],
                        ),
                        shadowColor: c.accent,
                        icon: LucideIcons.play,
                        label: 'Start Focus',
                      ),
                    )
                  else if (engineState.phase == EnginePhase.paused)
                    FocusTactileButton(
                      onTap: engine.resumeSession,
                      child: _StagePrimaryButton(
                        gradient: LinearGradient(
                          colors: [c.accent, c.indigo],
                        ),
                        shadowColor: c.accent,
                        icon: LucideIcons.play,
                        label: 'Resume',
                      ),
                    )
                  else if (isBreak)
                    FocusTactileButton(
                      onTap: engine.skipBreak,
                      child: _StagePrimaryButton(
                        gradient: LinearGradient(
                          colors: [c.emerald, c.teal],
                        ),
                        shadowColor: c.emerald,
                        icon: LucideIcons.check,
                        label: 'Skip Break',
                      ),
                    )
                  else
                    FocusTactileButton(
                      onTap: engine.pauseSession,
                      child: _StagePrimaryButton(
                        gradient: LinearGradient(
                          colors: [c.accent, c.indigo],
                        ),
                        shadowColor: c.accent,
                        icon: LucideIcons.pause,
                        label: 'Pause',
                      ),
                    ),

                  // Stop / Strict Slide-To-Confirm
                  if (!isIdle && !isBreak)
                    settings.strictMode
                        ? FocusSlideToConfirm(
                            onConfirm: () =>
                                engine.stopSession(markAbandoned: true),
                          )
                        : FocusTactileButton(
                            onTap: () =>
                                engine.stopSession(markAbandoned: false),
                            child: Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: c.bgSecondary,
                                shape: BoxShape.circle,
                                border: Border.all(color: c.borderButton),
                              ),
                              child: Icon(
                                LucideIcons.square,
                                size: 15,
                                color: c.rose,
                              ),
                            ),
                          ),
                ],
              ),

              const SizedBox(height: 18),
              Divider(height: 1, color: c.separator),
              const SizedBox(height: 12),

              // Focus Notes / Distraction Parking Lot
              if (!_noteOpen && engineState.focusNotes.isEmpty)
                FocusTactileButton(
                  onTap: () {
                    FocusSfx.instance.playPop(positive: true);
                    setState(() => _noteOpen = true);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      '+ Add Focus Note (Distraction Parking Lot)',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: c.textTertiary,
                      ),
                    ),
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Focus Notes & Parking Lot (${engineState.focusNotes.length})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => setState(() => _noteOpen = !_noteOpen),
                          child: Text(
                            _noteOpen ? 'Hide input' : 'Add',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: c.accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_noteOpen) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _noteCtrl,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (v) {
                                if (v.trim().isEmpty) return;
                                engine.addFocusNote(v);
                                _noteCtrl.clear();
                              },
                              decoration: const InputDecoration(
                                isDense: true,
                                hintText: 'Park a sudden thought without breaking flow...',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FocusTactileButton(
                            onTap: () {
                              if (_noteCtrl.text.trim().isEmpty) return;
                              engine.addFocusNote(_noteCtrl.text);
                              _noteCtrl.clear();
                            },
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: c.accent,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                LucideIcons.send,
                                size: 15,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (engineState.focusNotes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ...engineState.focusNotes.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final text = entry.value;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: c.bgSecondary,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: c.separator),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    text,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FocusTactileButton(
                                  onTap: () => _convertNoteToTask(idx, text),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.accentSoft,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          LucideIcons.listTodo,
                                          size: 12,
                                          color: c.accent,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Task',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: c.accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () => engine.removeFocusNote(idx),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      LucideIcons.trash2,
                                      size: 14,
                                      color: c.textTertiary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Today's Momentum Card
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Today's Momentum",
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.textSecondary,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => widget.onNavigateTab(FocusViewTab.statistics),
                    child: Row(
                      children: [
                        Text(
                          'Statistics',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(LucideIcons.arrowRight, size: 12, color: c.accent),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.bgSecondary,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.separator),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Focused Today',
                            style: TextStyle(fontSize: 11, color: c.textTertiary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            formatFocusDurationHuman(widget.todayMinutes),
                            style: FinanceTypography.mono(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.bgSecondary,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.separator),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Active Streak',
                            style: TextStyle(fontSize: 11, color: c.textTertiary),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(LucideIcons.flame, size: 16, color: c.amber),
                              const SizedBox(width: 5),
                              Text(
                                '${widget.streakDays}d',
                                style: FinanceTypography.mono(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: c.amber,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Custom Timers Quick Launch Card
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Custom Timers',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.textSecondary,
                    ),
                  ),
                  FocusTactileButton(
                    onTap: widget.onOpenNewTimer,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.plus, size: 12, color: c.accent),
                          const SizedBox(width: 4),
                          Text(
                            'Add',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: c.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (timers.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Create a custom timer to jump straight into deep work.',
                    style: TextStyle(fontSize: 12, color: c.textTertiary),
                  ),
                )
              else
                ...timers.map((t) {
                  final selected = engineState.selectedTimerId == t.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: selected ? c.accentSoft : c.bgSecondary,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? c.accent : c.separator,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => widget.onNavigateTab(FocusViewTab.timers),
                              child: Row(
                                children: [
                                  FocusTimerAvatar(
                                    icon: t.icon,
                                    monogram: t.monogram,
                                    colorHex: t.color,
                                    size: 36,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          t.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: c.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          '${t.mode == FocusMode.stopwatch ? 'Stopwatch' : '${t.defaultMinutes}m ${t.mode.shortLabel}'} • ${formatFocusDurationHuman(t.todayMinutes)} today',
                                          style: TextStyle(
                                            fontSize: 11,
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
                            onTap: isIdle
                                ? () => engine.startSession(overrideTimer: t)
                                : null,
                            child: Opacity(
                              opacity: isIdle ? 1.0 : 0.4,
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: c.accent,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  LucideIcons.play,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Focus Shield & Detox Summary Row
        FocusGlassCard(
          borderRadius: 18,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: c.emeraldSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(LucideIcons.sparkles, size: 18, color: c.emerald),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Focus Shield & Detox',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      '${settings.strictMode ? 'Strict Mode armed' : 'Standard guard'} • Cross-device synced',
                      style: TextStyle(fontSize: 11, color: c.textTertiary),
                    ),
                  ],
                ),
              ),
              BoardButton(
                label: 'Manage',
                variant: 'secondary',
                height: 34,
                onPressed: () => widget.onNavigateTab(FocusViewTab.shield),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StagePrimaryButton extends StatelessWidget {
  const _StagePrimaryButton({
    required this.gradient,
    required this.shadowColor,
    required this.icon,
    required this.label,
  });

  final Gradient gradient;
  final Color shadowColor;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: shadowColor.withValues(alpha: 0.34),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
