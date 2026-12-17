import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../theme/finance_theme.dart';

/// Frosted ambient glass card matching Web `.finance-glass-card` (`index.css`).
class FinanceGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final Gradient? tintGradient;
  final Color? borderColor;
  final VoidCallback? onTap;

  const FinanceGlassCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = 16,
    this.tintGradient,
    this.borderColor,
    this.onTap,
  });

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
      content = TdPressable(onTap: onTap, borderRadius: radius, child: content);
    }

    return content;
  }
}

/// Frosted compact glass pill matching Web `.finance-glass-pill`.
class FinanceGlassPill extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? borderColor;
  final Color? backgroundColor;

  const FinanceGlassPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    this.borderRadius = 999,
    this.borderColor,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: backgroundColor,
            gradient: backgroundColor == null ? c.pillSurfaceGradient : null,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: borderColor ?? c.glassCardBorder),
            boxShadow: [
              BoxShadow(
                color: c.shadowColor,
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Aceternity UI-inspired radial spotlight card reacting smoothly to touch/pointer.
class SpotlightCard extends StatefulWidget {
  final Widget child;
  final Color spotlightColor;
  final Gradient? tintGradient;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;

  const SpotlightCard({
    super.key,
    required this.child,
    this.spotlightColor = const Color(0x2410B981),
    this.tintGradient,
    this.borderRadius = 16,
    this.padding,
    this.borderColor,
  });

  @override
  State<SpotlightCard> createState() => _SpotlightCardState();
}

class _SpotlightCardState extends State<SpotlightCard> {
  Offset? _localPos;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final radius = BorderRadius.circular(widget.borderRadius);

    return Listener(
      onPointerDown: (e) => setState(() => _localPos = e.localPosition),
      onPointerMove: (e) => setState(() => _localPos = e.localPosition),
      onPointerHover: (e) => setState(() => _localPos = e.localPosition),
      onPointerUp: (_) => setState(() => _localPos = null),
      onPointerCancel: (_) => setState(() => _localPos = null),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Stack(
            children: [
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: c.cardSurfaceGradient,
                  borderRadius: radius,
                  border: Border.all(color: widget.borderColor ?? c.glassCardBorder),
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
                    if (widget.tintGradient != null)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: widget.tintGradient,
                              borderRadius: radius,
                            ),
                          ),
                        ),
                      ),
                    if (widget.padding != null)
                      Padding(padding: widget.padding!, child: widget.child)
                    else
                      widget.child,
                  ],
                ),
              ),
              if (_localPos != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _SpotlightPainter(
                        center: _localPos!,
                        color: widget.spotlightColor,
                      ),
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

class _SpotlightPainter extends CustomPainter {
  final Offset center;
  final Color color;

  const _SpotlightPainter({required this.center, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = RadialGradient(
        center: Alignment(
          (center.dx / size.width) * 2 - 1,
          (center.dy / size.height) * 2 - 1,
        ),
        radius: 0.75,
        colors: [color, color.withValues(alpha: 0)],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) => old.center != center || old.color != color;
}

/// ObsidianUI-inspired crisp vertical flip/slide transition for live numeric values.
class FlipCounter extends StatelessWidget {
  final String value;
  final TextStyle style;
  final int maxLines;

  const FlipCounter({
    super.key,
    required this.value,
    required this.style,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      return Text(value, style: style, maxLines: maxLines, overflow: TextOverflow.ellipsis);
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      switchInCurve: const Cubic(0.16, 1, 0.3, 1),
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, anim) {
        final offsetAnim = Tween<Offset>(
          begin: const Offset(0, 0.25),
          end: Offset.zero,
        ).animate(anim);
        return FadeTransition(
          opacity: anim,
          child: SlideTransition(position: offsetAnim, child: child),
        );
      },
      child: Text(
        value,
        key: ValueKey<String>(value),
        style: style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Transitions.dev `.td-pressable` tactile scale-down (0.97 in 120ms).
class TdPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;

  const TdPressable({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
  });

  @override
  State<TdPressable> createState() => _TdPressableState();
}

class _TdPressableState extends State<TdPressable> {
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
              HapticFeedback.selectionClick();
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: (_pressed && !reduceMotion) ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: const Cubic(0.22, 1, 0.36, 1),
        child: widget.child,
      ),
    );
  }
}

/// Transitions.dev `.td-section-collapse` animated expand/collapse (180ms).
class TdSectionCollapse extends StatelessWidget {
  final bool expanded;
  final Widget child;

  const TdSectionCollapse({
    super.key,
    required this.expanded,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedCrossFade(
      duration: const Duration(milliseconds: 180),
      sizeCurve: const Cubic(0.16, 1, 0.3, 1),
      firstCurve: Curves.easeOut,
      secondCurve: const Cubic(0.16, 1, 0.3, 1),
      crossFadeState: expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
      firstChild: const SizedBox.shrink(),
      secondChild: child,
    );
  }
}

/// Meta Astryx-inspired deterministic inset surface (`AstryxSurface variant="inset"`).
class AstryxInsetSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final Color? borderColor;
  final Color? backgroundColor;

  const AstryxInsetSurface({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = 16,
    this.borderColor,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? c.bgSecondary.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor ?? c.separator),
      ),
      child: child,
    );
  }
}

