import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';

/// Safe modal bottom sheet launcher that captures [ThemeData] BEFORE pushing
/// the modal route, preventing `InheritedElement._dependents.isEmpty` crashes
/// when a parent route rebuilds or deactivates during sheet transitions.
Future<T?> showMindModalSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isDismissible = true,
}) {
  final capturedTheme = Theme.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.48),
    builder: (sheetCtx) => Theme(
      data: capturedTheme,
      child: RepaintBoundary(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
          ),
          child: builder(sheetCtx),
        ),
      ),
    ),
  );
}

// ═════════════════════════════════════════════════════════════════════════════
// 1. OBSIDIAN UI (obsidianui.dev) — Split Showcase Card, Interactive Button, Flip Counter
// ═════════════════════════════════════════════════════════════════════════════

/// ObsidianUI Split-Showcase Card:
/// 2-column split on wide viewports (>= 560dp), stacked on narrow, with a
/// luminous gradient border and soft interactive pointer spotlight sheen.
class ObsidianSplitShowcaseCard extends StatefulWidget {
  const ObsidianSplitShowcaseCard({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.preview,
    this.actions = const [],
    this.onTap,
    this.accentColor,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget? preview;
  final List<Widget> actions;
  final VoidCallback? onTap;
  final Color? accentColor;

  @override
  State<ObsidianSplitShowcaseCard> createState() =>
      _ObsidianSplitShowcaseCardState();
}

class _ObsidianSplitShowcaseCardState extends State<ObsidianSplitShowcaseCard> {
  Offset? _pointerLocal;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final accent = widget.accentColor ?? c.accent;
    const radius = BorderRadius.all(Radius.circular(22));

    Widget card = Listener(
      onPointerDown: (e) => setState(() => _pointerLocal = e.localPosition),
      onPointerMove: (e) => setState(() => _pointerLocal = e.localPosition),
      onPointerHover: (e) => setState(() {
        _pointerLocal = e.localPosition;
        _hovered = true;
      }),
      onPointerUp: (_) => setState(() => _pointerLocal = null),
      onPointerCancel: (_) => setState(() {
        _pointerLocal = null;
        _hovered = false;
      }),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pointerLocal = null;
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(1.2),
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                accent.withValues(alpha: _hovered ? 0.65 : 0.42),
                c.glassCardBorder,
                c.sky.withValues(alpha: _hovered ? 0.45 : 0.22),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: c.isDark ? 0.16 : 0.10),
                blurRadius: _hovered ? 26 : 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(20.8)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Stack(
                children: [
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: c.cardSurfaceGradient,
                    ),
                    padding: const EdgeInsets.all(18),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide =
                            widget.preview != null && constraints.maxWidth >= 560;
                        final leftCol = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.32),
                                ),
                              ),
                              child: Text(
                                widget.eyebrow.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.9,
                                  color: accent,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              widget.title,
                              style: FinanceTypography.display(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.subtitle,
                              style: FinanceTypography.body(
                                fontSize: 13,
                                color: c.textSecondary,
                                height: 1.45,
                              ),
                            ),
                            if (widget.actions.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: widget.actions,
                              ),
                            ],
                          ],
                        );

                        if (!isWide) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              leftCol,
                              if (widget.preview != null) ...[
                                const SizedBox(height: 14),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: c.bgSecondary.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: c.separator),
                                  ),
                                  child: widget.preview,
                                ),
                              ],
                            ],
                          );
                        }

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(flex: 6, child: leftCol),
                            const SizedBox(width: 18),
                            Expanded(
                              flex: 5,
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: c.bgSecondary.withValues(alpha: 0.78),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: c.separator),
                                ),
                                child: widget.preview,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  if (_pointerLocal != null)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _ObsidianSheenPainter(
                            center: _pointerLocal!,
                            color: accent.withValues(alpha: 0.16),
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
    );

    if (widget.onTap != null) {
      card = TdPressable(
        onTap: widget.onTap,
        borderRadius: radius,
        child: card,
      );
    }

    return card;
  }
}

