import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/planner_enums.dart';
import '../models/subtask.dart';
import '../models/task.dart';
import '../models/task_list.dart';
import '../services/planner_api_service.dart';

final plannerApiServiceProvider = Provider<PlannerApiService>((ref) {
  return PlannerApiService();
});

final selectedSmartViewProvider = StateProvider<SmartView>((ref) {
  return SmartView.today;
});

/// When non-null, Planner displays tasks for this custom list ID instead of [selectedSmartViewProvider].
final selectedListIdProvider = StateProvider<String?>((ref) => null);

final plannerViewModeProvider = StateProvider<PlannerViewMode>((ref) {
  return PlannerViewMode.kanban;
});

final plannerSearchProvider = StateProvider<String>((ref) => '');

/// When non-null (`YYYY-MM-DD`), highlights and filters the calendar strip
/// without mutating [selectedSmartViewProvider].
final selectedPlannerDateProvider = StateProvider<String?>((ref) => null);

/// Currently browsed calendar month in Planner (`YYYY-MM`).
final selectedPlannerMonthProvider = StateProvider<String>((ref) {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}';
});

/// Task IDs selected for batch operations via [BenchoBatchDock].
final selectedPlannerTaskIdsProvider = StateProvider<Set<String>>((ref) {
  return <String>{};
});

final plannerListsProvider =
    AsyncNotifierProvider<PlannerListsNotifier, PlannerListsBundle>(
  PlannerListsNotifier.new,
);

/// Manages Planner lists, folders, Kanban columns, and live smart counts.
class PlannerListsNotifier extends AsyncNotifier<PlannerListsBundle> {
  @override
  Future<PlannerListsBundle> build() {
    final userId = ref.watch(
      authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
    );
    if (userId == null) {
      return Future.value(const PlannerListsBundle());
    }
    final api = ref.watch(plannerApiServiceProvider);
    return api.getLists();
  }

  Future<void> refresh() async {
    final api = ref.read(plannerApiServiceProvider);
    try {
      final bundle = await api.getLists();
      state = AsyncValue.data(bundle);
    } catch (err, st) {
      if (!state.hasValue) {
        state = AsyncValue.error(err, st);
      }
    }
  }

