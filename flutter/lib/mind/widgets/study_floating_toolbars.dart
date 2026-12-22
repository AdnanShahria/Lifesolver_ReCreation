import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// True frosted glassmorphic surface tuned to look crisp & translucent even
/// over bright white PDF pages as well as dark Cyber-Noir studio surrounds.
class GlassmorphicToolbarSurface extends StatelessWidget {
  const GlassmorphicToolbarSurface({
    super.key,
    required this.child,
    required this.isDark,
    this.borderRadius = 24,
    this.padding = const EdgeInsets.all(6),
    this.blurSigma = 24,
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
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFF1E2230).withValues(alpha: 0.50),
                      const Color(0xFF0E1018).withValues(alpha: 0.36),
                    ],
                  )
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.58),
                      const Color(0xFFE2E8F0).withValues(alpha: 0.34),
                    ],
                  ),
            border: Border.all(
              color: accentBorderColor ??
                  (isDark
                      ? Colors.white.withValues(alpha: 0.24)
                      : Colors.white.withValues(alpha: 0.78)),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.36)
                    : const Color(0x1F0F172A),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
              if (!isDark)
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 6,
                  offset: const Offset(0, 1),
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
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: accentColor.withValues(alpha: 0.75),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: 4,
                  bottom: 4,
                  child: Icon(
                    icon,
                    size: 9,
                    color: isDark ? Colors.white70 : Colors.black54,
                  ),
                ),
              ],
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
