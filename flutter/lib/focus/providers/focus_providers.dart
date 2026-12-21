import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/intl.dart';

import '../../auth/providers/auth_provider.dart';
import '../../planner/providers/planner_providers.dart';
import '../models/focus_enums.dart';
import '../models/focus_session.dart';
import '../models/focus_settings.dart';
import '../models/focus_stats.dart';
import '../models/focus_timer.dart';
import '../services/focus_api_service.dart';
import '../services/focus_audio_engine.dart';
import '../services/focus_sfx.dart';

String formatTodayIsoDate([DateTime? date]) {
  return DateFormat('yyyy-MM-dd').format(date ?? DateTime.now());
}

final focusApiServiceProvider = Provider<FocusApiService>((ref) {
  return FocusApiService();
});

final focusActiveTabProvider = StateProvider<FocusViewTab>((ref) {
  return FocusViewTab.stage;
});

final focusTabDirectionProvider = StateProvider<int>((ref) => 1);

class FocusStatsQuery {
  const FocusStatsQuery({
    this.range = StatsRange.week,
    this.trendsRange = TrendsRange.week,
    this.groupBy = 'timer',
    required this.anchor,
    this.from,
    this.to,
  });

  final StatsRange range;
  final TrendsRange trendsRange;
  final String groupBy; // 'timer' | 'task' | 'mode'
  final String anchor;
  final String? from;
  final String? to;

  FocusStatsQuery copyWith({
    StatsRange? range,
    TrendsRange? trendsRange,
    String? groupBy,
    String? anchor,
    String? from,
    String? to,
    bool clearCustomDates = false,
  }) {
    return FocusStatsQuery(
      range: range ?? this.range,
      trendsRange: trendsRange ?? this.trendsRange,
      groupBy: groupBy ?? this.groupBy,
      anchor: anchor ?? this.anchor,
      from: clearCustomDates ? null : (from ?? this.from),
      to: clearCustomDates ? null : (to ?? this.to),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is FocusStatsQuery &&
        other.range == range &&
        other.trendsRange == trendsRange &&
        other.groupBy == groupBy &&
        other.anchor == anchor &&
        other.from == from &&
        other.to == to;
  }

  @override
  int get hashCode => Object.hash(range, trendsRange, groupBy, anchor, from, to);
}

final focusStatsQueryProvider = StateProvider<FocusStatsQuery>((ref) {
  return FocusStatsQuery(anchor: formatTodayIsoDate());
});

final focusDetoxStateProvider =
    StateProvider<({String? lockedUntil, String? codeHint})>(
  (ref) => (lockedUntil: null, codeHint: null),
);

// ── Timers Provider ─────────────────────────────────────────────

final focusTimersProvider =
    AsyncNotifierProvider<FocusTimersNotifier, List<FocusTimer>>(
  FocusTimersNotifier.new,
);

class FocusTimersNotifier extends AsyncNotifier<List<FocusTimer>> {
  @override
  Future<List<FocusTimer>> build() async {
    final userId = ref.watch(
      authProvider.select((a) => a.valueOrNull?.user?.id),
    );
    if (userId == null) return const [];
    return ref.watch(focusApiServiceProvider).getTimers();
  }

  Future<void> refresh() async {
    try {
      final list = await ref.read(focusApiServiceProvider).getTimers();
      state = AsyncValue.data(list);
    } catch (err, st) {
      if (!state.hasValue) state = AsyncValue.error(err, st);
    }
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
  }) async {
    final created = await ref.read(focusApiServiceProvider).createTimer(
          name: name,
          icon: icon,
          monogram: monogram,
          color: color,
          mode: mode,
          defaultMinutes: defaultMinutes,
          shortBreakMinutes: shortBreakMinutes,
          longBreakMinutes: longBreakMinutes,
          isPinned: isPinned,
        );
    final current = state.valueOrNull ?? const <FocusTimer>[];
    state = AsyncValue.data([...current, created]);
    ref.invalidate(focusStatsProvider);
    return created;
  }

  Future<FocusTimer> updateTimer(
    String id,
    Map<String, dynamic> payload,
  ) async {
    final updated = await ref.read(focusApiServiceProvider).updateTimer(id, payload);
    final current = state.valueOrNull ?? const <FocusTimer>[];
    state = AsyncValue.data(
      current.map((t) => t.id == id ? updated : t).toList(),
    );
    ref.invalidate(focusStatsProvider);
    ref.invalidate(focusTimerDetailProvider);
    return updated;
  }

  Future<void> deleteTimer(String id) async {
    await ref.read(focusApiServiceProvider).deleteTimer(id);
    final current = state.valueOrNull ?? const <FocusTimer>[];
    state = AsyncValue.data(current.where((t) => t.id != id).toList());
    ref.invalidate(focusStatsProvider);
  }
}

// ── Per-Timer Detail Stats Provider ─────────────────────────────

typedef FocusTimerDetailKey = ({
  String timerId,
  TrendsRange period,
  String anchor,
});

