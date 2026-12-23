part of '../planner_library_primitives.dart';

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
