import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'planner_enums.dart';

/// Customizable toolbar options for the Quick Add task sheet.
enum QuickAddOptionId {
  date('date', 'Date', true, LucideIcons.calendar),
  priority('priority', 'Priority', false, LucideIcons.flag),
  tag('tag', 'Tag', false, LucideIcons.tag),
  list('list', 'List', false, LucideIcons.inbox),
  image('image', 'Image', false, LucideIcons.image),
  template('template', 'Template', false, LucideIcons.layoutTemplate),
  convertNote('convert_note', 'Convert to Note', false, LucideIcons.fileText),
  fullScreen('fullscreen', 'Full-Screen', false, LucideIcons.maximize2),
  time('time', 'Due Time', false, LucideIcons.clock),
  repeat('repeat', 'Repeat', false, LucideIcons.repeat),
  subtask('subtask', 'Subtask', false, LucideIcons.listTodo),
  voice('voice', 'Voice Note', false, LucideIcons.mic);

  const QuickAddOptionId(
    this.storageKey,
    this.label,
    this.isLocked,
    this.icon,
  );

  final String storageKey;
  final String label;
  final bool isLocked;
  final IconData icon;

  /// Default active options displayed directly on the Quick Add toolbar.
  static const List<QuickAddOptionId> defaultActive = [
    QuickAddOptionId.date,
    QuickAddOptionId.priority,
    QuickAddOptionId.tag,
    QuickAddOptionId.list,
  ];

  /// Default inactive options displayed inside the `•••` More menu.
  static const List<QuickAddOptionId> defaultMore = [
    QuickAddOptionId.image,
    QuickAddOptionId.template,
    QuickAddOptionId.time,
    QuickAddOptionId.repeat,
    QuickAddOptionId.subtask,
    QuickAddOptionId.voice,
    QuickAddOptionId.convertNote,
    QuickAddOptionId.fullScreen,
  ];

  static QuickAddOptionId? fromKey(dynamic raw) {
    final key = raw?.toString().trim().toLowerCase();
    for (final option in QuickAddOptionId.values) {
      if (option.storageKey == key || option.name.toLowerCase() == key) {
        return option;
      }
    }
    return null;
  }

  /// Serializes a list of [QuickAddOptionId]s into persistence keys.
  static List<String> toJsonList(List<QuickAddOptionId> options) {
    return options.map((o) => o.storageKey).toList(growable: false);
  }

  /// Deserializes a JSON list of option keys into unique [QuickAddOptionId]s.
  static List<QuickAddOptionId> fromJsonList(dynamic raw) {
    if (raw is! List) return const [];
    final seen = <QuickAddOptionId>{};
    final result = <QuickAddOptionId>[];
    for (final entry in raw) {
      final parsed = fromKey(entry);
      if (parsed != null && seen.add(parsed)) {
        result.add(parsed);
      }
    }
    return result;
  }
}

/// Reusable task template preset available inside Quick Add's `Template` action.
class QuickAddTemplateItem {
  const QuickAddTemplateItem({
    required this.id,
    required this.name,
    required this.title,
    required this.priority,
    this.tags = const [],
    this.notes = '',
    this.subtasks = const [],
    this.isCustom = false,
  });

  final String id;
  final String name;
  final String title;
  final PriorityLevel priority;
  final List<String> tags;
  final String notes;
  final List<String> subtasks;
  final bool isCustom;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'title': title,
        'priority': priority.apiValue,
        'tags': tags,
        'notes': notes,
        'subtasks': subtasks,
        'isCustom': isCustom,
      };

  factory QuickAddTemplateItem.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    final rawSubtasks = json['subtasks'];
    return QuickAddTemplateItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Template',
      title: json['title']?.toString() ?? '',
      priority: PriorityLevel.fromApi(json['priority']),
      tags: rawTags is List
          ? rawTags.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList()
          : const [],
      notes: json['notes']?.toString() ?? '',
      subtasks: rawSubtasks is List
          ? rawSubtasks.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList()
          : const [],
      isCustom: json['isCustom'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuickAddTemplateItem &&
          other.id == id &&
          other.name == name &&
          other.title == title &&
          other.priority == priority);

  @override
  int get hashCode => Object.hash(id, name, title, priority);
}

/// Built-in templates matching Web Mobile Planner 1:1.
const List<QuickAddTemplateItem> kQuickAddTemplates = [
  QuickAddTemplateItem(
    id: 'deep_work_sprint',
    name: 'Deep Work Sprint',
    title: 'Deep Work Sprint: ',
    priority: PriorityLevel.high,
    tags: ['focus', 'deep-work'],
    notes: '90-minute distraction-free execution block.',
    subtasks: [
      'Define concrete deliverable',
      'Silence notifications & start timer',
      'Review output & log next step',
    ],
  ),
  QuickAddTemplateItem(
    id: 'bug_investigation',
    name: 'Bug Investigation',
    title: 'Investigate: ',
    priority: PriorityLevel.urgent,
    tags: ['bug', 'triage'],
    notes: 'Capture reproduction steps, root cause, and regression test.',
    subtasks: [
      'Reproduce consistently',
      'Isolate root cause',
      'Implement fix & verify tests',
    ],
  ),
  QuickAddTemplateItem(
    id: 'client_follow_up',
    name: 'Client Follow-up',
    title: 'Follow up with ',
    priority: PriorityLevel.high,
    tags: ['client', 'comms'],
    notes: 'Summarize key updates, decisions, and next milestones.',
    subtasks: [
      'Review last thread & open items',
      'Send concise update',
    ],
  ),
  QuickAddTemplateItem(
    id: 'study_session',
    name: 'Study Session',
    title: 'Study: ',
    priority: PriorityLevel.low,
    tags: ['learning'],
    notes: 'Active recall + practice exercises.',
    subtasks: [
      'Read core material',
      'Write summary notes',
      'Solve practice problems',
    ],
  ),
];