final focusTimerDetailProvider = FutureProvider.family<
    TimerDetailStatsResponse, FocusTimerDetailKey>((ref, key) async {
  final userId = ref.watch(
    authProvider.select((a) => a.valueOrNull?.user?.id),
  );
  if (userId == null) {
    return TimerDetailStatsResponse(
      timer: FocusTimer(id: key.timerId, name: 'Focus'),
    );
  }
  return ref.watch(focusApiServiceProvider).getTimerStats(
        key.timerId,
        period: key.period,
        anchor: key.anchor,
      );
});

// ── Sessions Provider ───────────────────────────────────────────

final focusSessionsProvider =
    AsyncNotifierProvider<FocusSessionsNotifier, List<FocusSession>>(
  FocusSessionsNotifier.new,
);

class FocusSessionsNotifier extends AsyncNotifier<List<FocusSession>> {
  @override
  Future<List<FocusSession>> build() async {
    final userId = ref.watch(
      authProvider.select((a) => a.valueOrNull?.user?.id),
    );
    if (userId == null) return const [];
    return ref.watch(focusApiServiceProvider).getSessions(limit: 80);
  }

  Future<void> refresh() async {
    try {
      final list = await ref.read(focusApiServiceProvider).getSessions(limit: 80);
      state = AsyncValue.data(list);
    } catch (err, st) {
      if (!state.hasValue) state = AsyncValue.error(err, st);
    }
  }

  Future<FocusSession> createSession(Map<String, dynamic> payload) async {
    final created = await ref.read(focusApiServiceProvider).createSession(payload);
    final current = state.valueOrNull ?? const <FocusSession>[];
    state = AsyncValue.data([created, ...current]);
    unawaited(ref.read(focusTimersProvider.notifier).refresh());
    ref.invalidate(focusStatsProvider);
    ref.invalidate(focusTimerDetailProvider);
    return created;
  }

  Future<FocusSession> updateSession(
    String id,
    Map<String, dynamic> payload,
  ) async {
    final updated = await ref.read(focusApiServiceProvider).updateSession(id, payload);
    final current = state.valueOrNull ?? const <FocusSession>[];
    state = AsyncValue.data(
      current.map((s) => s.id == id ? updated : s).toList(),
    );
    ref.invalidate(focusStatsProvider);
    return updated;
  }

  Future<void> deleteSession(String id) async {
    await ref.read(focusApiServiceProvider).deleteSession(id);
    final current = state.valueOrNull ?? const <FocusSession>[];
    state = AsyncValue.data(current.where((s) => s.id != id).toList());
    unawaited(ref.read(focusTimersProvider.notifier).refresh());
    ref.invalidate(focusStatsProvider);
    ref.invalidate(focusTimerDetailProvider);
  }
}

// ── Stats Telemetry Provider ────────────────────────────────────

final focusStatsProvider = FutureProvider<FocusStatsResponse>((ref) async {
  final userId = ref.watch(
    authProvider.select((a) => a.valueOrNull?.user?.id),
  );
  if (userId == null) return const FocusStatsResponse();
  final q = ref.watch(focusStatsQueryProvider);
  return ref.watch(focusApiServiceProvider).getStats(
        range: q.range,
        trendsRange: q.trendsRange,
        groupBy: q.groupBy,
        anchor: q.anchor,
        from: q.range == StatsRange.custom ? q.from : null,
        to: q.range == StatsRange.custom ? q.to : null,
      );
});

// ── Settings Provider ───────────────────────────────────────────

final focusSettingsProvider =
    AsyncNotifierProvider<FocusSettingsNotifier, FocusSettings>(
  FocusSettingsNotifier.new,
);

class FocusSettingsNotifier extends AsyncNotifier<FocusSettings> {
  @override
  Future<FocusSettings> build() async {
    final userId = ref.watch(
      authProvider.select((a) => a.valueOrNull?.user?.id),
    );
    if (userId == null) return const FocusSettings();
    final settings = await ref.watch(focusApiServiceProvider).getSettings();
    FocusSfx.instance.setEnabled(settings.uiSfxEnabled);
    return settings;
  }

  Future<void> refresh() async {
    try {
      final settings = await ref.read(focusApiServiceProvider).getSettings();
      FocusSfx.instance.setEnabled(settings.uiSfxEnabled);
      state = AsyncValue.data(settings);
    } catch (_) {}
  }

  Future<FocusSettings> updatePartial(Map<String, dynamic> partial) async {
    final prev = state.valueOrNull ?? const FocusSettings();
    // Apply optimistic uiSfx toggle immediately
    if (partial.containsKey('uiSfxEnabled')) {
      FocusSfx.instance.setEnabled(focusParseBool(partial['uiSfxEnabled']));
    }
    try {
      final updated = await ref.read(focusApiServiceProvider).updateSettings(partial);
      FocusSfx.instance.setEnabled(updated.uiSfxEnabled);
      state = AsyncValue.data(updated);
      ref.invalidate(focusStatsProvider);
      return updated;
    } catch (_) {
      FocusSfx.instance.setEnabled(prev.uiSfxEnabled);
      state = AsyncValue.data(prev);
      rethrow;
    }
  }
}

// ── Focus Engine State & Notifier ───────────────────────────────

class CompletedSessionReceipt {
  const CompletedSessionReceipt({
    required this.session,
    required this.recommendedBreakMinutes,
    this.linkedTaskId,
    this.linkedTaskTitle,
  });

