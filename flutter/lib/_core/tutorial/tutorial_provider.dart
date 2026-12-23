import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import '../../auth/providers/auth_provider.dart';
import 'tutorial_models.dart';

/// Persisted tutorial & onboarding state per authenticated user.
class AppTutorialState {
  const AppTutorialState({
    this.userId,
    this.hydrated = false,
    this.seenModules = const {},
    this.activeSteps = const [],
    this.activeIndex = 0,
    this.activeModule,
    this.isFullTour = false,
  });

  final String? userId;
  final bool hydrated;
  final Set<TutorialModule> seenModules;
  final List<TutorialStep> activeSteps;
  final int activeIndex;
  final TutorialModule? activeModule;
  final bool isFullTour;

  bool get isVisible => activeSteps.isNotEmpty && activeIndex < activeSteps.length;

  TutorialStep? get currentStep =>
      isVisible ? activeSteps[activeIndex] : null;

  bool hasSeen(TutorialModule module) => seenModules.contains(module);

  AppTutorialState copyWith({
    String? userId,
    bool? hydrated,
    Set<TutorialModule>? seenModules,
    List<TutorialStep>? activeSteps,
    int? activeIndex,
    TutorialModule? activeModule,
    bool clearActiveModule = false,
    bool? isFullTour,
  }) {
    return AppTutorialState(
      userId: userId ?? this.userId,
      hydrated: hydrated ?? this.hydrated,
      seenModules: seenModules ?? this.seenModules,
      activeSteps: activeSteps ?? this.activeSteps,
      activeIndex: activeIndex ?? this.activeIndex,
      activeModule:
          clearActiveModule ? null : (activeModule ?? this.activeModule),
      isFullTour: isFullTour ?? this.isFullTour,
    );
  }
}

