part of '../planner_library_primitives.dart';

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
