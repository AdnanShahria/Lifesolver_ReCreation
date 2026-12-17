import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../services/planner_api_service.dart';
import 'planner_ui_helpers.dart';

/// Swipeable 7-day Sunday-first horizontal week strip matching Screenshot 1.
class MinimalWeekStrip extends StatefulWidget {
  const MinimalWeekStrip({
    super.key,
    required this.selectedIsoDate,
    required this.datesWithTasks,
    required this.onDateSelected,
    this.onVisibleWeekChanged,
  });

  /// Currently highlighted ISO day (`YYYY-MM-DD`).
  final String selectedIsoDate;

  /// Set of ISO dates (`YYYY-MM-DD`) that contain incomplete tasks.
  final Set<String> datesWithTasks;

  /// Invoked when user taps any day cell.
  final ValueChanged<String> onDateSelected;

  /// Invoked when the visible week page changes, passing the week's representative date.
  final ValueChanged<DateTime>? onVisibleWeekChanged;

  /// Returns the local Sunday (`00:00`) of the week containing [date].
  static DateTime sundayOfWeek(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    final daysSinceSunday = normalized.weekday % 7;
    return normalized.subtract(Duration(days: daysSinceSunday));
  }

  /// Returns the 7 days (`Sun`..`Sat`) starting at [sunday].
  static List<DateTime> daysInWeek(DateTime sunday) {
    return List<DateTime>.generate(
      7,
      (index) => DateTime(sunday.year, sunday.month, sunday.day + index),
      growable: false,
    );
  }

  @override
  State<MinimalWeekStrip> createState() => _MinimalWeekStripState();
}

class _MinimalWeekStripState extends State<MinimalWeekStrip> {
  static const int _kBasePage = 500;
  static const List<String> _weekdayLabels = [
    'Sun',
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
  ];

  late final DateTime _anchorSunday;
  late final PageController _pageController;
  int _currentPage = _kBasePage;

  @override
  void initState() {
    super.initState();
    _anchorSunday = MinimalWeekStrip.sundayOfWeek(DateTime.now());
    final initialPage = _pageForIso(widget.selectedIsoDate);
    _currentPage = initialPage;
    _pageController = PageController(initialPage: initialPage);
  }

  @override
  void didUpdateWidget(covariant MinimalWeekStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIsoDate != widget.selectedIsoDate) {
      final targetPage = _pageForIso(widget.selectedIsoDate);
      if (targetPage != _currentPage && _pageController.hasClients) {
        final disableAnimations = MediaQuery.disableAnimationsOf(context);
        if (disableAnimations) {
          _pageController.jumpToPage(targetPage);
        } else {
          _pageController.animateToPage(
            targetPage,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  int _pageForIso(String iso) {
    final parsed = tryParseIsoDay(iso);
    if (parsed == null) return _kBasePage;
    final targetSunday = MinimalWeekStrip.sundayOfWeek(parsed);
    final diffDays = targetSunday.difference(_anchorSunday).inDays;
    final weekOffset = (diffDays / 7).round();
    return _kBasePage + weekOffset;
  }

  DateTime _sundayForPage(int page) {
    final offsetWeeks = page - _kBasePage;
    return DateTime(
      _anchorSunday.year,
      _anchorSunday.month,
      _anchorSunday.day + (offsetWeeks * 7),
    );
  }

  void _handlePageChanged(int page) {
    _currentPage = page;
    final sunday = _sundayForPage(page);
    // Use mid-week Wednesday so cross-month weeks show the majority month.
    final midWeek = DateTime(sunday.year, sunday.month, sunday.day + 3);
    widget.onVisibleWeekChanged?.call(midWeek);
  }

  @override
  Widget build(BuildContext context) {
    final palette = PlannerPalette.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final todayIso = PlannerApiService.formatTodayIso();

    return Container(
      height: 68,
      decoration: BoxDecoration(
        color: palette.canvas,
        border: Border(
          bottom: BorderSide(color: palette.hairline, width: 1),
        ),
      ),
      child: PageView.builder(
        controller: _pageController,
        onPageChanged: _handlePageChanged,
        itemBuilder: (context, pageIndex) {
          final sunday = _sundayForPage(pageIndex);
          final days = MinimalWeekStrip.daysInWeek(sunday);

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: List.generate(days.length, (i) {
                final day = days[i];
                final dayIso = PlannerApiService.formatTodayIso(day);
                final isSelected = dayIso == widget.selectedIsoDate;
                final isToday = dayIso == todayIso;
                final hasTasks = widget.datesWithTasks.contains(dayIso);
                final semanticLabel = DateFormat('EEEE, MMMM d').format(day);

                return Expanded(
                  child: Semantics(
                    button: true,
                    selected: isSelected,
                    label: hasTasks
                        ? '$semanticLabel, has tasks'
                        : semanticLabel,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        widget.onDateSelected(dayIso);
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 56,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _weekdayLabels[i],
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isToday || isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: isSelected
                                    ? PlannerPalette.accentBlue
                                    : isToday
                                        ? palette.textPrimary
                                        : palette.textMuted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            AnimatedContainer(
                              duration: disableAnimations
                                  ? Duration.zero
                                  : const Duration(milliseconds: 180),
                              curve: Curves.easeOutCubic,
                              width: 30,
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected
                                    ? PlannerPalette.accentBlue
                                    : Colors.transparent,
                                border: !isSelected && isToday
                                    ? Border.all(
                                        color: PlannerPalette.accentBlue
                                            .withValues(alpha: 0.45),
                                        width: 1,
                                      )
                                    : null,
                              ),
                              child: Text(
                                '${day.day}',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: isSelected || isToday
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: isSelected
                                      ? Colors.white
                                      : isToday
                                          ? PlannerPalette.accentBlue
                                          : palette.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Container(
                              width: 4,
                              height: 4,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: hasTasks
                                    ? (isSelected
                                        ? PlannerPalette.accentBlue
                                        : PlannerPalette.accentBlue
                                            .withValues(alpha: 0.75))
                                    : Colors.transparent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          );
        },
      ),
    );
  }
}
