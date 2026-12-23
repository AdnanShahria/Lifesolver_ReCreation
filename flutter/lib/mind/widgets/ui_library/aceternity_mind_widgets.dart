part of '../mind_ui_library.dart';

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
