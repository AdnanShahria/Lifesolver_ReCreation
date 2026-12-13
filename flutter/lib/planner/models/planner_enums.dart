/// Task priority levels matching backend `PRIORITY_VALUES`.
enum PriorityLevel {
  urgent('urgent', 'Urgent', 'q1'),
  high('high', 'High', 'q2'),
  medium('medium', 'Medium', 'q3'),
  low('low', 'Low', 'q4'),
  none('none', 'None', 'q4');

  const PriorityLevel(this.apiValue, this.label, this.quadrant);

  final String apiValue;
  final String label;
  final String quadrant;

  static PriorityLevel fromApi(dynamic raw) {
    final value = raw?.toString().trim().toLowerCase();
    for (final level in PriorityLevel.values) {
      if (level.apiValue == value) return level;
    }
    return PriorityLevel.medium;
  }
}

/// Task lifecycle statuses matching backend `TASK_STATUS_VALUES`.
enum TaskStatus {
  todo('todo', 'To Do'),
  inProgress('in_progress', 'In Progress'),
  done('done', 'Done'),
  wontDo('wont_do', "Won't Do"),
  archived('archived', 'Archived'),
  trashed('trashed', 'Trashed');

  const TaskStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static TaskStatus fromApi(dynamic raw) {
    final value = raw?.toString().trim().toLowerCase();
    for (final status in TaskStatus.values) {
      if (status.apiValue == value) return status;
    }
    return TaskStatus.todo;
  }
}

/// Built-in Planner smart views.
enum SmartView {
  inbox('inbox', 'Inbox'),
  today('today', 'Today'),
  tomorrow('tomorrow', 'Tomorrow'),
  next7Days('7days', 'Next 7 Days'),
  matrix('matrix', 'Matrix'),
  wontDo('wont_do', "Won't Do"),
  completed('completed', 'Completed'),
  trash('trash', 'Trash'),
  all('all', 'All');

  const SmartView(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

/// Visual layout modes for Planner tasks.
enum PlannerViewMode {
  list('list', 'List'),
  kanban('kanban', 'Kanban'),
  matrix('matrix', 'Matrix');

  const PlannerViewMode(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static PlannerViewMode fromApi(dynamic raw) {
    final value = raw?.toString().trim().toLowerCase();
    for (final mode in PlannerViewMode.values) {
      if (mode.apiValue == value) return mode;
    }
    return PlannerViewMode.list;
  }
}

/// Defensive parser for booleans arriving as `bool`, `0`/`1`, `'true'`/`'false'`, or `null`.
bool parseFlexibleBool(dynamic value, {bool defaultValue = false}) {
  if (value == null) return defaultValue;
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final s = value.trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0' || s.isEmpty) return false;
  }
  return defaultValue;
}

/// Defensive parser for integers arriving as `int`, `num`, `String`, or `null`.
int parseFlexibleInt(dynamic value, {int defaultValue = 0}) {
  if (value == null) return defaultValue;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? defaultValue;
  return defaultValue;
}

/// Defensive parser for doubles arriving as `double`, `num`, `String`, or `null`.
double parseFlexibleDouble(dynamic value, {double defaultValue = 0.0}) {
  if (value == null) return defaultValue;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? defaultValue;
  return defaultValue;
}

/// Normalizes ISO date/timestamp strings (e.g. `2026-12-13T10:30:00Z`) to `YYYY-MM-DD`.
String? normalizeIsoDate(dynamic raw) {
  if (raw == null) return null;
  final str = raw.toString().trim();
  if (str.isEmpty) return null;
  return str.length >= 10 ? str.substring(0, 10) : str;
}

/// Returns `null` when [raw] is null or blank, otherwise trims it.
String? nonEmptyString(dynamic raw) {
  if (raw == null) return null;
  final str = raw.toString().trim();
  return str.isEmpty ? null : str;
}
