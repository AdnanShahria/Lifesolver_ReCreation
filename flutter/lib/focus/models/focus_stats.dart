import 'focus_enums.dart';

class FocusKpis {
  const FocusKpis({
    this.todayPomoCount = 0,
    this.yesterdayPomoCount = 0,
    this.todayFocusMinutes = 0,
    this.yesterdayFocusMinutes = 0,
    this.totalPomoCount = 0,
    this.totalFocusMinutes = 0,
    this.currentStreakDays = 0,
    this.bestStreakDays = 0,
    this.dailyGoalMinutes = 120,
    this.avgFlowRating,
  });

  final int todayPomoCount;
  final int yesterdayPomoCount;
  final int todayFocusMinutes;
  final int yesterdayFocusMinutes;
  final int totalPomoCount;
  final int totalFocusMinutes;
  final int currentStreakDays;
  final int bestStreakDays;
  final int dailyGoalMinutes;
  final double? avgFlowRating;

  factory FocusKpis.fromJson(Map<String, dynamic> json) {
    return FocusKpis(
      todayPomoCount: focusParseInt(json['todayPomoCount']),
      yesterdayPomoCount: focusParseInt(json['yesterdayPomoCount']),
      todayFocusMinutes: focusParseInt(json['todayFocusMinutes']),
      yesterdayFocusMinutes: focusParseInt(json['yesterdayFocusMinutes']),
      totalPomoCount: focusParseInt(json['totalPomoCount']),
      totalFocusMinutes: focusParseInt(json['totalFocusMinutes']),
      currentStreakDays: focusParseInt(json['currentStreakDays']),
      bestStreakDays: focusParseInt(json['bestStreakDays']),
      dailyGoalMinutes: focusParseInt(json['dailyGoalMinutes'], fallback: 120),
      avgFlowRating: json['avgFlowRating'] != null
          ? focusParseDouble(json['avgFlowRating'])
          : null,
    );
  }
}

class FocusBreakdownItem {
  const FocusBreakdownItem({
    required this.id,
    required this.name,
    this.color = '#8b5cf6',
    this.minutes = 0,
    this.sessions = 0,
    this.percentage = 0,
  });

  final String id;
  final String name;
  final String color;
  final int minutes;
  final int sessions;
  final int percentage;

  factory FocusBreakdownItem.fromJson(Map<String, dynamic> json) {
    return FocusBreakdownItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Focus',
      color: (json['color']?.toString().trim().isNotEmpty ?? false)
          ? json['color'].toString().trim()
          : '#8b5cf6',
      minutes: focusParseInt(json['minutes']),
      sessions: focusParseInt(json['sessions']),
      percentage: focusParseInt(json['percentage']),
    );
  }
}

class FocusBreakdown {
  const FocusBreakdown({
    this.range = 'week',
    this.fromIso = '',
    this.toIso = '',
    this.totalMinutes = 0,
    this.items = const [],
  });

  final String range;
  final String fromIso;
  final String toIso;
  final int totalMinutes;
  final List<FocusBreakdownItem> items;

  factory FocusBreakdown.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => FocusBreakdownItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <FocusBreakdownItem>[];
    return FocusBreakdown(
      range: json['range']?.toString() ?? 'week',
      fromIso: json['fromIso']?.toString() ?? '',
      toIso: json['toIso']?.toString() ?? '',
      totalMinutes: focusParseInt(json['totalMinutes']),
      items: items,
    );
  }
}

class FocusTrendBar {
  const FocusTrendBar({
    required this.key,
    required this.label,
    this.minutes = 0,
  });

  final String key;
  final String label;
  final int minutes;

  factory FocusTrendBar.fromJson(Map<String, dynamic> json) {
    return FocusTrendBar(
      key: json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      minutes: focusParseInt(json['minutes']),
    );
  }
}

class FocusTrends {
  const FocusTrends({
    this.range = TrendsRange.week,
    this.totalMinutes = 0,
    this.dailyAverageMinutes = 0,
    this.bars = const [],
  });

