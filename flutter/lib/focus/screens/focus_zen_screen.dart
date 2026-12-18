import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../models/focus_enums.dart';
import '../models/focus_settings.dart';
import '../models/focus_timer.dart';
import '../providers/focus_providers.dart';
import '../sheets/sound_mixer_sheet.dart';
import '../widgets/focus_micro_motion.dart';

/// Fullscreen Zen overlay with 60s Anti Burn-in micro-shift and
/// 4-4-4-4 Box Breathing coach during recovery breaks.
class FocusZenScreen extends ConsumerStatefulWidget {
  const FocusZenScreen({super.key});

  @override
  ConsumerState<FocusZenScreen> createState() => _FocusZenScreenState();
}

class _FocusZenScreenState extends ConsumerState<FocusZenScreen> {
  static const List<String> _breathStates = ['Inhale', 'Hold', 'Exhale', 'Hold'];

  Timer? _burnTimer;
  Timer? _breathTimer;
  Offset _burnOffset = Offset.zero;
  int _breathIndex = 0;

  @override
  void initState() {
    super.initState();
    _burnTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      final settings =
          ref.read(focusSettingsProvider).valueOrNull ?? const FocusSettings();
      if (!settings.antiBurnIn || !mounted) {
        if (_burnOffset != Offset.zero) setState(() => _burnOffset = Offset.zero);
        return;
      }
      final rnd = math.Random();
      setState(() {
        _burnOffset = Offset(
          (rnd.nextDouble() - 0.5) * 12.0,
          (rnd.nextDouble() - 0.5) * 12.0,
        );
      });
    });

    _breathTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      final phase = ref.read(focusEngineProvider).phase;
      if (phase != EnginePhase.breakPhase || !mounted) return;
      setState(() {
        _breathIndex = (_breathIndex + 1) % _breathStates.length;
      });
    });
  }

  @override
  void dispose() {
    _burnTimer?.cancel();
    _breathTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final engineState = ref.watch(focusEngineProvider);
    final engine = ref.read(focusEngineProvider.notifier);
    final settings =
        ref.watch(focusSettingsProvider).valueOrNull ?? const FocusSettings();
    final timers =
        ref.watch(focusTimersProvider).valueOrNull ?? const <FocusTimer>[];

    final activeColor = parseFocusHexColor(
      engine.resolveActiveColor(timers),
      const Color(0xFF8B5CF6),
    );
    final activeLabel = engine.resolveActiveLabel(timers);
    final effectiveOffset = settings.antiBurnIn ? _burnOffset : Offset.zero;

    final breathLabel = _breathStates[_breathIndex];
    final breathScale = breathLabel == 'Inhale'
        ? 1.14
        : breathLabel == 'Exhale'
            ? 0.92
            : 1.04;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          engine.setZenFullscreen(false);
        }
      },
      child: Material(
        color: const Color(0xFF060609),
        child: SafeArea(
          child: Stack(
            children: [
              // Breathing Ambient Aura
              Center(
                child: FocusAmbientAura(
                  color: activeColor,
                  active: engineState.phase == EnginePhase.running ||
                      engineState.phase == EnginePhase.breakPhase,
                  size: 380,
                ),
              ),

              // Top Bar: Strict Mode badge + Exit Zen
              Positioned(
                top: 16,
                left: 16,
                right: 16,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (settings.strictMode)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF43F5E).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: const Color(0xFFF43F5E).withValues(alpha: 0.35),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.shieldAlert,
                              size: 13,
                              color: Color(0xFFFB7185),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Strict Mode',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFFB7185),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                    FocusTactileButton(
                      onTap: () => engine.setZenFullscreen(false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.minimize2,
                              size: 14,
                              color: Color(0xFFE4E4E7),
                            ),
                            SizedBox(width: 7),
                            Text(
                              'Exit Zen',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFE4E4E7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Main Centered Zen Readout with Anti Burn-In Shift
              Center(
                child: TweenAnimationBuilder<Offset>(
                  tween: Tween<Offset>(end: effectiveOffset),
                  duration: const Duration(milliseconds: 1200),
                  curve: Curves.easeInOut,
                  builder: (_, offset, child) => Transform.translate(
                    offset: offset,
                    child: child,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Active Target Pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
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
                              constraints: const BoxConstraints(maxWidth: 240),
                              child: Text(
                                activeLabel.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4,
                                  color: Color(0xFFD4D4D8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),

                      // Giant Clock
                      FocusFlipDigit(
                        value: formatFocusClock(engineState.remainingSeconds),
                        style: FinanceTypography.mono(
                          fontSize: 66,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFFAFAFA),
                          letterSpacing: -1.5,
                        ),
                      ),

                      if (engineState.phase == EnginePhase.breakPhase) ...[
                        const SizedBox(height: 22),
                        AnimatedScale(
                          scale: breathScale,
                          duration: const Duration(milliseconds: 3600),
                          curve: Curves.easeInOut,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0xFF10B981).withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  LucideIcons.wind,
                                  size: 16,
                                  color: Color(0xFF6EE7B7),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Box Breathing (4-4-4-4): $breathLabel',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF6EE7B7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 36),

                      // Primary Action Row
                      Wrap(
                        spacing: 14,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FocusTactileButton(
                            onTap: () => SoundMixerSheet.show(context),
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.16),
                                ),
                              ),
                              child: Icon(
                                LucideIcons.music,
                                size: 18,
                                color: engineState.activeSoundCount > 0 &&
                                        !engineState.isSoundMuted
                                    ? const Color(0xFFA78BFA)
                                    : const Color(0xFFD4D4D8),
                              ),
                            ),
                          ),
                          if (engineState.phase == EnginePhase.idle)
                            FocusTactileButton(
                              onTap: () => engine.startSession(),
                              child: _ZenPrimaryPill(
                                color: activeColor,
                                icon: LucideIcons.play,
                                label: 'Start Focus',
                              ),
                            )
                          else if (engineState.phase == EnginePhase.paused)
                            FocusTactileButton(
                              onTap: engine.resumeSession,
                              child: _ZenPrimaryPill(
                                color: activeColor,
                                icon: LucideIcons.play,
                                label: 'Resume',
                              ),
                            )
                          else if (engineState.phase == EnginePhase.breakPhase)
                            FocusTactileButton(
                              onTap: engine.skipBreak,
                              child: const _ZenPrimaryPill(
                                color: Color(0xFF10B981),
                                icon: LucideIcons.check,
                                label: 'Skip Break',
                              ),
                            )
                          else
                            FocusTactileButton(
                              onTap: engine.pauseSession,
                              child: _ZenPrimaryPill(
                                color: activeColor,
                                icon: LucideIcons.pause,
                                label: 'Pause',
                              ),
                            ),
                          if (engineState.phase != EnginePhase.idle &&
                              engineState.phase != EnginePhase.breakPhase)
                            settings.strictMode
                                ? FocusSlideToConfirm(
                                    onConfirm: () =>
                                        engine.stopSession(markAbandoned: true),
                                  )
                                : FocusTactileButton(
                                    onTap: () =>
                                        engine.stopSession(markAbandoned: false),
                                    child: Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF43F5E)
                                            .withValues(alpha: 0.16),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: const Color(0xFFF43F5E)
                                              .withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: const Icon(
                                        LucideIcons.square,
                                        size: 16,
                                        color: Color(0xFFFB7185),
                                      ),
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
        ),
      ),
    );
  }
}

class _ZenPrimaryPill extends StatelessWidget {
  const _ZenPrimaryPill({
    required this.color,
    required this.icon,
    required this.label,
  });

  final Color color;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.38),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: Colors.white),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