class _ObsidianSheenPainter extends CustomPainter {
  const _ObsidianSheenPainter({required this.center, required this.color});

  final Offset center;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = RadialGradient(
        center: Alignment(
          (center.dx / size.width) * 2 - 1,
          (center.dy / size.height) * 2 - 1,
        ),
        radius: 0.85,
        colors: [color, color.withValues(alpha: 0)],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(_ObsidianSheenPainter old) =>
      old.center != center || old.color != color;
}

/// ObsidianUI Interactive Button with animated pill glow, hover elevation,
/// and spring scale feedback.
class ObsidianInteractiveButton extends StatefulWidget {
  const ObsidianInteractiveButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.accentColor,
    this.isPrimary = true,
    this.isLoading = false,
    this.compact = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color? accentColor;
  final bool isPrimary;
  final bool isLoading;
  final bool compact;

  @override
  State<ObsidianInteractiveButton> createState() =>
      _ObsidianInteractiveButtonState();
}

class _ObsidianInteractiveButtonState extends State<ObsidianInteractiveButton> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final accent = widget.accentColor ?? c.accent;
    final disabled = widget.onPressed == null || widget.isLoading;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final double scale = reduceMotion
        ? 1.0
        : (_pressed && !disabled ? 0.96 : (_hovered && !disabled ? 1.02 : 1.0));

    final fg = widget.isPrimary ? Colors.white : accent;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
        onTapUp: disabled ? null : (_) => setState(() => _pressed = false),
        onTapCancel: disabled ? null : () => setState(() => _pressed = false),
        onTap: disabled
            ? null
            : () {
                HapticFeedback.selectionClick();
                widget.onPressed!();
              },
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 140),
          curve: const Cubic(0.22, 1, 0.36, 1),
          child: Opacity(
            opacity: disabled ? 0.52 : 1.0,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? 12 : 16,
                vertical: widget.compact ? 7 : 10,
              ),
              decoration: BoxDecoration(
                gradient: widget.isPrimary
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          accent,
                          Color.lerp(accent, c.indigo, 0.35) ?? accent,
                        ],
                      )
                    : null,
                color: widget.isPrimary
                    ? null
                    : accent.withValues(alpha: _hovered ? 0.16 : 0.10),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: widget.isPrimary
                      ? Colors.white.withValues(alpha: 0.22)
                      : accent.withValues(alpha: _hovered ? 0.55 : 0.32),
                ),
                boxShadow: widget.isPrimary && !disabled
                    ? [
                        BoxShadow(
                          color: accent.withValues(alpha: _hovered ? 0.42 : 0.24),
                          blurRadius: _hovered ? 18 : 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.isLoading) ...[
                    SizedBox(
                      width: widget.compact ? 12 : 14,
                      height: widget.compact ? 12 : 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: fg,
                      ),
                    ),
                    const SizedBox(width: 7),
                  ] else if (widget.icon != null) ...[
                    Icon(
                      widget.icon,
                      size: widget.compact ? 13.5 : 15,
                      color: fg,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: widget.compact ? 12 : 13,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ObsidianUI Animated Flip Counter using [AnimatedSwitcher] slide & fade.
class ObsidianFlipCounter extends StatelessWidget {
  const ObsidianFlipCounter({
    super.key,
    required this.value,
    this.label,
    this.style,
    this.color,
  });

  final int value;
  final String? label;
  final TextStyle? style;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final effectiveStyle = (style ??
            FinanceTypography.mono(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: color ?? c.textPrimary,
            ))
        .copyWith(color: color ?? style?.color ?? c.textPrimary);

    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final Widget numberWidget = reduceMotion
        ? Text('$value', style: effectiveStyle)
        : AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: const Cubic(0.16, 1, 0.3, 1),
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, anim) {
              final offset = Tween<Offset>(
                begin: const Offset(0, 0.32),
                end: Offset.zero,
              ).animate(anim);
              return FadeTransition(
                opacity: anim,
                child: SlideTransition(position: offset, child: child),
              );
            },
            child: Text(
              '$value',
              key: ValueKey<int>(value),
              style: effectiveStyle,
            ),
          );

    if (label == null || label!.isEmpty) return numberWidget;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        numberWidget,
        const SizedBox(height: 2),
        Text(
          label!,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: c.textSecondary,
          ),
        ),
      ],
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 2. ACETERNITY UI — 3D Flip Card, Card Stack, Bento Grid, Floating Dock
// ═════════════════════════════════════════════════════════════════════════════

