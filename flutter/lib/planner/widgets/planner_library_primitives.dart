import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/planner_enums.dart';

// ---------------------------------------------------------------------------
// Shared Transitions.dev Entrance Lifecycle Helper
// ---------------------------------------------------------------------------

class _TdEntranceAnimator extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Curve curve;
  final Duration delay;
  final bool visible;
  final Widget Function(
    BuildContext context,
    Animation<double> animation,
    Widget child,
  ) builder;

  const _TdEntranceAnimator({
    required this.child,
    required this.duration,
    required this.curve,
    required this.delay,
    required this.visible,
    required this.builder,
  });

  @override
  State<_TdEntranceAnimator> createState() => _TdEntranceAnimatorState();
}

class _TdEntranceAnimatorState extends State<_TdEntranceAnimator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late Animation<double> _curved;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
    _curved = CurvedAnimation(parent: _ctrl, curve: widget.curve);
    if (widget.visible) {
      _scheduleForward();
    }
  }

  void _scheduleForward() {
    _delayTimer?.cancel();
    if (widget.delay > Duration.zero) {
      _delayTimer = Timer(widget.delay, () {
        if (mounted && widget.visible) {
          _ctrl.forward();
        }
      });
    } else {
      _ctrl.forward();
    }
  }

  @override
  void didUpdateWidget(covariant _TdEntranceAnimator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _ctrl.duration = widget.duration;
    }
    if (oldWidget.curve != widget.curve) {
      _curved = CurvedAnimation(parent: _ctrl, curve: widget.curve);
    }
    if (oldWidget.visible != widget.visible) {
      if (widget.visible) {
        _scheduleForward();
      } else {
        _delayTimer?.cancel();
        _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      return widget.visible ? widget.child : const SizedBox.shrink();
    }

    return AnimatedBuilder(
      animation: _ctrl,
      child: widget.child,
      builder: (ctx, child) {
        if (!widget.visible && _ctrl.isDismissed) {
          return const SizedBox.shrink();
        }
        return widget.builder(ctx, _curved, child!);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Transitions.dev Motion Primitives
// ---------------------------------------------------------------------------

/// Port of Transitions.dev `@keyframes td-pop-in` / `.td-popover-enter`.
///
/// 190ms `Cubic(0.16, 1, 0.3, 1)` fade + scale (`0.95 -> 1.0`) + subtle
/// vertical translate (`6px -> 0`), reduced-motion safe.
class TdPopoverReveal extends StatelessWidget {
  final Widget child;
  final Alignment alignment;
  final Duration duration;
  final Duration delay;
  final double translateY;
  final double beginScale;
  final bool visible;

  const TdPopoverReveal({
    super.key,
    required this.child,
    this.alignment = Alignment.topCenter,
    this.duration = const Duration(milliseconds: 190),
    this.delay = Duration.zero,
    this.translateY = 6.0,
    this.beginScale = 0.95,
    this.visible = true,
  });

  @override
  Widget build(BuildContext context) {
    return _TdEntranceAnimator(
      duration: duration,
      curve: const Cubic(0.16, 1, 0.3, 1),
      delay: delay,
      visible: visible,
      builder: (context, anim, child) {
        final t = anim.value.clamp(0.0, 1.0);
        final scale = lerpDouble(beginScale, 1.0, anim.value)!;
        final dy = lerpDouble(translateY, 0.0, anim.value)!;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, dy),
            child: Transform.scale(
              scale: scale,
              alignment: alignment,
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }
}

/// Port of Transitions.dev `@keyframes td-spring-badge` / `.td-badge-enter`.
///
/// 260ms `Cubic(0.22, 1, 0.36, 1)` springy scale (`0.86 -> 1.03 -> 1.0`),
/// vertical settle (`3px -> 0`), and fade entrance.
class TdSpringBadge extends StatelessWidget {
  final Widget child;
  final Duration duration;
  final Duration delay;
  final bool visible;
  final Alignment alignment;

  const TdSpringBadge({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 260),
    this.delay = Duration.zero,
    this.visible = true,
    this.alignment = Alignment.center,
  });

  static final _scaleSeq = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.86, end: 1.03), weight: 70),
    TweenSequenceItem(tween: Tween(begin: 1.03, end: 1.0), weight: 30),
  ]);

  static final _dySeq = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 3.0, end: 0.0), weight: 70),
    TweenSequenceItem(tween: ConstantTween(0.0), weight: 30),
  ]);

  @override
  Widget build(BuildContext context) {
    return _TdEntranceAnimator(
      duration: duration,
      curve: const Cubic(0.22, 1, 0.36, 1),
      delay: delay,
      visible: visible,
      builder: (context, anim, child) {
        final t = anim.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, _dySeq.transform(t)),
            child: Transform.scale(
              scale: _scaleSeq.transform(t),
              alignment: alignment,
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }
}

/// Port of Transitions.dev `@keyframes td-row-settle-in` / `.td-row-settle`.
///
/// 220ms `Cubic(0.22, 1, 0.36, 1)` settle (`translateY 5px -> -1px -> 0`,
/// `scale 0.985 -> 1.003 -> 1.0`) with optional stagger [delay].
class TdRowSettleIn extends StatelessWidget {
  final Widget child;
  final Duration duration;
  final Duration delay;
  final bool visible;

  const TdRowSettleIn({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 220),
    this.delay = Duration.zero,
    this.visible = true,
  });

  static final _scaleSeq = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.985, end: 1.003), weight: 70),
    TweenSequenceItem(tween: Tween(begin: 1.003, end: 1.0), weight: 30),
  ]);

  static final _dySeq = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 5.0, end: -1.0), weight: 70),
    TweenSequenceItem(tween: Tween(begin: -1.0, end: 0.0), weight: 30),
  ]);

  @override
  Widget build(BuildContext context) {
    return _TdEntranceAnimator(
      duration: duration,
      curve: const Cubic(0.22, 1, 0.36, 1),
      delay: delay,
      visible: visible,
      builder: (context, anim, child) {
        final t = anim.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, _dySeq.transform(t)),
            child: Transform.scale(
              scale: _scaleSeq.transform(t),
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }
}

// ---------------------------------------------------------------------------
// Bencho Task Checkbox
// ---------------------------------------------------------------------------

/// Port of `BenchoTaskCheckbox.tsx`.
///
/// Accessible `44x44` hit target, priority-colored ring (circle or squircle),
/// 380ms completion burst (`0.6 -> 1.75`, opacity `0.55 -> 0`), 220ms drawn
/// checkmark stroke, tactile `0.88` press scale, and `HapticFeedback.lightImpact`.
class BenchoTaskCheckbox extends StatefulWidget {
  final bool checked;
  final bool wontDo;
  final Color? priorityColor;
  final Color? completedColor;
  final bool squircle;
  final double visualSize;
  final String? semanticLabel;
  final VoidCallback? onTap;

  const BenchoTaskCheckbox({
    super.key,
    required this.checked,
    this.wontDo = false,
    this.priorityColor,
    this.completedColor,
    this.squircle = false,
    this.visualSize = 18.0,
    this.semanticLabel,
    this.onTap,
  });

  @override
  State<BenchoTaskCheckbox> createState() => _BenchoTaskCheckboxState();
}

class _BenchoTaskCheckboxState extends State<BenchoTaskCheckbox>
    with TickerProviderStateMixin {
  late final AnimationController _checkCtrl;
  late final AnimationController _burstCtrl;
  late final Animation<double> _checkScale;
  late final Animation<double> _strokeProgress;
  late final Animation<double> _burstScale;
  late final Animation<double> _burstOpacity;

  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _checkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: widget.checked ? 1.0 : 0.0,
    );
    _checkScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(parent: _checkCtrl, curve: Curves.easeOutBack),
    );
    _strokeProgress = CurvedAnimation(
      parent: _checkCtrl,
      curve: Curves.easeOut,
    );

    _burstCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _burstScale = Tween<double>(begin: 0.6, end: 1.75).animate(
      CurvedAnimation(parent: _burstCtrl, curve: Curves.easeOut),
    );
    _burstOpacity = Tween<double>(begin: 0.55, end: 0.0).animate(
      CurvedAnimation(parent: _burstCtrl, curve: Curves.easeOut),
    );
  }

  @override
  void didUpdateWidget(covariant BenchoTaskCheckbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    if (widget.checked != oldWidget.checked) {
      if (widget.checked && !widget.wontDo) {
        if (reduceMotion) {
          _checkCtrl.value = 1.0;
        } else {
          _checkCtrl.forward(from: 0.0);
          _burstCtrl.forward(from: 0.0);
        }
      } else {
        if (reduceMotion) {
          _checkCtrl.value = 0.0;
        } else {
          _checkCtrl.reverse();
        }
      }
    }
  }

  @override
  void dispose() {
    _checkCtrl.dispose();
    _burstCtrl.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.onTap == null) return;
    HapticFeedback.lightImpact();
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final ringColor = widget.priorityColor ?? c.borderButtonHover;
    final fillColor = widget.completedColor ?? widget.priorityColor ?? c.accent;
    final radius = widget.squircle
        ? BorderRadius.circular(6)
        : BorderRadius.circular(999);

    Widget visual;
    if (widget.wontDo) {
      visual = Container(
        width: widget.visualSize,
        height: widget.visualSize,
        decoration: BoxDecoration(
          color: c.bgTertiary,
          borderRadius: radius,
        ),
        child: Icon(
          LucideIcons.ban,
          size: widget.visualSize * 0.62,
          color: c.textSecondary,
        ),
      );
    } else if (widget.checked) {
      visual = ScaleTransition(
        scale: _checkScale,
        child: Container(
          width: widget.visualSize,
          height: widget.visualSize,
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: fillColor.withValues(alpha: 0.28),
                blurRadius: 6,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: AnimatedBuilder(
            animation: _strokeProgress,
            builder: (context, _) {
              return CustomPaint(
                painter: _CheckmarkStrokePainter(
                  progress: _strokeProgress.value,
                  color: Colors.white,
                ),
              );
            },
          ),
        ),
      );
    } else {
      visual = AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: widget.visualSize,
        height: widget.visualSize,
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: radius,
          border: Border.all(color: ringColor, width: 1.8),
        ),
      );
    }

    final target = SizedBox(
      width: 44,
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (!reduceMotion)
            AnimatedBuilder(
              animation: _burstCtrl,
              builder: (context, _) {
                if (!_burstCtrl.isAnimating && _burstCtrl.value == 0.0) {
                  return const SizedBox.shrink();
                }
                return Opacity(
                  opacity: _burstOpacity.value.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: _burstScale.value,
                    child: Container(
                      width: widget.visualSize,
                      height: widget.visualSize,
                      decoration: BoxDecoration(
                        color: fillColor,
                        borderRadius: radius,
                      ),
                    ),
                  ),
                );
              },
            ),
          AnimatedScale(
            scale: (_pressed && !reduceMotion) ? 0.88 : 1.0,
            duration: const Duration(milliseconds: 120),
            curve: const Cubic(0.22, 1, 0.36, 1),
            child: visual,
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      checked: widget.checked,
      label: widget.semanticLabel ?? (widget.checked ? 'Mark incomplete' : 'Mark complete'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap != null ? (_) => setState(() => _pressed = true) : null,
        onTapUp: widget.onTap != null ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: widget.onTap != null ? () => setState(() => _pressed = false) : null,
        onTap: widget.onTap != null ? _handleTap : null,
        child: widget.semanticLabel != null
            ? Tooltip(message: widget.semanticLabel!, child: target)
            : target,
      ),
    );
  }
}

