import 'planner_enums.dart';

/// Checklist subtask attached to a parent [Task].
class Subtask {
  const Subtask({
    required this.id,
    required this.taskId,
    required this.title,
    this.completed = false,
    this.orderIndex = 0,
    this.dueDate,
    this.reminderTime,
    this.createdAt,
  });

  final String id;
  final String taskId;
  final String title;
  final bool completed;
  final int orderIndex;
  final String? dueDate;
  final String? reminderTime;
  final String? createdAt;

  factory Subtask.fromJson(
    Map<String, dynamic> json, {
    String? fallbackTaskId,
  }) {
    final bool isDone = json.containsKey('completed') && json['completed'] != null
        ? parseFlexibleBool(json['completed'])
        : parseFlexibleBool(json['isCompleted']);

    return Subtask(
      id: json['id']?.toString() ?? '',
      taskId: nonEmptyString(json['taskId']) ?? fallbackTaskId ?? '',
      title: json['title']?.toString() ?? '',
      completed: isDone,
      orderIndex: parseFlexibleInt(json['orderIndex']),
      dueDate: normalizeIsoDate(json['dueDate']),
      reminderTime: nonEmptyString(json['reminderTime']),
      createdAt: nonEmptyString(json['createdAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'taskId': taskId,
      'title': title,
      'completed': completed,
      'isCompleted': completed ? 1 : 0,
      'orderIndex': orderIndex,
      'dueDate': dueDate,
      'reminderTime': reminderTime,
      'createdAt': createdAt,
    };
  }

  Subtask copyWith({
    String? id,
    String? taskId,
    String? title,
    bool? completed,
    int? orderIndex,
    String? dueDate,
    bool clearDueDate = false,
    String? reminderTime,
    String? createdAt,
  }) {
    return Subtask(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      title: title ?? this.title,
      completed: completed ?? this.completed,
      orderIndex: orderIndex ?? this.orderIndex,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      reminderTime: reminderTime ?? this.reminderTime,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Subtask &&
        other.id == id &&
        other.taskId == taskId &&
        other.title == title &&
        other.completed == completed &&
        other.orderIndex == orderIndex &&
        other.dueDate == dueDate &&
        other.reminderTime == reminderTime &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        taskId,
        title,
        completed,
        orderIndex,
        dueDate,
        reminderTime,
        createdAt,
      );
}
