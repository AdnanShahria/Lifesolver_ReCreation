import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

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
  static const _storage = FlutterSecureStorage();
  static String _keyFor(String userId) => 'lifesolver_tutorial_seen_v1_$userId';

  String? _loadedUserId;

  @override
  AppTutorialState build() {
    final userId = ref.watch(
      authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
    );
    if (userId == null || userId.isEmpty) {
      _loadedUserId = null;
      return const AppTutorialState(hydrated: false);
    }
    if (_loadedUserId != userId) {
      _loadedUserId = userId;
      Future.microtask(() => _hydrate(userId));
    }
    return AppTutorialState(userId: userId, hydrated: false);
  }

  Future<void> _hydrate(String userId) async {
    final seen = <TutorialModule>{};
    try {
      final raw = await _storage.read(key: _keyFor(userId));
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            final name = item?.toString();
            for (final m in TutorialModule.values) {
              if (m.name == name) seen.add(m);
            }
          }
        }
      }
    } catch (_) {}
    if (_loadedUserId != userId) return;
    state = state.copyWith(
      userId: userId,
      hydrated: true,
      seenModules: seen,
    );
  }

  Future<void> _persistSeen(String userId, Set<TutorialModule> seen) async {
    try {
      final list = seen.map((m) => m.name).toList();
      await _storage.write(key: _keyFor(userId), value: jsonEncode(list));
    } catch (_) {}
  }

  /// Automatically starts a module tutorial the very first time a user visits it.
  void maybeStartForFirstVisit(TutorialModule module) {
    if (!state.hydrated || state.userId == null) return;
    if (state.isVisible) return;
    if (state.hasSeen(module)) return;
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
    final userId = state.userId;
    final nextSeen = <TutorialModule>{...state.seenModules};
    if (state.isFullTour) {
      nextSeen.addAll(TutorialCatalog.tourOrder);
    } else if (state.activeModule != null) {
      nextSeen.add(state.activeModule!);
    }
    state = state.copyWith(
      seenModules: nextSeen,
      activeSteps: const [],
      activeIndex: 0,
      clearActiveModule: true,
      isFullTour: false,
    );
    if (userId != null && userId.isNotEmpty) {
      _persistSeen(userId, nextSeen);
    }
  }

  /// Clears in-memory active overlay on logout so User B never sees User A's state.
  void resetInMemory() {
    _loadedUserId = null;
    state = const AppTutorialState(hydrated: false);
  }
}

final appTutorialProvider =
    NotifierProvider<AppTutorialNotifier, AppTutorialState>(
  AppTutorialNotifier.new,
);
