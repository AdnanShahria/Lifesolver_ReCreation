import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// True frosted glassmorphic surface tuned to feel like a flagship Samsung
/// Notes / DeX floating toolbar: crisp translucent glass over bright PDF
/// pages and dark studio surrounds alike, keeping canvas chrome quiet.
class GlassmorphicToolbarSurface extends StatelessWidget {
  const GlassmorphicToolbarSurface({
    super.key,
    required this.child,
    required this.isDark,
    this.borderRadius = 22,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    this.blurSigma = 20,
    this.accentBorderColor,
  });

  final Widget child;
  final bool isDark;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final double blurSigma;
  final Color? accentBorderColor;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: isDark
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF232736).withValues(alpha: 0.72),
                      const Color(0xFF141722).withValues(alpha: 0.64),
                    ],
                  )
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.84),
                      const Color(0xFFF1F5F9).withValues(alpha: 0.72),
                    ],
                  ),
            border: Border.all(
              color: accentBorderColor ??
                  (isDark
                      ? Colors.white.withValues(alpha: 0.16)
                      : const Color(0xFF0F172A).withValues(alpha: 0.10)),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.42)
                    : const Color(0x1A0F172A),
                blurRadius: 22,
                spreadRadius: -2,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.20)
                    : Colors.black.withValues(alpha: 0.05),
                blurRadius: 6,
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

/// Edge anchor where a draggable toolbar currently rests.
enum ToolbarDockEdge { left, right, top, bottom }

/// Draggable, smart-axis, glassmorphic floating toolbar host.
///
/// Features:
/// - Drag freely to any edge (`left`, `right`, `top`, `bottom`).
/// - Automatically switches orientation:
///   - Top / Bottom edge → `Axis.horizontal` (X-axis elongation)
///   - Left / Right edge → `Axis.vertical` (Y-axis elongation)
/// - Optional [autoCollapseAfter]: after inactivity, smoothly collapses into
///   a small glowing dot until tapped again (used for Toolbar 1).
/// - Optional [expandOnTouch]: stays compact when idle and gently grows when
///   touched/interacted with (used for Toolbar 2).
class SmartDraggableToolbarHost extends StatefulWidget {
  const SmartDraggableToolbarHost({
    super.key,
    required this.initialEdge,
    required this.isDark,
    required this.builder,
    required this.dotIcon,
    required this.dotTooltip,
    required this.accentColor,
    this.autoCollapseAfter,
    this.expandOnTouch = false,
    this.idleScale = 0.90,
    this.activeScale = 1.04,
    this.initialOffsetRatio = 0.5,
    this.topSafePadding = 58.0,
    this.bottomSafePadding = 14.0,
    this.sideSafePadding = 10.0,
    this.collapsedDotSize = 36.0,
    this.hidden = false,
  });

  final ToolbarDockEdge initialEdge;
  final bool isDark;
  final Widget Function(
    BuildContext context,
    Axis axis,
    bool isExpanded,
    VoidCallback onInteract,
  ) builder;
  final IconData dotIcon;
  final String dotTooltip;
  final Color accentColor;
  final Duration? autoCollapseAfter;
  final bool expandOnTouch;
  final double idleScale;
  final double activeScale;
  final double initialOffsetRatio;
  final double topSafePadding;
  final double bottomSafePadding;
  final double sideSafePadding;
  final double collapsedDotSize;
  final bool hidden;

  @override
  State<SmartDraggableToolbarHost> createState() =>
      _SmartDraggableToolbarHostState();
}

class _SmartDraggableToolbarHostState extends State<SmartDraggableToolbarHost> {
  late ToolbarDockEdge _edge;
  Offset? _dragPos;
  bool _isDragging = false;
  bool _isCollapsed = false;
  bool _isTouchExpanded = false;
  Timer? _collapseTimer;
  Timer? _shrinkTimer;
  Size _lastChildSize = const Size(44, 180);
  double _crossAxisRatio = 0.5;

