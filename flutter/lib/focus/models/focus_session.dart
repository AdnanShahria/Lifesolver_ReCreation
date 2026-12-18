import 'focus_enums.dart';

/// Focus session record matching `/api/focus/sessions` payload.
class FocusSession {
  const FocusSession({
    required this.id,
    this.type = 'pomodoro',
    this.timerId,
    this.taskId,
    this.mindNoteId,
    this.label = 'Focus',
    this.durationMinutes = 0,
    this.durationSeconds = 0,
    this.effectiveMinutes = 0,
    this.plannedSeconds = 1500,
    this.startedAt = '',
    this.endedAt = '',
    this.status = FocusSessionStatus.completed,
    this.completed = true,
    this.note,
    this.flowRating,
    this.interruptions = 0,
    this.ambientSound,
    this.strictMode = false,
    this.deviceType = 'mobile',
    this.createdAt,
    this.timerName,
    this.timerColor,
    this.timerIcon,
  });

  final String id;
  final String type;
  final String? timerId;
  final String? taskId;
  final String? mindNoteId;
  final String label;
  final int durationMinutes;
  final int durationSeconds;
  final int effectiveMinutes;
  final int plannedSeconds;
  final String startedAt;
  final String endedAt;
  final FocusSessionStatus status;
  final bool completed;
  final String? note;
  final int? flowRating;
  final int interruptions;
  final String? ambientSound;
  final bool strictMode;
  final String deviceType;
  final String? createdAt;
  final String? timerName;
  final String? timerColor;
  final String? timerIcon;

  int get resolvedMinutes =>
      effectiveMinutes > 0 ? effectiveMinutes : durationMinutes;

  factory FocusSession.fromJson(Map<String, dynamic> json) {
    final durationMins = focusParseInt(json['durationMinutes']);
    final durationSecs = focusParseInt(json['durationSeconds']);
    final effective = json['effectiveMinutes'] != null
        ? focusParseInt(json['effectiveMinutes'])
        : (durationSecs > 0 ? (durationSecs / 60).round() : durationMins);

    final rawNote = json['note']?.toString();
    final rawFlow = json['flowRating'];
    int? parsedFlow;
    if (rawFlow != null) {
      final v = focusParseInt(rawFlow);
      if (v >= 1 && v <= 3) parsedFlow = v;
    }

    return FocusSession(
      id: json['id']?.toString() ?? '',
      type: (json['type']?.toString().trim().isNotEmpty ?? false)
          ? json['type'].toString().trim()
          : 'pomodoro',
      timerId: json['timerId']?.toString().trim().isNotEmpty == true
          ? json['timerId'].toString().trim()
          : null,
      taskId: json['taskId']?.toString().trim().isNotEmpty == true
          ? json['taskId'].toString().trim()
          : null,
      mindNoteId: json['mindNoteId']?.toString().trim().isNotEmpty == true
          ? json['mindNoteId'].toString().trim()
          : null,
      label: (json['label']?.toString().trim().isNotEmpty ?? false)
          ? json['label'].toString().trim()
          : 'Focus',
      durationMinutes: durationMins,
      durationSeconds: durationSecs,
      effectiveMinutes: effective,
      plannedSeconds: focusParseInt(json['plannedSeconds'], fallback: 1500),
      startedAt: json['startedAt']?.toString() ?? '',
      endedAt: json['endedAt']?.toString() ?? '',
      status: FocusSessionStatus.fromApi(json['status']),
      completed: focusParseBool(json['completed'], fallback: true),
      note: (rawNote != null && rawNote.trim().isNotEmpty) ? rawNote : null,
      flowRating: parsedFlow,
      interruptions: focusParseInt(json['interruptions']),
      ambientSound: json['ambientSound']?.toString().trim().isNotEmpty == true
          ? json['ambientSound'].toString().trim()
          : null,
      strictMode: focusParseBool(json['strictMode']),
      deviceType: (json['deviceType']?.toString().trim().isNotEmpty ?? false)
          ? json['deviceType'].toString().trim()
          : 'web',
      createdAt: json['createdAt']?.toString(),
      timerName: json['timerName']?.toString().trim().isNotEmpty == true
          ? json['timerName'].toString().trim()
          : null,
      timerColor: json['timerColor']?.toString().trim().isNotEmpty == true
          ? json['timerColor'].toString().trim()
          : null,
      timerIcon: json['timerIcon']?.toString().trim().isNotEmpty == true
          ? json['timerIcon'].toString().trim()
          : null,
    );
  }
}

/// Cross-device synced active session state matching `/api/focus/active-state`.
class ActiveFocusState {
  const ActiveFocusState({
    this.sessionId,
    this.status = EnginePhase.idle,
    this.mode = FocusMode.pomodoro,
    this.timerId,
    this.taskId,
    this.mindNoteId,
    this.label = 'Focus',
    this.startedAt,
    this.pausedAt,
    this.accumulatedPausedSeconds = 0,
    this.plannedSeconds = 1500,
    this.strictMode = false,
    this.deviceId,
    this.updatedAt,
  });

  final String? sessionId;
  final EnginePhase status;
  final FocusMode mode;
  final String? timerId;
  final String? taskId;
  final String? mindNoteId;
  final String label;
  final String? startedAt;
  final String? pausedAt;
  final int accumulatedPausedSeconds;
  final int plannedSeconds;
  final bool strictMode;
  final String? deviceId;
  final String? updatedAt;

  factory ActiveFocusState.fromJson(Map<String, dynamic> json) {
    return ActiveFocusState(
      sessionId: json['sessionId']?.toString(),
      status: EnginePhase.fromApi(json['status']),
      mode: FocusMode.fromApi(json['mode']),
      timerId: json['timerId']?.toString(),
      taskId: json['taskId']?.toString(),
      mindNoteId: json['mindNoteId']?.toString(),
      label: (json['label']?.toString().trim().isNotEmpty ?? false)
          ? json['label'].toString().trim()
          : 'Focus',
      startedAt: json['startedAt']?.toString(),
      pausedAt: json['pausedAt']?.toString(),
      accumulatedPausedSeconds: focusParseInt(json['accumulatedPausedSeconds']),
      plannedSeconds: focusParseInt(json['plannedSeconds'], fallback: 1500),
      strictMode: focusParseBool(json['strictMode']),
      deviceId: json['deviceId']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sessionId': sessionId,
      'status': status.apiValue,
      'mode': mode.apiValue,
      'timerId': timerId,
      'taskId': taskId,
      'mindNoteId': mindNoteId,
      'label': label,
      'startedAt': startedAt,
      'pausedAt': pausedAt,
      'accumulatedPausedSeconds': accumulatedPausedSeconds,
      'plannedSeconds': plannedSeconds,
      'strictMode': strictMode,
      'deviceId': deviceId,
    };
  }
}
