part of '../mind_ui_library.dart';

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