  final TrendsRange range;
  final int totalMinutes;
  final int dailyAverageMinutes;
  final List<FocusTrendBar> bars;

  factory FocusTrends.fromJson(Map<String, dynamic> json) {
    final rawBars = json['bars'];
    final bars = rawBars is List
        ? rawBars
            .whereType<Map>()
            .map((e) => FocusTrendBar.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <FocusTrendBar>[];
    return FocusTrends(
      range: TrendsRange.fromApi(json['range']),
      totalMinutes: focusParseInt(json['totalMinutes']),
      dailyAverageMinutes: focusParseInt(json['dailyAverageMinutes']),
      bars: bars,
    );
  }
}

class FocusTimelineBlock {
  const FocusTimelineBlock({
    required this.id,
    this.date = '',
    this.dayIndex = 0,
    this.startMinute = 0,
    this.endMinute = 0,
    this.durationMinutes = 0,
    this.label = 'Focus',
    this.color = '#8b5cf6',
  });

  final String id;
  final String date;
  final int dayIndex;
  final int startMinute;
  final int endMinute;
  final int durationMinutes;
  final String label;
  final String color;

  factory FocusTimelineBlock.fromJson(Map<String, dynamic> json) {
    return FocusTimelineBlock(
      id: json['id']?.toString() ?? '',
      date: json['date']?.toString() ?? '',
      dayIndex: focusParseInt(json['dayIndex']),
      startMinute: focusParseInt(json['startMinute']),
      endMinute: focusParseInt(json['endMinute']),
      durationMinutes: focusParseInt(json['durationMinutes']),
      label: json['label']?.toString() ?? 'Focus',
      color: (json['color']?.toString().trim().isNotEmpty ?? false)
          ? json['color'].toString().trim()
          : '#8b5cf6',
    );
  }
}

class FocusTimeline {
  const FocusTimeline({
    this.weekStart = '',
    this.weekEnd = '',
    this.blocks = const [],
  });

  final String weekStart;
  final String weekEnd;
  final List<FocusTimelineBlock> blocks;

  factory FocusTimeline.fromJson(Map<String, dynamic> json) {
    final rawBlocks = json['blocks'];
    final blocks = rawBlocks is List
        ? rawBlocks
            .whereType<Map>()
            .map((e) => FocusTimelineBlock.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <FocusTimelineBlock>[];
    return FocusTimeline(
      weekStart: json['weekStart']?.toString() ?? '',
      weekEnd: json['weekEnd']?.toString() ?? '',
      blocks: blocks,
    );
  }
}

class FocusHourBucket {
  const FocusHourBucket({
    this.hour = 0,
    this.label = '00:00',
    this.totalMinutes = 0,
    this.sessions = 0,
  });

  final int hour;
  final String label;
  final int totalMinutes;
  final int sessions;

  factory FocusHourBucket.fromJson(Map<String, dynamic> json) {
    return FocusHourBucket(
      hour: focusParseInt(json['hour']),
      label: json['label']?.toString() ?? '00:00',
      totalMinutes: focusParseInt(json['totalMinutes']),
      sessions: focusParseInt(json['sessions']),
    );
  }
}

class MostFocusedTime {
  const MostFocusedTime({
    this.peakWindowLabel = 'No peak window yet',
    this.hours = const [],
  });

  final String peakWindowLabel;
  final List<FocusHourBucket> hours;

  factory MostFocusedTime.fromJson(Map<String, dynamic> json) {
    final rawHours = json['hours'];
    final hours = rawHours is List
        ? rawHours
            .whereType<Map>()
            .map((e) => FocusHourBucket.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <FocusHourBucket>[];
    return MostFocusedTime(
      peakWindowLabel:
          json['peakWindowLabel']?.toString() ?? 'No peak window yet',
      hours: hours,
    );
  }
}

class FocusHeatmapDay {
  const FocusHeatmapDay({
    required this.date,
    this.minutes = 0,
    this.level = 0,
  });

