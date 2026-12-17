import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';

class FinanceTabMeta {
  final FinanceTab tab;
  final String label;
  final String shortLabel;
  final IconData icon;
  final Color lightAccent;
  final Color darkAccent;
  final Color lightPillBg;
  final Color darkPillBg;

  const FinanceTabMeta({
    required this.tab,
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.lightAccent,
    required this.darkAccent,
    required this.lightPillBg,
    required this.darkPillBg,
  });

  static const List<FinanceTabMeta> all = [
    FinanceTabMeta(
      tab: FinanceTab.overview,
      label: 'Overview',
      shortLabel: 'Overview',
      icon: LucideIcons.sparkles,
      lightAccent: Color(0xFF0369A1),
      darkAccent: Color(0xFF7DD3FC),
      lightPillBg: Color(0x240EA5E9),
      darkPillBg: Color(0x2E38BDF8),
    ),
    FinanceTabMeta(
      tab: FinanceTab.ledger,
      label: 'Activity',
      shortLabel: 'Activity',
      icon: LucideIcons.wallet,
      lightAccent: Color(0xFF047857),
      darkAccent: Color(0xFF6EE7B7),
      lightPillBg: Color(0x2410B981),
      darkPillBg: Color(0x2E34D399),
    ),
    FinanceTabMeta(
      tab: FinanceTab.budgets,
      label: 'Budget',
      shortLabel: 'Budget',
      icon: LucideIcons.target,
      lightAccent: Color(0xFFB45309),
      darkAccent: Color(0xFFFCD34D),
      lightPillBg: Color(0x24F59E0B),
      darkPillBg: Color(0x2EFBBF24),
    ),
    FinanceTabMeta(
      tab: FinanceTab.savings,
      label: 'Pots',
      shortLabel: 'Pots',
      icon: LucideIcons.piggyBank,
      lightAccent: Color(0xFF0F766E),
      darkAccent: Color(0xFF5EEAD4),
      lightPillBg: Color(0x2414B8A6),
      darkPillBg: Color(0x2E2DD4BF),
    ),
    FinanceTabMeta(
      tab: FinanceTab.bills,
      label: 'Bills',
      shortLabel: 'Bills',
      icon: LucideIcons.creditCard,
      lightAccent: Color(0xFFBE123C),
      darkAccent: Color(0xFFFDA4AF),
      lightPillBg: Color(0x24F43F5E),
      darkPillBg: Color(0x2EFB7185),
    ),
    FinanceTabMeta(
      tab: FinanceTab.analytics,
      label: 'Analytics',
      shortLabel: 'Analytics',
      icon: LucideIcons.barChart3,
      lightAccent: Color(0xFF6D28D9),
      darkAccent: Color(0xFFC4B5FD),
      lightPillBg: Color(0x248B5CF6),
      darkPillBg: Color(0x2EA78BFA),
    ),
    FinanceTabMeta(
      tab: FinanceTab.categories,
      label: 'Categories',
      shortLabel: 'Categories',
      icon: LucideIcons.tags,
      lightAccent: Color(0xFFA21CAF),
      darkAccent: Color(0xFFF0ABFC),
      lightPillBg: Color(0x24D946EF),
      darkPillBg: Color(0x2EE879F9),
    ),
    FinanceTabMeta(
      tab: FinanceTab.wallets,
      label: 'Wallets',
      shortLabel: 'Wallets',
      icon: LucideIcons.walletCards,
      lightAccent: Color(0xFF1D4ED8),
      darkAccent: Color(0xFF93C5FD),
      lightPillBg: Color(0x243B82F6),
      darkPillBg: Color(0x2E60A5FA),
    ),
    FinanceTabMeta(
      tab: FinanceTab.loans,
      label: 'Loans',
      shortLabel: 'Loans',
      icon: LucideIcons.handCoins,
      lightAccent: Color(0xFF4338CA),
      darkAccent: Color(0xFFA5B4FC),
      lightPillBg: Color(0x246366F1),
      darkPillBg: Color(0x2E818CF8),
    ),
  ];

