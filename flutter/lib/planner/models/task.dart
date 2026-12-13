import 'dart:convert';
import 'planner_enums.dart';
import 'subtask.dart';

/// Normalized Planner task model matching backend `formatTaskResponse`.
class Task {
  const Task({
    required this.id,
    required this.title,
    this.notes = '',
    this.completed = false,
    this.wontDo = false,
    this.status = TaskStatus.todo,
    this.priority = PriorityLevel.medium,
    this.kind = 'TEXT',
    this.dueDate,
    this.dueTime,
    this.isAllDay = false,
    this.listId,
    this.columnId,
    this.parentTaskId,
    this.tags = const [],
    this.isPinned = false,
    this.isFloating = false,
    this.orderIndex = 0,
    this.progress = 0,
    this.subtasks = const [],
    this.recurrence = 'none',
    this.repeatFrom = 'due_date',
    this.reminderTime,
    this.orbitmailNotify = false,
    this.expectedCost = 0.0,
    this.budgetCategory,
    this.createdAt,
    this.updatedAt,
    this.completedAt,
  });

  final String id;
  final String title;
  final String notes;
  final bool completed;
  final bool wontDo;
  final TaskStatus status;
  final PriorityLevel priority;
  final String kind;
  final String? dueDate;
  final String? dueTime;
  final bool isAllDay;
  final String? listId;
  final String? columnId;
  final String? parentTaskId;
  final List<String> tags;
  final bool isPinned;
  final bool isFloating;
  final int orderIndex;
  final int progress;
  final List<Subtask> subtasks;
  final String recurrence;
  final String repeatFrom;
  final String? reminderTime;
  final bool orbitmailNotify;
  final double expectedCost;
  final String? budgetCategory;
  final String? createdAt;
  final String? updatedAt;
  final String? completedAt;

  static List<String> _parseTags(dynamic rawTags, dynamic rawLabels) {
    dynamic source = rawTags ?? rawLabels;
    if (source == null) return const [];
    if (source is List) {
      return source
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    if (source is String) {
      final trimmed = source.trim();
      if (trimmed.isEmpty) return const [];
      if (trimmed.startsWith('[')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is List) {
            return decoded
                .map((e) => e.toString().trim())
                .where((s) => s.isNotEmpty)
                .toList();
          }
        } catch (_) {
          // Fallback to comma-separated parsing.
        }
      }
      return trimmed
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return const [];
  }

  factory Task.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';

    final bool hasCompletedFlag =
        json.containsKey('completed') && json['completed'] != null;
    final bool rawCompleted = parseFlexibleBool(json['completed']);
    final bool rawWontDo = parseFlexibleBool(json['wontDo']);

    final TaskStatus status;
    if (json['status'] != null) {
      status = TaskStatus.fromApi(json['status']);
    } else if (rawCompleted) {
      status = TaskStatus.done;
    } else if (rawWontDo) {
      status = TaskStatus.wontDo;
    } else {
      status = TaskStatus.todo;
    }

    final bool completed =
        hasCompletedFlag ? rawCompleted : status == TaskStatus.done;
    final bool wontDo = status == TaskStatus.wontDo || rawWontDo;

    final rawSubtasks = json['subtasks'];
    final subtasks = rawSubtasks is List
        ? rawSubtasks
            .whereType<Map>()
            .map(
              (s) => Subtask.fromJson(
                Map<String, dynamic>.from(s),
                fallbackTaskId: id,
              ),
            )
            .toList()
        : const <Subtask>[];

    final bool orbitmail = json.containsKey('orbitmailNotify') &&
            json['orbitmailNotify'] != null
        ? parseFlexibleBool(json['orbitmailNotify'])
        : json['contextType'] == 'orbitmail';

