import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class SessionSnapshot {
  const SessionSnapshot({
    this.lastRoute = '/home',
    this.openNoteId,
    this.openNoteType,
    this.openNotePageIndex = 0,
    this.financeTabIndex = 0,
    this.mindViewIndex = 0,
    this.selectedFolderId,
    this.updatedAtMs = 0,
  });

  final String lastRoute;
  final String? openNoteId;
  final String? openNoteType;
  final int openNotePageIndex;
  final int financeTabIndex;
  final int mindViewIndex;
  final String? selectedFolderId;
  final int updatedAtMs;

  SessionSnapshot copyWith({
    String? lastRoute,
    String? openNoteId,
    bool clearOpenNote = false,
    String? openNoteType,
    int? openNotePageIndex,
    int? financeTabIndex,
    int? mindViewIndex,
    String? selectedFolderId,
    bool clearSelectedFolder = false,
    int? updatedAtMs,
  }) {
    return SessionSnapshot(
      lastRoute: lastRoute ?? this.lastRoute,
      openNoteId: clearOpenNote ? null : (openNoteId ?? this.openNoteId),
      openNoteType: clearOpenNote ? null : (openNoteType ?? this.openNoteType),
      openNotePageIndex:
          clearOpenNote ? 0 : (openNotePageIndex ?? this.openNotePageIndex),
      financeTabIndex: financeTabIndex ?? this.financeTabIndex,
      mindViewIndex: mindViewIndex ?? this.mindViewIndex,
      selectedFolderId: clearSelectedFolder
          ? null
          : (selectedFolderId ?? this.selectedFolderId),
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'lastRoute': lastRoute,
        if (openNoteId != null) 'openNoteId': openNoteId,
        if (openNoteType != null) 'openNoteType': openNoteType,
        'openNotePageIndex': openNotePageIndex,
        'financeTabIndex': financeTabIndex,
        'mindViewIndex': mindViewIndex,
        if (selectedFolderId != null) 'selectedFolderId': selectedFolderId,
        'updatedAtMs': updatedAtMs,
      };

  factory SessionSnapshot.fromJson(Map<String, dynamic> json) {
    final route = json['lastRoute']?.toString().trim() ?? '/home';
    return SessionSnapshot(
      lastRoute: SessionStateStore.isAllowedRoute(route) ? route : '/home',
      openNoteId: json['openNoteId']?.toString(),
      openNoteType: json['openNoteType']?.toString(),
      openNotePageIndex: (json['openNotePageIndex'] as num?)?.toInt() ?? 0,
      financeTabIndex: (json['financeTabIndex'] as num?)?.toInt() ?? 0,
      mindViewIndex: (json['mindViewIndex'] as num?)?.toInt() ?? 0,
      selectedFolderId: json['selectedFolderId']?.toString(),
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Persists navigation route, active tab, open note ID, and active PDF page
/// so Android/iOS background kills restore the user right where they left off.
class SessionStateStore {
  SessionStateStore._();

  static const Set<String> _allowedRoutes = {
    '/home',
    '/planner',
    '/finance',
    '/mind',
    '/focus',
    '/copilot',
    '/me',
  };

  static SessionSnapshot _current = const SessionSnapshot();
  static Timer? _debounce;

  static SessionSnapshot get cached => _current;
  static String get cachedLastRoute =>
      isAllowedRoute(_current.lastRoute) ? _current.lastRoute : '/home';

  static bool isAllowedRoute(String route) {
    return _allowedRoutes.contains(route);
  }

  static Future<File?> _file() async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/lifesolver_offline_v1');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return File('${dir.path}/session_state.json');
    } catch (_) {
      return null;
    }
  }

  static Future<SessionSnapshot> load() async {
    try {
      final f = await _file();
      if (f != null && await f.exists()) {
        final decoded = jsonDecode(await f.readAsString());
        if (decoded is Map) {
          _current =
              SessionSnapshot.fromJson(Map<String, dynamic>.from(decoded));
          return _current;
        }
      }
    } catch (_) {}
    _current = const SessionSnapshot();
    return _current;
  }

  static void update({
    String? lastRoute,
    String? openNoteId,
    bool clearOpenNote = false,
    String? openNoteType,
    int? openNotePageIndex,
    int? financeTabIndex,
    int? mindViewIndex,
    String? selectedFolderId,
    bool clearSelectedFolder = false,
    bool immediate = false,
  }) {
    final safeRoute = (lastRoute != null && isAllowedRoute(lastRoute))
        ? lastRoute
        : _current.lastRoute;
    _current = _current.copyWith(
      lastRoute: safeRoute,
      openNoteId: openNoteId,
      clearOpenNote: clearOpenNote,
      openNoteType: openNoteType,
      openNotePageIndex: openNotePageIndex,
      financeTabIndex: financeTabIndex,
      mindViewIndex: mindViewIndex,
      selectedFolderId: selectedFolderId,
      clearSelectedFolder: clearSelectedFolder,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    if (immediate) {
      _debounce?.cancel();
      unawaited(saveNow());
    } else if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      _debounce?.cancel();
    } else {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 350), () {
        unawaited(saveNow());
      });
    }
  }

  static Future<void> saveNow() async {
    _debounce?.cancel();
    try {
      final f = await _file();
      if (f == null) return;
      await f.writeAsString(jsonEncode(_current.toJson()), flush: true);
    } catch (_) {}
  }

  static Future<void> clear() async {
    _debounce?.cancel();
    _current = const SessionSnapshot();
    try {
      final f = await _file();
      if (f != null && await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }
}
