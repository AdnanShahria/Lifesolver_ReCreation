import 'package:flutter/material.dart';

/// Responsive multi-column card grid powered by [LayoutBuilder] so it reacts
/// to the available workspace pane width (accounting for docked sidebars).
class FinanceResponsiveGrid extends StatelessWidget {
  const FinanceResponsiveGrid({
    super.key,
    required this.children,
    this.spacing = 12,
    this.twoColBreakpoint = 500,
    this.threeColBreakpoint = 820,
    this.allowThreeCols = true,
  });

  final List<Widget> children;
  final double spacing;
  final double twoColBreakpoint;
  final double threeColBreakpoint;
  final bool allowThreeCols;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = allowThreeCols && w >= threeColBreakpoint
            ? 3
            : (w >= twoColBreakpoint ? 2 : 1);
        if (cols == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                children[i],
                if (i < children.length - 1) SizedBox(height: spacing),
              ],
            ],
          );
        }
        final itemW = (w - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: itemW, child: child),
          ],
        );
      },
    );
  }
}