  static FinanceTabMeta forTab(FinanceTab tab) =>
      all.firstWhere((e) => e.tab == tab, orElse: () => all.first);
}

/// Exact port of Web `FinanceTopNav.tsx` sticky single-row sliding glass pill rail.
class FinanceTopNav extends StatefulWidget {
  final FinanceTab activeTab;
  final ValueChanged<FinanceTab> onSelectTab;
  final int overdueBillsCount;
  final int activeLoansCount;

  const FinanceTopNav({
    super.key,
    required this.activeTab,
    required this.onSelectTab,
    this.overdueBillsCount = 0,
    this.activeLoansCount = 0,
  });

  @override
  State<FinanceTopNav> createState() => _FinanceTopNavState();
}

class _FinanceTopNavState extends State<FinanceTopNav> {
  final ScrollController _scrollController = ScrollController();
  final Map<FinanceTab, GlobalKey> _tabKeys = {
    for (final m in FinanceTabMeta.all) m.tab: GlobalKey(),
  };

  @override
  void didUpdateWidget(covariant FinanceTopNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeTab != widget.activeTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollActiveIntoView());
    }
  }

  void _scrollActiveIntoView() {
    final key = _tabKeys[widget.activeTab];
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

    return ClipRRect(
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
              children: FinanceTabMeta.all.map((meta) {
                final isActive = widget.activeTab == meta.tab;
                final activeColor = c.isDark ? meta.darkAccent : meta.lightAccent;
                final activeBg = c.isDark ? meta.darkPillBg : meta.lightPillBg;

                int? badge;
                if (meta.tab == FinanceTab.bills && widget.overdueBillsCount > 0) {
                  badge = widget.overdueBillsCount;
                } else if (meta.tab == FinanceTab.loans && widget.activeLoansCount > 0) {
                  badge = widget.activeLoansCount;
                }

                return GestureDetector(
                  key: _tabKeys[meta.tab],
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.onSelectTab(meta.tab);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: const Cubic(0.16, 1, 0.3, 1),
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    margin: const EdgeInsets.only(right: 3),
                    decoration: BoxDecoration(
                      color: isActive ? activeBg : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: isActive
                            ? activeColor.withValues(alpha: 0.35)
                            : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedFinanceTabIcon(
                          icon: meta.icon,
                          size: 14,
                          color: isActive ? activeColor : c.textSecondary,
                          isActive: isActive,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          meta.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isActive ? activeColor : c.textSecondary,
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: meta.tab == FinanceTab.bills
                                  ? c.roseSoft
                                  : c.bgSecondary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '$badge',
                              style: FinanceTypography.mono(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: meta.tab == FinanceTab.bills
                                    ? c.rose
                                    : c.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

/// Spring micro-animated icon for Finance top & bottom tab bars (#3).
class AnimatedFinanceTabIcon extends StatefulWidget {
  final IconData icon;
  final double size;
  final Color color;
  final bool isActive;

  const AnimatedFinanceTabIcon({
    super.key,
    required this.icon,
    required this.size,
    required this.color,
    required this.isActive,
  });

  @override
  State<AnimatedFinanceTabIcon> createState() => _AnimatedFinanceTabIconState();
}

class _AnimatedFinanceTabIconState extends State<AnimatedFinanceTabIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _tilt;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.82).chain(CurveTween(curve: Curves.easeOut)),
        weight: 28,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.82, end: 1.18).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.18, end: 1.0).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 30,
      ),
    ]).animate(_ctrl);
    _tilt = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -0.09).chain(CurveTween(curve: Curves.easeOut)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -0.09, end: 0.04).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.04, end: 0.0).chain(CurveTween(curve: Curves.easeOut)),
        weight: 30,
      ),
    ]).animate(_ctrl);
  }

  @override
  void didUpdateWidget(covariant AnimatedFinanceTabIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (!reduceMotion) {
        _ctrl.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        return Transform.rotate(
          angle: _tilt.value,
          child: Transform.scale(
            scale: _scale.value,
            child: child,
          ),
        );
      },
      child: Icon(widget.icon, size: widget.size, color: widget.color),
    );
  }
}