  Future<TaskList> createList({
    required String name,
    String color = '#8b5cf6',
    String? icon,
    String? viewMode,
    String? folderId,
  }) async {
    final api = ref.read(plannerApiServiceProvider);
    final created = await api.createList(
      name: name,
      color: color,
      icon: icon,
      viewMode: viewMode,
      folderId: folderId,
    );

    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncValue.data(
        current.copyWith(lists: [...current.lists, created]),
      );
    } else {
      await refresh();
    }
    return created;
  }

  Future<void> deleteList(String id) async {
    final api = ref.read(plannerApiServiceProvider);
    await api.deleteList(id);

    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncValue.data(
        current.copyWith(
          lists: current.lists.where((l) => l.id != id).toList(),
        ),
      );
    }

    if (ref.read(selectedListIdProvider) == id) {
      ref.read(selectedListIdProvider.notifier).state = null;
      ref.read(selectedSmartViewProvider.notifier).state = SmartView.today;
    }

    await refresh();
    ref.invalidate(tasksProvider);
  }

  Future<TaskFolder> createFolder({required String name}) async {
    final api = ref.read(plannerApiServiceProvider);
    final created = await api.createFolder(name: name);
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncValue.data(
        current.copyWith(folders: [...current.folders, created]),
      );
    } else {
      await refresh();
    }
    return created;
  }

  Future<void> toggleFolderCollapse(TaskFolder folder) async {
    final api = ref.read(plannerApiServiceProvider);
    final nextCollapsed = !folder.isCollapsed;
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncValue.data(
        current.copyWith(
          folders: current.folders
              .map(
                (f) => f.id == folder.id
                    ? TaskFolder(
                        id: f.id,
                        name: f.name,
                        isCollapsed: nextCollapsed,
                      )
                    : f,
              )
              .toList(),
        ),
      );
    }
    await api.updateFolder(folder.id, isCollapsed: nextCollapsed);
  }

  Future<void> deleteFolder(String id) async {
    final api = ref.read(plannerApiServiceProvider);
    await api.deleteFolder(id);
    await refresh();
  }

  Future<TaskSection> createColumn(String listId, String name) async {
    final api = ref.read(plannerApiServiceProvider);
    final created = await api.createColumn(listId: listId, name: name);

    final current = state.valueOrNull;
    if (current != null) {
      final updatedLists = current.lists.map((list) {
        if (list.id != listId) return list;
        return list.copyWith(columns: [...list.columns, created]);
      }).toList();
      state = AsyncValue.data(current.copyWith(lists: updatedLists));
    }
    return created;
  }

  Future<TaskSection> renameColumn(String colId, String name) async {
    final api = ref.read(plannerApiServiceProvider);
    final updated = await api.updateColumn(columnId: colId, name: name);

    final current = state.valueOrNull;
    if (current != null) {
      final updatedLists = current.lists.map((list) {
        final hasColumn = list.columns.any((c) => c.id == colId);
        if (!hasColumn) return list;
        return list.copyWith(
          columns: list.columns
              .map((c) => c.id == colId ? updated : c)
              .toList(),
        );
      }).toList();
      state = AsyncValue.data(current.copyWith(lists: updatedLists));
    }
    return updated;
  }

  Future<void> deleteColumn(String colId) async {
    final api = ref.read(plannerApiServiceProvider);
    await api.deleteColumn(colId);

    final current = state.valueOrNull;
    if (current != null) {
      final updatedLists = current.lists.map((list) {
        final hasColumn = list.columns.any((c) => c.id == colId);
        if (!hasColumn) return list;
        return list.copyWith(
          columns: list.columns.where((c) => c.id != colId).toList(),
        );
      }).toList();
      state = AsyncValue.data(current.copyWith(lists: updatedLists));
    }
    ref.invalidate(tasksProvider);
  }
}

final tasksProvider = AsyncNotifierProvider<TasksNotifier, List<Task>>(
  TasksNotifier.new,
);

/// Manages tasks for the active smart view / custom list + search query,
/// with optimistic updates and automatic rollback on failure.
class TasksNotifier extends AsyncNotifier<List<Task>> {
  @override
  Future<List<Task>> build() {
    final userId = ref.watch(
      authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
    );
    if (userId == null) {
      return Future.value(const <Task>[]);
    }
    final api = ref.watch(plannerApiServiceProvider);
    final view = ref.watch(selectedSmartViewProvider);
    final selectedListId = ref.watch(selectedListIdProvider);
    final selectedDate = ref.watch(selectedPlannerDateProvider);
    final search = ref.watch(plannerSearchProvider);
    final inboxId = ref.watch(
      plannerListsProvider.select((asyncBundle) => asyncBundle.valueOrNull?.inboxId),
    );

    final effectiveView = _resolveEffectiveQueryView(
      view: view,
      selectedListId: selectedListId,
      selectedDate: selectedDate,
    );

    return api.getTasks(
      view: effectiveView,
      selectedListId: selectedListId,
      inboxId: inboxId,
      search: search,
    );
  }

  static SmartView _resolveEffectiveQueryView({
    required SmartView view,
    required String? selectedListId,
    required String? selectedDate,
  }) {
    if (selectedListId != null || selectedDate == null) return view;
    final todayIso = PlannerApiService.formatTodayIso();
    if ((view == SmartView.today || view == SmartView.tomorrow) &&
        selectedDate != todayIso) {
      return SmartView.all;
    }
    return view;
  }

