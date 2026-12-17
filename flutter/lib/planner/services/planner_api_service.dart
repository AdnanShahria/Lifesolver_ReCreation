import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import '../../_core/api_client.dart';
import '../models/planner_enums.dart';
import '../models/subtask.dart';
import '../models/task.dart';
import '../models/task_list.dart';

/// API service for `/api/planner/*` endpoints.
class PlannerApiService {
  PlannerApiService({Dio? dio}) : _injectedDio = dio;

  final Dio? _injectedDio;

  Dio get _dio => _injectedDio ?? ApiClient.client;

  static Map<String, dynamic> _requireMap(dynamic data) {
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    throw const ApiException(
      code: 'INVALID_RESPONSE',
      message: 'Unexpected response format from server.',
    );
  }

  static Map<String, dynamic> _requireNestedMap(
    Map<String, dynamic> parent,
    String key,
  ) {
    final value = parent[key];
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    throw const ApiException(
      code: 'INVALID_RESPONSE',
      message: 'Unexpected response format from server.',
    );
  }

  static final DateFormat _isoDayFormat = DateFormat('yyyy-MM-dd');

  /// Formats [date] (defaults to local `DateTime.now()`) as `YYYY-MM-DD`.
  static String formatTodayIso([DateTime? date]) {
    return _isoDayFormat.format(date ?? DateTime.now());
  }

  /// Maps Planner smart view, custom list, and search state to `/api/planner/tasks`
  /// query parameters matching the Hono backend and `usePlanner.ts`.
  static Map<String, dynamic> buildTaskQueryParams({
    required SmartView view,
    String? selectedListId,
    String? inboxId,
    String? search,
    required String todayIso,
    int limit = 200,
  }) {
    final params = <String, dynamic>{
      'today': todayIso,
      'limit': limit,
    };

    final trimmedSearch = search?.trim();
    if (trimmedSearch != null && trimmedSearch.isNotEmpty) {
      params['search'] = trimmedSearch;
    }

    if (selectedListId != null && selectedListId.isNotEmpty) {
      params['listId'] = selectedListId;
      return params;
    }

    switch (view) {
      case SmartView.inbox:
        params['listId'] =
            (inboxId != null && inboxId.isNotEmpty) ? inboxId : 'inbox';
      case SmartView.today:
        params['dueDate'] = 'today';
      case SmartView.tomorrow:
        params['dueDate'] = 'tomorrow';
      case SmartView.next7Days:
        params['dueDate'] = '7days';
      case SmartView.completed:
        params['status'] = 'done';
      case SmartView.wontDo:
        params['status'] = 'wont_do';
      case SmartView.trash:
        params['status'] = 'trashed';
      case SmartView.all:
      case SmartView.matrix:
        break;
    }

    return params;
  }

  // ── Lists, Folders & Sections ────────────────────────────────────

  Future<PlannerListsBundle> getLists({String? todayIso}) {
    final today = todayIso ?? formatTodayIso();
    return ApiClient.request(
      () => _dio.get(
        '/api/planner/lists',
        queryParameters: {'today': today},
      ),
      (data) => PlannerListsBundle.fromJson(_requireMap(data)),
    );
  }