  final FocusSession session;
  final int recommendedBreakMinutes;
  final String? linkedTaskId;
  final String? linkedTaskTitle;
}

class FocusEngineState {
  const FocusEngineState({
    this.phase = EnginePhase.idle,
    this.mode = FocusMode.pomodoro,
    this.plannedMinutes = 25,
    this.elapsedSeconds = 0,
    this.breakTargetSeconds = 300,
    this.completedCycles = 0,
    this.selectedTimerId,
    this.linkedTask,
    this.linkedMindNote,
    this.focusNotes = const [],
    this.interruptions = 0,
    this.isZenFullscreen = false,
    this.soundMix = const {},
    this.isSoundMuted = false,
    this.completionReceipt,
    this.strictModeGraceWarning = false,
    this.strictViolationMessage,
  });

  final EnginePhase phase;
  final FocusMode mode;
  final int plannedMinutes;
  final int elapsedSeconds;
  final int breakTargetSeconds;
  final int completedCycles;
  final String? selectedTimerId;
  final ({String id, String title})? linkedTask;
  final ({String id, String title})? linkedMindNote;
  final List<String> focusNotes;
  final int interruptions;
  final bool isZenFullscreen;
  final Map<String, double> soundMix;
  final bool isSoundMuted;
  final CompletedSessionReceipt? completionReceipt;
  final bool strictModeGraceWarning;
  final String? strictViolationMessage;

  int get plannedSeconds => phase == EnginePhase.breakPhase
      ? breakTargetSeconds
      : max(60, plannedMinutes * 60);

  int get remainingSeconds {
    if (mode == FocusMode.pomodoro || phase == EnginePhase.breakPhase) {
      return max(0, plannedSeconds - elapsedSeconds);
    }
    return elapsedSeconds;
  }

  double get progressFraction {
    if (phase == EnginePhase.breakPhase || mode == FocusMode.pomodoro) {
      if (plannedSeconds <= 0) return 0.0;
      return (elapsedSeconds / plannedSeconds).clamp(0.0, 1.0);
    }
    return (elapsedSeconds % 60) / 60.0;
  }

  int get activeSoundCount =>
      soundMix.values.where((v) => v > 0.01).length;

  int get flowtimeEarnedBreakMinutes =>
      max(3, (elapsedSeconds / 60.0 / 5.0).round());

  FocusEngineState copyWith({
    EnginePhase? phase,
    FocusMode? mode,
    int? plannedMinutes,
    int? elapsedSeconds,
    int? breakTargetSeconds,
    int? completedCycles,
    String? selectedTimerId,
    bool clearSelectedTimerId = false,
    ({String id, String title})? linkedTask,
    bool clearLinkedTask = false,
    ({String id, String title})? linkedMindNote,
    bool clearLinkedMindNote = false,
    List<String>? focusNotes,
    int? interruptions,
    bool? isZenFullscreen,
    Map<String, double>? soundMix,
    bool? isSoundMuted,
    CompletedSessionReceipt? completionReceipt,
    bool clearCompletionReceipt = false,
    bool? strictModeGraceWarning,
    String? strictViolationMessage,
    bool clearStrictViolationMessage = false,
  }) {
    return FocusEngineState(
      phase: phase ?? this.phase,
      mode: mode ?? this.mode,
      plannedMinutes: plannedMinutes ?? this.plannedMinutes,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      breakTargetSeconds: breakTargetSeconds ?? this.breakTargetSeconds,
      completedCycles: completedCycles ?? this.completedCycles,
      selectedTimerId: clearSelectedTimerId
          ? null
          : (selectedTimerId ?? this.selectedTimerId),
      linkedTask: clearLinkedTask ? null : (linkedTask ?? this.linkedTask),
      linkedMindNote:
          clearLinkedMindNote ? null : (linkedMindNote ?? this.linkedMindNote),
      focusNotes: focusNotes ?? this.focusNotes,
      interruptions: interruptions ?? this.interruptions,
      isZenFullscreen: isZenFullscreen ?? this.isZenFullscreen,
      soundMix: soundMix ?? this.soundMix,
      isSoundMuted: isSoundMuted ?? this.isSoundMuted,
      completionReceipt: clearCompletionReceipt
          ? null
          : (completionReceipt ?? this.completionReceipt),
      strictModeGraceWarning:
          strictModeGraceWarning ?? this.strictModeGraceWarning,
      strictViolationMessage: clearStrictViolationMessage
          ? null
          : (strictViolationMessage ?? this.strictViolationMessage),
    );
  }
}

final focusEngineProvider =
    NotifierProvider<FocusEngineNotifier, FocusEngineState>(
  FocusEngineNotifier.new,
);

