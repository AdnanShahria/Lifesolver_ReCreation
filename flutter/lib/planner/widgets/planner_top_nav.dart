import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_top_nav.dart';
import '../models/planner_enums.dart';
import '../models/smart_counts.dart';

class PlannerViewMeta {
  final SmartView view;
  final String label;
  final IconData icon;
  final Color lightAccent;
  final Color darkAccent;
  final Color lightPillBg;
  final Color darkPillBg;

  const PlannerViewMeta({
    required this.view,
    required this.label,
    required this.icon,
    required this.lightAccent,
    required this.darkAccent,
    required this.lightPillBg,
    required this.darkPillBg,
  });

  static const List<PlannerViewMeta> all = [
    PlannerViewMeta(
      view: SmartView.today,
      label: 'Today',
      icon: LucideIcons.sun,
      lightAccent: Color(0xFFB45309),
      darkAccent: Color(0xFFFCD34D),
      lightPillBg: Color(0x24F59E0B),
      darkPillBg: Color(0x2EFBBF24),
    ),
    PlannerViewMeta(
      view: SmartView.inbox,
      label: 'Inbox',
      icon: LucideIcons.inbox,
      lightAccent: Color(0xFF0369A1),
      darkAccent: Color(0xFF7DD3FC),
      lightPillBg: Color(0x240EA5E9),
      darkPillBg: Color(0x2E38BDF8),
    ),
    PlannerViewMeta(
      view: SmartView.tomorrow,
      label: 'Tomorrow',
      icon: LucideIcons.sunrise,
      lightAccent: Color(0xFF0F766E),
      darkAccent: Color(0xFF5EEAD4),
      lightPillBg: Color(0x2414B8A6),
      darkPillBg: Color(0x2E2DD4BF),
    ),
    PlannerViewMeta(
      view: SmartView.next7Days,
      label: '7 Days',
      icon: LucideIcons.calendarDays,
      lightAccent: Color(0xFF6D28D9),
      darkAccent: Color(0xFFC4B5FD),
      lightPillBg: Color(0x248B5CF6),
      darkPillBg: Color(0x2EA78BFA),
    ),
    PlannerViewMeta(
      view: SmartView.all,
      label: 'All',
      icon: LucideIcons.layers,
      lightAccent: Color(0xFF1D4ED8),
      darkAccent: Color(0xFF93C5FD),
      lightPillBg: Color(0x243B82F6),
      darkPillBg: Color(0x2E60A5FA),
    ),
    PlannerViewMeta(
      view: SmartView.matrix,
      label: 'Matrix',
      icon: LucideIcons.layoutGrid,
      lightAccent: Color(0xFF047857),
      darkAccent: Color(0xFF6EE7B7),
      lightPillBg: Color(0x2410B981),
      darkPillBg: Color(0x2E34D399),
    ),
    PlannerViewMeta(
      view: SmartView.completed,
      label: 'Done',
      icon: LucideIcons.checkSquare,
      lightAccent: Color(0xFF047857),
      darkAccent: Color(0xFF6EE7B7),
      lightPillBg: Color(0x2410B981),
      darkPillBg: Color(0x2E34D399),
    ),
    PlannerViewMeta(
      view: SmartView.trash,
      label: 'Trash',
      icon: LucideIcons.trash2,
      lightAccent: Color(0xFFBE123C),
      darkAccent: Color(0xFFFDA4AF),
      lightPillBg: Color(0x24F43F5E),
      darkPillBg: Color(0x2EFB7185),
    ),
  ];
}

/// Sticky frosted glass capsule top navigation rail matching `FinanceTopNav`.
class PlannerTopNav extends StatefulWidget {
  final SmartView activeView;
  final String? selectedListId;
  final String? selectedListName;
  final SmartCounts counts;
  final ValueChanged<SmartView> onSelectView;
  final VoidCallback onClearList;
  final VoidCallback? onQuickAdd;

  const PlannerTopNav({
    super.key,
    required this.activeView,
    required this.selectedListId,
    this.selectedListName,
    required this.counts,
    required this.onSelectView,
    required this.onClearList,
    this.onQuickAdd,
  });

  @override
  State<PlannerTopNav> createState() => _PlannerTopNavState();
}

class _PlannerTopNavState extends State<PlannerTopNav> {
  final ScrollController _scrollController = ScrollController();
  final Map<SmartView, GlobalKey> _tabKeys = {
    for (final m in PlannerViewMeta.all) m.view: GlobalKey(),
  };

  @override
  void didUpdateWidget(covariant PlannerTopNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeView != widget.activeView &&
        widget.selectedListId == null) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _scrollActiveIntoView());
    }
  }

  void _scrollActiveIntoView() {
    final key = _tabKeys[widget.activeView];
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.5,
        duration: const Duration(milliseconds: 260),
        curve: const Cubic(0.16, 1, 0.3, 1),
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);

    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                height: 42,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: c.glassPillBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: c.isDark
                        ? c.glassCardBorder
                        : Colors.white.withValues(alpha: 0.75),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: c.isDark
                          ? Colors.black.withValues(alpha: 0.55)
                          : const Color(0x1A0F172A),
                      blurRadius: 24,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      if (widget.selectedListId != null &&
                          widget.selectedListName != null)
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            widget.onClearList();
                          },
                          child: Container(
                            height: 32,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 12),
                            margin: const EdgeInsets.only(right: 4),
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: c.accent.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.folderKanban,
                                  size: 13,
                                  color: c.accent,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  widget.selectedListName!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: c.accent,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Icon(
                                  LucideIcons.x,
                                  size: 12,
                                  color: c.accent,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ...PlannerViewMeta.all.map((meta) {
                        final isActive = widget.selectedListId == null &&
                            widget.activeView == meta.view;
                        final activeColor =
                            c.isDark ? meta.darkAccent : meta.lightAccent;
                        final activeBg =
                            c.isDark ? meta.darkPillBg : meta.lightPillBg;
                        final count = widget.counts.countForView(meta.view);

                        return GestureDetector(
                          key: _tabKeys[meta.view],
                          onTap: () {
                            HapticFeedback.selectionClick();
                            widget.onSelectView(meta.view);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: const Cubic(0.16, 1, 0.3, 1),
                            height: 34,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 12),
                            margin: const EdgeInsets.only(right: 4),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? activeBg
                                  : activeColor.withValues(
                                      alpha: c.isDark ? 0.08 : 0.05,
                                    ),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isActive
                                    ? activeColor.withValues(alpha: 0.55)
                                    : activeColor.withValues(
                                        alpha: c.isDark ? 0.22 : 0.14,
                                      ),
                                width: isActive ? 1.2 : 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedFinanceTabIcon(
                                  icon: meta.icon,
                                  size: 14,
                                  color: isActive
                                      ? activeColor
                                      : activeColor.withValues(alpha: 0.88),
                                  isActive: isActive,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  meta.label,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isActive
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isActive
                                        ? activeColor
                                        : c.textPrimary.withValues(alpha: 0.86),
                                  ),
                                ),
                                if (count > 0 &&
                                    meta.view != SmartView.completed) ...[
                                  const SizedBox(width: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: meta.view == SmartView.trash
                                          ? c.roseSoft
                                          : isActive
                                              ? activeColor.withValues(alpha: 0.18)
                                              : c.bgSecondary,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '$count',
                                      style: FinanceTypography.mono(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: meta.view == SmartView.trash
                                            ? c.rose
                                            : isActive
                                                ? activeColor
                                                : c.textPrimary.withValues(alpha: 0.85),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
