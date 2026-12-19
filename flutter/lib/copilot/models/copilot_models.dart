import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum CopilotActionStatus { pending, executing, executed, dismissed, error }

class CopilotAction {
  const CopilotAction({
    required this.id,
    required this.type,
    required this.label,
    required this.payload,
  });

  final String id;
  final String type;
  final String label;
  final Map<String, dynamic> payload;

  String get displayTitle => switch (type) {
        'create_task' => 'Planner Task',
        'log_expense' => 'Log Expense',
        'log_income' => 'Log Income',
        'create_note' => 'Mind Note',
        'create_flashcard' => 'SM-2 Flashcard',
        'start_focus' => 'Focus Session',
        _ => 'Action',
      };

  IconData get icon => switch (type) {
        'create_task' => LucideIcons.checkSquare,
        'log_expense' => LucideIcons.arrowDownCircle,
        'log_income' => LucideIcons.arrowUpCircle,
        'create_note' => LucideIcons.fileText,
        'create_flashcard' => LucideIcons.layers,
        'start_focus' => LucideIcons.timer,
        _ => LucideIcons.sparkles,
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'label': label,
        'payload': payload,
      };

  factory CopilotAction.fromJson(Map<String, dynamic> json) {
    return CopilotAction(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'create_task',
      label: json['label']?.toString() ?? 'Proposed action',
      payload: json['payload'] is Map
          ? Map<String, dynamic>.from(json['payload'] as Map)
          : <String, dynamic>{},
    );
  }
}

class CopilotActionItem {
  const CopilotActionItem({
    required this.action,
    this.status = CopilotActionStatus.pending,
    this.resultRoute,
    this.errorMessage,
  });

  final CopilotAction action;
  final CopilotActionStatus status;
  final String? resultRoute;
  final String? errorMessage;

  CopilotActionItem copyWith({
    CopilotActionStatus? status,
    String? resultRoute,
    String? errorMessage,
  }) {
    return CopilotActionItem(
      action: action,
      status: status ?? this.status,
      resultRoute: resultRoute ?? this.resultRoute,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  Map<String, dynamic> toJson() => {
        'action': action.toJson(),
        'status': status.name,
        if (resultRoute != null) 'resultRoute': resultRoute,
        if (errorMessage != null) 'errorMessage': errorMessage,
      };

  factory CopilotActionItem.fromJson(Map<String, dynamic> json) {
    final statusName = json['status']?.toString() ?? 'pending';
    final status = CopilotActionStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => CopilotActionStatus.pending,
    );
    return CopilotActionItem(
      action: CopilotAction.fromJson(
        json['action'] is Map
            ? Map<String, dynamic>.from(json['action'] as Map)
            : <String, dynamic>{},
      ),
      status: status,
      resultRoute: json['resultRoute']?.toString(),
      errorMessage: json['errorMessage']?.toString(),
    );
  }
}

class CopilotMessage {
  const CopilotMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAtMs,
    this.generatedBy,
    this.actions = const [],
  });

  final String id;
  final String role; // 'user' | 'assistant'
  final String content;
  final int createdAtMs;
  final String? generatedBy;
  final List<CopilotActionItem> actions;

  CopilotMessage copyWith({List<CopilotActionItem>? actions}) {
    return CopilotMessage(
      id: id,
      role: role,
      content: content,
      createdAtMs: createdAtMs,
      generatedBy: generatedBy,
      actions: actions ?? this.actions,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role,
        'content': content,
        'createdAtMs': createdAtMs,
        if (generatedBy != null) 'generatedBy': generatedBy,
        'actions': actions.map((a) => a.toJson()).toList(),
      };

  factory CopilotMessage.fromJson(Map<String, dynamic> json) {
    final rawActions = json['actions'] as List<dynamic>? ?? const [];
    return CopilotMessage(
      id: json['id']?.toString() ?? '',
      role: json['role']?.toString() ?? 'assistant',
      content: json['content']?.toString() ?? '',
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
      generatedBy: json['generatedBy']?.toString(),
      actions: rawActions
          .whereType<Map>()
          .map((e) => CopilotActionItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class CopilotMetrics {
  const CopilotMetrics({
    this.openTasks = 0,
    this.overdueTasks = 0,
    this.todayTasks = 0,
    this.completedTasks = 0,
    this.netBalance = 0,
    this.todayIncome = 0,
    this.todayExpense = 0,
    this.totalNotes = 0,
    this.dueFlashcards = 0,
    this.todayFocusMinutes = 0,
  });

  final int openTasks;
  final int overdueTasks;
  final int todayTasks;
  final int completedTasks;
  final double netBalance;
  final double todayIncome;
  final double todayExpense;
  final int totalNotes;
  final int dueFlashcards;
  final int todayFocusMinutes;

  factory CopilotMetrics.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const CopilotMetrics();
    return CopilotMetrics(
      openTasks: (json['openTasks'] as num?)?.toInt() ?? 0,
      overdueTasks: (json['overdueTasks'] as num?)?.toInt() ?? 0,
      todayTasks: (json['todayTasks'] as num?)?.toInt() ?? 0,
      completedTasks: (json['completedTasks'] as num?)?.toInt() ?? 0,
      netBalance: (json['netBalance'] as num?)?.toDouble() ?? 0,
      todayIncome: (json['todayIncome'] as num?)?.toDouble() ?? 0,
      todayExpense: (json['todayExpense'] as num?)?.toDouble() ?? 0,
      totalNotes: (json['totalNotes'] as num?)?.toInt() ?? 0,
      dueFlashcards: (json['dueFlashcards'] as num?)?.toInt() ?? 0,
      todayFocusMinutes: (json['todayFocusMinutes'] as num?)?.toInt() ?? 0,
    );
  }
}

class CopilotBriefing {
  const CopilotBriefing({
    required this.metrics,
    required this.summary,
    required this.generatedBy,
    this.topTaskTitles = const [],
    this.upcomingBills = const [],
  });

  final CopilotMetrics metrics;
  final String summary;
  final String generatedBy;
  final List<String> topTaskTitles;
  final List<({String name, double amount, String dueDate})> upcomingBills;

  factory CopilotBriefing.fromJson(Map<String, dynamic> json) {
    final tasks = (json['topTasks'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((e) => e['title']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    final bills = (json['upcomingBills'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map(
          (e) => (
            name: e['name']?.toString() ?? '',
            amount: (e['amount'] as num?)?.toDouble() ?? 0,
            dueDate: e['dueDate']?.toString() ?? '',
          ),
        )
        .toList();
    return CopilotBriefing(
      metrics: CopilotMetrics.fromJson(
        json['metrics'] is Map
            ? Map<String, dynamic>.from(json['metrics'] as Map)
            : null,
      ),
      summary: json['summary']?.toString() ?? '',
      generatedBy: json['generatedBy']?.toString() ?? 'deterministic',
      topTaskTitles: tasks,
      upcomingBills: bills,
    );
  }
}
