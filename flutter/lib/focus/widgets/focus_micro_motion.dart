import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../models/focus_enums.dart';
import '../services/focus_sfx.dart';

/// Transitions.dev-inspired directional horizontal slide (`±0.08`) + fade + subtle scale
/// using `Cubic(0.16, 1, 0.3, 1)` easing.
class FocusDirectionalSwitcher extends StatelessWidget {
  const FocusDirectionalSwitcher({
    super.key,
    required this.viewKey,
    required this.direction,
    required this.child,
  });

  final String viewKey;
  final int direction; // +1 forward, -1 backward
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) return child;

    final targetKey = ValueKey<String>(viewKey);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: const Cubic(0.16, 1, 0.3, 1),
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (widget, anim) {
        final isIncoming = widget.key == targetKey;
        final slideBegin = isIncoming
            ? Offset(0.08 * direction, 0.0)
            : Offset(-0.08 * direction, 0.0);
        final offsetAnim = Tween<Offset>(
          begin: slideBegin,
          end: Offset.zero,
        ).animate(CurvedAnimation(
          parent: anim,
          curve: const Cubic(0.16, 1, 0.3, 1),
        ));
        final scaleAnim = Tween<double>(begin: 0.985, end: 1.0).animate(anim);
        return FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: offsetAnim,
            child: ScaleTransition(
              scale: scaleAnim,
              child: widget,
            ),
          ),
        );
      },
      child: KeyedSubtree(
        key: targetKey,
        child: child,
      ),
    );
  }
}

/// Per-digit vertical slide/fade tabular counter matching Web Obsidian `FlipCounter`.
/// Only the individual digits that actually changed animate — unchanged digits
/// remain completely still with zero full-clock re-render or jitter.
class FocusFlipDigit extends StatelessWidget {
  const FocusFlipDigit({
    super.key,
    required this.value,
    required this.style,
    this.maxLines = 1,
  });

  final String value;
  final TextStyle style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final tabularStyle = style.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      return Text(
        value,
        style: tabularStyle,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
      );
    }

    // Split into per-character slots so e.g. 26:57 -> 26:56 only animates 7 -> 6.
    final chars = value.split('');
    return RepaintBoundary(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          for (int i = 0; i < chars.length; i++)
            _SingleFlipGlyph(
              key: ValueKey<int>(i),
              glyph: chars[i],
              style: tabularStyle,
            ),
        ],
      ),
    );
  }
}

class _SingleFlipGlyph extends StatelessWidget {
  const _SingleFlipGlyph({
    super.key,
    required this.glyph,
    required this.style,
  });

  final String glyph;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    // Punctuation like ':' never animates.
    if (glyph == ':' || glyph == ' ') {
      return Text(glyph, style: style, maxLines: 1);
    }
    return ClipRect(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: const Cubic(0.16, 1, 0.3, 1),
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, anim) {
          final isIncoming = child.key == ValueKey<String>(glyph);
          final offset = Tween<Offset>(
            begin: Offset(0, isIncoming ? 0.55 : -0.55),
            end: Offset.zero,
          ).animate(anim);
          return FadeTransition(
            opacity: anim,
            child: SlideTransition(position: offset, child: child),
          );
        },
        child: Text(
          glyph,
          key: ValueKey<String>(glyph),
          style: style,
          maxLines: 1,
        ),
      ),
    );
  }
}

/// Spring-scale press (`0.95`) + light haptic impact + subtle click sound.
class FocusTactileButton extends StatefulWidget {
  const FocusTactileButton({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
    this.playClick = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  final bool playClick;

  @override
  State<FocusTactileButton> createState() => _FocusTactileButtonState();
}

class _FocusTactileButtonState extends State<FocusTactileButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap != null ? (_) => setState(() => _pressed = true) : null,
      onTapUp: widget.onTap != null ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: widget.onTap != null ? () => setState(() => _pressed = false) : null,
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.playClick) {
                FocusSfx.instance.playPop(positive: true);
              } else {
                HapticFeedback.lightImpact();
              }
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: (_pressed && !reduceMotion) ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: const Cubic(0.22, 1, 0.36, 1),
        child: widget.child,
      ),
    );
  }
}

/// Physics draggable slide-to-confirm pill for Strict Mode session termination.
class FocusSlideToConfirm extends StatefulWidget {
  const FocusSlideToConfirm({
    super.key,
    this.label = 'Slide to End Strict Focus',
    required this.onConfirm,
    this.width = 248,
  });

  final String label;
  final VoidCallback onConfirm;
  final double width;

