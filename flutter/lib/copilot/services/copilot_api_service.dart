import 'package:dio/dio.dart';

import '../../_core/api_client.dart';
import '../models/copilot_models.dart';

class CopilotApiService {
  CopilotApiService({Dio? dio}) : _dio = dio ?? ApiClient.client;

  final Dio _dio;

  Future<CopilotBriefing> getBriefing() {
    return ApiClient.request(
      () => _dio.get(
        '/api/copilot/briefing',
        options: Options(extra: const {'bypassOfflineQueue': true}),
      ),
      (data) => CopilotBriefing.fromJson(
        data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
      ),
    );
  }

  Future<({String reply, List<CopilotAction> actions, String generatedBy})> chat({
    required String message,
    required List<Map<String, String>> history,
    String pageContext = 'Copilot Studio',
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/copilot/chat',
        data: {
          'message': message,
          'history': history,
          'pageContext': pageContext,
        },
        options: Options(
          extra: const {'bypassOfflineQueue': true},
          receiveTimeout: const Duration(seconds: 25),
        ),
      ),
      (data) {
        final map = data is Map
            ? Map<String, dynamic>.from(data)
            : <String, dynamic>{};
        final rawActions = map['actions'] as List<dynamic>? ?? const [];
        return (
          reply: map['reply']?.toString() ?? '',
          actions: rawActions
              .whereType<Map>()
              .map((e) => CopilotAction.fromJson(Map<String, dynamic>.from(e)))
              .toList(),
          generatedBy: map['generatedBy']?.toString() ?? 'deterministic',
        );
      },
    );
  }

  Future<({bool executed, String? route, bool clientAction})> executeAction(
    CopilotAction action,
  ) {
    return ApiClient.request(
      () => _dio.post(
        '/api/copilot/execute',
        data: {'action': action.toJson()},
        options: Options(extra: const {'bypassOfflineQueue': true}),
      ),
      (data) {
        final map = data is Map
            ? Map<String, dynamic>.from(data)
            : <String, dynamic>{};
        return (
          executed: map['executed'] == true,
          route: map['route']?.toString(),
          clientAction: map['clientAction'] == true,
        );
      },
    );
  }
}