class FocusEngineNotifier extends Notifier<FocusEngineState>
    with WidgetsBindingObserver {
  static const _deviceIdStorageKey = 'lifesolver_focus_device_id';
  static const _secureStorage = FlutterSecureStorage();

  DateTime? _startedAt;
  DateTime? _pausedAt;
  Duration _accumulatedPaused = Duration.zero;
  String? _sessionId;
  bool _finishing = false;
  bool _observerAttached = false;
  bool _appliedInitialSettings = false;
  String _deviceId = 'mobile';

  Timer? _tickTimer;
  Timer? _autoFullscreenTimer;
  Timer? _strictAwayTimer;
  Timer? _syncPollTimer;

  @override
  FocusEngineState build() {
    // Watch active userId so any logout or account switch resets all in-memory
    // timers & links cleanly and restores only the newly authenticated user's session.
    final userId = ref.watch(
      authProvider.select((a) => a.valueOrNull?.user?.id),
    );
    _cancelAllTimers();
    _startedAt = null;
    _pausedAt = null;
    _accumulatedPaused = Duration.zero;
    _sessionId = null;
    _finishing = false;
    _appliedInitialSettings = false;

    _ensureObserverAttached();
    _initDeviceId();
    if (userId != null) {
      _startSyncPoller();
      Future.microtask(() => _pollRemoteActiveState(allowSameDevice: true));
    }

    ref.listen<AsyncValue<FocusSettings>>(focusSettingsProvider, (_, next) {
      final s = next.valueOrNull;
      if (s != null) {
        _applyLoadedSettings(s);
      }
    });

    ref.onDispose(() {
      if (_observerAttached) {
        WidgetsBinding.instance.removeObserver(this);
        _observerAttached = false;
      }
      _cancelAllTimers();
    });

    if (userId == null) {
      return const FocusEngineState();
    }

    final initialSettings = ref.read(focusSettingsProvider).valueOrNull;
    if (initialSettings != null) {
      FocusSfx.instance.setEnabled(initialSettings.uiSfxEnabled);
      return FocusEngineState(
        plannedMinutes: initialSettings.pomoMinutes,
        soundMix: Map<String, double>.from(initialSettings.soundscapeMix),
      );
    }

    return const FocusEngineState();
  }

  void _ensureObserverAttached() {
    if (!_observerAttached) {
      WidgetsBinding.instance.addObserver(this);
      _observerAttached = true;
    }
  }

  Future<void> _initDeviceId() async {
    try {
      final saved = await _secureStorage.read(key: _deviceIdStorageKey);
      if (saved != null && saved.isNotEmpty) {
        _deviceId = saved;
        return;
      }
      final rnd = Random();
      final hex = List.generate(8, (_) => rnd.nextInt(16).toRadixString(16)).join();
      _deviceId = 'mob_$hex';
      await _secureStorage.write(key: _deviceIdStorageKey, value: _deviceId);
    } catch (_) {
      _deviceId = 'mobile';
    }
  }

  void _applyLoadedSettings(FocusSettings s) {
    FocusSfx.instance.setEnabled(s.uiSfxEnabled);
    if (!_appliedInitialSettings) {
      _appliedInitialSettings = true;
      var nextState = state;
      if (state.phase == EnginePhase.idle && state.selectedTimerId == null) {
        nextState = nextState.copyWith(plannedMinutes: s.pomoMinutes);
      }
      if (state.soundMix.isEmpty && s.soundscapeMix.isNotEmpty) {
        nextState = nextState.copyWith(
          soundMix: Map<String, double>.from(s.soundscapeMix),
        );
      }
      state = nextState;
    }
  }

  FocusSettings get _settings =>
      ref.read(focusSettingsProvider).valueOrNull ?? const FocusSettings();

  bool get _isAuthenticated =>
      ref.read(authProvider).valueOrNull?.user?.id != null;

  FocusTimer? get activeTimer {
    final id = state.selectedTimerId;
    if (id == null) return null;
    final timers = ref.read(focusTimersProvider).valueOrNull ?? const <FocusTimer>[];
    for (final t in timers) {
      if (t.id == id) return t;
    }
    return null;
  }

  String resolveActiveLabel([List<FocusTimer>? timersOverride]) {
    if (state.phase == EnginePhase.breakPhase) return 'Recovery Break';
    if (state.linkedTask != null) return state.linkedTask!.title;
    if (state.linkedMindNote != null) return state.linkedMindNote!.title;
    final id = state.selectedTimerId;
    if (id != null) {
      final list = timersOverride ??
          ref.read(focusTimersProvider).valueOrNull ??
          const <FocusTimer>[];
      for (final t in list) {
        if (t.id == id) return t.name;
      }
    }
    return 'Focus';
  }

  String resolveActiveColor([List<FocusTimer>? timersOverride]) {
    if (state.phase == EnginePhase.breakPhase) return '#10b981';
    final id = state.selectedTimerId;
    if (id != null) {
      final list = timersOverride ??
          ref.read(focusTimersProvider).valueOrNull ??
          const <FocusTimer>[];
      for (final t in list) {
        if (t.id == id) return t.color;
      }
    }
    return '#8b5cf6';
  }

  void _cancelAllTimers() {
    _tickTimer?.cancel();
    _tickTimer = null;
    _autoFullscreenTimer?.cancel();
    _autoFullscreenTimer = null;
    _strictAwayTimer?.cancel();
    _strictAwayTimer = null;
    _syncPollTimer?.cancel();
    _syncPollTimer = null;
  }

  // ── WidgetsBindingObserver Strict Mode Background Detection ───

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _handleLifecycleChange(state);
  }

  void _handleLifecycleChange(AppLifecycleState lifecycleState) {
    if (state.phase != EnginePhase.running || !_settings.strictMode) return;

    final isBackgrounded = lifecycleState == AppLifecycleState.paused ||
        lifecycleState == AppLifecycleState.inactive ||
        lifecycleState == AppLifecycleState.hidden;

    if (isBackgrounded) {
      if (_strictAwayTimer != null) return;
      state = state.copyWith(
        interruptions: state.interruptions + 1,
        strictModeGraceWarning: true,
      );
      FocusSfx.instance.playStopThud();
      _strictAwayTimer = Timer(const Duration(seconds: 4), () {
        _strictAwayTimer = null;
        if (state.phase == EnginePhase.running && _settings.strictMode) {
          state = state.copyWith(
            strictModeGraceWarning: false,
            strictViolationMessage:
                'Strict Mode violation: you left Focus for >4s. Session marked abandoned.',
          );
          unawaited(stopSession(markAbandoned: true));
        }
      });
    } else if (lifecycleState == AppLifecycleState.resumed) {
      if (_strictAwayTimer != null) {
        _strictAwayTimer!.cancel();
        _strictAwayTimer = null;
      }
      if (state.strictModeGraceWarning) {
        state = state.copyWith(strictModeGraceWarning: false);
      }
      _recomputeTick();
    }
  }

  // ── Drift-Free Clock Loop ───────────────────────────────────────

  void _startTicker() {
    _tickTimer?.cancel();
    _recomputeTick();
    _tickTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      _recomputeTick();
    });
  }

  void _stopTicker() {
    _tickTimer?.cancel();
    _tickTimer = null;
  }

  void _recomputeTick() {
    if (state.phase != EnginePhase.running &&
        state.phase != EnginePhase.breakPhase) {
      return;
    }
    final started = _startedAt;
    if (started == null) return;

    final elapsedMs = DateTime.now().difference(started).inMilliseconds -
        _accumulatedPaused.inMilliseconds;
    final elapsedSec = max(0, elapsedMs ~/ 1000);

    if (elapsedSec != state.elapsedSeconds) {
      state = state.copyWith(elapsedSeconds: elapsedSec);
    }

    if ((state.mode == FocusMode.pomodoro ||
            state.phase == EnginePhase.breakPhase) &&
        elapsedSec >= state.plannedSeconds) {
      unawaited(_finishSession(abandoned: false));
    }
  }

  void _scheduleAutoFullscreenIfEnabled() {
    _autoFullscreenTimer?.cancel();
    _autoFullscreenTimer = null;
    if (!_settings.autoFullscreen) return;
    _autoFullscreenTimer = Timer(const Duration(seconds: 5), () {
      if (state.phase == EnginePhase.running) {
        state = state.copyWith(isZenFullscreen: true);
      }
    });
  }

  // ── Cross-Device Active State Sync ──────────────────────────────

  void _startSyncPoller() {
    _syncPollTimer?.cancel();
    _syncPollTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      unawaited(_pollRemoteActiveState());
    });
  }

  Future<void> _pollRemoteActiveState({bool allowSameDevice = false}) async {
    if (!_isAuthenticated ||
        !_settings.syncAcrossDevices ||
        state.phase != EnginePhase.idle) {
      return;
    }
    try {
      final remote = await ref.read(focusApiServiceProvider).getActiveState();
      if ((remote.status == EnginePhase.running || remote.status == EnginePhase.paused) &&
          remote.startedAt != null &&
          (allowSameDevice || remote.deviceId != _deviceId)) {
        final parsedStart = DateTime.tryParse(remote.startedAt!);
        if (parsedStart != null &&
            DateTime.now().difference(parsedStart).inHours < 12) {
          _startedAt = parsedStart;
          _pausedAt = remote.pausedAt != null ? DateTime.tryParse(remote.pausedAt!) : null;
          _accumulatedPaused =
              Duration(seconds: remote.accumulatedPausedSeconds);
          _sessionId = remote.sessionId;
          state = state.copyWith(
            mode: remote.mode,
            plannedMinutes: max(1, (remote.plannedSeconds / 60).round()),
            selectedTimerId: remote.timerId,
            clearSelectedTimerId: remote.timerId == null,
            linkedMindNote: remote.mindNoteId != null
                ? (id: remote.mindNoteId!, title: remote.label)
                : null,
            linkedTask: remote.taskId != null
                ? (id: remote.taskId!, title: remote.label)
                : null,
            phase: remote.status,
            strictModeGraceWarning: false,
          );
          if (remote.status == EnginePhase.running) {
            _startTicker();
          } else {
            _recomputeTick();
          }
          unawaited(ref.read(focusTimersProvider.notifier).refresh());
        }
      }
    } catch (_) {
      // Ignore transient poll errors
    }
  }

  Future<void> _pushServerActiveState(
    EnginePhase nextPhase, {
    String? startedAtIso,
    String? pausedAtIso,
  }) async {
    if (!_isAuthenticated || !_settings.syncAcrossDevices) return;
    try {
      await ref.read(focusApiServiceProvider).syncActiveState({
        'sessionId': _sessionId,
        'status': nextPhase.apiValue,
        'mode': state.mode.apiValue,
        'timerId': state.selectedTimerId,
        'taskId': state.linkedTask?.id,
        'mindNoteId': state.linkedMindNote?.id,
        'label': resolveActiveLabel(),
        'startedAt': startedAtIso ?? _startedAt?.toUtc().toIso8601String(),
        'pausedAt': pausedAtIso ?? _pausedAt?.toUtc().toIso8601String(),
        'accumulatedPausedSeconds': _accumulatedPaused.inSeconds,
        'plannedSeconds': state.plannedSeconds,
        'strictMode': _settings.strictMode,
        'deviceId': _deviceId,
      });
    } catch (_) {
      // Non-fatal sync
    }
  }

  // ── Session Lifecycle Controls ──────────────────────────────────

  void startSession({FocusTimer? overrideTimer}) {
    if (overrideTimer != null) {
      state = state.copyWith(
        selectedTimerId: overrideTimer.id,
        mode: overrideTimer.mode,
        plannedMinutes: overrideTimer.defaultMinutes,
      );
    }

    final rnd = Random();
    final randHex = List.generate(10, (_) => rnd.nextInt(16).toRadixString(16)).join();
    _sessionId = 'ses_$randHex';
    _startedAt = DateTime.now();
    _pausedAt = null;
    _accumulatedPaused = Duration.zero;

    state = state.copyWith(
      elapsedSeconds: 0,
      interruptions: 0,
      clearCompletionReceipt: true,
      clearStrictViolationMessage: true,
      strictModeGraceWarning: false,
      phase: EnginePhase.running,
    );

    FocusSfx.instance.playStartChime();
    unawaited(FocusAudioEngine.instance.applyMix(state.soundMix, muted: state.isSoundMuted));
    _startTicker();
    _scheduleAutoFullscreenIfEnabled();

    unawaited(_pushServerActiveState(
      EnginePhase.running,
      startedAtIso: _startedAt!.toUtc().toIso8601String(),
      pausedAtIso: null,
    ));
  }

  /// Launches a Mind/Study-linked Focus session directly from Keep Notes,
  /// Study Canvas, Flashcards, or MCQ practice, applying the chosen relaxing mix.
  void startStudyFocus({
    String? mindNoteId,
    required String title,
    required int minutes,
    required FocusMode mode,
    String? presetId,
  }) {
    final timers = ref.read(focusTimersProvider).valueOrNull ?? const <FocusTimer>[];
    FocusTimer? studyTimer;
    for (final t in timers) {
      if (t.name.toLowerCase().contains('study') || t.icon == 'book-open') {
        studyTimer = t;
        break;
      }
    }

    final nextMix = Map<String, double>.from(state.soundMix);
    if (presetId != null) {
      for (final preset in kFocusStudyPresets) {
        if (preset.id == presetId) {
          for (final layer in kFocusSoundLayers) {
            nextMix[layer.id] = preset.mix[layer.id] ?? 0.0;
          }
          break;
        }
      }
    }

    final rnd = Random();
    final randHex = List.generate(10, (_) => rnd.nextInt(16).toRadixString(16)).join();
    _sessionId = 'ses_$randHex';
    _startedAt = DateTime.now();
    _pausedAt = null;
    _accumulatedPaused = Duration.zero;

    state = state.copyWith(
      selectedTimerId: studyTimer?.id,
      clearSelectedTimerId: studyTimer == null,
      clearLinkedTask: true,
      linkedMindNote: (id: mindNoteId ?? 'study_${DateTime.now().millisecondsSinceEpoch}', title: title),
      mode: mode,
      plannedMinutes: minutes.clamp(1, 360),
      soundMix: nextMix,
      elapsedSeconds: 0,
      interruptions: 0,
      clearCompletionReceipt: true,
      clearStrictViolationMessage: true,
      strictModeGraceWarning: false,
      phase: EnginePhase.running,
    );

    FocusSfx.instance.playStartChime();
    unawaited(FocusAudioEngine.instance.applyMix(nextMix, muted: state.isSoundMuted));
    _startTicker();
    _scheduleAutoFullscreenIfEnabled();

    unawaited(_pushServerActiveState(
      EnginePhase.running,
      startedAtIso: _startedAt!.toUtc().toIso8601String(),
      pausedAtIso: null,
    ));
  }

  void pauseSession() {
    if (state.phase != EnginePhase.running &&
        state.phase != EnginePhase.breakPhase) {
      return;
    }
    _pausedAt = DateTime.now();
    _stopTicker();
    _autoFullscreenTimer?.cancel();
    _strictAwayTimer?.cancel();
    state = state.copyWith(
      phase: EnginePhase.paused,
      strictModeGraceWarning: false,
    );
    FocusSfx.instance.playStopThud();
    unawaited(FocusAudioEngine.instance.setMuted(true));
    unawaited(_pushServerActiveState(
      EnginePhase.paused,
      pausedAtIso: _pausedAt!.toUtc().toIso8601String(),
    ));
  }

  void resumeSession() {
    if (state.phase != EnginePhase.paused) return;
    if (_pausedAt != null) {
      _accumulatedPaused += DateTime.now().difference(_pausedAt!);
      _pausedAt = null;
    }
    state = state.copyWith(phase: EnginePhase.running);
    FocusSfx.instance.playPop(positive: true);
    unawaited(FocusAudioEngine.instance.setMuted(state.isSoundMuted));
    _startTicker();
    _scheduleAutoFullscreenIfEnabled();
    unawaited(_pushServerActiveState(EnginePhase.running, pausedAtIso: null));
  }

  Future<void> stopSession({bool markAbandoned = false}) async {
    await _finishSession(abandoned: markAbandoned);
  }

  Future<void> _finishSession({required bool abandoned}) async {
    if (_finishing) return;
    _finishing = true;

    try {
      final now = DateTime.now();
      final int actualSeconds;
      if (_startedAt != null) {
        final effectiveEnd = _pausedAt ?? now;
        final rawMs = effectiveEnd.difference(_startedAt!).inMilliseconds -
            _accumulatedPaused.inMilliseconds;
        actualSeconds = max(0, (rawMs / 1000).round());
      } else {
        actualSeconds = state.elapsedSeconds;
      }

      final wasBreak = state.phase == EnginePhase.breakPhase;
      final savedMode = state.mode;
      final savedTimerId = state.selectedTimerId;
      final savedTask = state.linkedTask;
      final savedMindNote = state.linkedMindNote;
      final savedLabel = resolveActiveLabel();
      final savedPlannedSeconds = state.plannedSeconds;
      final savedNotes = List<String>.from(state.focusNotes);
      final savedInterruptions = state.interruptions;
      final savedSoundMix = Map<String, double>.from(state.soundMix);

      _stopTicker();
      unawaited(FocusAudioEngine.instance.stopAll());
      _autoFullscreenTimer?.cancel();
      _strictAwayTimer?.cancel();
      _strictAwayTimer = null;
      _startedAt = null;
      _pausedAt = null;
      _accumulatedPaused = Duration.zero;

      state = state.copyWith(
        phase: EnginePhase.idle,
        elapsedSeconds: 0,
        isZenFullscreen: false,
        strictModeGraceWarning: false,
      );

      unawaited(_pushServerActiveState(
        EnginePhase.idle,
        startedAtIso: null,
        pausedAtIso: null,
      ));

      if (wasBreak) {
        FocusSfx.instance.playCompleteChime();
        if (_settings.autoStartNextPomo) {
          startSession();
        }
        return;
      }

      if (abandoned) {
        FocusSfx.instance.playStopThud();
      } else {
        FocusSfx.instance.playCompleteChime();
      }

      if (actualSeconds >= 10 && _isAuthenticated) {
        final durationMinutes = max(1, (actualSeconds / 60).round());
        final activeLayers = savedSoundMix.entries
            .where((e) => e.value > 0.05)
            .map((e) => e.key)
            .join(',');

        final created = await ref.read(focusSessionsProvider.notifier).createSession({
          'type': savedMode.apiValue,
          'timerId': savedTimerId,
          'taskId': savedTask?.id,
          'mindNoteId': savedMindNote?.id,
          'label': savedLabel,
          'durationMinutes': durationMinutes,
          'durationSeconds': actualSeconds,
          'plannedSeconds': savedPlannedSeconds,
          'startedAt': now
              .subtract(Duration(seconds: actualSeconds))
              .toUtc()
              .toIso8601String(),
          'endedAt': now.toUtc().toIso8601String(),
          'status': abandoned ? 'abandoned' : 'completed',
          'note': savedNotes.isNotEmpty ? savedNotes.join('\n') : null,
          'interruptions': savedInterruptions,
          'ambientSound': activeLayers.isNotEmpty ? activeLayers : null,
          'strictMode': _settings.strictMode,
          'deviceType': 'mobile',
        });

        final nextCycles = state.completedCycles + (abandoned ? 0 : 1);
        state = state.copyWith(completedCycles: nextCycles);

        if (!abandoned) {
          final recommendedBreak = savedMode == FocusMode.flowtime
              ? max(3, (durationMinutes / 5).round())
              : (nextCycles % max(1, _settings.longBreakInterval) == 0
                  ? _settings.longBreakMinutes
                  : _settings.shortBreakMinutes);

          state = state.copyWith(
            completionReceipt: CompletedSessionReceipt(
              session: created,
              recommendedBreakMinutes: recommendedBreak,
              linkedTaskId: savedTask?.id,
              linkedTaskTitle: savedTask?.title,
            ),
          );

          if (_settings.autoStartBreak) {
            startBreak(minutes: recommendedBreak);
          }
        }
      }
    } finally {
      _finishing = false;
    }
  }

  void startBreak({int? minutes}) {
    final mins = minutes ?? _settings.shortBreakMinutes;
    _startedAt = DateTime.now();
    _pausedAt = null;
    _accumulatedPaused = Duration.zero;
    state = state.copyWith(
      breakTargetSeconds: max(60, mins * 60),
      elapsedSeconds: 0,
      clearCompletionReceipt: true,
      phase: EnginePhase.breakPhase,
    );
    FocusSfx.instance.playStartChime();
    _startTicker();
  }

  void skipBreak() {
    _stopTicker();
    _startedAt = null;
    _pausedAt = null;
    _accumulatedPaused = Duration.zero;
    state = state.copyWith(
      phase: EnginePhase.idle,
      elapsedSeconds: 0,
    );
    FocusSfx.instance.playPop(positive: false);
  }

  void setMode(FocusMode mode) {
    if (state.phase != EnginePhase.idle) return;
    FocusSfx.instance.playTick();
    state = state.copyWith(mode: mode);
  }

  void setPlannedMinutes(int minutes) {
    final clamped = minutes.clamp(1, 360);
    state = state.copyWith(plannedMinutes: clamped);
    FocusSfx.instance.playPop(positive: true);
  }

  void selectTimer(FocusTimer? timer) {
    if (timer == null) {
      state = state.copyWith(clearSelectedTimerId: true);
    } else {
      state = state.copyWith(
        selectedTimerId: timer.id,
        mode: state.phase == EnginePhase.idle ? timer.mode : state.mode,
        plannedMinutes: state.phase == EnginePhase.idle
            ? timer.defaultMinutes
            : state.plannedMinutes,
      );
    }
    FocusSfx.instance.playPop(positive: true);
  }

  void setLinkedTask(({String id, String title})? task) {
    if (task == null) {
      state = state.copyWith(clearLinkedTask: true);
    } else {
      state = state.copyWith(
        linkedTask: task,
        clearLinkedMindNote: true,
      );
    }
    FocusSfx.instance.playPop(positive: true);
  }

  void setLinkedMindNote(({String id, String title})? note) {
    if (note == null) {
      state = state.copyWith(clearLinkedMindNote: true);
    } else {
      state = state.copyWith(
        linkedMindNote: note,
        clearLinkedTask: true,
      );
    }
    FocusSfx.instance.playPop(positive: true);
  }

  void clearLinkedTarget() {
    state = state.copyWith(
      clearSelectedTimerId: true,
      clearLinkedTask: true,
      clearLinkedMindNote: true,
    );
    FocusSfx.instance.playPop(positive: false);
  }

  void setZenFullscreen(bool open) {
    FocusSfx.instance.playSwoosh();
    state = state.copyWith(isZenFullscreen: open);
  }

  void clearStrictViolationMessage() {
    state = state.copyWith(clearStrictViolationMessage: true);
  }

  // ── Focus Notes / Distraction Parking Lot ───────────────────────

  void addFocusNote(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return;
    state = state.copyWith(focusNotes: [clean, ...state.focusNotes]);
    FocusSfx.instance.playPop(positive: true);
  }

  void removeFocusNote(int index) {
    if (index < 0 || index >= state.focusNotes.length) return;
    final next = List<String>.from(state.focusNotes)..removeAt(index);
    state = state.copyWith(focusNotes: next);
    FocusSfx.instance.playTick();
  }

  void clearFocusNotes() {
    state = state.copyWith(focusNotes: const []);
  }

  Future<void> parkNoteToTask(int index, String title) async {
    await ref.read(focusApiServiceProvider).parkToTask(title: title);
    removeFocusNote(index);
    FocusSfx.instance.playCompleteChime();
    ref.invalidate(tasksProvider);
    ref.invalidate(plannerListsProvider);
  }

  // ── Soundscape Mix State ────────────────────────────────────────

  void setSoundVolume(String layerId, double volume) {
    final next = Map<String, double>.from(state.soundMix);
    next[layerId] = volume.clamp(0.0, 1.0);
    state = state.copyWith(soundMix: next);
    unawaited(FocusAudioEngine.instance.applyMix(next, muted: state.isSoundMuted));
  }

  void applySoundPreset(Map<String, double> preset) {
    final next = <String, double>{};
    for (final l in kFocusSoundLayers) {
      next[l.id] = (preset[l.id] ?? 0.0).clamp(0.0, 1.0);
    }
    state = state.copyWith(soundMix: next);
    FocusSfx.instance.playPop(positive: true);
    unawaited(FocusAudioEngine.instance.applyMix(next, muted: state.isSoundMuted));
  }

  void toggleSoundMute() {
    final next = !state.isSoundMuted;
    state = state.copyWith(isSoundMuted: next);
    FocusSfx.instance.playPop(positive: !next);
    unawaited(FocusAudioEngine.instance.setMuted(next));
  }

  Future<void> saveDefaultSoundMix() async {
    await ref.read(focusSettingsProvider.notifier).updatePartial({
      'soundscapeMix': state.soundMix,
    });
    FocusSfx.instance.playCompleteChime();
  }

  // ── Post-Session Completion Feedback ────────────────────────────

  void dismissCompletionReceipt() {
    state = state.copyWith(clearCompletionReceipt: true);
  }

  Future<void> rateCompletedSession(
    int rating, {
    bool markTaskDone = false,
  }) async {
    final receipt = state.completionReceipt;
    if (receipt == null) return;

    await ref.read(focusSessionsProvider.notifier).updateSession(
      receipt.session.id,
      {'flowRating': rating},
    );

    if (markTaskDone && receipt.linkedTaskId != null) {
      await ref
          .read(focusApiServiceProvider)
          .markPlannerTaskDone(receipt.linkedTaskId!);
      ref.invalidate(tasksProvider);
      ref.invalidate(plannerListsProvider);
    }

    FocusSfx.instance.playPop(positive: true);
    state = state.copyWith(clearCompletionReceipt: true);
  }
}
