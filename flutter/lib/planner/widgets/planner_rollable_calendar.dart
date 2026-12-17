import 'package:flutter/material.dart';
import '../../finance/widgets/rollable_calendar_strip.dart';

/// Planner's rollable full-month calendar strip reusing Finance Activity's
/// `RollableCalendarStrip` 1:1 with pending & completed task counters.
class PlannerRollableCalendar extends StatelessWidget {
  final String monthKey; // YYYY-MM
  final String? selectedDate; // YYYY-MM-DD or null
  final Set<String> datesWithTasks;
  final String todayIso;
  final int pendingCount;
  final int doneCount;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<String> onSelectDate;
  final VoidCallback onClearDate;

  const PlannerRollableCalendar({
    super.key,
    required this.monthKey,
    required this.selectedDate,
    required this.datesWithTasks,
    required this.todayIso,
    required this.pendingCount,
    required this.doneCount,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onSelectDate,
    required this.onClearDate,
  });

  @override
  Widget build(BuildContext context) {
    return RollableCalendarStrip(
      monthKey: monthKey,
      selectedDate: selectedDate,
      markedDates: datesWithTasks,
      todayIso: todayIso,
      expenseLabel: '$pendingCount open',
      incomeLabel: '$doneCount done',
      monthFontSize: 14.0,
      onPrevMonth: onPrevMonth,
      onNextMonth: onNextMonth,
      onSelectDate: onSelectDate,
      onClearDate: onClearDate,
    );
  }
}
