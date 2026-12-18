import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Top-level views within Focus OS mirroring Web `FocusViewTab`.
enum FocusViewTab {
  stage('stage', 'Focus Stage', 'Stage', LucideIcons.clock),
  timers('timers', 'My Timers', 'Timers', LucideIcons.flame),
  statistics('statistics', 'Statistics', 'Stats', LucideIcons.barChart3),
  records('records', 'Focus Records', 'Records', LucideIcons.history),
  shield('shield', 'Shield & Detox', 'Shield', LucideIcons.shieldCheck),
  settings('settings', 'Settings', 'Settings', LucideIcons.settings);

  const FocusViewTab(this.apiValue, this.label, this.shortLabel, this.icon);

  final String apiValue;
  final String label;
  final String shortLabel;
  final IconData icon;

  Color accentColor(bool isDark) {
    switch (this) {
      case FocusViewTab.stage:
        return isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED);
      case FocusViewTab.timers:
        return isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
      case FocusViewTab.statistics:
        return isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5);
      case FocusViewTab.records:
        return isDark ? const Color(0xFF22D3EE) : const Color(0xFF0891B2);
      case FocusViewTab.shield:
        return isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
      case FocusViewTab.settings:
        return isDark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
    }
  }

  Color pillBgColor(bool isDark) {
    return accentColor(isDark).withValues(alpha: isDark ? 0.18 : 0.14);
  }
}

/// Timer operating mode mirroring Web `FocusMode`.
enum FocusMode {
  pomodoro('pomodoro', 'Pomodoro', 'Pomo'),
  stopwatch('stopwatch', 'Stopwatch', 'Stopwatch'),
  flowtime('flowtime', 'Flowtime', 'Flowtime');

  const FocusMode(this.apiValue, this.label, this.shortLabel);

  final String apiValue;
  final String label;
  final String shortLabel;

  static FocusMode fromApi(dynamic raw) {
    final value = raw?.toString().trim().toLowerCase();
    for (final mode in FocusMode.values) {
      if (mode.apiValue == value) return mode;
    }
    return FocusMode.pomodoro;
  }
}

/// Focus session status mirroring Web `FocusSessionStatus`.
enum FocusSessionStatus {
  completed('completed', 'Completed'),
  abandoned('abandoned', 'Abandoned'),
  manual('manual', 'Manual');

  const FocusSessionStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static FocusSessionStatus fromApi(dynamic raw) {
    final value = raw?.toString().trim().toLowerCase();
    for (final status in FocusSessionStatus.values) {
      if (status.apiValue == value) return status;
    }
    return FocusSessionStatus.completed;
  }
}

/// Floating PiP / mini-window style preference mirroring Web `FloatingWindowStyle`.
enum FloatingWindowStyle {
  standard('standard', 'Standard'),
  compact('compact', 'Compact'),
  ring('ring', 'Ring');

  const FloatingWindowStyle(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static FloatingWindowStyle fromApi(dynamic raw) {
    final value = raw?.toString().trim().toLowerCase();
    for (final style in FloatingWindowStyle.values) {
      if (style.apiValue == value) return style;
    }
    return FloatingWindowStyle.standard;
  }
}

/// Details breakdown range mirroring Web `StatsRange`.
enum StatsRange {
  day('day', 'Day'),
  week('week', 'Week'),
  month('month', 'Month'),
  year('year', 'Year'),
  custom('custom', 'Custom');

  const StatsRange(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static StatsRange fromApi(dynamic raw) {
    final value = raw?.toString().trim().toLowerCase();
    for (final r in StatsRange.values) {
      if (r.apiValue == value) return r;
    }
    return StatsRange.week;
  }
}

/// Trends & timer detail chart period mirroring Web `TrendsRange`.
enum TrendsRange {
  week('week', 'Week'),
  month('month', 'Month'),
  year('year', 'Year');

  const TrendsRange(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static TrendsRange fromApi(dynamic raw) {
    final value = raw?.toString().trim().toLowerCase();
    for (final r in TrendsRange.values) {
      if (r.apiValue == value) return r;
    }
    return TrendsRange.week;
  }
}

/// Runtime timer engine phase mirroring Web `EnginePhase`.
enum EnginePhase {
  idle('idle'),
  running('running'),
  paused('paused'),
  breakPhase('break');

  const EnginePhase(this.apiValue);

  final String apiValue;

  static EnginePhase fromApi(dynamic raw) {
    final value = raw?.toString().trim().toLowerCase();
    for (final p in EnginePhase.values) {
      if (p.apiValue == value) return p;
    }
    return EnginePhase.idle;
  }
}

class FocusTimerIconMeta {
  const FocusTimerIconMeta({
    required this.id,
    required this.label,
    required this.icon,
  });

