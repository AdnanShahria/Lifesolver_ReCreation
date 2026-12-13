import 'planner_enums.dart';

/// Eisenhower Matrix active task counts (`Q1`..`Q4`).
class EisenhowerCounts {
  const EisenhowerCounts({
    this.q1 = 0,
    this.q2 = 0,
    this.q3 = 0,
    this.q4 = 0,
  });

  final int q1;
  final int q2;
  final int q3;
  final int q4;

  factory EisenhowerCounts.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const EisenhowerCounts();
    return EisenhowerCounts(
      q1: parseFlexibleInt(json['q1']),
      q2: parseFlexibleInt(json['q2']),
      q3: parseFlexibleInt(json['q3']),
      q4: parseFlexibleInt(json['q4']),
    );
  }

  int get total => q1 + q2 + q3 + q4;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EisenhowerCounts &&
        other.q1 == q1 &&
        other.q2 == q2 &&
        other.q3 == q3 &&
        other.q4 == q4;
  }

  @override
  int get hashCode => Object.hash(q1, q2, q3, q4);
}

/// Live server-computed counts for Planner smart views.
class SmartCounts {
  const SmartCounts({
    this.inbox = 0,
    this.today = 0,
    this.todayOnly = 0,
    this.overdue = 0,
    this.tomorrow = 0,
    this.next7Days = 0,
    this.all = 0,
    this.inProgress = 0,
    this.completed = 0,
    this.completedToday = 0,
    this.wontDo = 0,
    this.trashed = 0,
    this.orbitmail = 0,
    this.eisenhower = const EisenhowerCounts(),
  });

  final int inbox;
  final int today;
  final int todayOnly;
  final int overdue;
  final int tomorrow;
  final int next7Days;
  final int all;
  final int inProgress;
  final int completed;
  final int completedToday;
  final int wontDo;
  final int trashed;
  final int orbitmail;
  final EisenhowerCounts eisenhower;

  factory SmartCounts.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SmartCounts();
    final rawEisenhower = json['eisenhower'];
    final eisenhowerMap = rawEisenhower is Map
        ? Map<String, dynamic>.from(rawEisenhower)
        : null;

    return SmartCounts(
      inbox: parseFlexibleInt(json['inbox']),
      today: parseFlexibleInt(json['today']),
      todayOnly: parseFlexibleInt(json['todayOnly']),
      overdue: parseFlexibleInt(json['overdue']),
      tomorrow: parseFlexibleInt(json['tomorrow']),
      next7Days: parseFlexibleInt(json['next7Days']),
      all: parseFlexibleInt(json['all']),
      inProgress: parseFlexibleInt(json['inProgress']),
      completed: parseFlexibleInt(json['completed']),
      completedToday: parseFlexibleInt(json['completedToday']),
      wontDo: parseFlexibleInt(json['wontDo']),
      trashed: parseFlexibleInt(json['trashed']),
      orbitmail: parseFlexibleInt(json['orbitmail']),
      eisenhower: EisenhowerCounts.fromJson(eisenhowerMap),
    );
  }

  int countForView(SmartView view) {
    switch (view) {
      case SmartView.inbox:
        return inbox;
      case SmartView.today:
        return today;
      case SmartView.tomorrow:
        return tomorrow;
      case SmartView.next7Days:
        return next7Days;
      case SmartView.matrix:
        return eisenhower.total;
      case SmartView.wontDo:
        return wontDo;
      case SmartView.completed:
        return completed;
      case SmartView.trash:
        return trashed;
      case SmartView.all:
        return all;
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SmartCounts &&
        other.inbox == inbox &&
        other.today == today &&
        other.todayOnly == todayOnly &&
        other.overdue == overdue &&
        other.tomorrow == tomorrow &&
        other.next7Days == next7Days &&
        other.all == all &&
        other.inProgress == inProgress &&
        other.completed == completed &&
        other.completedToday == completedToday &&
        other.wontDo == wontDo &&
        other.trashed == trashed &&
        other.orbitmail == orbitmail &&
        other.eisenhower == eisenhower;
  }

  @override
  int get hashCode => Object.hash(
        inbox,
        today,
        todayOnly,
        overdue,
        tomorrow,
        next7Days,
        all,
        inProgress,
        completed,
        completedToday,
        wontDo,
        trashed,
        orbitmail,
        eisenhower,
      );
}