  @override
  void initState() {
    super.initState();
    _edge = widget.initialEdge;
    _crossAxisRatio = widget.initialOffsetRatio.clamp(0.08, 0.92);
    _resetCollapseTimer();
  }

  @override
  void didUpdateWidget(covariant SmartDraggableToolbarHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.autoCollapseAfter != widget.autoCollapseAfter) {
      if (widget.autoCollapseAfter == null) {
        _collapseTimer?.cancel();
        if (_isCollapsed) {
          setState(() => _isCollapsed = false);
        }
      } else {
        _resetCollapseTimer();
      }
    }
  }

  @override
  void dispose() {
    _collapseTimer?.cancel();
    _shrinkTimer?.cancel();
    super.dispose();
  }

  void _resetCollapseTimer() {
    _collapseTimer?.cancel();
    final dur = widget.autoCollapseAfter;
    if (dur == null) return;
    _collapseTimer = Timer(dur, () {
      if (!mounted || _isDragging || _isCollapsed) return;
      setState(() {
        _isCollapsed = true;
        _isTouchExpanded = false;
      });
    });
  }

  void _handleInteract() {
    if (widget.expandOnTouch) {
      _shrinkTimer?.cancel();
      if (!_isTouchExpanded && mounted) {
        setState(() => _isTouchExpanded = true);
      }
      _shrinkTimer = Timer(const Duration(seconds: 3), () {
        if (mounted && !_isDragging && _isTouchExpanded) {
          setState(() => _isTouchExpanded = false);
        }
      });
    }
    if (_isCollapsed && mounted) {
      setState(() => _isCollapsed = false);
    }
    _resetCollapseTimer();
  }

  void _expandFromDot() {
    HapticFeedback.selectionClick();
    setState(() {
      _isCollapsed = false;
      _isTouchExpanded = widget.expandOnTouch;
    });
    _handleInteract();
  }

  ToolbarDockEdge _detectEdge(Offset center, Size viewport) {
    final topZone = widget.topSafePadding + viewport.height * 0.16;
    final bottomZone =
        viewport.height - widget.bottomSafePadding - viewport.height * 0.16;

    if (center.dy <= topZone) return ToolbarDockEdge.top;
    if (center.dy >= bottomZone) return ToolbarDockEdge.bottom;
    if (center.dx <= viewport.width * 0.5) return ToolbarDockEdge.left;
    return ToolbarDockEdge.right;
  }

  Axis _axisForEdge(ToolbarDockEdge edge) {
    return (edge == ToolbarDockEdge.top || edge == ToolbarDockEdge.bottom)
        ? Axis.horizontal
        : Axis.vertical;
  }

  Offset _restingTopLeft(Size viewport, Size childSize) {
    final minX = widget.sideSafePadding;
    final maxX =
        (viewport.width - widget.sideSafePadding - childSize.width).clamp(
      minX,
      double.infinity,
    );
    final minY = widget.topSafePadding;
    final maxY =
        (viewport.height - widget.bottomSafePadding - childSize.height).clamp(
      minY,
      double.infinity,
    );

    switch (_edge) {
      case ToolbarDockEdge.left:
        final y = (minY + (maxY - minY) * _crossAxisRatio).clamp(minY, maxY);
        return Offset(minX, y);
      case ToolbarDockEdge.right:
        final y = (minY + (maxY - minY) * _crossAxisRatio).clamp(minY, maxY);
        return Offset(maxX, y);
      case ToolbarDockEdge.top:
        final x = (minX + (maxX - minX) * _crossAxisRatio).clamp(minX, maxX);
        return Offset(x, minY);
      case ToolbarDockEdge.bottom:
        final x = (minX + (maxX - minX) * _crossAxisRatio).clamp(minX, maxX);
        return Offset(x, maxY);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.hidden) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(
          constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width,
          constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : MediaQuery.sizeOf(context).height,
        );

        final activeSize = _isCollapsed
            ? Size(widget.collapsedDotSize, widget.collapsedDotSize)
            : _lastChildSize;
        final basePos = _dragPos ?? _restingTopLeft(viewport, activeSize);

        final minX = widget.sideSafePadding;
        final maxX = (viewport.width - minX - activeSize.width)
            .clamp(minX, double.infinity);
        final minY = widget.topSafePadding;
        final maxY =
            (viewport.height - widget.bottomSafePadding - activeSize.height)
                .clamp(minY, double.infinity);

        final clampedPos = Offset(
          basePos.dx.clamp(minX, maxX),
          basePos.dy.clamp(minY, maxY),
        );

        final axis = _axisForEdge(_edge);
        final scale = _isCollapsed
            ? 1.0
            : (widget.expandOnTouch
                ? (_isTouchExpanded || _isDragging
                    ? widget.activeScale
                    : widget.idleScale)
                : 1.0);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedPositioned(
              duration: _isDragging
                  ? Duration.zero
                  : const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              left: clampedPos.dx,
              top: clampedPos.dy,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onPanStart: (_) {
                  _collapseTimer?.cancel();
                  _shrinkTimer?.cancel();
                  setState(() {
                    _isDragging = true;
                    _dragPos = clampedPos;
                    if (widget.expandOnTouch) _isTouchExpanded = true;
                  });
                },
                onPanUpdate: (details) {
                  final next = (_dragPos ?? clampedPos) + details.delta;
                  final center = Offset(
                    next.dx + activeSize.width * 0.5,
                    next.dy + activeSize.height * 0.5,
                  );
                  final detected = _detectEdge(center, viewport);
                  setState(() {
                    _dragPos = next;
                    if (!_isCollapsed && detected != _edge) {
                      _edge = detected;
                      HapticFeedback.selectionClick();
                    }
                  });
                },
                onPanEnd: (_) {
                  final current = _dragPos ?? clampedPos;
                  final center = Offset(
                    current.dx + activeSize.width * 0.5,
                    current.dy + activeSize.height * 0.5,
                  );
                  final nextEdge = _detectEdge(center, viewport);
                  double nextRatio;
                  if (nextEdge == ToolbarDockEdge.left ||
                      nextEdge == ToolbarDockEdge.right) {
                    final avail =
                        (viewport.height - widget.topSafePadding - widget.bottomSafePadding)
                            .clamp(1.0, double.infinity);
                    nextRatio =
                        ((center.dy - widget.topSafePadding) / avail).clamp(0.06, 0.94);
                  } else {
                    final avail = (viewport.width - widget.sideSafePadding * 2)
                        .clamp(1.0, double.infinity);
                    nextRatio =
                        ((center.dx - widget.sideSafePadding) / avail).clamp(0.06, 0.94);
                  }

                  setState(() {
                    _isDragging = false;
                    _edge = nextEdge;
                    _crossAxisRatio = nextRatio;
                    _dragPos = null;
                  });
                  if (!_isCollapsed) {
                    _handleInteract();
                  }
                },
                onPanCancel: () {
                  setState(() {
                    _isDragging = false;
                    _dragPos = null;
                  });
                  if (!_isCollapsed) {
                    _handleInteract();
                  }
                },
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (_) {
                    if (!_isCollapsed) _handleInteract();
                  },
                  child: AnimatedScale(
                    scale: scale,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      switchInCurve: Curves.easeOutBack,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, anim) => ScaleTransition(
                        scale: anim,
                        child: FadeTransition(opacity: anim, child: child),
                      ),
                      child: _isCollapsed
                          ? _CollapsedToolbarDot(
                              key: const ValueKey('dot'),
                              size: widget.collapsedDotSize,
                              isDark: widget.isDark,
                              icon: widget.dotIcon,
                              tooltip: widget.dotTooltip,
                              accentColor: widget.accentColor,
                              onTap: _expandFromDot,
                            )
                          : _MeasuredSizeBox(
                              key: ValueKey('bar_${axis.name}'),
                              onSize: (s) {
                                if (s != _lastChildSize &&
                                    s.width > 10 &&
                                    s.height > 10 &&
                                    mounted) {
                                  WidgetsBinding.instance
                                      .addPostFrameCallback((_) {
                                    if (mounted) {
                                      setState(() => _lastChildSize = s);
                                    }
                                  });
                                }
                              },
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: (viewport.width -
                                          widget.sideSafePadding * 2)
                                      .clamp(120.0, 720.0),
                                  maxHeight: (viewport.height -
                                          widget.topSafePadding -
                                          widget.bottomSafePadding)
                                      .clamp(120.0, 720.0),
                                ),
                                child: widget.builder(
                                  context,
                                  axis,
                                  _isTouchExpanded || _isDragging,
                                  _handleInteract,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CollapsedToolbarDot extends StatelessWidget {
  const _CollapsedToolbarDot({
    super.key,
    required this.size,
    required this.isDark,
    required this.icon,
    required this.tooltip,
    required this.accentColor,
    required this.onTap,
  });

  final double size;
  final bool isDark;
  final IconData icon;
  final String tooltip;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: GlassmorphicToolbarSurface(
          isDark: isDark,
          borderRadius: 999,
          padding: EdgeInsets.zero,
          accentBorderColor: accentColor.withValues(alpha: 0.65),
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: Icon(
                icon,
                size: size * 0.48,
                color: accentColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MeasuredSizeBox extends StatefulWidget {
  const _MeasuredSizeBox({
    super.key,
    required this.onSize,
    required this.child,
  });

  final ValueChanged<Size> onSize;
  final Widget child;

  @override
  State<_MeasuredSizeBox> createState() => _MeasuredSizeBoxState();
}

class _MeasuredSizeBoxState extends State<_MeasuredSizeBox> {
  final GlobalKey _key = GlobalKey();
  Size? _last;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _report());
  }

  @override
  void didUpdateWidget(covariant _MeasuredSizeBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _report());
  }

  void _report() {
    if (!mounted) return;
    final box = _key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    if (_last != box.size) {
      _last = box.size;
      widget.onSize(box.size);
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(key: _key, child: widget.child);
  }
}

/// Quiet hairline divider matching Samsung Notes single-row toolbar strips.
class SamsungToolbarHairlineDivider extends StatelessWidget {
  const SamsungToolbarHairlineDivider({
    super.key,
    required this.isDark,
    this.vertical = true,
    this.length = 22.0,
    this.margin = const EdgeInsets.symmetric(horizontal: 6),
  });

  final bool isDark;
  final bool vertical;
  final double length;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final color = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFF0F172A).withValues(alpha: 0.12);
    return Container(
      width: vertical ? 1.0 : length,
      height: vertical ? length : 1.0,
      margin: margin,
      color: color,
    );
  }
}

/// Descriptor for a quick tool slot in [SamsungRadialToolWheel].
class SamsungWheelToolItem {
  const SamsungWheelToolItem({
    required this.id,
    required this.label,
    required this.icon,
    this.color,
  });

  final String id;
  final String label;
  final IconData icon;
  final Color? color;
}

/// Floating Samsung Notes-style translucent Radial Color & Tool Wheel.
///
/// - Draggable anywhere over the canvas (clamped to viewport).
/// - Outer ring: curated circular color swatches + custom picker dot.
/// - Inner ring: quick tool buttons (Pen, Highlighter, Eraser, Lasso).
/// - Center hub: active nib color preview (tap to close wheel).
class SamsungRadialToolWheel extends StatefulWidget {
  const SamsungRadialToolWheel({
    super.key,
    required this.isDark,
    required this.colors,
    required this.activeColor,
    required this.tools,
    required this.activeToolId,
    required this.accentColor,
    required this.onSelectColor,
    required this.onSelectTool,
    required this.onCustomColorTap,
    required this.onClose,
    this.diameter = 216.0,
  });

  final bool isDark;
  final List<Color> colors;
  final Color activeColor;
  final List<SamsungWheelToolItem> tools;
  final String activeToolId;
  final Color accentColor;
  final ValueChanged<Color> onSelectColor;
  final ValueChanged<String> onSelectTool;
  final VoidCallback onCustomColorTap;
  final VoidCallback onClose;
  final double diameter;

  @override
  State<SamsungRadialToolWheel> createState() => _SamsungRadialToolWheelState();
}

class _SamsungRadialToolWheelState extends State<SamsungRadialToolWheel> {
  Offset? _position;

  @override
  Widget build(BuildContext context) {
    final size = widget.diameter;
    final half = size / 2;
    final outerRadius = size * 0.37;
    final innerRadius = size * 0.195;
    final swatchSize = 24.0;
    final toolSlotCount = widget.tools.length;

    // Outer ring slots: curated colors + 1 rainbow custom color dot.
    final totalOuterSlots = widget.colors.length + 1;

    return LayoutBuilder(
      builder: (context, constraints) {
        final vw = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final vh = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : MediaQuery.sizeOf(context).height;

        final defaultPos = Offset(
          (vw - size - 18).clamp(8.0, math.max(8.0, vw - size - 8.0)),
          (vh * 0.5 - half).clamp(56.0, math.max(56.0, vh - size - 16.0)),
        );
        final rawPos = _position ?? defaultPos;
        final clamped = Offset(
          rawPos.dx.clamp(8.0, math.max(8.0, vw - size - 8.0)),
          rawPos.dy.clamp(48.0, math.max(48.0, vh - size - 12.0)),
        );

        final activeTool = widget.tools.firstWhere(
          (t) => t.id == widget.activeToolId,
          orElse: () => widget.tools.first,
        );

        return Stack(
          children: [
            Positioned(
              left: clamped.dx,
              top: clamped.dy,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (details) {
                  final next = clamped + details.delta;
                  setState(() {
                    _position = Offset(
                      next.dx.clamp(8.0, math.max(8.0, vw - size - 8.0)),
                      next.dy.clamp(48.0, math.max(48.0, vh - size - 12.0)),
                    );
                  });
                },
                child: ClipOval(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                    child: Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: widget.isDark
                            ? RadialGradient(
                                colors: [
                                  const Color(0xFF1E2232).withValues(alpha: 0.84),
                                  const Color(0xFF0E1019).withValues(alpha: 0.78),
                                ],
                              )
                            : RadialGradient(
                                colors: [
                                  Colors.white.withValues(alpha: 0.90),
                                  const Color(0xFFE9EFF6).withValues(alpha: 0.82),
                                ],
                              ),
                        border: Border.all(
                          color: widget.isDark
                              ? Colors.white.withValues(alpha: 0.16)
                              : const Color(0xFF0F172A).withValues(alpha: 0.10),
                          width: 1.0,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black
                                .withValues(alpha: widget.isDark ? 0.45 : 0.16),
                            blurRadius: 24,
                            spreadRadius: -2,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Subtle concentric separator ring between color & tool rings
                          Container(
                            width: size * 0.56,
                            height: size * 0.56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: widget.isDark
                                    ? Colors.white.withValues(alpha: 0.09)
                                    : const Color(0xFF0F172A)
                                        .withValues(alpha: 0.08),
                                width: 1.0,
                              ),
                            ),
                          ),

                          // Outer ring: circular color swatches
                          for (int i = 0; i < totalOuterSlots; i++)
                            Builder(
                              builder: (_) {
                                final angle = -math.pi / 2 +
                                    (2 * math.pi * i) / totalOuterSlots;
                                final cx =
                                    half + outerRadius * math.cos(angle);
                                final cy =
                                    half + outerRadius * math.sin(angle);
                                final isCustom = i == widget.colors.length;
                                if (isCustom) {
                                  return Positioned(
                                    left: cx - swatchSize / 2,
                                    top: cy - swatchSize / 2,
                                    child: Tooltip(
                                      message: 'More Colors & Size',
                                      child: GestureDetector(
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          widget.onCustomColorTap();
                                        },
                                        child: Container(
                                          width: swatchSize,
                                          height: swatchSize,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: const SweepGradient(
                                              colors: [
                                                Color(0xFFEF4444),
                                                Color(0xFFF59E0B),
                                                Color(0xFF10B981),
                                                Color(0xFF06B6D4),
                                                Color(0xFF6366F1),
                                                Color(0xFFEC4899),
                                                Color(0xFFEF4444),
                                              ],
                                            ),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.7),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.add,
                                            size: 13,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }

                                final color = widget.colors[i];
                                final isActive = widget.activeColor.toARGB32() ==
                                    color.toARGB32();
                                final dim = isActive ? swatchSize + 5 : swatchSize;
                                return Positioned(
                                  left: cx - dim / 2,
                                  top: cy - dim / 2,
                                  child: GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      widget.onSelectColor(color);
                                    },
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 140),
                                      width: dim,
                                      height: dim,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: color,
                                        border: Border.all(
                                          color: isActive
                                              ? (widget.isDark
                                                  ? Colors.white
                                                  : widget.accentColor)
                                              : Colors.white
                                                  .withValues(alpha: 0.25),
                                          width: isActive ? 2.4 : 1.0,
                                        ),
                                        boxShadow: isActive
                                            ? [
                                                BoxShadow(
                                                  color: color.withValues(
                                                    alpha: 0.55,
                                                  ),
                                                  blurRadius: 8,
                                                ),
                                              ]
                                            : null,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),

                          // Inner ring: quick tool buttons
                          for (int i = 0; i < toolSlotCount; i++)
                            Builder(
                              builder: (_) {
                                final tool = widget.tools[i];
                                final isActive = tool.id == widget.activeToolId;
                                final angle = -math.pi / 2 +
                                    (2 * math.pi * i) / toolSlotCount;
                                final cx =
                                    half + innerRadius * math.cos(angle);
                                final cy =
                                    half + innerRadius * math.sin(angle);
                                return Positioned(
                                  left: cx - 18,
                                  top: cy - 18,
                                  child: Tooltip(
                                    message: tool.label,
                                    child: GestureDetector(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        widget.onSelectTool(tool.id);
                                      },
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 140),
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isActive
                                              ? widget.accentColor
                                                  .withValues(alpha: 0.24)
                                              : Colors.transparent,
                                          border: isActive
                                              ? Border.all(
                                                  color: widget.accentColor
                                                      .withValues(alpha: 0.65),
                                                  width: 1.2,
                                                )
                                              : null,
                                        ),
                                        child: Icon(
                                          tool.icon,
                                          size: 16,
                                          color: isActive
                                              ? widget.accentColor
                                              : (widget.isDark
                                                  ? Colors.white
                                                      .withValues(alpha: 0.80)
                                                  : const Color(0xFF334155)),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),

                          // Center hub: active nib preview (tap to close)
                          Tooltip(
                            message: 'Close Radial Wheel',
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                widget.onClose();
                              },
                              child: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: widget.isDark
                                      ? const Color(0xFF0F121D)
                                      : Colors.white,
                                  border: Border.all(
                                    color: widget.activeColor
                                        .withValues(alpha: 0.85),
                                    width: 2.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: widget.activeColor
                                          .withValues(alpha: 0.35),
                                      blurRadius: 10,
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Icon(
                                    activeTool.icon,
                                    size: 15,
                                    color: widget.activeColor,
                                  ),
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
          ],
        );
      },
    );
  }
}