    return Task(
      id: id,
      title: json['title']?.toString() ?? '',
      notes: json['notes']?.toString() ??
          json['description']?.toString() ??
          '',
      completed: completed,
      wontDo: wontDo,
      status: status,
      priority: PriorityLevel.fromApi(json['priority']),
      kind: nonEmptyString(json['kind']) ?? 'TEXT',
      dueDate: normalizeIsoDate(json['dueDate']),
      dueTime: nonEmptyString(json['dueTime']) ??
          nonEmptyString(json['startTime']),
      isAllDay: parseFlexibleBool(json['isAllDay']),
      listId: nonEmptyString(json['listId']),
      columnId: nonEmptyString(json['columnId']),
      parentTaskId: nonEmptyString(json['parentTaskId']),
      tags: _parseTags(json['tags'], json['labels']),
      isPinned: parseFlexibleBool(json['isPinned']),
      isFloating: parseFlexibleBool(json['isFloating']),
      orderIndex: parseFlexibleInt(json['orderIndex']),
      progress: parseFlexibleInt(json['progress']),
      subtasks: subtasks,
      recurrence: nonEmptyString(json['recurrence']) ??
          nonEmptyString(json['recurrenceRule']) ??
          'none',
      repeatFrom: nonEmptyString(json['repeatFrom']) ?? 'due_date',
      reminderTime: nonEmptyString(json['reminderTime']),
      orbitmailNotify: orbitmail,
      expectedCost: parseFlexibleDouble(json['expectedCost']),
      budgetCategory: nonEmptyString(json['budgetCategory']) ??
          nonEmptyString(json['financeType']),
      createdAt: nonEmptyString(json['createdAt']),
      updatedAt: nonEmptyString(json['updatedAt']),
      completedAt: nonEmptyString(json['completedAt']),
    );
  }

  Task copyWith({
    String? id,
    String? title,
    String? notes,
    bool? completed,
    bool? wontDo,
    TaskStatus? status,
    PriorityLevel? priority,
    String? kind,
    String? dueDate,
    bool clearDueDate = false,
    String? dueTime,
    bool clearDueTime = false,
    bool? isAllDay,
    String? listId,
    bool clearListId = false,
    String? columnId,
    bool clearColumnId = false,
    String? parentTaskId,
    List<String>? tags,
    bool? isPinned,
    bool? isFloating,
    int? orderIndex,
    int? progress,
    List<Subtask>? subtasks,
    String? recurrence,
    String? repeatFrom,
    String? reminderTime,
    bool? orbitmailNotify,
    double? expectedCost,
    String? budgetCategory,
    String? createdAt,
    String? updatedAt,
    String? completedAt,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      completed: completed ?? this.completed,
      wontDo: wontDo ?? this.wontDo,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      kind: kind ?? this.kind,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      dueTime: clearDueTime ? null : (dueTime ?? this.dueTime),
      isAllDay: isAllDay ?? this.isAllDay,
      listId: clearListId ? null : (listId ?? this.listId),
      columnId: clearColumnId ? null : (columnId ?? this.columnId),
      parentTaskId: parentTaskId ?? this.parentTaskId,
      tags: tags ?? this.tags,
      isPinned: isPinned ?? this.isPinned,
      isFloating: isFloating ?? this.isFloating,
      orderIndex: orderIndex ?? this.orderIndex,
      progress: progress ?? this.progress,
      subtasks: subtasks ?? this.subtasks,
      recurrence: recurrence ?? this.recurrence,
      repeatFrom: repeatFrom ?? this.repeatFrom,
      reminderTime: reminderTime ?? this.reminderTime,
      orbitmailNotify: orbitmailNotify ?? this.orbitmailNotify,
      expectedCost: expectedCost ?? this.expectedCost,
      budgetCategory: budgetCategory ?? this.budgetCategory,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }
}

/// Payload for `POST /api/planner/tasks`.
class CreateTaskInput {
  const CreateTaskInput({
    required this.title,
    this.priority = PriorityLevel.medium,
    this.kind = 'TEXT',
    this.dueDate,
    this.dueTime,
    this.isAllDay = false,
    this.listId,
    this.columnId,
    this.parentTaskId,
    this.tags = const [],
    this.notes,
    this.status = TaskStatus.todo,
    this.recurrence = 'none',
    this.repeatFrom = 'due_date',
    this.reminderTime,
    this.isPinned = false,
    this.orbitmailNotify = false,
    this.subtasks = const [],
  });

