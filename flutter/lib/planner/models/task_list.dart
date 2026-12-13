import 'planner_enums.dart';
import 'smart_counts.dart';

/// Kanban column / section belonging to a [TaskList].
class TaskSection {
  const TaskSection({
    required this.id,
    required this.listId,
    required this.name,
    this.orderIndex = 0,
  });

  final String id;
  final String listId;
  final String name;
  final int orderIndex;

  factory TaskSection.fromJson(
    Map<String, dynamic> json, {
    String? fallbackListId,
  }) {
    return TaskSection(
      id: json['id']?.toString() ?? '',
      listId: nonEmptyString(json['listId']) ?? fallbackListId ?? '',
      name: json['name']?.toString() ?? '',
      orderIndex: parseFlexibleInt(json['orderIndex']),
    );
  }

  TaskSection copyWith({
    String? id,
    String? listId,
    String? name,
    int? orderIndex,
  }) {
    return TaskSection(
      id: id ?? this.id,
      listId: listId ?? this.listId,
      name: name ?? this.name,
      orderIndex: orderIndex ?? this.orderIndex,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TaskSection &&
        other.id == id &&
        other.listId == listId &&
        other.name == name &&
        other.orderIndex == orderIndex;
  }

  @override
  int get hashCode => Object.hash(id, listId, name, orderIndex);
}

/// User task list (including the default Inbox list).
class TaskList {
  const TaskList({
    required this.id,
    required this.name,
    this.color = '#8b5cf6',
    this.icon = 'list',
    this.folderId,
    this.isInbox = false,
    this.viewMode = PlannerViewMode.list,
    this.columns = const [],
    this.activeCount = 0,
    this.totalCount = 0,
  });

  final String id;
  final String name;
  final String color;
  final String icon;
  final String? folderId;
  final bool isInbox;
  final PlannerViewMode viewMode;
  final List<TaskSection> columns;
  final int activeCount;
  final int totalCount;

  factory TaskList.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final rawColumns = json['columns'];
    final columns = rawColumns is List
        ? rawColumns
            .whereType<Map>()
            .map(
              (c) => TaskSection.fromJson(
                Map<String, dynamic>.from(c),
                fallbackListId: id,
              ),
            )
            .toList()
        : const <TaskSection>[];

    return TaskList(
      id: id,
      name: json['name']?.toString() ?? '',
      color: nonEmptyString(json['color']) ?? '#8b5cf6',
      icon: nonEmptyString(json['icon']) ?? 'list',
      folderId: nonEmptyString(json['folderId']),
      isInbox: parseFlexibleBool(json['isInbox']),
      viewMode: PlannerViewMode.fromApi(json['viewMode']),
      columns: columns,
      activeCount: parseFlexibleInt(json['activeCount']),
      totalCount: parseFlexibleInt(json['totalCount']),
    );
  }

  TaskList copyWith({
    String? id,
    String? name,
    String? color,
    String? icon,
    String? folderId,
    bool clearFolderId = false,
    bool? isInbox,
    PlannerViewMode? viewMode,
    List<TaskSection>? columns,
    int? activeCount,
    int? totalCount,
  }) {
    return TaskList(
      id: id ?? this.id,
      name: name ?? this.name,
      color: color ?? this.color,
      icon: icon ?? this.icon,
      folderId: clearFolderId ? null : (folderId ?? this.folderId),
      isInbox: isInbox ?? this.isInbox,
      viewMode: viewMode ?? this.viewMode,
      columns: columns ?? this.columns,
      activeCount: activeCount ?? this.activeCount,
      totalCount: totalCount ?? this.totalCount,
    );
  }
}

/// Optional folder grouping custom [TaskList] items.
class TaskFolder {
  const TaskFolder({
    required this.id,
    required this.name,
    this.isCollapsed = false,
  });

  final String id;
  final String name;
  final bool isCollapsed;

  factory TaskFolder.fromJson(Map<String, dynamic> json) {
    return TaskFolder(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      isCollapsed: parseFlexibleBool(json['isCollapsed']),
    );
  }
}

/// Complete response bundle from `GET /api/planner/lists`.
class PlannerListsBundle {
  const PlannerListsBundle({
    this.lists = const [],
    this.folders = const [],
    this.smartCounts = const SmartCounts(),
    this.inboxId,
  });

  final List<TaskList> lists;
  final List<TaskFolder> folders;
  final SmartCounts smartCounts;
  final String? inboxId;

  factory PlannerListsBundle.fromJson(Map<String, dynamic> json) {
    final rawLists = json['lists'];
    final lists = rawLists is List
        ? rawLists
            .whereType<Map>()
            .map((l) => TaskList.fromJson(Map<String, dynamic>.from(l)))
            .toList()
        : const <TaskList>[];

    final rawFolders = json['folders'];
    final folders = rawFolders is List
        ? rawFolders
            .whereType<Map>()
            .map((f) => TaskFolder.fromJson(Map<String, dynamic>.from(f)))
            .toList()
        : const <TaskFolder>[];

    final rawSmartCounts = json['smartCounts'];
    final smartCountsMap = rawSmartCounts is Map
        ? Map<String, dynamic>.from(rawSmartCounts)
        : null;

    return PlannerListsBundle(
      lists: lists,
      folders: folders,
      smartCounts: SmartCounts.fromJson(smartCountsMap),
      inboxId: nonEmptyString(json['inboxId']),
    );
  }

  PlannerListsBundle copyWith({
    List<TaskList>? lists,
    List<TaskFolder>? folders,
    SmartCounts? smartCounts,
    String? inboxId,
  }) {
    return PlannerListsBundle(
      lists: lists ?? this.lists,
      folders: folders ?? this.folders,
      smartCounts: smartCounts ?? this.smartCounts,
      inboxId: inboxId ?? this.inboxId,
    );
  }
}
