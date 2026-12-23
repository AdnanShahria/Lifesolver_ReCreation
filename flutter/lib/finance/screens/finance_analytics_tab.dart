import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/finance_analytics.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import '../widgets/finance_ui_primitives.dart';

class _DonutSliceData {
  final String category;
  final double amount;
  final double percent;
  final Color color;
  final LinearGradient gradient;
  final double startAngle;
  final double sweepAngle;

  const _DonutSliceData({
    required this.category,
    required this.amount,
    required this.percent,
    required this.color,
    required this.gradient,
    required this.startAngle,
    required this.sweepAngle,
  });
}

/// 1-to-1 port of Web `FinanceAnalytics.tsx` for mobile Finance.
class FinanceAnalyticsTab extends ConsumerStatefulWidget {
  const FinanceAnalyticsTab({super.key});

  @override
  ConsumerState<FinanceAnalyticsTab> createState() =>
      _FinanceAnalyticsTabState();
}

class _FinanceAnalyticsTabState extends ConsumerState<FinanceAnalyticsTab> {
  static const List<Color> _sliceColors = [
    Color(0xFF6366F1), // Indigo
    Color(0xFF06B6D4), // Cyan
    Color(0xFF10B981), // Emerald
    Color(0xFF8B5CF6), // Violet
    Color(0xFFF59E0B), // Amber
    Color(0xFF0EA5E9), // Sky
    Color(0xFF14B8A6), // Teal
    Color(0xFFF43F5E), // Rose
    Color(0xFF3B82F6), // Blue
    Color(0xFF64748B), // Slate
  ];

  static Color _resolveCategoryColor(
    String categoryName,
    int index,
    Set<int> usedArgb,
  ) {
    final styleColor = FinanceCategoryUtils.getCategoryStyle(categoryName).color;
    final argb = styleColor.toARGB32();
    const neutralGrayArgb = 0xFFA1A1AA;
    if (argb != neutralGrayArgb && !usedArgb.contains(argb)) {
      usedArgb.add(argb);
      return styleColor;
    }
    for (final candidate in _sliceColors) {
      if (!usedArgb.contains(candidate.toARGB32())) {
        usedArgb.add(candidate.toARGB32());
        return candidate;
      }
    }
    return _sliceColors[index % _sliceColors.length];
  }

  String _periodMode = 'month'; // 'month' | 'year' | 'all'
  String _selectedPeriod = DateFormat('MMM yyyy').format(DateTime.now());
  String _categoryView = 'top5'; // 'top3' | 'top5' | 'all'
  bool _isCategoriesOpen = true;
  int? _activeSliceIndex;
  int? _selectedBarIndex;

  List<String> _buildPeriods(String mode) {
    final now = DateTime.now();
    if (mode == 'year') {
      return [
        '${now.year - 2}',
        '${now.year - 1}',
        '${now.year}',
      ];
    }
    if (mode == 'all') {
      return const ['All Time'];
    }
    return [
      for (int i = -4; i <= 1; i++)
        DateFormat('MMM yyyy').format(DateTime(now.year, now.month + i, 1)),
    ];
  }

  void _handleModeChange(String nextMode) {
    final now = DateTime.now();
    setState(() {
      _periodMode = nextMode;
      if (nextMode == 'month') {
        _selectedPeriod = DateFormat('MMM yyyy').format(now);
      } else if (nextMode == 'year') {
        _selectedPeriod = '${now.year}';
      } else {
        _selectedPeriod = 'All Time';
      }
    });
  }