  final String id;
  final String label;
  final IconData icon;
}

/// 32-icon vector Lucide registry matching Web `FOCUS_TIMER_ICONS` (zero emojis).
const List<FocusTimerIconMeta> focusTimerIconList = [
  FocusTimerIconMeta(id: 'target', label: 'Target', icon: LucideIcons.target),
  FocusTimerIconMeta(id: 'flame', label: 'Deep Fire', icon: LucideIcons.flame),
  FocusTimerIconMeta(id: 'book-open', label: 'Study', icon: LucideIcons.bookOpen),
  FocusTimerIconMeta(id: 'graduation-cap', label: 'Exam', icon: LucideIcons.graduationCap),
  FocusTimerIconMeta(id: 'brain', label: 'Mind', icon: LucideIcons.brain),
  FocusTimerIconMeta(id: 'code-2', label: 'Code', icon: LucideIcons.code2),
  FocusTimerIconMeta(id: 'terminal', label: 'Terminal', icon: LucideIcons.terminal),
  FocusTimerIconMeta(id: 'cpu', label: 'Compute', icon: LucideIcons.cpu),
  FocusTimerIconMeta(id: 'pen-tool', label: 'Design', icon: LucideIcons.penTool),
  FocusTimerIconMeta(id: 'palette', label: 'Creative', icon: LucideIcons.palette),
  FocusTimerIconMeta(id: 'feather', label: 'Write', icon: LucideIcons.feather),
  FocusTimerIconMeta(id: 'microscope', label: 'Research', icon: LucideIcons.microscope),
  FocusTimerIconMeta(id: 'briefcase', label: 'Work', icon: LucideIcons.briefcase),
  FocusTimerIconMeta(id: 'folder-kanban', label: 'Project', icon: LucideIcons.folderKanban),
  FocusTimerIconMeta(id: 'layers', label: 'Stack', icon: LucideIcons.layers),
  FocusTimerIconMeta(id: 'lightbulb', label: 'Ideate', icon: LucideIcons.lightbulb),
  FocusTimerIconMeta(id: 'rocket', label: 'Launch', icon: LucideIcons.rocket),
  FocusTimerIconMeta(id: 'zap', label: 'Sprint', icon: LucideIcons.zap),
  FocusTimerIconMeta(id: 'timer', label: 'Sprint Timer', icon: LucideIcons.timer),
  FocusTimerIconMeta(id: 'headphones', label: 'Audio', icon: LucideIcons.headphones),
  FocusTimerIconMeta(id: 'music', label: 'Music', icon: LucideIcons.music),
  FocusTimerIconMeta(id: 'dumbbell', label: 'Train', icon: LucideIcons.dumbbell),
  FocusTimerIconMeta(id: 'activity', label: 'Cardio', icon: LucideIcons.activity),
  FocusTimerIconMeta(id: 'heart-pulse', label: 'Wellness', icon: LucideIcons.heartPulse),
  FocusTimerIconMeta(id: 'sun', label: 'Morning', icon: LucideIcons.sun),
  FocusTimerIconMeta(id: 'coffee', label: 'Routine', icon: LucideIcons.coffee),
  FocusTimerIconMeta(id: 'compass', label: 'Explore', icon: LucideIcons.compass),
  FocusTimerIconMeta(id: 'globe', label: 'Language', icon: LucideIcons.globe),
  FocusTimerIconMeta(id: 'shield', label: 'Shield', icon: LucideIcons.shield),
  FocusTimerIconMeta(id: 'sparkles', label: 'Flow', icon: LucideIcons.sparkles),
  FocusTimerIconMeta(id: 'award', label: 'Milestone', icon: LucideIcons.award),
  FocusTimerIconMeta(id: 'trophy', label: 'Goal', icon: LucideIcons.trophy),
];

/// Lookup map of the 32 Lucide icons keyed by backend icon ID.
final Map<String, IconData> focusTimerIcons = {
  for (final item in focusTimerIconList) item.id: item.icon,
};

IconData resolveFocusTimerIcon(String? iconId) {
  if (iconId == null) return LucideIcons.target;
  return focusTimerIcons[iconId.trim()] ?? LucideIcons.target;
}

/// Color swatch palette matching Web `FOCUS_TIMER_COLORS`.
const List<String> focusTimerColors = [
  '#8b5cf6',
  '#6366f1',
  '#10b981',
  '#06b6d4',
  '#f59e0b',
  '#f43f5e',
  '#3b82f6',
  '#ec4899',
];

Color parseFocusHexColor(String? raw, [Color fallback = const Color(0xFF8B5CF6)]) {
  if (raw == null) return fallback;
  final clean = raw.trim().replaceFirst('#', '');
  if (clean.length == 6) {
    final v = int.tryParse('FF$clean', radix: 16);
    if (v != null) return Color(v);
  } else if (clean.length == 8) {
    final v = int.tryParse(clean, radix: 16);
    if (v != null) return Color(v);
  }
  return fallback;
}

String formatFocusClock(int totalSeconds) {
  final safe = totalSeconds < 0 ? 0 : totalSeconds;
  final hrs = safe ~/ 3600;
  final mins = (safe % 3600) ~/ 60;
  final secs = safe % 60;
  if (hrs > 0) {
    return '${hrs.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
  return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
}

String formatFocusDurationHuman(int totalMinutes) {
  final safe = totalMinutes < 0 ? 0 : totalMinutes;
  final h = safe ~/ 60;
  final m = safe % 60;
  if (h == 0) return '${m}m';
  if (m == 0) return '${h}h 0m';
  return '${h}h ${m}m';
}

bool focusParseBool(dynamic value, {bool fallback = false}) {
  if (value == null) return fallback;
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final s = value.trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0' || s.isEmpty) return false;
  }
  return fallback;
}

int focusParseInt(dynamic value, {int fallback = 0}) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

double focusParseDouble(dynamic value, {double fallback = 0.0}) {
  if (value == null) return fallback;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}
