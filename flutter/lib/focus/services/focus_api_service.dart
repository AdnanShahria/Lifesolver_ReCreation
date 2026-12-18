import 'package:dio/dio.dart';
import '../../_core/api_client.dart';
import '../../mind/models/mind_enums.dart';
import '../../mind/models/note_item.dart';
import '../../mind/services/mind_api_service.dart';
import '../../planner/models/planner_enums.dart';
import '../../planner/models/task.dart';
import '../../planner/services/planner_api_service.dart';
import '../models/focus_enums.dart';
import '../models/focus_session.dart';
import '../models/focus_settings.dart';
import '../models/focus_stats.dart';
import '../models/focus_timer.dart';

/// API service for `/api/focus/*` endpoints plus Planner/Mind linker bridges.
class FocusApiService {
  FocusApiService({Dio? dio}) : _injectedDio = dio;

  final Dio? _injectedDio;

  Dio get _dio => _injectedDio ?? ApiClient.client;

  static Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const ApiException(
      code: 'INVALID_RESPONSE',
      message: 'Unexpected response format from server.',
    );
  }

  // ── Timers ──────────────────────────────────────────────────────

  Future<List<FocusTimer>> getTimers({bool includeArchived = false}) {
    return ApiClient.request(
      () => _dio.get(
        '/api/focus/timers',
        queryParameters: includeArchived ? {'archived': '1'} : null,
      ),
      (data) {
        final map = _asMap(data);
        final raw = map['timers'];
        if (raw is! List) return const <FocusTimer>[];
        return raw
            .whereType<Map>()
            .map((e) => FocusTimer.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      },
    );
  }

  Future<FocusTimer> createTimer({
    required String name,
    required String icon,
    String? monogram,
    required String color,
    required FocusMode mode,
    required int defaultMinutes,
    int shortBreakMinutes = 5,
    int longBreakMinutes = 15,
    bool isPinned = false,
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/focus/timers',
        data: {
          'name': name.trim(),
          'icon': icon,
          'monogram': monogram,
          'color': color,
          'mode': mode.apiValue,
          'defaultMinutes': defaultMinutes,
          'shortBreakMinutes': shortBreakMinutes,
          'longBreakMinutes': longBreakMinutes,
          'isPinned': isPinned,
        },
      ),
      (data) {
        final map = _asMap(data);
        return FocusTimer.fromJson(_asMap(map['timer']));
      },
    );
  }

  Future<FocusTimer> updateTimer(String id, Map<String, dynamic> payload) {
    final encoded = Uri.encodeComponent(id);
    return ApiClient.request(
      () => _dio.put('/api/focus/timers/$encoded', data: payload),
      (data) {
        final map = _asMap(data);
        return FocusTimer.fromJson(_asMap(map['timer']));
      },
    );
  }

  Future<void> deleteTimer(String id) {
    final encoded = Uri.encodeComponent(id);
    return ApiClient.request<void>(
      () => _dio.delete('/api/focus/timers/$encoded'),
      (_) {},
    );
  }

  Future<TimerDetailStatsResponse> getTimerStats(
    String id, {
    required TrendsRange period,
    required String anchor,
  }) {
    final encoded = Uri.encodeComponent(id);
    return ApiClient.request(
      () => _dio.get(
        '/api/focus/timers/$encoded/stats',
        queryParameters: {'period': period.apiValue, 'anchor': anchor},
      ),
      (data) => TimerDetailStatsResponse.fromJson(_asMap(data)),
    );
  }

  // ── Sessions ────────────────────────────────────────────────────

  Future<List<FocusSession>> getSessions({
    String? from,
    String? to,
    String? timerId,
    String? taskId,
    int limit = 80,
  }) {
    final params = <String, dynamic>{'limit': limit};
    if (from != null && from.isNotEmpty) params['from'] = from;
    if (to != null && to.isNotEmpty) params['to'] = to;
    if (timerId != null && timerId.isNotEmpty) params['timerId'] = timerId;
    if (taskId != null && taskId.isNotEmpty) params['taskId'] = taskId;

    return ApiClient.request(
      () => _dio.get('/api/focus/sessions', queryParameters: params),
      (data) {
        final map = _asMap(data);
        final raw = map['sessions'];
        if (raw is! List) return const <FocusSession>[];
        return raw
            .whereType<Map>()
            .map((e) => FocusSession.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      },
    );
  }

  Future<FocusSession> createSession(Map<String, dynamic> payload) {
    return ApiClient.request(
      () => _dio.post('/api/focus/sessions', data: payload),
      (data) {
        final map = _asMap(data);
        return FocusSession.fromJson(_asMap(map['session']));
      },
    );
  }

  Future<FocusSession> updateSession(String id, Map<String, dynamic> payload) {
    final encoded = Uri.encodeComponent(id);
    return ApiClient.request(
      () => _dio.patch('/api/focus/sessions/$encoded', data: payload),
      (data) {
        final map = _asMap(data);
        return FocusSession.fromJson(_asMap(map['session']));
      },
    );
  }

  Future<void> deleteSession(String id) {
    final encoded = Uri.encodeComponent(id);
    return ApiClient.request<void>(
      () => _dio.delete('/api/focus/sessions/$encoded'),
      (_) {},
    );
  }

  Future<({String id, String title, String? dueDate})> parkToTask({
    String sessionId = 'quick',
    required String title,
    String? dueDate,
    String priority = 'medium',
  }) {
    final encoded = Uri.encodeComponent(sessionId);
    return ApiClient.request(
      () => _dio.post(
        '/api/focus/sessions/$encoded/park-to-task',
        data: {
          'title': title.trim(),
          if (dueDate != null) 'dueDate': dueDate,
          'priority': priority,
        },
      ),
      (data) {
        final map = _asMap(data);
        final task = _asMap(map['task']);
        return (
          id: task['id']?.toString() ?? '',
          title: task['title']?.toString() ?? title.trim(),
          dueDate: task['dueDate']?.toString(),
        );
      },
    );
  }

  // ── Stats & Telemetry ───────────────────────────────────────────

  Future<FocusStatsResponse> getStats({
    required StatsRange range,
    required TrendsRange trendsRange,
    required String groupBy,
    required String anchor,
    String? from,
    String? to,
  }) {
    final params = <String, dynamic>{
      'range': range.apiValue,
      'trendsRange': trendsRange.apiValue,
      'groupBy': groupBy,
      'anchor': anchor,
    };
    if (from != null && from.isNotEmpty) params['from'] = from;
    if (to != null && to.isNotEmpty) params['to'] = to;

    return ApiClient.request(
      () => _dio.get('/api/focus/stats', queryParameters: params),
      (data) => FocusStatsResponse.fromJson(_asMap(data)),
    );
  }

  // ── Settings & Active State Sync ────────────────────────────────

  Future<FocusSettings> getSettings() {
    return ApiClient.request(
      () => _dio.get('/api/focus/settings'),
      (data) {
        final map = _asMap(data);
        return FocusSettings.fromJson(_asMap(map['settings']));
      },
    );
  }

  Future<FocusSettings> updateSettings(Map<String, dynamic> partial) {
    return ApiClient.request(
      () => _dio.put('/api/focus/settings', data: partial),
      (data) {
        final map = _asMap(data);
        return FocusSettings.fromJson(_asMap(map['settings']));
      },
    );
  }

  Future<ActiveFocusState> getActiveState() {
    return ApiClient.request(
      () => _dio.get(
        '/api/focus/active-state',
        options: Options(extra: const {'bypassOfflineCache': true}),
      ),
      (data) {
        final map = _asMap(data);
        return ActiveFocusState.fromJson(_asMap(map['activeState']));
      },
    );
  }

  Future<ActiveFocusState> syncActiveState(Map<String, dynamic> payload) {
    return ApiClient.request(
      () => _dio.put(
        '/api/focus/active-state',
        data: payload,
        options: Options(extra: const {'bypassOfflineQueue': true}),
      ),
      (data) {
        final map = _asMap(data);
        return ActiveFocusState.fromJson(_asMap(map['activeState']));
      },
    );
  }

  // ── Dopamine Detox Lock ─────────────────────────────────────────

  Future<({bool locked, int minutes, String lockedUntil, String emergencyCode})>
      lockDetox(int minutes) {
    return ApiClient.request(
      () => _dio.post('/api/focus/detox/lock', data: {'minutes': minutes}),
      (data) {
        final map = _asMap(data);
        return (
          locked: focusParseBool(map['locked'], fallback: true),
          minutes: focusParseInt(map['minutes'], fallback: minutes),
          lockedUntil: map['lockedUntil']?.toString() ?? '',
          emergencyCode: map['emergencyCode']?.toString() ?? '',
        );
      },
    );
  }

  Future<bool> unlockDetox(String code) {
    return ApiClient.request(
      () => _dio.post('/api/focus/detox/unlock', data: {'code': code.trim()}),
      (data) => focusParseBool(_asMap(data)['unlocked'], fallback: true),
    );
  }

  // ── Planner & Mind Cross-Vertical Helpers ───────────────────────

  Future<List<Task>> getLinkerTasks() async {
    final planner = PlannerApiService(dio: _injectedDio);
    return planner.getTasks(view: SmartView.all);
  }

  Future<void> markPlannerTaskDone(String taskId) async {
    final planner = PlannerApiService(dio: _injectedDio);
    await planner.updateTaskStatus(
      taskId,
      status: TaskStatus.done,
      completed: true,
    );
  }

  Future<List<NoteItem>> getLinkerMindNotes() async {
    final mind = MindApiService(dio: _injectedDio);
    final bundle = await mind.getNotes(view: MindView.all);
    return bundle.notes;
  }
}