  @override
  State<FocusSlideToConfirm> createState() => _FocusSlideToConfirmState();
}

class _FocusSlideToConfirmState extends State<FocusSlideToConfirm>
    with SingleTickerProviderStateMixin {
  late final AnimationController _snapCtrl;
  Animation<double>? _snapAnim;
  double _dragX = 0.0;
  bool _confirmed = false;

  static const double _height = 44.0;
  static const double _thumbSize = 36.0;
  static const double _padding = 4.0;

  double get _maxDrag => widget.width - _thumbSize - _padding * 2;

  @override
  void initState() {
    super.initState();
    _snapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(() {
        if (_snapAnim != null) {
          setState(() => _dragX = _snapAnim!.value);
        }
      });
  }

  @override
  void dispose() {
    _snapCtrl.dispose();
    super.dispose();
  }

  void _springBack() {
    _snapAnim = Tween<double>(begin: _dragX, end: 0.0).animate(
      CurvedAnimation(parent: _snapCtrl, curve: Curves.easeOutBack),
    );
    _snapCtrl.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final fraction = (_maxDrag > 0 ? (_dragX / _maxDrag) : 0.0).clamp(0.0, 1.0);
    final textOpacity = (1.0 - fraction * 1.4).clamp(0.0, 1.0);

    return Container(
      width: widget.width,
      height: _height,
      decoration: BoxDecoration(
        color: c.rose.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.rose.withValues(alpha: 0.36)),
      ),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          // Progress fill
          FractionallySizedBox(
            widthFactor: (0.16 + fraction * 0.84).clamp(0.16, 1.0),
            heightFactor: 1.0,
            child: Container(
              decoration: BoxDecoration(
                color: c.rose.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          // Label
          Positioned.fill(
            left: 34,
            child: Center(
              child: Opacity(
                opacity: textOpacity,
                child: Text(
                  _confirmed ? 'Ending session...' : widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.rose,
                  ),
                ),
              ),
            ),
          ),
          // Draggable thumb
          Positioned(
            left: _padding + _dragX,
            top: _padding,
            child: GestureDetector(
              onHorizontalDragStart: (_) => _snapCtrl.stop(),
              onHorizontalDragUpdate: (details) {
                if (_confirmed) return;
                setState(() {
                  _dragX = (_dragX + details.delta.dx).clamp(0.0, _maxDrag);
                });
              },
              onHorizontalDragEnd: (_) {
                if (_confirmed) return;
                if (_dragX >= _maxDrag * 0.72) {
                  setState(() {
                    _confirmed = true;
                    _dragX = _maxDrag;
                  });
                  FocusSfx.instance.playStopThud();
                  widget.onConfirm();
                  Future.delayed(const Duration(milliseconds: 500), () {
                    if (!mounted) return;
                    setState(() => _confirmed = false);
                    _springBack();
                  });
                } else {
                  FocusSfx.instance.playTick();
                  _springBack();
                }
              },
              child: Container(
                width: _thumbSize,
                height: _thumbSize,
                decoration: BoxDecoration(
                  color: c.rose,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: c.rose.withValues(alpha: 0.4),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  LucideIcons.chevronsRight,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bencho-inspired Wake Slider: multi-bar array where swept bars spring up
/// with tactile haptic ticks per step.
class FocusWakeSlider extends StatefulWidget {
  const FocusWakeSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.color,
    this.barCount = 24,
  });

  final double value; // 0..1
  final ValueChanged<double> onChanged;
  final Color? color;
  final int barCount;

  @override
  State<FocusWakeSlider> createState() => _FocusWakeSliderState();
}

class _FocusWakeSliderState extends State<FocusWakeSlider> {
  bool _dragging = false;
  late int _lastStep;

  @override
  void initState() {
    super.initState();
    _lastStep = (widget.value * widget.barCount).round();
  }

  void _updateFromLocalDx(double localDx, double width) {
    if (width <= 0) return;
    final ratio = (localDx / width).clamp(0.0, 1.0);
    final step = (ratio * widget.barCount).round();
    if (step != _lastStep) {
      _lastStep = step;
      FocusSfx.instance.playTick();
    }
    final next = double.parse((step / widget.barCount).toStringAsFixed(2));
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final activeColor = widget.color ?? c.accent;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) {
            setState(() => _dragging = true);
            _updateFromLocalDx(d.localPosition.dx, width);
          },
          onHorizontalDragUpdate: (d) {
            _updateFromLocalDx(d.localPosition.dx, width);
          },
          onHorizontalDragEnd: (_) => setState(() => _dragging = false),
          onHorizontalDragCancel: () => setState(() => _dragging = false),
          onTapDown: (d) {
            setState(() => _dragging = true);
            _updateFromLocalDx(d.localPosition.dx, width);
          },
          onTapUp: (_) => setState(() => _dragging = false),
          child: SizedBox(
            height: 32,
            width: double.infinity,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: List.generate(widget.barCount, (idx) {
                final threshold = (idx + 0.5) / widget.barCount;
                final active = widget.value >= threshold;
                final distFromEdge = (widget.value - threshold).abs();
                final liftScale = _dragging && distFromEdge < 0.14
                    ? 1.48
                    : active
                        ? 1.06
                        : 0.65;

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.4),
                    child: AnimatedScale(
                      scale: liftScale,
                      duration: const Duration(milliseconds: 140),
                      curve: Curves.easeOutBack,
                      child: Container(
                        height: 16,
                        decoration: BoxDecoration(
                          color: active
                              ? activeColor
                              : c.textTertiary.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        );
      },
    );
  }
}

/// Elevated frosted glass surface matching `FinanceColors`.
class FocusGlassCard extends StatelessWidget {
  const FocusGlassCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = 20,
    this.borderColor,
    this.tintGradient,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final Color? borderColor;
  final Gradient? tintGradient;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final radius = BorderRadius.circular(borderRadius);

    Widget content = ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            gradient: c.cardSurfaceGradient,
            borderRadius: radius,
            border: Border.all(color: borderColor ?? c.glassCardBorder),
            boxShadow: [
              BoxShadow(
                color: c.shadowColor,
                blurRadius: c.isDark ? 24 : 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            children: [
              if (tintGradient != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: tintGradient,
                        borderRadius: radius,
                      ),
                    ),
                  ),
                ),
              if (padding != null)
                Padding(padding: padding!, child: child)
              else
                child,
            ],
          ),
        ),
      ),
    );

    if (onTap != null) {
      content = FocusTactileButton(
        onTap: onTap,
        borderRadius: radius,
        child: content,
      );
    }

    return content;
  }
}

/// Aceternity-inspired breathing radial aura behind the Hero Focus Dial.
class FocusAmbientAura extends StatefulWidget {
  const FocusAmbientAura({
    super.key,
    required this.color,
    required this.active,
    this.size = 280,
  });

  final Color color;
  final bool active;
  final double size;

  @override
  State<FocusAmbientAura> createState() => _FocusAmbientAuraState();
}

class _FocusAmbientAuraState extends State<FocusAmbientAura>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );
    if (widget.active) _ctrl.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant FocusAmbientAura oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    } else if (!widget.active && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) {
          final t = widget.active ? Curves.easeInOut.transform(_ctrl.value) : 0.0;
          final scale = widget.active ? (0.95 + 0.12 * t) : 0.92;
          final opacity = widget.active ? (0.20 + 0.20 * t) : 0.10;
          return Transform.scale(
            scale: scale,
            child: Opacity(
              opacity: opacity,
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      widget.color.withValues(alpha: 0.48),
                      widget.color.withValues(alpha: 0.14),
                      widget.color.withValues(alpha: 0.0),
                    ],
                    stops: const [0.0, 0.48, 0.78],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Clean vector Lucide icon or 1-2 letter Monogram badge for a Focus Timer (zero emojis).
class FocusTimerAvatar extends StatelessWidget {
  const FocusTimerAvatar({
    super.key,
    this.icon,
    this.monogram,
    this.colorHex,
    this.size = 38,
  });

  final String? icon;
  final String? monogram;
  final String? colorHex;
  final double size;

  @override
  Widget build(BuildContext context) {
    final safeColor = parseFocusHexColor(colorHex);
    final radius = size >= 44 ? 14.0 : 11.0;
    final cleanMono = monogram?.trim();
    final hasMono = cleanMono != null && cleanMono.isNotEmpty;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: safeColor.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: safeColor.withValues(alpha: 0.34)),
      ),
      alignment: Alignment.center,
      child: hasMono
          ? Text(
              cleanMono.substring(0, cleanMono.length.clamp(1, 2)).toUpperCase(),
              style: FinanceTypography.display(
                fontSize: size * 0.38,
                fontWeight: FontWeight.w800,
                color: safeColor,
              ),
            )
          : Icon(
              resolveFocusTimerIcon(icon),
              size: size * 0.48,
              color: safeColor,
            ),
    );
  }
}
