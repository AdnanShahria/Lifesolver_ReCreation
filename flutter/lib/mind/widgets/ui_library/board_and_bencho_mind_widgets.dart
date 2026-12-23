part of '../mind_ui_library.dart';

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

