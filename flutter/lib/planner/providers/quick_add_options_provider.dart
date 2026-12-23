import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../_core/offline/offline_store.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/quick_add_option.dart';

/// Storage key prefix for Quick Add toolbar option ordering, visibility, and custom templates.
const String kQuickAddOptionsStorageKey = 'planner_quick_add_options_v1';

/// Immutable state partitioning [QuickAddOptionId]s into active toolbar items, `More` items,
/// and user-defined [QuickAddTemplateItem] presets.
class QuickAddOptionsState {
  const QuickAddOptionsState({
    required this.activeOptions,
    required this.moreOptions,
    this.customTemplates = const [],
  });

  factory QuickAddOptionsState.defaults() {
    return const QuickAddOptionsState(
      activeOptions: QuickAddOptionId.defaultActive,
      moreOptions: QuickAddOptionId.defaultMore,
      customTemplates: [],
    );
  }

  /// Normalizes arbitrary active/more lists so `date` stays locked in active,
  /// no option is duplicated, and every [QuickAddOptionId] is present.
  factory QuickAddOptionsState.normalized({
    required List<QuickAddOptionId> active,
    required List<QuickAddOptionId> more,
    List<QuickAddTemplateItem> customTemplates = const [],
  }) {
    final seen = <QuickAddOptionId>{};
    final normalizedActive = <QuickAddOptionId>[];
    final normalizedMore = <QuickAddOptionId>[];

    for (final opt in active) {
      if (seen.add(opt)) {
        normalizedActive.add(opt);
      }
    }

    if (!seen.contains(QuickAddOptionId.date)) {
      normalizedActive.insert(0, QuickAddOptionId.date);
      seen.add(QuickAddOptionId.date);
    }

    for (final opt in more) {
      if (!opt.isLocked && seen.add(opt)) {
        normalizedMore.add(opt);
      }
    }

    for (final opt in QuickAddOptionId.values) {
      if (seen.add(opt)) {
        if (opt.isLocked || QuickAddOptionId.defaultActive.contains(opt)) {
          normalizedActive.add(opt);
        } else {
          normalizedMore.add(opt);
        }
      }
    }

    return QuickAddOptionsState(
      activeOptions: List.unmodifiable(normalizedActive),
      moreOptions: List.unmodifiable(normalizedMore),
      customTemplates: List.unmodifiable(customTemplates),
    );
  }

