import 'focus_enums.dart';
import 'focus_stats.dart';

/// Custom Focus Timer profile matching `/api/focus/timers` payload.
class FocusTimer {
  const FocusTimer({
    required this.id,
    this.userId,
    required this.name,
    this.icon = 'target',
    this.monogram,
    this.color = '#8b5cf6',
    this.mode = FocusMode.pomodoro,
    this.defaultMinutes = 25,
    this.shortBreakMinutes = 5,
    this.longBreakMinutes = 15,
    this.isPinned = false,
    this.sortOrder = 0,
    this.archived = false,
    this.todayMinutes = 0,
    this.totalMinutes = 0,
    this.focusedDays = 0,
    this.sessionCount = 0,
  });

  final String id;
  final String? userId;
  final String name;
  final String icon;
  final String? monogram;
  final String color;
  final FocusMode mode;
  final int defaultMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final bool isPinned;
  final int sortOrder;
  final bool archived;
  final int todayMinutes;
  final int totalMinutes;
  final int focusedDays;
  final int sessionCount;

  factory FocusTimer.fromJson(Map<String, dynamic> json) {
    final rawMono = json['monogram']?.toString().trim();
    return FocusTimer(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString(),
      name: json['name']?.toString() ?? 'Focus',
      icon: (json['icon']?.toString().trim().isNotEmpty ?? false)
          ? json['icon'].toString().trim()
          : 'target',
      monogram: (rawMono != null && rawMono.isNotEmpty) ? rawMono : null,
      color: (json['color']?.toString().trim().isNotEmpty ?? false)
          ? json['color'].toString().trim()
          : '#8b5cf6',
      mode: FocusMode.fromApi(json['mode']),
      defaultMinutes: focusParseInt(json['defaultMinutes'], fallback: 25),
      shortBreakMinutes: focusParseInt(json['shortBreakMinutes'], fallback: 5),
      longBreakMinutes: focusParseInt(json['longBreakMinutes'], fallback: 15),
      isPinned: focusParseBool(json['isPinned']),
      sortOrder: focusParseInt(json['sortOrder']),
      archived: focusParseBool(json['archived']),
      todayMinutes: focusParseInt(json['todayMinutes']),
      totalMinutes: focusParseInt(json['totalMinutes']),
      focusedDays: focusParseInt(json['focusedDays']),
      sessionCount: focusParseInt(json['sessionCount']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (userId != null) 'userId': userId,
      'name': name,
      'icon': icon,
      'monogram': monogram,
      'color': color,
      'mode': mode.apiValue,
      'defaultMinutes': defaultMinutes,
      'shortBreakMinutes': shortBreakMinutes,
      'longBreakMinutes': longBreakMinutes,
      'isPinned': isPinned,
      'sortOrder': sortOrder,
      'archived': archived,
      'todayMinutes': todayMinutes,
      'totalMinutes': totalMinutes,
      'focusedDays': focusedDays,
      'sessionCount': sessionCount,
    };
  }

  FocusTimer copyWith({
    String? id,
    String? userId,
    String? name,
    String? icon,
    String? monogram,
    bool clearMonogram = false,
    String? color,
    FocusMode? mode,
    int? defaultMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    bool? isPinned,
    int? sortOrder,
    bool? archived,
    int? todayMinutes,
    int? totalMinutes,
    int? focusedDays,
    int? sessionCount,
  }) {
    return FocusTimer(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      monogram: clearMonogram ? null : (monogram ?? this.monogram),
      color: color ?? this.color,
      mode: mode ?? this.mode,
      defaultMinutes: defaultMinutes ?? this.defaultMinutes,
      shortBreakMinutes: shortBreakMinutes ?? this.shortBreakMinutes,
      longBreakMinutes: longBreakMinutes ?? this.longBreakMinutes,
      isPinned: isPinned ?? this.isPinned,
      sortOrder: sortOrder ?? this.sortOrder,
      archived: archived ?? this.archived,
      todayMinutes: todayMinutes ?? this.todayMinutes,
      totalMinutes: totalMinutes ?? this.totalMinutes,
      focusedDays: focusedDays ?? this.focusedDays,
      sessionCount: sessionCount ?? this.sessionCount,
    );
  }
}

class TimerDetailSummary {
  const TimerDetailSummary({
    this.focusedDays = 0,
    this.todayMinutes = 0,
    this.totalMinutes = 0,
    this.sessionCount = 0,
  });

  final int focusedDays;
  final int todayMinutes;
  final int totalMinutes;
  final int sessionCount;

  factory TimerDetailSummary.fromJson(Map<String, dynamic> json) {
    return TimerDetailSummary(
      focusedDays: focusParseInt(json['focusedDays']),
      todayMinutes: focusParseInt(json['todayMinutes']),
      totalMinutes: focusParseInt(json['totalMinutes']),
      sessionCount: focusParseInt(json['sessionCount']),
    );
  }
}

class TimerDetailChart {
  const TimerDetailChart({
    this.period = TrendsRange.week,
    this.rangeLabel = '',
    this.periodTotalMinutes = 0,
    this.averageMinutes = 0,
    this.bars = const [],
  });

  final TrendsRange period;
  final String rangeLabel;
  final int periodTotalMinutes;
  final int averageMinutes;
  final List<FocusTrendBar> bars;

  factory TimerDetailChart.fromJson(Map<String, dynamic> json) {
    final rawBars = json['bars'];
    final bars = rawBars is List
        ? rawBars
            .whereType<Map>()
            .map((e) => FocusTrendBar.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <FocusTrendBar>[];
    return TimerDetailChart(
      period: TrendsRange.fromApi(json['period']),
      rangeLabel: json['rangeLabel']?.toString() ?? '',
      periodTotalMinutes: focusParseInt(json['periodTotalMinutes']),
      averageMinutes: focusParseInt(json['averageMinutes']),
      bars: bars,
    );
  }
}

/// Response from `GET /api/focus/timers/:id/stats`.
class TimerDetailStatsResponse {
  const TimerDetailStatsResponse({
    required this.timer,
    this.summary = const TimerDetailSummary(),
    this.chart = const TimerDetailChart(),
  });

  final FocusTimer timer;
  final TimerDetailSummary summary;
  final TimerDetailChart chart;

  factory TimerDetailStatsResponse.fromJson(Map<String, dynamic> json) {
    final timerMap = json['timer'] is Map
        ? Map<String, dynamic>.from(json['timer'] as Map)
        : <String, dynamic>{};
    final summaryMap = json['summary'] is Map
        ? Map<String, dynamic>.from(json['summary'] as Map)
        : <String, dynamic>{};
    final chartMap = json['chart'] is Map
        ? Map<String, dynamic>.from(json['chart'] as Map)
        : <String, dynamic>{};

    return TimerDetailStatsResponse(
      timer: FocusTimer.fromJson(timerMap),
      summary: TimerDetailSummary.fromJson(summaryMap),
      chart: TimerDetailChart.fromJson(chartMap),
    );
  }
}
