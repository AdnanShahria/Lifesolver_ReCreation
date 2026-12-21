import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../models/focus_enums.dart';
import '../models/focus_settings.dart';
import '../providers/focus_providers.dart';
import '../services/focus_sfx.dart';
import '../sheets/sound_mixer_sheet.dart';
import 'focus_micro_motion.dart';

/// Floating bottom-right Study Focus Prompt for Mind OS (Notes, Study Canvas,
/// Flashcards, MCQ). Asks "Do you want to open a focus session?" when idle,
/// lets the student pick duration + relaxing audio preset, and collapses into
/// an active countdown + soundscape capsule while running.
/// Also provides [DraggableFloatingFocusHost] to keep the timer smoothly
/// draggable in EVERY state (idle, expanded, active, and minimized/docked)
/// across Study Canvas, Notes, MCQ, and Flashcards.
class DraggableFloatingFocusHost extends StatefulWidget {
  const DraggableFloatingFocusHost({
    super.key,
    required this.child,
    this.initialRight = 14,
    this.initialBottom = 76,
  });

  final Widget child;
  final double initialRight;
  final double initialBottom;

  @override
  State<DraggableFloatingFocusHost> createState() =>
      _DraggableFloatingFocusHostState();
}

class _DraggableFloatingFocusHostState
    extends State<DraggableFloatingFocusHost> {
  Offset? _pos;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final safeTop = MediaQuery.paddingOf(context).top + 8.0;
    final safeBottom = MediaQuery.paddingOf(context).bottom + 12.0;

    final clamped = _pos == null
        ? null
        : Offset(
            _pos!.dx.clamp(8.0, (size.width - 96.0).clamp(8.0, double.infinity)),
            _pos!.dy.clamp(safeTop, (size.height - safeBottom - 48.0).clamp(safeTop, double.infinity)),
          );

    return Positioned(
      left: clamped?.dx,
      top: clamped?.dy,
      right: clamped == null ? widget.initialRight : null,
      bottom: clamped == null ? widget.initialBottom : null,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onPanUpdate: (details) {
          final box = context.findRenderObject() as RenderBox?;
          final w = box?.size.width ?? 220;
          final h = box?.size.height ?? 56;
          final fallback = Offset(
            (size.width - w - widget.initialRight).clamp(8.0, double.infinity),
            (size.height - h - widget.initialBottom).clamp(safeTop, double.infinity),
          );
          final base = clamped ?? fallback;
          setState(() {
            _pos = Offset(
              (base.dx + details.delta.dx).clamp(8.0, (size.width - 88.0).clamp(8.0, double.infinity)),
              (base.dy + details.delta.dy).clamp(safeTop, (size.height - safeBottom - 44.0).clamp(safeTop, double.infinity)),
            );
          });
        },
        child: widget.child,
      ),
    );
  }
}

class StudyFocusCornerPrompt extends ConsumerStatefulWidget {
  const StudyFocusCornerPrompt({
    super.key,
    required this.studyTitle,
    this.mindNoteId,
    this.studyKind = 'note',
    this.reopenTrigger,
  });

  final String studyTitle;
  final String? mindNoteId;
  final String studyKind;
  final ValueNotifier<int>? reopenTrigger;

  @override
  ConsumerState<StudyFocusCornerPrompt> createState() =>
      _StudyFocusCornerPromptState();
}

