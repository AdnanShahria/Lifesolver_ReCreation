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
    return DateFormat('MMM yyyy').format(DateTime(year, month, 1));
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

    const itemWidth = 46.0; // 42 + 4 gap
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

    return FinanceGlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        children: [
          // Top bar: < Month Year > | -Expense | Income
          Row(
            children: [
              TdPressable(
                onTap: widget.onPrevMonth,
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: Icon(LucideIcons.chevronLeft, size: 16, color: c.textSecondary),
                ),
              ),
              GestureDetector(
                onTap: widget.selectedDate != null ? widget.onClearDate : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    monthLabel,
                    style: FinanceTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ),
              TdPressable(
                onTap: widget.onNextMonth,
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: Icon(LucideIcons.chevronRight, size: 16, color: c.textSecondary),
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
          const SizedBox(height: 6),
          // Horizontal scroll date pills with soft edge fade
          SizedBox(
            height: 50,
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
                    onTap: () {
                      HapticFeedback.selectionClick();
                      if (isSelected && widget.onClearDate != null) {
                        widget.onClearDate!();
                      } else {
                        widget.onSelectDate(day.iso);
                      }
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: const Cubic(0.16, 1, 0.3, 1),
                      width: 42,
                      height: 48,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF059669)
                            : isToday
                                ? c.emeraldSoft
                                : c.bgSecondary.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? Colors.transparent
                              : isToday
                                  ? c.emerald.withValues(alpha: 0.35)
                                  : Colors.transparent,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            day.weekday.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w500,
                              color: isSelected
                                  ? Colors.white.withValues(alpha: 0.82)
                                  : c.textTertiary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${day.dayNum}',
                            style: FinanceTypography.mono(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? Colors.white
                                  : isToday
                                      ? c.emerald
                                      : c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Container(
                            width: 4,
                            height: 4,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: hasTx
                                  ? (isSelected ? Colors.white : c.emerald)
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
        ],
      ),
    );
  }
}