  void _handleDonutTap(
    TapUpDetails details,
    Size chartSize,
    List<_DonutSliceData> slices,
  ) {
    final center = Offset(chartSize.width / 2, chartSize.height / 2);
    final dx = details.localPosition.dx - center.dx;
    final dy = details.localPosition.dy - center.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    final outerR = chartSize.shortestSide / 2;
    final innerR = outerR - 30;
    if (dist < innerR * 0.7 || dist > outerR * 1.05) {
      setState(() => _activeSliceIndex = null);
      return;
    }

    // Angle relative to -pi/2 (12 o'clock) clockwise in [0, 2*pi)
    double angle = math.atan2(dy, dx) + math.pi / 2;
    if (angle < 0) angle += 2 * math.pi;

    for (int i = 0; i < slices.length; i++) {
      final s = slices[i];
      final relStart = s.startAngle + math.pi / 2;
      if (angle >= relStart && angle <= relStart + s.sweepAngle) {
        setState(() {
          _activeSliceIndex = _activeSliceIndex == i ? null : i;
        });
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final currency = ref.watch(financeCurrencyProvider);
    ref.watch(financeMetaVersionProvider);
    final analyticsAsync = ref.watch(financeAnalyticsProvider);
    final analytics = analyticsAsync.valueOrNull;
    final isLoading = analyticsAsync.isLoading && analytics == null;
    final mom = analytics?.monthOverMonth ?? const MonthOverMonth();
    final cashflow = analytics?.cashflowHistory ?? const <CashflowPoint>[];

    final periods = _buildPeriods(_periodMode);
    final activePeriod = periods.contains(_selectedPeriod)
        ? _selectedPeriod
        : (_periodMode == 'month' && periods.length >= 2
            ? periods[periods.length - 2]
            : periods.last);
    final activePeriodIndex = periods.indexOf(activePeriod);

    final categories = analytics?.topCategories ?? const <CategorySpend>[];
    final rankedCategories = [...categories]
      ..sort((a, b) => b.currentAmount.compareTo(a.currentAmount));

    final double totalSpend = categories.fold<double>(
      0.0,
      (sum, item) => sum + item.currentAmount,
    );

    double currentAngle = -math.pi / 2;
    final donutSlices = <_DonutSliceData>[];
    final usedSliceArgb = <int>{};
    for (int i = 0; i < rankedCategories.length; i++) {
      final cat = rankedCategories[i];
      final double pct =
          totalSpend > 0 ? (cat.currentAmount / totalSpend) * 100.0 : 0.0;
      final double sweep = (pct / 100.0) * 2 * math.pi;
      final baseColor = _resolveCategoryColor(cat.category, i, usedSliceArgb);
      final gradient = FinanceCategoryUtils.dynamicGradient(baseColor);
      donutSlices.add(
        _DonutSliceData(
          category: cat.category,
          amount: cat.currentAmount,
          percent: double.parse(pct.toStringAsFixed(1)),
          color: baseColor,
          gradient: gradient,
          startAngle: currentAngle,
          sweepAngle: sweep,
        ),
      );
      currentAngle += sweep;
    }

    final int limit = _categoryView == 'top3'
        ? 3
        : (_categoryView == 'top5' ? 5 : rankedCategories.length);
    final rankedItems = rankedCategories.take(limit).toList();

    final _DonutSliceData? activeCategory =
        (_activeSliceIndex != null && _activeSliceIndex! < donutSlices.length)
            ? donutSlices[_activeSliceIndex!]
            : null;
    final String categoryCountLabel = donutSlices.length == 1
        ? '1 category'
        : '${donutSlices.length} categories';

    final double cashflowInflow =
        cashflow.fold<double>(0.0, (s, p) => s + p.income);
    final double cashflowOutflow =
        cashflow.fold<double>(0.0, (s, p) => s + p.expense);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Unified Period Bar: Month | Year | All + < activePeriod > ──
        FinanceGlassCard(
          borderRadius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 168,
                child: BoardSegmentedControl<String>(
                  value: _periodMode,
                  height: 32,
                  items: const [
                    (value: 'month', label: 'Month', icon: null, activeColor: null),
                    (value: 'year', label: 'Year', icon: null, activeColor: null),
                    (value: 'all', label: 'All', icon: null, activeColor: null),
                  ],
                  onChanged: _handleModeChange,
                ),
              ),
              const Spacer(),
              Container(
                height: 32,
                decoration: BoxDecoration(
                  color: c.bgPrimary,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.borderButton),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TdPressable(
                      onTap: activePeriodIndex > 0
                          ? () => setState(
                                () => _selectedPeriod = periods[activePeriodIndex - 1],
                              )
                          : null,
                      child: Opacity(
                        opacity: activePeriodIndex > 0 ? 1.0 : 0.35,
                        child: SizedBox(
                          width: 28,
                          height: 32,
                          child: Center(
                            child: Icon(
                              LucideIcons.chevronLeft,
                              size: 15,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    VerticalDivider(width: 1, color: c.separator),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        activePeriod,
                        style: FinanceTypography.mono(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    VerticalDivider(width: 1, color: c.separator),
                    TdPressable(
                      onTap: activePeriodIndex < periods.length - 1
                          ? () => setState(
                                () => _selectedPeriod = periods[activePeriodIndex + 1],
                              )
                          : null,
                      child: Opacity(
                        opacity: activePeriodIndex < periods.length - 1 ? 1.0 : 0.35,
                        child: SizedBox(
                          width: 28,
                          height: 32,
                          child: Center(
                            child: Icon(
                              LucideIcons.chevronRight,
                              size: 15,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ── 3-Col Velocity Strip: Income | Burn | Saved ──
        SpotlightCard(
          spotlightColor: c.accent.withValues(alpha: 0.14),
          borderRadius: 24,
          tintGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              c.emerald.withValues(alpha: 0.04),
              Colors.transparent,
              c.accent.withValues(alpha: 0.04),
            ],
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                _VelocityMetricCell(
                  icon: LucideIcons.arrowDownLeft,
                  iconColor: c.emerald,
                  label: 'Income',
                  value: formatFinanceCurrency(mom.currentIncome, currency),
                  valueColor: c.textPrimary,
                  badge:
                      '${mom.incomeChangePercent >= 0 ? '+' : ''}${mom.incomeChangePercent.toStringAsFixed(0)}%',
                  badgeColor: c.emerald,
                ),
                VerticalDivider(width: 1, color: c.separator),
                _VelocityMetricCell(
                  icon: LucideIcons.arrowUpRight,
                  iconColor: c.rose,
                  label: 'Burn',
                  value: formatFinanceCurrency(mom.currentExpense, currency),
                  valueColor: c.textPrimary,
                  badge:
                      '${mom.expenseChangePercent >= 0 ? '+' : ''}${mom.expenseChangePercent.toStringAsFixed(0)}%',
                  badgeColor: c.rose,
                ),
                VerticalDivider(width: 1, color: c.separator),
                _VelocityMetricCell(
                  icon: LucideIcons.percent,
                  iconColor: c.accent,
                  label: 'Saved',
                  value:
                      '${mom.netSavingsRate % 1 == 0 ? mom.netSavingsRate.toStringAsFixed(0) : mom.netSavingsRate.toStringAsFixed(1)}%',
                  valueColor: c.accent,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // ── Spending Distribution + Top Categories (5/7 split on tablet/desktop) ──
        LayoutBuilder(
          builder: (context, constraints) {
            final spendingCard = FinanceGlassCard(
              borderRadius: 24,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(LucideIcons.pieChart, size: 16, color: c.accent),
                          const SizedBox(width: 8),
                          Text(
                            'Spending Distribution',
                            style: FinanceTypography.display(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: c.separator),
                        ),
                        child: Text(
                          categoryCountLabel,
                          style: FinanceTypography.mono(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: c.textSecondary,
                          ),
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (donutSlices.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: c.bgSecondary,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: c.separator),
                          ),
                          child: Icon(
                            LucideIcons.pieChart,
                            size: 22,
                            color: c.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          isLoading ? 'Loading spending breakdown...' : 'No expenses yet',
                          style: FinanceTypography.display(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isLoading
                              ? 'Fetching your latest transactions.'
                              : 'Add your first expense using the + button to see category insights here.',
                          textAlign: TextAlign.center,
                          style: FinanceTypography.body(
                            fontSize: 12.5,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else if (donutSlices.length <= 2) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Expenses',
                      style: FinanceTypography.body(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: c.textSecondary,
                      ),
                    ),
                    FlipCounter(
                      value: formatFinanceCurrency(totalSpend, currency),
                      style: FinanceTypography.mono(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 12,
                    width: double.infinity,
                    color: c.bgTertiary,
                    child: Row(
                      children: [
                        for (int i = 0; i < donutSlices.length; i++) ...[
                          Expanded(
                            flex: math.max(4, donutSlices[i].percent.round()),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: donutSlices[i].gradient,
                              ),
                            ),
                          ),
                          if (i < donutSlices.length - 1) const SizedBox(width: 2),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: donutSlices
                      .map(
                        (slice) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: c.bgSecondary,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: c.separator),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  gradient: slice.gradient,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                slice.category,
                                style: FinanceTypography.body(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${slice.percent}%',
                                style: FinanceTypography.mono(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
              ] else ...[
                Row(
                  children: [
                    SizedBox(
                      width: 132,
                      height: 132,
                      child: GestureDetector(
                        onTapUp: (details) => _handleDonutTap(
                          details,
                          const Size(132, 132),
                          donutSlices,
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: const Size(132, 132),
                              painter: _InteractiveDonutPainter(
                                slices: donutSlices,
                                activeIndex: _activeSliceIndex,
                                trackColor: c.bgTertiary,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    activeCategory != null
                                        ? activeCategory.category
                                        : 'Total',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: FinanceTypography.body(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    formatFinanceCurrency(
                                      activeCategory != null
                                          ? activeCategory.amount
                                          : totalSpend,
                                      currency,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: FinanceTypography.mono(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                  if (activeCategory != null)
                                    Text(
                                      '${activeCategory.percent}%',
                                      style: FinanceTypography.mono(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: c.accent,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        children: List.generate(
                          math.min(5, donutSlices.length),
                          (i) {
                            final slice = donutSlices[i];
                            final isSelected = _activeSliceIndex == i;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: TdPressable(
                                onTap: () => setState(() {
                                  _activeSliceIndex = isSelected ? null : i;
                                }),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? c.accentSoft
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          gradient: slice.gradient,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          slice.category,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: FinanceTypography.body(
                                            fontSize: 12,
                                            fontWeight: isSelected
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                            color: isSelected
                                                ? c.textPrimary
                                                : c.textSecondary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${slice.percent}%',
                                        style: FinanceTypography.mono(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: c.textTertiary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );

        final topCategoriesCard = FinanceGlassCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TdPressable(
                    onTap: () =>
                        setState(() => _isCategoriesOpen = !_isCategoriesOpen),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Top Categories',
                          style: FinanceTypography.display(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          _isCategoriesOpen
                              ? LucideIcons.chevronUp
                              : LucideIcons.chevronDown,
                          size: 16,
                          color: c.textTertiary,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: c.bgSecondary,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.borderButton),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _categoryView,
                        isDense: true,
                        dropdownColor: c.bgFull,
                        icon: Icon(
                          LucideIcons.chevronDown,
                          size: 14,
                          color: c.textSecondary,
                        ),
                        style: FinanceTypography.body(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                        items: [
                          const DropdownMenuItem(value: 'top3', child: Text('Top 3')),
                          const DropdownMenuItem(value: 'top5', child: Text('Top 5')),
                          DropdownMenuItem(
                            value: 'all',
                            child: Text('All (${rankedCategories.length})'),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _categoryView = val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
              TdSectionCollapse(
                expanded: _isCategoriesOpen,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: rankedItems.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: Text(
                              isLoading
                                  ? 'Loading categories...'
                                  : 'No spending categories to rank yet. Add your first expense to get started.',
                              textAlign: TextAlign.center,
                              style: FinanceTypography.body(
                                fontSize: 12.5,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                        )
                      : Column(
                    children: List.generate(rankedItems.length, (index) {
                      final cat = rankedItems[index];
                      final double pct = totalSpend > 0
                          ? (cat.currentAmount / totalSpend) * 100.0
                          : 0.0;
                      final slice = index < donutSlices.length ? donutSlices[index] : null;
                      final style = FinanceCategoryUtils.getCategoryStyle(cat.category);
                      final Color color = slice?.color ?? style.color;
                      final LinearGradient barGradient =
                          slice?.gradient ?? FinanceCategoryUtils.dynamicGradient(color);
                      final bool isActive = _activeSliceIndex == index;

                      return Column(
                        children: [
                          if (index > 0) Divider(height: 16, color: c.separator),
                          TdPressable(
                            onTap: () => setState(() {
                              _activeSliceIndex = isActive ? null : index;
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isActive
                                    ? c.accent.withValues(alpha: 0.06)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          color: c.isDark ? style.darkBg : style.lightBg,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: style.borderColor),
                                        ),
                                        child: Icon(
                                          style.icon,
                                          size: 15,
                                          color: style.color,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              cat.category,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: FinanceTypography.body(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w500,
                                                color: c.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 1),
                                            Wrap(
                                              spacing: 8,
                                              children: [
                                                Text(
                                                  '${pct.toStringAsFixed(1)}%',
                                                  style: FinanceTypography.mono(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w500,
                                                    color: c.textTertiary,
                                                  ),
                                                ),
                                                if (cat.changePercent != 0)
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 1.5,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: cat.changePercent <= 0
                                                          ? c.emeraldSoft
                                                          : c.bgTertiary,
                                                      borderRadius: BorderRadius.circular(999),
                                                    ),
                                                    child: Text(
                                                      '${cat.changePercent >= 0 ? '+' : ''}${cat.changePercent.toStringAsFixed(1)}% vs last mo',
                                                      style: FinanceTypography.mono(
                                                        fontSize: 10.5,
                                                        fontWeight: FontWeight.w500,
                                                        color: cat.changePercent <= 0
                                                            ? c.emerald
                                                            : c.textSecondary,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        formatFinanceCurrency(
                                          cat.currentAmount,
                                          currency,
                                        ),
                                        style: FinanceTypography.mono(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: Container(
                                      height: 6,
                                      width: double.infinity,
                                      color: c.bgTertiary,
                                      child: FractionallySizedBox(
                                        alignment: Alignment.centerLeft,
                                        widthFactor:
                                            (pct.clamp(3.0, 100.0)) / 100.0,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            gradient: barGradient,
                                            borderRadius: BorderRadius.circular(999),
                                            boxShadow: [
                                              BoxShadow(
                                                color: color.withValues(alpha: c.isDark ? 0.28 : 0.18),
                                                blurRadius: 6,
                                                offset: const Offset(0, 1),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
            ],
          ),
        );

        if (constraints.maxWidth >= 640) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: spendingCard),
              const SizedBox(width: 14),
              Expanded(flex: 7, child: topCategoriesCard),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            spendingCard,
            const SizedBox(height: 14),
            topCategoriesCard,
          ],
        );
      },
    ),
        const SizedBox(height: 14),

        // ── Monthly Cashflow Grouped Bar Chart ──
        FinanceGlassCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.barChart3, size: 16, color: c.accent),
                  const SizedBox(width: 8),
                  Text(
                    'Monthly Cashflow',
                    style: FinanceTypography.display(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: c.emeraldSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'In ${formatFinanceCurrency(cashflowInflow, currency)}',
                      style: FinanceTypography.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: c.emerald,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: c.roseSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Out ${formatFinanceCurrency(cashflowOutflow, currency)}',
                      style: FinanceTypography.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: c.rose,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF34D399), Color(0xFF059669)],
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Inflow',
                        style: FinanceTypography.body(
                          fontSize: 11.5,
                          color: c.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFFFB7185), Color(0xFFE11D48)],
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Outflow',
                        style: FinanceTypography.body(
                          fontSize: 11.5,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 215,
                width: double.infinity,
                child: isLoading
                    ? Center(
                        child: Text(
                          'Loading timeline...',
                          style: FinanceTypography.body(
                            fontSize: 13,
                            color: c.textSecondary,
                          ),
                        ),
                      )
                    : cashflow.isEmpty
                        ? Center(
                            child: Text(
                              'No historical entries found for the past 6 months.',
                              textAlign: TextAlign.center,
                              style: FinanceTypography.body(
                                fontSize: 13,
                                color: c.textSecondary,
                              ),
                            ),
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final chartW = constraints.maxWidth;
                              const leftPad = 36.0;
                              const rightPad = 8.0;
                              final plotW = math.max(1.0, chartW - leftPad - rightPad);

                              return Stack(
                                children: [
                                  GestureDetector(
                                    onTapUp: (details) {
                                      final x = details.localPosition.dx - leftPad;
                                      if (x < 0 || x > plotW) {
                                        setState(() => _selectedBarIndex = null);
                                        return;
                                      }
                                      final groupW = plotW / cashflow.length;
                                      final idx = (x / groupW).floor().clamp(
                                            0,
                                            cashflow.length - 1,
                                          );
                                      setState(() {
                                        _selectedBarIndex =
                                            _selectedBarIndex == idx ? null : idx;
                                      });
                                    },
                                    child: CustomPaint(
                                      size: Size(chartW, 215),
                                      painter: _MonthlyCashflowPainter(
                                        points: cashflow,
                                        selectedIndex: _selectedBarIndex,
                                        gridColor: c.separator,
                                        labelColor: c.textSecondary,
                                        highlightBg: c.bgSecondary.withValues(alpha: 0.7),
                                      ),
                                    ),
                                  ),
                                  if (_selectedBarIndex != null &&
                                      _selectedBarIndex! < cashflow.length)
                                    Positioned(
                                      top: 4,
                                      right: 8,
                                      child: _CashflowTooltipCard(
                                        point: cashflow[_selectedBarIndex!],
                                        currency: currency,
                                        onClose: () =>
                                            setState(() => _selectedBarIndex = null),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VelocityMetricCell extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color valueColor;
  final String? badge;
  final Color? badgeColor;

  const _VelocityMetricCell({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.valueColor,
    this.badge,
    this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 12, color: iconColor),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FinanceTypography.body(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: c.textSecondary,
                    ),
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 3),
                  Text(
                    badge!,
                    style: FinanceTypography.mono(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: badgeColor ?? c.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 5),
            FlipCounter(
              value: value,
              style: FinanceTypography.mono(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: valueColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InteractiveDonutPainter extends CustomPainter {
  final List<_DonutSliceData> slices;
  final int? activeIndex;
  final Color trackColor;

  const _InteractiveDonutPainter({
    required this.slices,
    required this.activeIndex,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) - 14;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 15;
    canvas.drawCircle(center, radius, trackPaint);

    final gapRad = slices.length > 1 ? 0.025 : 0.0;

    for (int i = 0; i < slices.length; i++) {
      final slice = slices[i];
      if (slice.sweepAngle <= 0) continue;
      final isActive = activeIndex == i;
      final isDimmed = activeIndex != null && !isActive;
      final alpha = isDimmed ? 0.36 : 1.0;

      final drawSweep = slice.sweepAngle > gapRad * 2
          ? slice.sweepAngle - gapRad
          : slice.sweepAngle;
      final drawStart = slice.sweepAngle > gapRad * 2
          ? slice.startAngle + gapRad / 2
          : slice.startAngle;

      final gradColors = slice.gradient.colors
          .map((col) => col.withValues(alpha: alpha))
          .toList();

      final shader = SweepGradient(
        startAngle: 0.0,
        endAngle: math.max(0.02, drawSweep),
        colors: gradColors,
        transform: GradientRotation(drawStart),
      ).createShader(rect);

      if (isActive) {
        final glowPaint = Paint()
          ..color = slice.color.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 22.0
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
        canvas.drawArc(rect, drawStart, drawSweep, false, glowPaint);
      }

      final paint = Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = isActive ? 19.0 : 15.0
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        rect,
        drawStart,
        drawSweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_InteractiveDonutPainter old) =>
      old.slices != slices ||
      old.activeIndex != activeIndex ||
      old.trackColor != trackColor;
}

class _MonthlyCashflowPainter extends CustomPainter {
  final List<CashflowPoint> points;
  final int? selectedIndex;
  final Color gridColor;
  final Color labelColor;
  final Color highlightBg;

  const _MonthlyCashflowPainter({
    required this.points,
    required this.selectedIndex,
    required this.gridColor,
    required this.labelColor,
    required this.highlightBg,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 36.0;
    const rightPad = 8.0;
    const topPad = 12.0;
    const bottomPad = 24.0;

    final plotW = math.max(1.0, size.width - leftPad - rightPad);
    final plotH = math.max(1.0, size.height - topPad - bottomPad);

    double maxVal = 100.0;
    for (final p in points) {
      if (p.income > maxVal) maxVal = p.income;
      if (p.expense > maxVal) maxVal = p.expense;
    }
    maxVal *= 1.15;

    // 4 horizontal dashed gridlines + Y labels
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    const steps = 4;
    for (int i = 0; i <= steps; i++) {
      final ratio = i / steps;
      final y = topPad + plotH * (1 - ratio);

      // Dashed line
      const dashW = 4.0;
      const gapW = 4.0;
      double x = leftPad;
      while (x < leftPad + plotW) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + dashW, leftPad + plotW), y),
          gridPaint,
        );
        x += dashW + gapW;
      }

      final val = maxVal * ratio;
      final yLabel = val >= 1000
          ? '${(val / 1000).toStringAsFixed(val % 1000 == 0 ? 0 : 1)}k'
          : val.round().toString();
      final tp = TextPainter(
        text: TextSpan(
          text: yLabel,
          style: TextStyle(fontSize: 10, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: leftPad - 4);
      tp.paint(canvas, Offset(leftPad - tp.width - 6, y - tp.height / 2));
    }

    if (points.isEmpty) return;

    final groupW = plotW / points.length;
    final barW = math.min(18.0, (groupW * 0.62) / 2);
    const barGap = 3.0;

    for (int i = 0; i < points.length; i++) {
      final p = points[i];
      final groupCenterX = leftPad + groupW * (i + 0.5);

      if (selectedIndex == i) {
        final bgRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            leftPad + groupW * i + 2,
            topPad,
            groupW - 4,
            plotH,
          ),
          const Radius.circular(8),
        );
        canvas.drawRRect(bgRect, Paint()..color = highlightBg);
      }

      final inH = (p.income / maxVal).clamp(0.0, 1.0) * plotH;
      final outH = (p.expense / maxVal).clamp(0.0, 1.0) * plotH;

      final inRawRect = Rect.fromLTWH(
        groupCenterX - barW - barGap / 2,
        topPad + plotH - inH,
        barW,
        inH,
      );
      if (inH > 0) {
        final inPaint = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF34D399), Color(0xFF059669)],
          ).createShader(inRawRect);
        final inRect = RRect.fromRectAndCorners(
          inRawRect,
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
        );
        canvas.drawRRect(inRect, inPaint);
      }

      final outRawRect = Rect.fromLTWH(
        groupCenterX + barGap / 2,
        topPad + plotH - outH,
        barW,
        outH,
      );
      if (outH > 0) {
        final outPaint = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFB7185), Color(0xFFE11D48)],
          ).createShader(outRawRect);
        final outRect = RRect.fromRectAndCorners(
          outRawRect,
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
        );
        canvas.drawRRect(outRect, outPaint);
      }

      // X-axis label
      final xTp = TextPainter(
        text: TextSpan(
          text: p.label,
          style: TextStyle(fontSize: 10.5, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: groupW);
      xTp.paint(
        canvas,
        Offset(groupCenterX - xTp.width / 2, topPad + plotH + 6),
      );
    }
  }

  @override
  bool shouldRepaint(_MonthlyCashflowPainter old) =>
      old.points != points ||
      old.selectedIndex != selectedIndex ||
      old.gridColor != gridColor ||
      old.labelColor != labelColor;
}

class _CashflowTooltipCard extends StatelessWidget {
  final CashflowPoint point;
  final String currency;
  final VoidCallback onClose;

  const _CashflowTooltipCard({
    required this.point,
    required this.currency,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return GestureDetector(
      onTap: onClose,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: c.bgPrimary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.borderButton),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: c.isDark ? 0.45 : 0.12),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              point.label,
              style: FinanceTypography.body(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFF10B981),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  'Inflow  ',
                  style: FinanceTypography.body(fontSize: 11, color: c.textSecondary),
                ),
                Text(
                  formatFinanceCurrency(point.income, currency),
                  style: FinanceTypography.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF43F5E),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  'Outflow ',
                  style: FinanceTypography.body(fontSize: 11, color: c.textSecondary),
                ),
                Text(
                  formatFinanceCurrency(point.expense, currency),
                  style: FinanceTypography.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