/// Aceternity 3D Perspective Flip Card using `Matrix4..setEntry(3, 2, 0.001)..rotateY(...)`.
class Aceternity3DFlipCard extends StatelessWidget {
  const Aceternity3DFlipCard({
    super.key,
    required this.front,
    required this.back,
    this.isFlipped = false,
    this.onFlip,
    this.height,
  });

  final Widget front;
  final Widget back;
  final bool isFlipped;
  final VoidCallback? onFlip;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    Widget card = TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: reduceMotion ? 0 : 340),
      curve: Curves.easeOutCubic,
      tween: Tween<double>(end: isFlipped ? 1.0 : 0.0),
      builder: (_, val, __) {
        final angle = val * math.pi;
        final showBack = val >= 0.5;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..rotateY(angle),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.rotationY(showBack ? math.pi : 0),
            child: showBack ? back : front,
          ),
        );
      },
    );

    if (height != null) {
      card = SizedBox(height: height, child: card);
    }

    if (onFlip != null) {
      card = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onFlip!();
        },
        child: card,
      );
    }

    return card;
  }
}

/// Aceternity Stacked Depth Peek Cards with horizontal swipe gestures.
class AceternityCardStack extends StatefulWidget {
  const AceternityCardStack({
    super.key,
    required this.cards,
    this.onSwipeNext,
    this.onSwipePrev,
  });

  final List<Widget> cards;
  final VoidCallback? onSwipeNext;
  final VoidCallback? onSwipePrev;

  @override
  State<AceternityCardStack> createState() => _AceternityCardStackState();
}

class _AceternityCardStackState extends State<AceternityCardStack> {
  double _dragDx = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.cards.isEmpty) return const SizedBox.shrink();

    final visibleCount = math.min(widget.cards.length, 3);
    final peekOffset = visibleCount > 1 ? (visibleCount - 1) * 10.0 : 0.0;

    return Padding(
      padding: EdgeInsets.only(bottom: peekOffset),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          for (int i = visibleCount - 1; i >= 1; i--)
            Positioned(
              left: i * 8.0,
              right: i * 8.0,
              top: i * 9.0,
              child: IgnorePointer(
                child: Transform.scale(
                  scale: 1.0 - (i * 0.03),
                  alignment: Alignment.topCenter,
                  child: Opacity(
                    opacity: (1.0 - i * 0.28).clamp(0.3, 1.0),
                    child: widget.cards[i],
                  ),
                ),
              ),
            ),
          GestureDetector(
            onHorizontalDragUpdate: (details) {
              setState(() => _dragDx += details.delta.dx);
            },
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (_dragDx < -55 || velocity < -400) {
                HapticFeedback.selectionClick();
                widget.onSwipeNext?.call();
              } else if (_dragDx > 55 || velocity > 400) {
                HapticFeedback.selectionClick();
                widget.onSwipePrev?.call();
              }
              setState(() => _dragDx = 0);
            },
            onHorizontalDragCancel: () => setState(() => _dragDx = 0),
            child: AnimatedContainer(
              duration: _dragDx == 0
                  ? const Duration(milliseconds: 220)
                  : Duration.zero,
              curve: Curves.easeOutCubic,
              transform: Matrix4.identity()
                ..translateByDouble(_dragDx * 0.45, 0, 0, 1)
                ..rotateZ((_dragDx / 900).clamp(-0.08, 0.08)),
              transformAlignment: Alignment.center,
              child: widget.cards.first,
            ),
          ),
        ],
      ),
    );
  }
}