  final String title;
  final PriorityLevel priority;
  final String kind;
  final String? dueDate;
  final String? dueTime;
  final bool isAllDay;
  final String? listId;
  final String? columnId;
  final String? parentTaskId;
  final List<String> tags;
  final String? notes;
  final TaskStatus status;
  final String recurrence;
  final String repeatFrom;
  final String? reminderTime;
  final bool isPinned;
  final bool orbitmailNotify;
  final List<String> subtasks;

  Map<String, dynamic> toJson() {
    return {
      'title': title.trim(),
      'priority': priority.apiValue,
      'kind': kind,
      'dueDate': dueDate,
      'dueTime': dueTime,
      'isAllDay': isAllDay ? 1 : 0,
      'listId': listId == 'inbox' ? null : listId,
      'columnId': columnId,
      'parentTaskId': parentTaskId,
      'tags': tags,
      'notes': notes ?? '',
      'status': status.apiValue,
      'recurrence': recurrence,
      'repeatFrom': repeatFrom,
      'reminderTime': reminderTime,
      'isPinned': isPinned ? 1 : 0,
      'orbitmailNotify': orbitmailNotify,
      'subtasks': subtasks,
    };
  }
}

/// Partial update payload for `PUT /api/planner/tasks/:id`.
class UpdateTaskInput {
  const UpdateTaskInput({
    this.title,
    this.notes,
    this.priority,
    this.status,
    this.completed,
    this.dueDate,
    this.clearDueDate = false,
    this.dueTime,
    this.clearDueTime = false,
    this.isAllDay,
    this.listId,
    this.clearListId = false,
    this.columnId,
    this.clearColumnId = false,
    this.tags,
    this.isPinned,
    this.recurrence,
    this.repeatFrom,
    this.reminderTime,
    this.orbitmailNotify,
  });

  final String? title;
  final String? notes;
  final PriorityLevel? priority;
  final TaskStatus? status;
  final bool? completed;
  final String? dueDate;
  final bool clearDueDate;
  final String? dueTime;
  final bool clearDueTime;
  final bool? isAllDay;
  final String? listId;
  final bool clearListId;
  final String? columnId;
  final bool clearColumnId;
  final List<String>? tags;
  final bool? isPinned;
  final String? recurrence;
  final String? repeatFrom;
  final String? reminderTime;
  final bool? orbitmailNotify;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};

    if (title != null) map['title'] = title!.trim();
    if (notes != null) map['notes'] = notes;
    if (priority != null) map['priority'] = priority!.apiValue;

    if (status == TaskStatus.done || completed == true) {
      map['status'] = TaskStatus.done.apiValue;
      map['completed'] = true;
    } else if (status == TaskStatus.todo ||
        status == TaskStatus.inProgress ||
        completed == false) {
      map['status'] = (status ?? TaskStatus.todo).apiValue;
      map['completed'] = false;
    } else if (status != null) {
      map['status'] = status!.apiValue;
    }

    if (clearDueDate) {
      map['dueDate'] = null;
    } else if (dueDate != null) {
      map['dueDate'] = dueDate;
    }

    if (clearDueTime) {
      map['dueTime'] = null;
    } else if (dueTime != null) {
      map['dueTime'] = dueTime;
    }

    if (isAllDay != null) map['isAllDay'] = isAllDay! ? 1 : 0;

    if (clearListId) {
      map['listId'] = null;
    } else if (listId != null) {
      map['listId'] = listId == 'inbox' ? null : listId;
    }

    if (clearColumnId) {
      map['columnId'] = null;
    } else if (columnId != null) {
      map['columnId'] = columnId;
    }

    if (tags != null) map['tags'] = tags;
    if (isPinned != null) map['isPinned'] = isPinned! ? 1 : 0;
    if (recurrence != null) map['recurrence'] = recurrence;
    if (repeatFrom != null) map['repeatFrom'] = repeatFrom;
    if (reminderTime != null) map['reminderTime'] = reminderTime;
    if (orbitmailNotify != null) map['orbitmailNotify'] = orbitmailNotify;

    return map;
  }
}