/// BoardUI `SegmentedControl` with animated sliding thumb.
class BoardSegmentedControl<T> extends StatelessWidget {
  final T value;
  final List<({T value, String label, IconData? icon, Color? activeColor})> items;
  final ValueChanged<T> onChanged;
  final double height;
  final EdgeInsetsGeometry padding;

  const BoardSegmentedControl({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.height = 36,
    this.padding = const EdgeInsets.all(3),
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final selectedIdx = items.indexWhere((e) => e.value == value).clamp(0, items.length - 1);
    final activeItem = items[selectedIdx];

    return Container(
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: c.isDark ? const Color(0xFF1A1A20) : const Color(0xFFEBEBEB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.separator),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / items.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 200),
                curve: const Cubic(0.16, 1, 0.3, 1),
                left: selectedIdx * itemWidth,
                top: 0,
                bottom: 0,
                width: itemWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: activeItem.activeColor ?? (c.isDark ? c.bgPrimary : Colors.white),
                    borderRadius: BorderRadius.circular(7),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: c.isDark ? 0.28 : 0.08),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: items.map((item) {
                  final isSelected = item.value == value;
                  final textColor = isSelected
                      ? (item.activeColor != null ? Colors.white : c.textPrimary)
                      : c.textSecondary;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onChanged(item.value);
                      },
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (item.icon != null) ...[
                              Icon(item.icon, size: 14, color: textColor),
                              const SizedBox(width: 5),
                            ],
                            Flexible(
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// BoardUI `Button` matching primary gradient, secondary frosted, ghost, and danger styles.
class BoardButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? leadingIcon;
  final String variant; // 'primary' | 'secondary' | 'danger' | 'ghost'
  final Color? customColor;
  final bool loading;
  final double height;

  const BoardButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.variant = 'primary',
    this.customColor,
    this.loading = false,
    this.height = 42,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final disabled = onPressed == null || loading;

    Color bg;
    Color fg;
    BorderSide? border;
    Gradient? gradient;

    if (customColor != null) {
      bg = customColor!;
      fg = Colors.white;
    } else {
      switch (variant) {
        case 'secondary':
          bg = c.bgSecondary;
          fg = c.textPrimary;
          border = BorderSide(color: c.borderButton);
          break;
        case 'danger':
          bg = c.rose;
          fg = Colors.white;
          break;
        case 'ghost':
          bg = Colors.transparent;
          fg = c.rose;
          break;
        case 'primary':
        default:
          bg = c.accent;
          fg = Colors.white;
          gradient = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [c.accent, c.accentHover],
          );
          break;
      }
    }

    return TdPressable(
      onTap: disabled ? null : onPressed,
      borderRadius: BorderRadius.circular(999),
      child: Opacity(
        opacity: disabled ? 0.52 : 1.0,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: gradient == null ? bg : null,
            gradient: gradient,
            borderRadius: BorderRadius.circular(999),
            border: border != null ? Border.all(color: border.color) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading) ...[
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                ),
                const SizedBox(width: 8),
              ] else if (leadingIcon != null) ...[
                Icon(leadingIcon, size: 15, color: fg),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: fg,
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

/// Shared BoardUI-style Mobile Bottom Sheet matching `modal.tsx` (`rounded-t-[26px]`,
/// top drag handle `36x4`, frosted surface, header with soft secondary title + close `X`).
class FinanceModalSheet extends StatelessWidget {
  final String title;
  final Widget? titleLeading;
  final Widget child;
  final Widget? footer;
  final double maxHeightFactor;

  const FinanceModalSheet({
    super.key,
    required this.title,
    this.titleLeading,
    required this.child,
    this.footer,
    this.maxHeightFactor = 0.92,
  });

  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool isDismissible = true,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: isDismissible,
      enableDrag: isDismissible,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.48),
      builder: (ctx) => Theme(
        data: Theme.of(context),
        child: RepaintBoundary(
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
            child: builder(ctx),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final maxH = MediaQuery.sizeOf(context).height * maxHeightFactor;

    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.bgFull,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: c.separator)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.isDark ? 0.55 : 0.16),
            blurRadius: 28,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Grab handle (h-1 w-9 rounded-full)
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 4),
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: c.separator,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 12),
              child: Row(
                children: [
                  if (titleLeading != null) ...[
                    titleLeading!,
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      style: FinanceTypography.display(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(LucideIcons.x, size: 18, color: c.textSecondary),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: c.separator),
            // Body
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                child: child,
              ),
            ),
            if (footer != null) ...[
              Divider(height: 1, color: c.separator),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                child: footer!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Soft label matching Web `text-caption-1-medium text-text-tertiary/75 font-medium`.
class FieldLabel extends StatelessWidget {
  final String text;
  const FieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: c.textSecondary,
        ),
      ),
    );
  }
}
