import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../theme/finance_theme.dart';
import 'finance_ui_primitives.dart';

/// Exact port of Web Bencho `RollableCalendarStrip.tsx` for Flutter mobile.
class RollableCalendarStrip extends StatefulWidget {
  final String monthKey; // YYYY-MM
  final String? selectedDate; // YYYY-MM-DD or null
  final Set<String> markedDates;
  final String todayIso;
  final String expenseLabel;
  final String incomeLabel;
  final double monthFontSize;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<String> onSelectDate;
  final VoidCallback? onClearDate;

  const RollableCalendarStrip({
    super.key,
    required this.monthKey,
    required this.selectedDate,
    required this.markedDates,
    required this.todayIso,
    required this.expenseLabel,
    required this.incomeLabel,
    this.monthFontSize = 19.0,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onSelectDate,
    this.onClearDate,
  });

  @override
  State<RollableCalendarStrip> createState() => _RollableCalendarStripState();
}

class _RollableCalendarStripState extends State<RollableCalendarStrip> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToTarget());
  }

  @override
  void didUpdateWidget(covariant RollableCalendarStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.monthKey != widget.monthKey ||
        oldWidget.selectedDate != widget.selectedDate) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToTarget());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<({String iso, int dayNum, String weekday})> _buildDays() {
    final parts = widget.monthKey.split('-');
    final year = int.tryParse(parts.first) ?? DateTime.now().year;
    final month = parts.length > 1 ? (int.tryParse(parts[1]) ?? DateTime.now().month) : 1;
    final totalDays = DateTime(year, month + 1, 0).day;
    final list = <({String iso, int dayNum, String weekday})>[];
    for (int d = 1; d <= totalDays; d++) {
      final dt = DateTime(year, month, d);
      final iso = '$year-${month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
      final weekday = DateFormat('EEE').format(dt);
      list.add((iso: iso, dayNum: d, weekday: weekday));
    }
    return list;
  }

  String _formatMonthYear() {
    final parts = widget.monthKey.split('-');
    final year = int.tryParse(parts.first) ?? DateTime.now().year;
    final month = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
    return DateFormat('MMMM yyyy').format(DateTime(year, month, 1));
  }

  void _scrollToTarget() {
    if (!_scrollController.hasClients) return;
    final days = _buildDays();
    final targetIso = (widget.selectedDate != null &&
            widget.selectedDate!.startsWith(widget.monthKey))
        ? widget.selectedDate!
        : (widget.monthKey == widget.todayIso.substring(0, 7)
            ? widget.todayIso
            : '${widget.monthKey}-01');

    final idx = days.indexWhere((d) => d.iso == targetIso);
    if (idx < 0) return;

    const itemWidth = 50.0; // 46 + 4 gap
    final viewport = _scrollController.position.viewportDimension;
    final targetOffset =
        (idx * itemWidth - viewport / 2 + itemWidth / 2).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 280),
      curve: const Cubic(0.16, 1, 0.3, 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final days = _buildDays();
    final monthLabel = _formatMonthYear();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top bar: < Month Year > | -Expense | Income
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
          child: Row(
            children: [
              TdPressable(
                onTap: widget.onPrevMonth,
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: Icon(LucideIcons.chevronLeft, size: 17, color: c.textSecondary),
                ),
              ),
              GestureDetector(
                onTap: widget.selectedDate != null ? widget.onClearDate : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    monthLabel,
                    style: FinanceTypography.display(
                      fontSize: widget.monthFontSize,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                      letterSpacing: -0.25,
                    ),
                  ),
                ),
              ),
              TdPressable(
                onTap: widget.onNextMonth,
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: Icon(LucideIcons.chevronRight, size: 17, color: c.textSecondary),
                ),
              ),
              const Spacer(),
              Text(
                widget.expenseLabel,
                style: FinanceTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.rose,
                ),
              ),
              Container(
                width: 1,
                height: 14,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: c.separator,
              ),
              Text(
                widget.incomeLabel,
                style: FinanceTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.emerald,
                ),
              ),
            ],
          ),
        ),
        // Horizontal seamless rolling date strip with soft edge fade
        SizedBox(
          height: 64,
          child: ShaderMask(
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Colors.transparent,
                Colors.black,
                Colors.black,
                Colors.transparent,
              ],
              stops: [0.0, 0.05, 0.95, 1.0],
            ).createShader(rect),
            blendMode: BlendMode.dstIn,
            child: ListView.separated(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemCount: days.length,
              separatorBuilder: (_, __) => const SizedBox(width: 4),
              itemBuilder: (context, index) {
                final day = days[index];
                final isSelected = widget.selectedDate == day.iso;
                final isToday = day.iso == widget.todayIso;
                final hasTx = widget.markedDates.contains(day.iso);

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    if (isSelected && widget.onClearDate != null) {
                      widget.onClearDate!();
                    } else {
                      widget.onSelectDate(day.iso);
                    }
                  },
                  child: SizedBox(
                    width: 46,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          day.weekday,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: isSelected ? c.textPrimary : c.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: const Cubic(0.16, 1, 0.3, 1),
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected ? c.accent : Colors.transparent,
                            border: Border.all(
                              color: isSelected
                                  ? Colors.transparent
                                  : isToday
                                      ? c.accent.withValues(alpha: 0.5)
                                      : Colors.transparent,
                              width: 1.2,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: c.accent.withValues(alpha: 0.35),
                                      blurRadius: 10,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${day.dayNum}',
                            style: FinanceTypography.mono(
                              fontSize: 13.5,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                              color: isSelected
                                  ? Colors.white
                                  : isToday
                                      ? c.accent
                                      : c.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: hasTx
                                ? (isSelected ? c.accent : c.emerald)
                                : Colors.transparent,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 4),
        Divider(height: 1, color: c.separator),
      ],
    );
  }
}