class _StudyFocusCornerPromptState
    extends ConsumerState<StudyFocusCornerPrompt> {
  static const List<({String label, int minutes, FocusMode mode})> _durations = [
    (label: '25m', minutes: 25, mode: FocusMode.pomodoro),
    (label: '40m', minutes: 40, mode: FocusMode.pomodoro),
    (label: '60m', minutes: 60, mode: FocusMode.pomodoro),
    (label: 'Stopwatch', minutes: 25, mode: FocusMode.stopwatch),
  ];

  bool _dismissed = false;
  bool _expandedPrompt = false;
  bool _isEdgeDocked = false;
  bool _stopwatchPingBright = false;
  int _selectedDurationIdx = 0;
  String _selectedPresetId = 'deep_sanctuary';
  Timer? _autoDockTimer;
  Timer? _stopwatchPingTimer;

  @override
  void initState() {
    super.initState();
    widget.reopenTrigger?.addListener(_onReopenTriggered);
    _scheduleAutoDock();
    _stopwatchPingTimer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!mounted || !_isEdgeDocked) return;
      setState(() => _stopwatchPingBright = true);
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _stopwatchPingBright = false);
      });
    });
  }

  @override
  void dispose() {
    _autoDockTimer?.cancel();
    _stopwatchPingTimer?.cancel();
    widget.reopenTrigger?.removeListener(_onReopenTriggered);
    super.dispose();
  }

  void _scheduleAutoDock() {
    _autoDockTimer?.cancel();
    _autoDockTimer = Timer(const Duration(seconds: 7), () {
      if (!mounted) return;
      final engine = ref.read(focusEngineProvider);
      if (engine.phase != EnginePhase.idle && !_isEdgeDocked) {
        setState(() => _isEdgeDocked = true);
      }
    });
  }

  void _expandFromEdgeDock() {
    FocusSfx.instance.playTick();
    setState(() => _isEdgeDocked = false);
    _scheduleAutoDock();
  }

  void _onReopenTriggered() {
    if (!mounted) return;
    setState(() {
      _dismissed = false;
      _isEdgeDocked = false;
      _expandedPrompt = true;
    });
    _scheduleAutoDock();
  }

  @override
  void didUpdateWidget(covariant StudyFocusCornerPrompt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reopenTrigger != widget.reopenTrigger) {
      oldWidget.reopenTrigger?.removeListener(_onReopenTriggered);
      widget.reopenTrigger?.addListener(_onReopenTriggered);
    }
    if (oldWidget.mindNoteId != widget.mindNoteId ||
        oldWidget.studyKind != widget.studyKind) {
      _dismissed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final engine = ref.watch(focusEngineProvider);
    final notifier = ref.read(focusEngineProvider.notifier);

    final isRunning = engine.phase != EnginePhase.idle;
    if (!isRunning && _dismissed) {
      return const SizedBox.shrink();
    }

    if (isRunning) {
      final activeColor = parseFocusHexColor(notifier.resolveActiveColor());
      final isStopwatch = engine.mode == FocusMode.stopwatch;
      final totalSeconds = engine.elapsedSeconds + engine.remainingSeconds;
      final progress = (!isStopwatch && totalSeconds > 0)
          ? (engine.elapsedSeconds / totalSeconds).clamp(0.0, 1.0)
          : 0.0;

      // Smart Magnetic Edge-Docked State (freely draggable via DraggableFloatingFocusHost!)
      if (_isEdgeDocked) {
        return GestureDetector(
          onTap: _expandFromEdgeDock,
          child: Tooltip(
            message: 'Tap to expand · Drag anywhere to float',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  width: 92,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: c.isDark
                        ? const Color(0xDC09090B)
                        : Colors.black.withValues(alpha: 0.80),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.30),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isStopwatch)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 450),
                              width: _stopwatchPingBright ? 8 : 5,
                              height: _stopwatchPingBright ? 8 : 5,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(
                                  alpha: _stopwatchPingBright ? 1.0 : 0.45,
                                ),
                                shape: BoxShape.circle,
                                boxShadow: _stopwatchPingBright
                                    ? [
                                        BoxShadow(
                                          color: Colors.white.withValues(alpha: 0.8),
                                          blurRadius: 8,
                                        ),
                                      ]
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              formatFocusClock(engine.elapsedSeconds),
                              style: FinanceTypography.mono(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.92),
                              ),
                            ),
                          ],
                        )
                      else ...[
                        Container(
                          width: double.infinity,
                          height: 3.5,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: progress,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${(progress * 100).round()}% · ${formatFocusClock(engine.remainingSeconds)}',
                          style: FinanceTypography.mono(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }

      return GestureDetector(
        onTap: _scheduleAutoDock,
        child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
            decoration: BoxDecoration(
              color: c.isDark
                  ? const Color(0xE809090B)
                  : Colors.white.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: activeColor.withValues(alpha: 0.45),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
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
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 105),
                      child: Text(
                        notifier.resolveActiveLabel(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: c.textTertiary,
                        ),
                      ),
                    ),
                    Text(
                      formatFocusClock(engine.remainingSeconds),
                      style: FinanceTypography.mono(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 8),
                FocusTactileButton(
                  onTap: () => SoundMixerSheet.show(context),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: engine.activeSoundCount > 0 && !engine.isSoundMuted
                          ? c.emerald.withValues(alpha: 0.18)
                          : c.bgSecondary,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.headphones,
                      size: 14,
                      color: engine.activeSoundCount > 0 && !engine.isSoundMuted
                          ? c.emerald
                          : c.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                FocusTactileButton(
                  onTap: engine.phase == EnginePhase.paused
                      ? notifier.resumeSession
                      : notifier.pauseSession,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: activeColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      engine.phase == EnginePhase.paused
                          ? LucideIcons.play
                          : LucideIcons.pause,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                FocusTactileButton(
                  onTap: () => notifier.stopSession(markAbandoned: false),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: c.bgSecondary,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.square,
                      size: 12,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                FocusTactileButton(
                  onTap: () {
                    FocusSfx.instance.playTick();
                    _autoDockTimer?.cancel();
                    setState(() => _isEdgeDocked = true);
                  },
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: c.bgSecondary.withValues(alpha: 0.7),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.minimize2,
                      size: 11.5,
                      color: c.textTertiary,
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

    if (!_expandedPrompt) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 7, 6, 7),
            decoration: BoxDecoration(
              color: c.isDark
                  ? const Color(0xE809090B)
                  : Colors.white.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: c.accent.withValues(alpha: 0.42),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () {
                    FocusSfx.instance.playPop(positive: true);
                    setState(() => _expandedPrompt = true);
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.target, size: 15, color: c.accent),
                      const SizedBox(width: 7),
                      Text(
                        'Open Focus session?',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () {
                    FocusSfx.instance.playTick();
                    setState(() => _dismissed = true);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      LucideIcons.x,
                      size: 13.5,
                      color: c.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final chosen = _durations[_selectedDurationIdx];
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 310),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.isDark
                  ? const Color(0xF009090B)
                  : Colors.white.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: c.accent.withValues(alpha: 0.42),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.target, size: 15, color: c.accent),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'Do you want to open a focus session?',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        FocusSfx.instance.playTick();
                        setState(() => _expandedPrompt = false);
                      },
                      child: Icon(
                        LucideIcons.x,
                        size: 15,
                        color: c.textTertiary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Studying: ${widget.studyTitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: c.textTertiary),
                ),
                const SizedBox(height: 10),
                Row(
                  children: List.generate(_durations.length, (i) {
                    final d = _durations[i];
                    final active = _selectedDurationIdx == i;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: i < 3 ? 5 : 0),
                        child: GestureDetector(
                          onTap: () {
                            FocusSfx.instance.playTick();
                            setState(() => _selectedDurationIdx = i);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: active
                                  ? c.accent.withValues(alpha: 0.2)
                                  : c.bgSecondary,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: active
                                    ? c.accent.withValues(alpha: 0.6)
                                    : c.borderButton,
                              ),
                            ),
                            child: Text(
                              d.label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: active ? c.accent : c.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(LucideIcons.headphones, size: 12, color: c.emerald),
                    const SizedBox(width: 5),
                    Text(
                      'RELAXING STUDY AUDIO',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: c.textTertiary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: kFocusStudyPresets.map((preset) {
                    final active = _selectedPresetId == preset.id;
                    return GestureDetector(
                      onTap: () {
                        FocusSfx.instance.playPop(positive: true);
                        setState(() => _selectedPresetId = preset.id);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? c.emerald.withValues(alpha: 0.18)
                              : c.bgSecondary,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: active
                                ? c.emerald.withValues(alpha: 0.6)
                                : c.borderButton,
                          ),
                        ),
                        child: Text(
                          preset.name,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: active ? c.emerald : c.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () {
                        FocusSfx.instance.playTick();
                        setState(() {
                          _expandedPrompt = false;
                          _dismissed = true;
                        });
                      },
                      child: Text(
                        'Not now',
                        style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                      ),
                    ),
                    const SizedBox(width: 6),
                    FocusTactileButton(
                      onTap: () {
                        notifier.startStudyFocus(
                          mindNoteId: widget.mindNoteId,
                          title: widget.studyTitle,
                          minutes: chosen.minutes,
                          mode: chosen.mode,
                          presetId: _selectedPresetId,
                        );
                        setState(() => _expandedPrompt = false);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          gradient: LinearGradient(
                            colors: [c.accent, c.indigo],
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(LucideIcons.play, size: 13, color: Colors.white),
                            SizedBox(width: 5),
                            Text(
                              'Start Focus',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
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
        ),
      ),
    );
  }
}