/// Manages per-user first-visit guided tutorials and on-demand replays.
class AppTutorialNotifier extends Notifier<AppTutorialState> {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );
  static const _legacyStorage = FlutterSecureStorage();
  static String _keyFor(String userId) => 'lifesolver_tutorial_seen_v1_$userId';

  static final Map<String, Set<TutorialModule>> _seenByUserMem = {};
  static final Set<String> _hydratedUsers = {};
  static Future<File?>? _stateFileFuture;

  String? _loadedUserId;

  static Future<File?> _getStateFile() {
    return _stateFileFuture ??= _resolveStateFile();
  }

  static Future<File?> _resolveStateFile() async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/lifesolver_offline_v1');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return File('${dir.path}/tutorial_state.json');
    } catch (_) {
      return null;
    }
  }

  static Set<TutorialModule> _decodeModuleSet(dynamic decoded) {
    final result = <TutorialModule>{};
    if (decoded is List) {
      for (final item in decoded) {
        final name = item?.toString();
        for (final m in TutorialModule.values) {
          if (m.name == name) result.add(m);
        }
      }
    }
    return result;
  }

  static Future<Map<String, dynamic>> _readAllFromFile() async {
    try {
      final f = await _getStateFile();
      if (f != null && await f.exists()) {
        final decoded = jsonDecode(await f.readAsString());
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      }
    } catch (_) {}
    return <String, dynamic>{};
  }

  static Future<void> _writeUserToFile(
    String userId,
    Set<TutorialModule> seen,
  ) async {
    try {
      final f = await _getStateFile();
      if (f == null) return;
      final map = await _readAllFromFile();
      map[userId] = seen.map((m) => m.name).toList();
      await f.writeAsString(jsonEncode(map), flush: true);
    } catch (_) {}
  }

  @override
  AppTutorialState build() {
    final userId = ref.watch(
      authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
    );
    if (userId == null || userId.isEmpty) {
      _loadedUserId = null;
      return const AppTutorialState(hydrated: false);
    }
    final memSeen = Set<TutorialModule>.from(
      _seenByUserMem[userId] ?? const <TutorialModule>{},
    );
    if (_hydratedUsers.contains(userId)) {
      _loadedUserId = userId;
      return AppTutorialState(
        userId: userId,
        hydrated: true,
        seenModules: memSeen,
      );
    }
    if (_loadedUserId != userId) {
      _loadedUserId = userId;
      Future.microtask(() => _hydrate(userId));
    }
    return AppTutorialState(
      userId: userId,
      hydrated: false,
      seenModules: memSeen,
    );
  }

  Future<void> _hydrate(String userId) async {
    final seen = <TutorialModule>{
      ...?_seenByUserMem[userId],
    };

    // Primary persistence: plain JSON file (immune to Android Keystore errors).
    final fileMap = await _readAllFromFile();
    seen.addAll(_decodeModuleSet(fileMap[userId]));

    // One-time fallback/migration from encrypted or legacy secure storage.
    try {
      final raw = await _storage.read(key: _keyFor(userId));
      if (raw != null && raw.isNotEmpty) {
        seen.addAll(_decodeModuleSet(jsonDecode(raw)));
      }
    } catch (_) {}
    if (seen.isEmpty) {
      try {
        final raw = await _legacyStorage.read(key: _keyFor(userId));
        if (raw != null && raw.isNotEmpty) {
          seen.addAll(_decodeModuleSet(jsonDecode(raw)));
        }
      } catch (_) {}
    }

    if (_loadedUserId != userId) return;

    // Merge with any modules the user already dismissed before hydration finished.
    final merged = <TutorialModule>{
      ...seen,
      ...?_seenByUserMem[userId],
      ...state.seenModules,
    };
    _seenByUserMem[userId] = Set<TutorialModule>.from(merged);
    _hydratedUsers.add(userId);

    if (merged.isNotEmpty && fileMap[userId] == null) {
      unawaited(_writeUserToFile(userId, merged));
    }

    state = state.copyWith(
      userId: userId,
      hydrated: true,
      seenModules: merged,
    );
  }

  Future<void> _persistSeen(String userId, Set<TutorialModule> seen) async {
    final snapshot = Set<TutorialModule>.from(seen);
    _seenByUserMem[userId] = snapshot;
    _hydratedUsers.add(userId);
    await _writeUserToFile(userId, snapshot);
    try {
      final list = snapshot.map((m) => m.name).toList();
      await _storage.write(key: _keyFor(userId), value: jsonEncode(list));
    } catch (_) {}
  }

  /// Automatically starts a module tutorial the very first time a user visits it.
  void maybeStartForFirstVisit(TutorialModule module) {
    final userId = state.userId;
    if (!state.hydrated || userId == null || userId.isEmpty) return;
    if (state.isVisible) return;
    if (state.hasSeen(module)) return;
    if (_seenByUserMem[userId]?.contains(module) == true) return;
    startModule(module);
  }

  /// Starts (or replays) the guided tutorial for a specific [TutorialModule].
  void startModule(TutorialModule module) {
    final steps = TutorialCatalog.stepsFor(module);
    if (steps.isEmpty) return;
    state = state.copyWith(
      activeSteps: steps,
      activeIndex: 0,
      activeModule: module,
      isFullTour: false,
    );
  }

  /// Starts the complete guided tour across all modules.
  void startFullTour() {
    final allSteps = <TutorialStep>[
      for (final m in TutorialCatalog.tourOrder) ...TutorialCatalog.stepsFor(m),
    ];
    if (allSteps.isEmpty) return;
    state = state.copyWith(
      activeSteps: allSteps,
      activeIndex: 0,
      activeModule: TutorialModule.overview,
      isFullTour: true,
    );
  }

  void nextStep() {
    if (!state.isVisible) return;
    final next = state.activeIndex + 1;
    if (next >= state.activeSteps.length) {
      finishCurrent();
      return;
    }
    state = state.copyWith(
      activeIndex: next,
      activeModule: state.activeSteps[next].module,
    );
  }

  void previousStep() {
    if (!state.isVisible || state.activeIndex <= 0) return;
    final prev = state.activeIndex - 1;
    state = state.copyWith(
      activeIndex: prev,
      activeModule: state.activeSteps[prev].module,
    );
  }

  void skip() {
    finishCurrent();
  }

  void finishCurrent() {
    if (!state.isVisible && state.activeModule == null && !state.isFullTour) {
      return;
    }
    final userId = state.userId;
    final nextSeen = <TutorialModule>{
      if (userId != null) ...?_seenByUserMem[userId],
      ...state.seenModules,
    };
    if (state.isFullTour) {
      nextSeen.addAll(TutorialCatalog.tourOrder);
    } else {
      if (state.activeModule != null) {
        nextSeen.add(state.activeModule!);
      }
      for (final step in state.activeSteps) {
        nextSeen.add(step.module);
      }
    }
    if (userId != null && userId.isNotEmpty) {
      _seenByUserMem[userId] = Set<TutorialModule>.from(nextSeen);
      _hydratedUsers.add(userId);
    }
    state = state.copyWith(
      seenModules: nextSeen,
      activeSteps: const [],
      activeIndex: 0,
      clearActiveModule: true,
      isFullTour: false,
    );
    if (userId != null && userId.isNotEmpty) {
      unawaited(_persistSeen(userId, nextSeen));
    }
  }

  /// Clears in-memory active overlay on logout so User B never sees User A's overlay.
  void resetInMemory() {
    _loadedUserId = null;
    state = const AppTutorialState(hydrated: false);
  }
}

final appTutorialProvider =
    NotifierProvider<AppTutorialNotifier, AppTutorialState>(
  AppTutorialNotifier.new,
);