  Future<TaskList> createList({
    required String name,
    String color = '#8b5cf6',
    String? icon,
    String? viewMode,
    String? folderId,
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/planner/lists',
        data: {
          'name': name.trim(),
          'color': color,
          if (icon != null) 'icon': icon,
          if (viewMode != null) 'viewMode': viewMode,
          if (folderId != null) 'folderId': folderId,
        },
      ),
      (data) {
        final map = _requireMap(data);
        return TaskList.fromJson(_requireNestedMap(map, 'list'));
      },
    );
  }

  Future<void> deleteList(String listId) {
    final encoded = Uri.encodeComponent(listId);
    return ApiClient.request<void>(
      () => _dio.delete('/api/planner/lists/$encoded'),
      (_) {},
    );
  }

  Future<TaskFolder> createFolder({required String name}) {
    return ApiClient.request(
      () => _dio.post(
        '/api/planner/lists/folders',
        data: {'name': name.trim()},
      ),
      (data) {
        final map = _requireMap(data);
        return TaskFolder.fromJson(_requireNestedMap(map, 'folder'));
      },
    );
  }

  Future<TaskFolder> updateFolder(
    String folderId, {
    String? name,
    bool? isCollapsed,
  }) {
    final encoded = Uri.encodeComponent(folderId);
    return ApiClient.request(
      () => _dio.put(
        '/api/planner/lists/folders/$encoded',
        data: {
          if (name != null) 'name': name.trim(),
          if (isCollapsed != null) 'isCollapsed': isCollapsed ? 1 : 0,
        },
      ),
      (data) {
        final map = _requireMap(data);
        return TaskFolder.fromJson(_requireNestedMap(map, 'folder'));
      },
    );
  }

  Future<void> deleteFolder(String folderId) {
    final encoded = Uri.encodeComponent(folderId);
    return ApiClient.request<void>(
      () => _dio.delete('/api/planner/lists/folders/$encoded'),
      (_) {},
    );
  }

  Future<TaskSection> createColumn({
    required String listId,
    required String name,
    int? orderIndex,
  }) {
    final encoded = Uri.encodeComponent(listId);
    return ApiClient.request(
      () => _dio.post(
        '/api/planner/lists/$encoded/columns',
        data: {
          'name': name.trim(),
          if (orderIndex != null) 'orderIndex': orderIndex,
        },
      ),
      (data) {
        final map = _requireMap(data);
        return TaskSection.fromJson(
          _requireNestedMap(map, 'column'),
          fallbackListId: listId,
        );
      },
    );
  }

  Future<TaskSection> updateColumn({
    required String columnId,
    String? name,
    int? orderIndex,
  }) {
    final encoded = Uri.encodeComponent(columnId);
    return ApiClient.request(
      () => _dio.put(
        '/api/planner/lists/columns/$encoded',
        data: {
          if (name != null) 'name': name.trim(),
          if (orderIndex != null) 'orderIndex': orderIndex,
        },
      ),
      (data) {
        final map = _requireMap(data);
        return TaskSection.fromJson(_requireNestedMap(map, 'column'));
      },
    );
  }

  Future<void> deleteColumn(String columnId) {
    final encoded = Uri.encodeComponent(columnId);
    return ApiClient.request<void>(
      () => _dio.delete('/api/planner/lists/columns/$encoded'),
      (_) {},
    );
  }

  // ── Tasks ────────────────────────────────────────────────────────

  Future<List<Task>> getTasks({
    required SmartView view,
    String? selectedListId,
    String? inboxId,
    String? search,
    String? todayIso,
  }) {
    final queryParams = buildTaskQueryParams(
      view: view,
      selectedListId: selectedListId,
      inboxId: inboxId,
      search: search,
      todayIso: todayIso ?? formatTodayIso(),
    );

    return ApiClient.request(
      () => _dio.get(
        '/api/planner/tasks',
        queryParameters: queryParams,
      ),
      (data) {
        final map = _requireMap(data);
        final rawTasks = map['tasks'];
        if (rawTasks is! List) return const <Task>[];
        return rawTasks
            .whereType<Map>()
            .map((t) => Task.fromJson(Map<String, dynamic>.from(t)))
            .toList();
      },
    );
  }

  Future<Task> createTask(CreateTaskInput input) {
    return ApiClient.request(
      () => _dio.post('/api/planner/tasks', data: input.toJson()),
      (data) {
        final map = _requireMap(data);
        return Task.fromJson(_requireNestedMap(map, 'task'));
      },
    );
  }

  Future<Task> updateTask(
    String taskId,
    UpdateTaskInput input, {
    String? todayIso,
  }) {
    final today = todayIso ?? formatTodayIso();
    final encoded = Uri.encodeComponent(taskId);
    return ApiClient.request(
      () => _dio.put(
        '/api/planner/tasks/$encoded',
        queryParameters: {'today': today},
        data: input.toJson(),
      ),
      (data) {
        final map = _requireMap(data);
        return Task.fromJson(_requireNestedMap(map, 'task'));
      },
    );
  }

  Future<Task> updateTaskStatus(
    String taskId, {
    TaskStatus? status,
    bool? completed,
    String? todayIso,
  }) {
    final today = todayIso ?? formatTodayIso();
    final encoded = Uri.encodeComponent(taskId);
    final body = <String, dynamic>{
      if (status != null) 'status': status.apiValue,
      if (completed != null) 'completed': completed,
    };

    return ApiClient.request(
      () => _dio.patch(
        '/api/planner/tasks/$encoded/status',
        queryParameters: {'today': today},
        data: body,
      ),
      (data) {
        final map = _requireMap(data);
        return Task.fromJson(_requireNestedMap(map, 'task'));
      },
    );
  }

  Future<void> deleteTask(String taskId, {bool permanent = false}) {
    final encoded = Uri.encodeComponent(taskId);
    return ApiClient.request<void>(
      () => _dio.delete(
        '/api/planner/tasks/$encoded',
        queryParameters: permanent ? {'permanent': 'true'} : null,
      ),
      (_) {},
    );
  }

  Future<Task> restoreTask(String taskId) {
    final encoded = Uri.encodeComponent(taskId);
    return ApiClient.request(
      () => _dio.post('/api/planner/tasks/$encoded/restore', data: const {}),
      (data) {
        final map = _requireMap(data);
        return Task.fromJson(_requireNestedMap(map, 'task'));
      },
    );
  }

  Future<int> emptyTrash() {
    return ApiClient.request(
      () => _dio.post('/api/planner/tasks/trash/empty', data: const {}),
      (data) {
        final map = _requireMap(data);
        return parseFlexibleInt(map['count']);
      },
    );
  }

  Future<Task> reorderTask({
    required String taskId,
    required int orderIndex,
    String? columnId,
    bool includeColumnId = false,
    String? listId,
    bool includeListId = false,
  }) {
    final payload = <String, dynamic>{
      'orderIndex': orderIndex,
    };
    if (includeColumnId || columnId != null) {
      payload['columnId'] = columnId;
    }
    if (includeListId || listId != null) {
      payload['listId'] = listId;
    }

    final encoded = Uri.encodeComponent(taskId);
    return ApiClient.request(
      () => _dio.post('/api/planner/tasks/$encoded/reorder', data: payload),
      (data) {
        final map = _requireMap(data);
        return Task.fromJson(_requireNestedMap(map, 'task'));
      },
    );
  }

  Future<int> batchTasks({
    required List<String> taskIds,
    required String action,
    Map<String, dynamic>? data,
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/planner/tasks/batch',
        data: {
          'taskIds': taskIds,
          'action': action,
          if (data != null) 'data': data,
        },
      ),
      (resData) {
        final map = _requireMap(resData);
        return parseFlexibleInt(map['count']);
      },
    );
  }

  // ── Subtasks ─────────────────────────────────────────────────────

  Future<Subtask> addSubtask({
    required String taskId,
    required String title,
    String? dueDate,
  }) {
    final encoded = Uri.encodeComponent(taskId);
    return ApiClient.request(
      () => _dio.post(
        '/api/planner/tasks/$encoded/subtasks',
        data: {
          'title': title.trim(),
          if (dueDate != null) 'dueDate': dueDate,
        },
      ),
      (data) {
        final map = _requireMap(data);
        return Subtask.fromJson(
          _requireNestedMap(map, 'subtask'),
          fallbackTaskId: taskId,
        );
      },
    );
  }

  Future<void> updateSubtask({
    required String subtaskId,
    bool? isCompleted,
    String? title,
  }) {
    final encoded = Uri.encodeComponent(subtaskId);
    return ApiClient.request<void>(
      () => _dio.put(
        '/api/planner/tasks/subtasks/$encoded',
        data: {
          if (isCompleted != null) 'isCompleted': isCompleted ? 1 : 0,
          if (title != null) 'title': title.trim(),
        },
      ),
      (_) {},
    );
  }

  Future<void> deleteSubtask(String subtaskId) {
    final encoded = Uri.encodeComponent(subtaskId);
    return ApiClient.request<void>(
      () => _dio.delete('/api/planner/tasks/subtasks/$encoded'),
      (_) {},
    );
  }

  // ── Media & Voice Notes ──────────────────────────────────────────

  Future<String> uploadPlannerImage({
    required Uint8List bytes,
    required String filename,
    String mimeType = 'image/jpeg',
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/planner/media/image',
        data: {
          'base64': base64Encode(bytes),
          'filename': filename,
          'mimeType': mimeType,
        },
      ),
      (data) {
        final map = _requireMap(data);
        final url = map['url']?.toString().trim() ?? '';
        if (url.isEmpty) {
          throw const ApiException(
            code: 'UPLOAD_FAILED',
            message: 'Server did not return an image URL.',
          );
        }
        return url;
      },
    );
  }

  Future<String> transcribeVoiceNote({
    required Uint8List bytes,
    String mimeType = 'audio/m4a',
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/planner/voice/transcribe',
        data: {
          'audioBase64': base64Encode(bytes),
          'mimeType': mimeType,
        },
      ),
      (data) {
        final map = _requireMap(data);
        return map['text']?.toString().trim() ?? '';
      },
    );
  }
}
