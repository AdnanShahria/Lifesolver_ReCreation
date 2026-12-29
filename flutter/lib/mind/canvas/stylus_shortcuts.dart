import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';

/// Actions mappable to active-stylus double-click / triple-click gestures
/// (both barrel/side-button presses and rapid stylus tip taps).
enum StylusShortcutAction {
  eraser('eraser', 'Eraser', 'Switch to eraser tool', LucideIcons.eraser),
  highlighter(
    'highlighter',
    'Highlighter',
    'Switch to highlighter tool',
    LucideIcons.highlighter,
  ),
  lasso(
    'lasso',
    'Lasso Select',
    'Select and move strokes',
    LucideIcons.lasso,
  ),
  undo('undo', 'Undo', 'Undo the last stroke or action', LucideIcons.undo2),
  toggleToolbar(
    'toggle_toolbar',
    'Toggle Toolbar',
    'Show or hide floating toolbars',
    LucideIcons.panelLeft,
  ),
  lastTool(
    'last_tool',
    'Previous Tool',
    'Swap back to the previous tool',
    LucideIcons.repeat,
  ),
  none('none', 'Do Nothing', 'Ignore this stylus gesture', LucideIcons.ban);

  const StylusShortcutAction(this.id, this.label, this.subtitle, this.icon);

  final String id;
  final String label;
  final String subtitle;
  final IconData icon;

  static StylusShortcutAction fromId(dynamic raw, {required StylusShortcutAction fallback}) {
    final v = raw?.toString().trim().toLowerCase();
    for (final a in StylusShortcutAction.values) {
      if (a.id == v) return a;
    }
    return fallback;
  }
}

/// Persisted active-stylus button/tap shortcut configuration.
/// Stored durably using the app's local offline-first preferences folder
/// (`lifesolver_offline_v1/stylus_shortcuts.json`).
class StylusShortcutPrefs {
  const StylusShortcutPrefs({
    this.doubleClickAction = StylusShortcutAction.eraser,
    this.tripleClickAction = StylusShortcutAction.highlighter,
    this.enabled = true,
  });

  final StylusShortcutAction doubleClickAction;
  final StylusShortcutAction tripleClickAction;
  final bool enabled;

  StylusShortcutPrefs copyWith({
    StylusShortcutAction? doubleClickAction,
    StylusShortcutAction? tripleClickAction,
    bool? enabled,
  }) {
    return StylusShortcutPrefs(
      doubleClickAction: doubleClickAction ?? this.doubleClickAction,
      tripleClickAction: tripleClickAction ?? this.tripleClickAction,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'doubleClickAction': doubleClickAction.id,
        'tripleClickAction': tripleClickAction.id,
        'enabled': enabled,
      };

  factory StylusShortcutPrefs.fromJson(Map<String, dynamic> json) {
    return StylusShortcutPrefs(
      doubleClickAction: StylusShortcutAction.fromId(
        json['doubleClickAction'],
        fallback: StylusShortcutAction.eraser,
      ),
      tripleClickAction: StylusShortcutAction.fromId(
        json['tripleClickAction'],
        fallback: StylusShortcutAction.highlighter,
      ),
      enabled: json['enabled'] is bool ? json['enabled'] as bool : true,
    );
  }

  static StylusShortcutPrefs _cached = const StylusShortcutPrefs();
  static StylusShortcutPrefs get cached => _cached;

  static Future<File?> _file() async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/lifesolver_offline_v1');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return File('${dir.path}/stylus_shortcuts.json');
    } catch (_) {
      return null;
    }
  }

  static Future<StylusShortcutPrefs> load() async {
    final file = await _file();
    if (file == null || !await file.exists()) return _cached;
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        _cached = StylusShortcutPrefs.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return _cached;
  }

  static Future<void> save(StylusShortcutPrefs prefs) async {
    _cached = prefs;
    final file = await _file();
    if (file == null) return;
    try {
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(prefs.toJson()), flush: true);
      await tmp.rename(file.path);
    } catch (_) {
      try {
        await file.writeAsString(jsonEncode(prefs.toJson()), flush: true);
      } catch (_) {}
    }
  }
}

enum StylusClickKind { doubleClick, tripleClick }

/// Tracks rapid active-stylus barrel-button presses or quick tip taps and
/// resolves double-click vs triple-click cleanly without double-firing.
class StylusClickDetector {
  StylusClickDetector({
    required this.onTrigger,
    this.window = const Duration(milliseconds: 340),
  });

  final ValueChanged<StylusClickKind> onTrigger;
  final Duration window;

  int _clickCount = 0;
  DateTime? _lastClickAt;
  Timer? _flushTimer;

  void registerPress() {
    final now = DateTime.now();
    if (_lastClickAt == null || now.difference(_lastClickAt!) > window) {
      _clickCount = 1;
    } else {
      _clickCount += 1;
    }
    _lastClickAt = now;
    _flushTimer?.cancel();

    if (_clickCount >= 3) {
      _clickCount = 0;
      _lastClickAt = null;
      onTrigger(StylusClickKind.tripleClick);
      return;
    }

    if (_clickCount == 2) {
      _flushTimer = Timer(const Duration(milliseconds: 240), () {
        if (_clickCount == 2) {
          _clickCount = 0;
          _lastClickAt = null;
          onTrigger(StylusClickKind.doubleClick);
        }
      });
    }
  }

  void dispose() {
    _flushTimer?.cancel();
  }
}