  final String date;
  final int minutes;
  final int level; // 0..4

  factory FocusHeatmapDay.fromJson(Map<String, dynamic> json) {
    return FocusHeatmapDay(
      date: json['date']?.toString() ?? '',
      minutes: focusParseInt(json['minutes']),
      level: focusParseInt(json['level']).clamp(0, 4),
    );
  }
}

class ShieldDomainStat {
  const ShieldDomainStat({required this.domain, this.minutes = 0});

  final String domain;
  final int minutes;

  factory ShieldDomainStat.fromJson(Map<String, dynamic> json) {
    return ShieldDomainStat(
      domain: json['domain']?.toString() ?? '',
      minutes: focusParseInt(json['minutes']),
    );
  }
}

class ShieldTelemetry {
  const ShieldTelemetry({
    this.focusMinutes = 0,
    this.distractionMinutes = 0,
    this.blockedAttempts = 0,
    this.topDomains = const [],
  });

  final int focusMinutes;
  final int distractionMinutes;
  final int blockedAttempts;
  final List<ShieldDomainStat> topDomains;

  factory ShieldTelemetry.fromJson(Map<String, dynamic> json) {
    final rawDomains = json['topDomains'];
    final topDomains = rawDomains is List
        ? rawDomains
            .whereType<Map>()
            .map((e) => ShieldDomainStat.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <ShieldDomainStat>[];
    return ShieldTelemetry(
      focusMinutes: focusParseInt(json['focusMinutes']),
      distractionMinutes: focusParseInt(json['distractionMinutes']),
      blockedAttempts: focusParseInt(json['blockedAttempts']),
      topDomains: topDomains,
    );
  }
}

/// Complete analytics telemetry payload from `GET /api/focus/stats`.
class FocusStatsResponse {
  const FocusStatsResponse({
    this.kpis = const FocusKpis(),
    this.breakdown = const FocusBreakdown(),
    this.trends = const FocusTrends(),
    this.timeline = const FocusTimeline(),
    this.mostFocusedTime = const MostFocusedTime(),
    this.heatmap365 = const [],
    this.shieldTelemetry = const ShieldTelemetry(),
  });

  final FocusKpis kpis;
  final FocusBreakdown breakdown;
  final FocusTrends trends;
  final FocusTimeline timeline;
  final MostFocusedTime mostFocusedTime;
  final List<FocusHeatmapDay> heatmap365;
  final ShieldTelemetry shieldTelemetry;

  factory FocusStatsResponse.fromJson(Map<String, dynamic> json) {
    final rawHeat = json['heatmap365'];
    final heat = rawHeat is List
        ? rawHeat
            .whereType<Map>()
            .map((e) => FocusHeatmapDay.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <FocusHeatmapDay>[];

    return FocusStatsResponse(
      kpis: json['kpis'] is Map
          ? FocusKpis.fromJson(Map<String, dynamic>.from(json['kpis'] as Map))
          : const FocusKpis(),
      breakdown: json['breakdown'] is Map
          ? FocusBreakdown.fromJson(
              Map<String, dynamic>.from(json['breakdown'] as Map),
            )
          : const FocusBreakdown(),
      trends: json['trends'] is Map
          ? FocusTrends.fromJson(Map<String, dynamic>.from(json['trends'] as Map))
          : const FocusTrends(),
      timeline: json['timeline'] is Map
          ? FocusTimeline.fromJson(
              Map<String, dynamic>.from(json['timeline'] as Map),
            )
          : const FocusTimeline(),
      mostFocusedTime: json['mostFocusedTime'] is Map
          ? MostFocusedTime.fromJson(
              Map<String, dynamic>.from(json['mostFocusedTime'] as Map),
            )
          : const MostFocusedTime(),
      heatmap365: heat,
      shieldTelemetry: json['shieldTelemetry'] is Map
          ? ShieldTelemetry.fromJson(
              Map<String, dynamic>.from(json['shieldTelemetry'] as Map),
            )
          : const ShieldTelemetry(),
    );
  }
}