/// Aceternity Responsive Bento Grid (CSS-Grid-like multi-column card layout).
class AceternityBentoGrid extends StatelessWidget {
  const AceternityBentoGrid({
    super.key,
    required this.children,
    this.columns = 2,
    this.spacing = 14,
  });

  final List<Widget> children;
  final int columns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveCols = constraints.maxWidth < 380
            ? 1
            : columns.clamp(1, 4);

        if (effectiveCols == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < children.length; i++) ...[
                children[i],
                if (i < children.length - 1) SizedBox(height: spacing),
              ],
            ],
          );
        }

        final rows = <Widget>[];
        for (int i = 0; i < children.length; i += effectiveCols) {
          final rowItems = <Widget>[];
          for (int col = 0; col < effectiveCols; col++) {
            final idx = i + col;
            if (idx < children.length) {
              rowItems.add(Expanded(child: children[idx]));
            } else {
              rowItems.add(const Expanded(child: SizedBox.shrink()));
            }
            if (col < effectiveCols - 1) {
              rowItems.add(SizedBox(width: spacing));
            }
          }
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: rowItems,
            ),
          );
          if (i + effectiveCols < children.length) {
            rows.add(SizedBox(height: spacing));
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}

/// Aceternity Floating Translucent Glass Edge Dock for stylus tools & quick actions.
class AceternityFloatingDock extends StatelessWidget {
  const AceternityFloatingDock({
    super.key,
    required this.children,
    this.axis = Axis.horizontal,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    this.backgroundColor,
  });

  final List<Widget> children;
  final Axis axis;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final radius = BorderRadius.circular(999);

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: backgroundColor,
            gradient: backgroundColor == null ? c.pillSurfaceGradient : null,
            borderRadius: radius,
            border: Border.all(color: c.glassCardBorder),
            boxShadow: [
              BoxShadow(
                color: c.isDark
                    ? Colors.black.withValues(alpha: 0.55)
                    : const Color(0x1F0F172A),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: axis == Axis.horizontal
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: children,
                  ),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.vertical,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: children,
                  ),
                ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 3. BOARD UI — Pill Tabs, Accordion, Mastery Meter
// ═════════════════════════════════════════════════════════════════════════════

/// Descriptor for a single item inside [BoardPillTabs].
class BoardPillTabItem {
  const BoardPillTabItem({
    required this.id,
    required this.label,
    this.icon,
    this.badge,
    this.activeColor,
  });

  final String id;
  final String label;
  final IconData? icon;
  final int? badge;
  final Color? activeColor;
}

/// BoardUI-styled smooth animated pill tabs with optional icons & counters.
class BoardPillTabs extends StatelessWidget {
  const BoardPillTabs({
    super.key,
    required this.items,
    required this.activeId,
    required this.onSelected,
    this.scrollable = true,
  });

  final List<BoardPillTabItem> items;
  final String activeId;
  final ValueChanged<String> onSelected;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);