  factory QuickAddOptionsState.fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return QuickAddOptionsState.defaults();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return QuickAddOptionsState.defaults();
      }
      final active = QuickAddOptionId.fromJsonList(decoded['active']);
      final more = QuickAddOptionId.fromJsonList(decoded['more']);
      final rawTemplates = decoded['customTemplates'];
      final templates = rawTemplates is List
          ? rawTemplates
              .whereType<Map>()
              .map(
                (t) => QuickAddTemplateItem.fromJson(
                  Map<String, dynamic>.from(t),
                ),
              )
              .where((t) => t.id.isNotEmpty && t.name.isNotEmpty)
              .toList()
          : const <QuickAddTemplateItem>[];
      if (active.isEmpty && more.isEmpty) {
        return QuickAddOptionsState.normalized(
          active: QuickAddOptionId.defaultActive,
          more: QuickAddOptionId.defaultMore,
          customTemplates: templates,
        );
      }
      return QuickAddOptionsState.normalized(
        active: active,
        more: more,
        customTemplates: templates,
      );
    } catch (_) {
      return QuickAddOptionsState.defaults();
    }
  }

  final List<QuickAddOptionId> activeOptions;
  final List<QuickAddOptionId> moreOptions;
  final List<QuickAddTemplateItem> customTemplates;

  List<QuickAddTemplateItem> get allTemplates => [
        ...customTemplates,
        ...kQuickAddTemplates,
      ];

  String toJsonString() {
    return jsonEncode({
      'active': QuickAddOptionId.toJsonList(activeOptions),
      'more': QuickAddOptionId.toJsonList(moreOptions),
      'customTemplates': customTemplates.map((t) => t.toJson()).toList(),
    });
  }

  QuickAddOptionsState copyWith({
    List<QuickAddOptionId>? activeOptions,
    List<QuickAddOptionId>? moreOptions,
    List<QuickAddTemplateItem>? customTemplates,
  }) {
    return QuickAddOptionsState.normalized(
      active: activeOptions ?? this.activeOptions,
      more: moreOptions ?? this.moreOptions,
      customTemplates: customTemplates ?? this.customTemplates,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! QuickAddOptionsState) return false;
    if (activeOptions.length != other.activeOptions.length ||
        moreOptions.length != other.moreOptions.length ||
        customTemplates.length != other.customTemplates.length) {
      return false;
    }
    for (var i = 0; i < activeOptions.length; i++) {
      if (activeOptions[i] != other.activeOptions[i]) return false;
    }
    for (var i = 0; i < moreOptions.length; i++) {
      if (moreOptions[i] != other.moreOptions[i]) return false;
    }
    for (var i = 0; i < customTemplates.length; i++) {
      if (customTemplates[i] != other.customTemplates[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(activeOptions),
        Object.hashAll(moreOptions),
        Object.hashAll(customTemplates),
      );
}

/// Manages customizable Quick Add toolbar options and templates with [FlutterSecureStorage] persistence.
class QuickAddOptionsNotifier extends Notifier<QuickAddOptionsState> {
  QuickAddOptionsNotifier({FlutterSecureStorage? storage})
      : _injectedStorage = storage;

  final FlutterSecureStorage? _injectedStorage;
  bool _hasLocalMutation = false;
  String? _loadedUserId;
  static int _globalResetEpoch = 0;
  int _seenEpoch = 0;

  /// Resets in-memory state markers on logout so User B always reloads their own preferences.
  static void reset() {
    _globalResetEpoch++;
  }

  String _storageKey([String? explicitUserId]) {
    final resolved = (explicitUserId ?? OfflineStore.ownerUserId)?.trim();
    final scope = (resolved != null && resolved.isNotEmpty) ? resolved : 'anon';
    return '${kQuickAddOptionsStorageKey}_$scope';
  }

  FlutterSecureStorage get _storage =>
      _injectedStorage ??
      const FlutterSecureStorage(
        aOptions: AndroidOptions(encryptedSharedPreferences: true),
        iOptions: IOSOptions(
          accessibility: KeychainAccessibility.unlocked_this_device,
        ),
      );

  @override
  QuickAddOptionsState build() {
    final authUserId = ref.watch(
      authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
    );
    final activeUserId = (authUserId != null && authUserId.isNotEmpty)
        ? authUserId
        : OfflineStore.ownerUserId;
    if (_seenEpoch != _globalResetEpoch || _loadedUserId != activeUserId) {
      _seenEpoch = _globalResetEpoch;
      _loadedUserId = activeUserId;
      _hasLocalMutation = false;
      Future.microtask(() => _loadFromStorage(activeUserId));
    }
    return QuickAddOptionsState.defaults();
  }

  Future<void> _loadFromStorage(String? userId) async {
    try {
      final raw = await _storage.read(key: _storageKey(userId));
      if (_hasLocalMutation || _loadedUserId != userId) return;
      if (raw == null || raw.trim().isEmpty) return;
      state = QuickAddOptionsState.fromJsonString(raw);
    } catch (_) {
      // Fallback gracefully to default options if secure storage is unavailable (e.g. unit tests).
    }
  }

  Future<void> _persist(QuickAddOptionsState next) async {
    try {
      await _storage.write(
        key: _storageKey(_loadedUserId),
        value: next.toJsonString(),
      );
    } catch (_) {
      // Non-fatal in environments without platform secure storage channels.
    }
  }

  Future<void> moveToMore(QuickAddOptionId id) async {
    if (id.isLocked) return;
    if (!state.activeOptions.contains(id)) return;
    _hasLocalMutation = true;

    final nextActive = state.activeOptions.where((o) => o != id).toList();
    final nextMore = [...state.moreOptions.where((o) => o != id), id];
    final next = QuickAddOptionsState.normalized(
      active: nextActive,
      more: nextMore,
      customTemplates: state.customTemplates,
    );
    state = next;
    await _persist(next);
  }

  Future<void> moveToActive(QuickAddOptionId id) async {
    if (state.activeOptions.contains(id)) return;
    _hasLocalMutation = true;

    final nextActive = [...state.activeOptions, id];
    final nextMore = state.moreOptions.where((o) => o != id).toList();
    final next = QuickAddOptionsState.normalized(
      active: nextActive,
      more: nextMore,
      customTemplates: state.customTemplates,
    );
    state = next;
    await _persist(next);
  }

  Future<void> reorderActive(int oldIndex, int newIndex) async {
    final items = [...state.activeOptions];
    if (oldIndex < 0 || oldIndex >= items.length) return;
    var target = newIndex;
    if (oldIndex < target) target -= 1;
    if (target < 0 || target >= items.length || target == oldIndex) return;

    _hasLocalMutation = true;
    final moved = items.removeAt(oldIndex);
    items.insert(target, moved);

    final next = QuickAddOptionsState.normalized(
      active: items,
      more: state.moreOptions,
      customTemplates: state.customTemplates,
    );
    state = next;
    await _persist(next);
  }

  Future<void> reorderMore(int oldIndex, int newIndex) async {
    final items = [...state.moreOptions];
    if (oldIndex < 0 || oldIndex >= items.length) return;
    var target = newIndex;
    if (oldIndex < target) target -= 1;
    if (target < 0 || target >= items.length || target == oldIndex) return;

    _hasLocalMutation = true;
    final moved = items.removeAt(oldIndex);
    items.insert(target, moved);

    final next = QuickAddOptionsState.normalized(
      active: state.activeOptions,
      more: items,
      customTemplates: state.customTemplates,
    );
    state = next;
    await _persist(next);
  }

  Future<void> addCustomTemplate(QuickAddTemplateItem template) async {
    _hasLocalMutation = true;
    final nextTemplates = [
      template,
      ...state.customTemplates.where((t) => t.id != template.id),
    ];
    final next = state.copyWith(customTemplates: nextTemplates);
    state = next;
    await _persist(next);
  }

  Future<void> removeCustomTemplate(String id) async {
    _hasLocalMutation = true;
    final nextTemplates =
        state.customTemplates.where((t) => t.id != id).toList();
    final next = state.copyWith(customTemplates: nextTemplates);
    state = next;
    await _persist(next);
  }

  Future<void> resetDefaults() async {
    _hasLocalMutation = true;
    final next = QuickAddOptionsState.defaults();
    state = next;
    await _persist(next);
  }
}

final quickAddOptionsProvider =
    NotifierProvider<QuickAddOptionsNotifier, QuickAddOptionsState>(
  QuickAddOptionsNotifier.new,
);
