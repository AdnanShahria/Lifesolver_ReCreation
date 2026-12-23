part of '../planner_library_primitives.dart';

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