  Future<void> refresh() async {
    final api = ref.read(plannerApiServiceProvider);
    final view = ref.read(selectedSmartViewProvider);
    final selectedListId = ref.read(selectedListIdProvider);
    final selectedDate = ref.read(selectedPlannerDateProvider);
    final search = ref.read(plannerSearchProvider);
    final inboxId = ref.read(plannerListsProvider).valueOrNull?.inboxId;

    final effectiveView = _resolveEffectiveQueryView(
      view: view,
      selectedListId: selectedListId,
      selectedDate: selectedDate,
    );

    state = await AsyncValue.guard(
      () => api.getTasks(
        view: effectiveView,
        selectedListId: selectedListId,
        inboxId: inboxId,
        search: search,
      ),
    );
  }

  void _refreshListsSilently() {
    ref.read(plannerListsProvider.notifier).refresh();
  }

  void _patchTask(String taskId, Task Function(Task current) updater) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncValue.data(
      current.map((t) => t.id == taskId ? updater(t) : t).toList(),
    );
  }

  Future<Task> createTask(CreateTaskInput input) async {
    final api = ref.read(plannerApiServiceProvider);
    final created = await api.createTask(input);

    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncValue.data([created, ...current]);
    }
    _refreshListsSilently();
    return created;
  }

  Future<Task> updateTask(String id, UpdateTaskInput input) async {
    final api = ref.read(plannerApiServiceProvider);
    final updated = await api.updateTask(id, input);

    _patchTask(id, (_) => updated);
    _refreshListsSilently();
    return updated;
  }

  Future<void> toggleComplete(Task task) async {
    final previous = state.valueOrNull;
    final nextDone = !(task.completed || task.status == TaskStatus.done);
    final nextStatus = nextDone ? TaskStatus.done : TaskStatus.todo;

    _patchTask(
      task.id,
      (t) => t.copyWith(
        completed: nextDone,
        wontDo: false,
        status: nextStatus,
        progress: nextDone ? 100 : (t.progress == 100 ? 0 : t.progress),
      ),
    );

    try {
      final api = ref.read(plannerApiServiceProvider);
      final updated = await api.updateTaskStatus(
        task.id,
        status: nextStatus,
        completed: nextDone,
      );
      _patchTask(task.id, (_) => updated);
      _refreshListsSilently();
    } catch (_) {
      if (previous != null) {
        state = AsyncValue.data(previous);
      }
      rethrow;
    }
  }

  Future<void> setWontDo(Task task, bool wontDo) async {
    final previous = state.valueOrNull;
    final nextStatus = wontDo ? TaskStatus.wontDo : TaskStatus.todo;

    _patchTask(
      task.id,
      (t) => t.copyWith(
        completed: false,
        wontDo: wontDo,
        status: nextStatus,
      ),
    );

    try {
      final api = ref.read(plannerApiServiceProvider);
      final updated = await api.updateTaskStatus(task.id, status: nextStatus);
      _patchTask(task.id, (_) => updated);
      _refreshListsSilently();
    } catch (_) {
      if (previous != null) {
        state = AsyncValue.data(previous);
      }
      rethrow;
    }
  }

  Future<void> trashTask(String id) async {
    final previous = state.valueOrNull;
    if (previous != null) {
      state = AsyncValue.data(previous.where((t) => t.id != id).toList());
    }

    try {
      await ref.read(plannerApiServiceProvider).deleteTask(id);
      _refreshListsSilently();
    } catch (_) {
      if (previous != null) {
        state = AsyncValue.data(previous);
      }
      rethrow;
    }
  }

  Future<void> restoreTask(String id) async {
    final previous = state.valueOrNull;
    if (previous != null) {
      state = AsyncValue.data(previous.where((t) => t.id != id).toList());
    }

    try {
      await ref.read(plannerApiServiceProvider).restoreTask(id);
      _refreshListsSilently();
    } catch (_) {
      if (previous != null) {
        state = AsyncValue.data(previous);
      }
      rethrow;
    }
  }

  Future<void> deletePermanent(String id) async {
    final previous = state.valueOrNull;
    if (previous != null) {
      state = AsyncValue.data(previous.where((t) => t.id != id).toList());
    }

    try {
      await ref
          .read(plannerApiServiceProvider)
          .deleteTask(id, permanent: true);
      _refreshListsSilently();
    } catch (_) {
      if (previous != null) {
        state = AsyncValue.data(previous);
      }
      rethrow;
    }
  }

  Future<int> emptyTrash() async {
    final previous = state.valueOrNull;
    final currentView = ref.read(selectedSmartViewProvider);
    final selectedListId = ref.read(selectedListIdProvider);
    if (selectedListId == null && currentView == SmartView.trash) {
      state = const AsyncValue.data([]);
    }

    try {
      final count = await ref.read(plannerApiServiceProvider).emptyTrash();
      _refreshListsSilently();
      return count;
    } catch (_) {
      if (previous != null) {
        state = AsyncValue.data(previous);
      }
      rethrow;
    }
  }

  Future<Task> reorderTask(
    String taskId,
    int orderIndex, {
    String? columnId,
    bool clearColumn = false,
    String? listId,
  }) async {
    final previous = state.valueOrNull;
    _patchTask(
      taskId,
      (t) => t.copyWith(
        orderIndex: orderIndex,
        columnId: clearColumn ? null : columnId,
        clearColumnId: clearColumn,
        listId: listId,
      ),
    );

    try {
      final updated = await ref.read(plannerApiServiceProvider).reorderTask(
            taskId: taskId,
            orderIndex: orderIndex,
            columnId: clearColumn ? null : columnId,
            includeColumnId: clearColumn || columnId != null,
            listId: listId,
            includeListId: listId != null,
          );
      _patchTask(
        taskId,
        (t) => updated.copyWith(
          subtasks: updated.subtasks.isNotEmpty ? updated.subtasks : t.subtasks,
        ),
      );
      _refreshListsSilently();
      return updated;
    } catch (_) {
      if (previous != null) {
        state = AsyncValue.data(previous);
      }
      rethrow;
    }
  }

  Future<Subtask> addSubtask(
    String taskId,
    String title, {
    String? dueDate,
  }) async {
    final created = await ref.read(plannerApiServiceProvider).addSubtask(
          taskId: taskId,
          title: title,
          dueDate: dueDate,
        );

    _patchTask(
      taskId,
      (t) => t.copyWith(subtasks: [...t.subtasks, created]),
    );
    return created;
  }

  Future<void> toggleSubtask(
    String taskId,
    String subtaskId,
    bool completed,
  ) async {
    final previous = state.valueOrNull;
    _patchTask(
      taskId,
      (t) => t.copyWith(
        subtasks: t.subtasks
            .map((s) => s.id == subtaskId ? s.copyWith(completed: completed) : s)
            .toList(),
      ),
    );

    try {
      await ref.read(plannerApiServiceProvider).updateSubtask(
            subtaskId: subtaskId,
            isCompleted: completed,
          );
    } catch (_) {
      if (previous != null) {
        state = AsyncValue.data(previous);
      }
      rethrow;
    }
  }

  Future<void> deleteSubtask(String taskId, String subtaskId) async {
    final previous = state.valueOrNull;
    _patchTask(
      taskId,
      (t) => t.copyWith(
        subtasks: t.subtasks.where((s) => s.id != subtaskId).toList(),
      ),
    );

    try {
      await ref.read(plannerApiServiceProvider).deleteSubtask(subtaskId);
    } catch (_) {
      if (previous != null) {
        state = AsyncValue.data(previous);
      }
      rethrow;
    }
  }

  /// Runs a server-side batch mutation across [taskIds] and refreshes state.
  Future<int> batchTasks({
    required List<String> taskIds,
    required String action,
    Map<String, dynamic>? data,
  }) async {
    if (taskIds.isEmpty) return 0;
    final count = await ref.read(plannerApiServiceProvider).batchTasks(
          taskIds: taskIds,
          action: action,
          data: data,
        );
    await refresh();
    _refreshListsSilently();
    return count;
  }
}