    Widget buildChip(BoardPillTabItem item) {
      final isActive = item.id == activeId;
      final accent = item.activeColor ?? c.accent;

      return TdPressable(
        onTap: () => onSelected(item.id),
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: const Cubic(0.16, 1, 0.3, 1),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: isActive
                ? accent.withValues(alpha: c.isDark ? 0.22 : 0.14)
                : c.bgSecondary,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isActive
                  ? accent.withValues(alpha: 0.55)
                  : c.borderButton,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (item.icon != null) ...[
                Icon(
                  item.icon,
                  size: 13.5,
                  color: isActive ? accent : c.textSecondary,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                item.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isActive ? accent : c.textPrimary,
                ),
              ),
              if (item.badge != null && item.badge! > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? accent.withValues(alpha: 0.22)
                        : c.bgTertiary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${item.badge}',
                    style: FinanceTypography.mono(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isActive ? accent : c.textSecondary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    if (!scrollable) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [for (final item in items) buildChip(item)],
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            buildChip(items[i]),
            if (i < items.length - 1) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

/// BoardUI Glass Accordion card with animated expand/collapse and header badges.
class BoardAccordion extends StatefulWidget {
  const BoardAccordion({
    super.key,
    required this.title,
    this.subtitle,
    this.badgeText,
    this.badgeColor,
    this.icon,
    this.initiallyExpanded = false,
    this.headerActions = const [],
    required this.child,
  });

  final String title;
  final String? subtitle;
  final String? badgeText;
  final Color? badgeColor;
  final IconData? icon;
  final bool initiallyExpanded;
  final List<Widget> headerActions;
  final Widget child;

  @override
  State<BoardAccordion> createState() => _BoardAccordionState();
}

class _BoardAccordionState extends State<BoardAccordion> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final badgeAccent = widget.badgeColor ?? c.accent;

    return FinanceGlassCard(
      borderRadius: 18,
      borderColor: _expanded
          ? badgeAccent.withValues(alpha: 0.38)
          : c.glassCardBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _expanded = !_expanded);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                children: [
                  if (widget.icon != null) ...[
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: badgeAccent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(widget.icon, size: 16, color: badgeAccent),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                widget.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: FinanceTypography.display(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                            if (widget.badgeText != null &&
                                widget.badgeText!.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeAccent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  widget.badgeText!,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: badgeAccent,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (widget.subtitle != null &&
                            widget.subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            widget.subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (widget.headerActions.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    ...widget.headerActions,
                  ],
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      LucideIcons.chevronDown,
                      size: 16,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          TdSectionCollapse(
            expanded: _expanded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Divider(height: 1, color: c.separator),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: widget.child,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// BoardUI Mastery Progress Meter with animated gradient fill.
class BoardMasteryMeter extends StatelessWidget {
  const BoardMasteryMeter({
    super.key,
    required this.label,
    required this.progress,
    this.trailingText,
    this.color,
  });

  final String label;
  final double progress;
  final String? trailingText;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final accent = color ?? c.emerald;
    final clamped = progress.clamp(0.0, 1.0);
    final pctLabel = trailingText ?? '${(clamped * 100).round()}%';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              pctLabel,
              style: FinanceTypography.mono(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 8,
          decoration: BoxDecoration(
            color: c.bgTertiary,
            borderRadius: BorderRadius.circular(999),
          ),
          clipBehavior: Clip.antiAlias,
          child: TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 360),
            curve: const Cubic(0.16, 1, 0.3, 1),
            tween: Tween<double>(end: clamped),
            builder: (_, val, __) {
              return FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: val,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        accent.withValues(alpha: 0.78),
                        accent,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 4. BENCHO UI — Liquid Toggle
// ═════════════════════════════════════════════════════════════════════════════

/// Bencho-inspired fluid pill toggle switch with optional icon & label.
class BenchoLiquidToggle extends StatelessWidget {
  const BenchoLiquidToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.icon,
    this.activeColor,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String? label;
  final IconData? icon;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final accent = activeColor ?? c.accent;

    final track = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: const Cubic(0.16, 1, 0.3, 1),
      width: 44,
      height: 24,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: value ? accent : c.bgTertiary,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: value
              ? accent.withValues(alpha: 0.85)
              : c.borderButton,
        ),
        boxShadow: value
            ? [
                BoxShadow(
                  color: accent.withValues(alpha: 0.32),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 220),
        curve: const Cubic(0.16, 1, 0.3, 1),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 17,
          height: 17,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
      ),
    );

    if (label == null && icon == null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!value);
        },
        child: track,
      );
    }

    return TdPressable(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: value ? accent.withValues(alpha: 0.12) : c.bgSecondary,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: value ? accent.withValues(alpha: 0.4) : c.borderButton,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: value ? accent : c.textSecondary,
              ),
              const SizedBox(width: 6),
            ],
            if (label != null) ...[
              Text(
                label!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: value ? accent : c.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
            ],
            track,
          ],
        ),
      ),
    );
  }
}