class _CheckmarkStrokePainter extends CustomPainter {
  final double progress;
  final Color color;

  const _CheckmarkStrokePainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0) return;

    // SVG viewBox 0..14 -> M3 7.2 L5.7 10 L11 4.2
    final sx = size.width / 14.0;
    final sy = size.height / 14.0;
    final fullPath = Path()
      ..moveTo(3.0 * sx, 7.2 * sy)
      ..lineTo(5.7 * sx, 10.0 * sy)
      ..lineTo(11.0 * sx, 4.2 * sy);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * ((sx + sy) / 2.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final metrics = fullPath.computeMetrics();
    for (final metric in metrics) {
      final len = metric.length * progress.clamp(0.0, 1.0);
      canvas.drawPath(metric.extractPath(0, len), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CheckmarkStrokePainter old) =>
      old.progress != progress || old.color != color;
}

// ---------------------------------------------------------------------------
// Bencho Batch Dock
// ---------------------------------------------------------------------------

/// Port of `BenchoBatchDock.tsx`.
///
/// Frosted glass floating pill dock for multi-task batch actions using
/// [FinanceColors] and [TdPopoverReveal].
class BenchoBatchDock extends StatelessWidget {
  final int selectedCount;
  final bool isPending;
  final VoidCallback onCompleteAll;
  final VoidCallback onRescheduleToday;
  final VoidCallback onRescheduleTomorrow;
  final ValueChanged<PriorityLevel> onSetPriority;
  final VoidCallback onDeleteSelected;
  final VoidCallback onClearSelection;

  const BenchoBatchDock({
    super.key,
    required this.selectedCount,
    this.isPending = false,
    required this.onCompleteAll,
    required this.onRescheduleToday,
    required this.onRescheduleTomorrow,
    required this.onSetPriority,
    required this.onDeleteSelected,
    required this.onClearSelection,
  });

  static const _batchPriorities = [
    PriorityLevel.urgent,
    PriorityLevel.high,
    PriorityLevel.medium,
    PriorityLevel.low,
  ];

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);

    return TdPopoverReveal(
      visible: selectedCount > 0,
      alignment: Alignment.bottomCenter,
      translateY: 20.0,
      duration: const Duration(milliseconds: 220),
      child: IgnorePointer(
        ignoring: isPending,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: isPending ? 0.55 : 1.0,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  gradient: c.pillSurfaceGradient,
                  borderRadius: BorderRadius.circular(24),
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
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Selection count badge
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: c.accent,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$selectedCount',
                          style: FinanceTypography.mono(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'selected',
                        style: FinanceTypography.body(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 20,
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        color: c.separator,
                      ),

                      // Complete All
                      _BatchActionChip(
                        icon: LucideIcons.checkCircle2,
                        label: 'Complete',
                        bgColor: c.emeraldSoft,
                        fgColor: c.emerald,
                        iconColor: c.emerald,
                        onTap: onCompleteAll,
                      ),
                      const SizedBox(width: 6),

                      // Reschedule Today
                      _BatchActionChip(
                        icon: LucideIcons.calendar,
                        label: 'Today',
                        bgColor: c.bgSecondary,
                        fgColor: c.textPrimary,
                        iconColor: c.accent,
                        borderColor: c.borderButton,
                        onTap: onRescheduleToday,
                      ),
                      const SizedBox(width: 6),

                      // Reschedule Tomorrow
                      _BatchActionChip(
                        icon: LucideIcons.calendar,
                        label: 'Tomorrow',
                        bgColor: c.bgSecondary,
                        fgColor: c.textPrimary,
                        iconColor: c.sky,
                        borderColor: c.borderButton,
                        onTap: onRescheduleTomorrow,
                      ),
                      const SizedBox(width: 6),

                      // Priority Pill Group
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.borderButton),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(left: 2, right: 4),
                              child: Icon(
                                LucideIcons.flag,
                                size: 12,
                                color: c.textTertiary,
                              ),
                            ),
                            ..._batchPriorities.map((prio) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 2),
                                child: TdPressable(
                                  onTap: () => onSetPriority(prio),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 4,
                                    ),
                                    child: Text(
                                      prio.label,
                                      style: FinanceTypography.body(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: c.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),

                      // Delete Selected
                      _BatchActionChip(
                        icon: LucideIcons.trash2,
                        label: 'Delete',
                        bgColor: c.roseSoft,
                        fgColor: c.rose,
                        iconColor: c.rose,
                        onTap: onDeleteSelected,
                      ),
                      const SizedBox(width: 6),

                      // Clear Selection
                      TdPressable(
                        onTap: onClearSelection,
                        borderRadius: BorderRadius.circular(999),
                        child: Tooltip(
                          message: 'Clear selection',
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: c.bgTertiary,
                            ),
                            child: Icon(
                              LucideIcons.x,
                              size: 14,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BatchActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bgColor;
  final Color fgColor;
  final Color iconColor;
  final Color? borderColor;
  final VoidCallback onTap;

  const _BatchActionChip({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.fgColor,
    required this.iconColor,
    this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TdPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: borderColor != null ? Border.all(color: borderColor!) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: iconColor),
            const SizedBox(width: 5),
            Text(
              label,
              style: FinanceTypography.body(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fgColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ObsidianUI Magnetic Button
// ---------------------------------------------------------------------------

/// Port of ObsidianUI `MagneticButton.tsx`.
///
/// Tracks pointer offset relative to button center with a damped spring
/// (`stiffness: 360, damping: 24, mass: 0.4`) and applies tactile tap scale
/// `0.96` with `HapticFeedback.selectionClick()`.
class ObsidianMagneticButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double strength;
  final double maxOffset;
  final BorderRadius? borderRadius;

  const ObsidianMagneticButton({
    super.key,
    required this.child,
    this.onTap,
    this.strength = 0.22,
    this.maxOffset = 12.0,
    this.borderRadius,
  });

  @override
  State<ObsidianMagneticButton> createState() => _ObsidianMagneticButtonState();
}

class _ObsidianMagneticButtonState extends State<ObsidianMagneticButton>
    with TickerProviderStateMixin {
  static const _spring = SpringDescription(
    mass: 0.4,
    stiffness: 360.0,
    damping: 24.0,
  );

  late final AnimationController _xCtrl;
  late final AnimationController _yCtrl;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _xCtrl = AnimationController.unbounded(vsync: this, value: 0.0);
    _yCtrl = AnimationController.unbounded(vsync: this, value: 0.0);
  }

  @override
  void dispose() {
    _xCtrl.dispose();
    _yCtrl.dispose();
    super.dispose();
  }

  void _animateTo(Offset target) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) return;

    _xCtrl.animateWith(SpringSimulation(_spring, _xCtrl.value, target.dx, 0.0));
    _yCtrl.animateWith(SpringSimulation(_spring, _yCtrl.value, target.dy, 0.0));
  }

  void _handlePointerOffset(Offset localPosition) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final center = box.size.center(Offset.zero);
    final dx = ((localPosition.dx - center.dx) * widget.strength)
        .clamp(-widget.maxOffset, widget.maxOffset);
    final dy = ((localPosition.dy - center.dy) * widget.strength)
        .clamp(-widget.maxOffset, widget.maxOffset);
    _animateTo(Offset(dx, dy));
  }

  void _resetPosition() => _animateTo(Offset.zero);

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onExit: (_) => _resetPosition(),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerHover: (e) => _handlePointerOffset(e.localPosition),
        onPointerMove: (e) => _handlePointerOffset(e.localPosition),
        onPointerDown: (e) => _handlePointerOffset(e.localPosition),
        onPointerUp: (_) => _resetPosition(),
        onPointerCancel: (_) => _resetPosition(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.onTap != null ? (_) => setState(() => _pressed = true) : null,
          onTapUp: widget.onTap != null ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: widget.onTap != null ? () => setState(() => _pressed = false) : null,
          onTap: widget.onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  widget.onTap!();
                },
          child: AnimatedBuilder(
            animation: Listenable.merge([_xCtrl, _yCtrl]),
            builder: (context, child) {
              return Transform.translate(
                offset: reduceMotion
                    ? Offset.zero
                    : Offset(_xCtrl.value, _yCtrl.value),
                child: child,
              );
            },
            child: AnimatedScale(
              scale: (_pressed && !reduceMotion) ? 0.96 : 1.0,
              duration: const Duration(milliseconds: 120),
              curve: const Cubic(0.22, 1, 0.36, 1),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// BoardUI Popover Menu & Rows (`popover.tsx` + `menu-styles.ts`)
// ---------------------------------------------------------------------------

/// Port of BoardUI `popover.tsx` + `menu-styles.ts` (`MENU_POPOVER_SURFACE`
/// & `MENU_POPOVER_COMPACT`).
///
/// Compact mode uses `14px` radius and `4px` padding (`p-1`), pairing
/// concentrically with [BoardMenuRow]'s `10px` radius highlight. Standard mode
/// uses `16px` radius and `10px` padding (`p-2.5`).
class BoardPopoverMenu extends StatelessWidget {
  final List<Widget> children;
  final bool compact;
  final bool useGlassBackdrop;
  final double? width;
  final double maxWidth;
  final String? title;
  final String? description;
  final Widget? footer;
  final Alignment revealAlignment;
  final double itemSpacing;

  const BoardPopoverMenu({
    super.key,
    required this.children,
    this.compact = true,
    this.useGlassBackdrop = false,
    this.width,
    this.maxWidth = 300.0,
    this.title,
    this.description,
    this.footer,
    this.revealAlignment = Alignment.topLeft,
    this.itemSpacing = 4.0,
  });

  /// Opens an anchored [BoardPopoverMenu] above or below the widget referenced
  /// by [anchorKey], dismissing cleanly on outside press.
  static Future<T?> show<T>(
    BuildContext context, {
    required GlobalKey anchorKey,
    required WidgetBuilder builder,
    bool barrierDismissible = true,
    double verticalGap = 8.0,
  }) {
    final anchorBox =
        anchorKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.maybeOf(context)?.context.findRenderObject() as RenderBox?;

    Rect anchorRect = Rect.zero;
    if (anchorBox != null && anchorBox.hasSize && overlay != null) {
      final topLeft = anchorBox.localToGlobal(Offset.zero, ancestor: overlay);
      anchorRect = topLeft & anchorBox.size;
    }

    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (dialogCtx, _, __) {
        return Theme(
          data: Theme.of(context),
          child: Material(
            type: MaterialType.transparency,
            child: CustomSingleChildLayout(
              delegate: _AnchoredPopoverLayoutDelegate(
                anchorRect: anchorRect,
                verticalGap: verticalGap,
                screenPadding: MediaQuery.paddingOf(dialogCtx),
              ),
              child: builder(dialogCtx),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final radius = compact ? 14.0 : 16.0;
    final padding = EdgeInsets.all(compact ? 4.0 : 10.0);
    final borderRadius = BorderRadius.circular(radius);

    final spacedChildren = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      if (i > 0 && itemSpacing > 0) {
        spacedChildren.add(SizedBox(height: itemSpacing));
      }
      spacedChildren.add(children[i]);
    }

    Widget surface = Container(
      width: width,
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: padding,
      decoration: BoxDecoration(
        color: useGlassBackdrop ? c.glassCardBg : c.bgPrimary,
        borderRadius: borderRadius,
        border: Border.all(
          color: useGlassBackdrop ? c.glassCardBorder : c.borderButton,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: c.shadowColor,
            blurRadius: c.isDark ? 28 : 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null || description != null) ...[
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 8 : 4,
                compact ? 6 : 2,
                compact ? 8 : 4,
                8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(
                      title!,
                      style: FinanceTypography.body(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  if (description != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      description!,
                      style: FinanceTypography.body(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          ...spacedChildren,
          if (footer != null) ...[
            const SizedBox(height: 8),
            footer!,
          ],
        ],
      ),
    );

    if (useGlassBackdrop) {
      surface = ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: surface,
        ),
      );
    }

    return TdPopoverReveal(
      alignment: revealAlignment,
      duration: const Duration(milliseconds: 150),
      translateY: 4.0,
      child: surface,
    );
  }
}

class _AnchoredPopoverLayoutDelegate extends SingleChildLayoutDelegate {
  final Rect anchorRect;
  final double verticalGap;
  final EdgeInsets screenPadding;

  const _AnchoredPopoverLayoutDelegate({
    required this.anchorRect,
    required this.verticalGap,
    required this.screenPadding,
  });

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final maxW = (constraints.maxWidth - 32.0).clamp(160.0, 340.0);
    final maxH = (constraints.maxHeight - screenPadding.vertical - 32.0)
        .clamp(120.0, constraints.maxHeight);
    return BoxConstraints(maxWidth: maxW, maxHeight: maxH);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    if (anchorRect == Rect.zero) {
      return Offset(
        (size.width - childSize.width) / 2,
        (size.height - childSize.height) / 2,
      );
    }

    final minX = 16.0;
    final maxX = (size.width - childSize.width - 16.0).clamp(minX, size.width);
    final dx = anchorRect.left.clamp(minX, maxX);

    final belowY = anchorRect.bottom + verticalGap;
    final fitsBelow =
        belowY + childSize.height <= size.height - screenPadding.bottom - 16.0;
    final aboveY = anchorRect.top - verticalGap - childSize.height;

    final double dy;
    if (fitsBelow) {
      dy = belowY;
    } else if (aboveY >= screenPadding.top + 16.0) {
      dy = aboveY;
    } else {
      dy = (size.height - childSize.height - screenPadding.bottom - 16.0)
          .clamp(screenPadding.top + 16.0, size.height);
    }

    return Offset(dx, dy);
  }

  @override
  bool shouldRelayout(covariant _AnchoredPopoverLayoutDelegate old) {
    return old.anchorRect != anchorRect ||
        old.verticalGap != verticalGap ||
        old.screenPadding != screenPadding;
  }
}

/// Port of BoardUI `MENU_ITEM` / `MENU_ITEM_COMPACT` / `MENU_ITEM_ACTIVE`.
///
/// Concentric `10px` radius highlight (`4px` inset inside a `14px` compact
/// [BoardPopoverMenu]), `px-2 py-1.5` (`8px x 6px`) compact padding, and
/// crisp `LucideIcons` alignment.
class BoardMenuRow extends StatelessWidget {
  final String label;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? trailing;
  final bool selected;
  final bool destructive;
  final bool compact;
  final VoidCallback? onTap;

  const BoardMenuRow({
    super.key,
    required this.label,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.trailing,
    this.selected = false,
    this.destructive = false,
    this.compact = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final rowRadius = BorderRadius.circular(10);
    final activeBg =
        c.isDark ? Colors.white.withValues(alpha: 0.08) : c.bgSecondary;
    final labelColor = destructive ? c.rose : c.textPrimary;
    final resolvedIconColor =
        iconColor ?? (destructive ? c.rose : c.textSecondary);

    return Material(
      color: selected ? activeBg : Colors.transparent,
      borderRadius: rowRadius,
      child: InkWell(
        borderRadius: rowRadius,
        hoverColor: activeBg,
        splashColor: c.accent.withValues(alpha: 0.10),
        highlightColor: activeBg,
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: Padding(
          padding: compact
              ? const EdgeInsets.symmetric(horizontal: 8, vertical: 6)
              : const EdgeInsets.all(8),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: resolvedIconColor),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FinanceTypography.body(
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        color: labelColor,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FinanceTypography.body(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
                          color: c.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ] else if (selected) ...[
                const SizedBox(width: 8),
                Icon(LucideIcons.check, size: 14, color: c.accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Hairline divider sized for [BoardPopoverMenu] (`MENU_DIVIDER_COMPACT`).
class BoardMenuDivider extends StatelessWidget {
  const BoardMenuDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Divider(height: 1, thickness: 1, color: c.separator),
    );
  }
}
