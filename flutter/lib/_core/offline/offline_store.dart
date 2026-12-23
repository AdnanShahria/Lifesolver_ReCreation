import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class OfflineMutationOp {
  OfflineMutationOp({
    required this.opId,
    required this.method,
    required this.path,
    this.body,
    required this.domain,
    this.tempId,
    required this.createdAtMs,
    this.retries = 0,
    this.lastError,
  });

  final String opId;
  final String method;
  String path;
  dynamic body;
  final String domain;
  final String? tempId;
  final int createdAtMs;
  int retries;
  String? lastError;

  factory OfflineMutationOp.fromJson(Map<String, dynamic> json) {
    return OfflineMutationOp(
      opId: json['opId']?.toString() ?? '',
      method: json['method']?.toString() ?? 'POST',
      path: json['path']?.toString() ?? '',
      body: json['body'],
      domain: json['domain']?.toString() ?? 'planner',
      tempId: json['tempId']?.toString(),
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
      retries: (json['retries'] as num?)?.toInt() ?? 0,
      lastError: json['lastError']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'opId': opId,
      'method': method,
      'path': path,
      if (body != null) 'body': body,
      'domain': domain,
      if (tempId != null) 'tempId': tempId,
      'createdAtMs': createdAtMs,
      'retries': retries,
      if (lastError != null) 'lastError': lastError,
    };
  }
}

class CachedApiEntry {
  const CachedApiEntry({
    required this.key,
    required this.envelope,
    this.etag,
    required this.savedAtMs,
  });

  final String key;
  final Map<String, dynamic> envelope;
  final String? etag;
  final int savedAtMs;

  factory CachedApiEntry.fromJson(Map<String, dynamic> json) {
    return CachedApiEntry(
      key: json['key']?.toString() ?? '',
      envelope: json['envelope'] is Map
          ? Map<String, dynamic>.from(json['envelope'] as Map)
          : <String, dynamic>{},
      etag: json['etag']?.toString(),
      savedAtMs: (json['savedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'key': key,
      'envelope': envelope,
      if (etag != null) 'etag': etag,
      'savedAtMs': savedAtMs,
    };
  }
}

/// Persistent file-backed offline store for Flutter (`ApplicationDocumentsDirectory`).
/// Holds read-through GET snapshots + ETag, FIFO mutation outbox, and cached user profile.
class OfflineStore {
  OfflineStore._();

  static final Map<String, CachedApiEntry> _readCacheMem = {};
  static List<OfflineMutationOp>? _outboxMem;
  static Map<String, String>? _idMapMem;
  static Map<String, dynamic>? _cachedUserMem;
  static String? _ownerUserIdMem;

  /// Currently authenticated owner userId for cross-user cache scoping.
  static String? get ownerUserId => _ownerUserIdMem;

  /// Enforces strict cross-user cache isolation on shared devices.
  /// If a different user signs in without an explicit logout wipe, purges all cached data & outbox.
  static Future<void> ensureOwner(String userId) async {
    final trimmed = userId.trim();
    if (trimmed.isEmpty) return;

    var prevOwner = _ownerUserIdMem;
    if (prevOwner == null || prevOwner.isEmpty) {
      try {
        final root = await _rootDir();
        if (root != null) {
          final file = File('${root.path}/owner.txt');
          if (await file.exists()) {
            final raw = (await file.readAsString()).trim();
            if (raw.isNotEmpty) prevOwner = raw;
          }
        }
      } catch (_) {}
    }

    if (prevOwner != null && prevOwner.isNotEmpty && prevOwner != trimmed) {
      await clearAll();
    }

    _ownerUserIdMem = trimmed;
    try {
      final root = await _rootDir();
      if (root != null) {
        final file = File('${root.path}/owner.txt');
        await file.writeAsString(trimmed, flush: true);
      }
    } catch (_) {}
  }

  static Future<Directory?> _rootDir() async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/lifesolver_offline_v1');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  static Future<Directory?> _readCacheDir() async {
    final root = await _rootDir();
    if (root == null) return null;
    try {
      final dir = Directory('${root.path}/read_cache');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  static String _fnv1aHex(String input) {
    var hash = 0x811c9dc5;
    for (var i = 0; i < input.length; i++) {
      hash ^= input.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  static String buildCacheKey(String path, Map<String, dynamic>? queryParams) {
    final cleanPath = path.split('?').first;
    if (queryParams == null || queryParams.isEmpty) {
      return cleanPath;
    }
    final entries = queryParams.entries
        .where((e) => e.value != null)
        .map((e) => MapEntry(e.key, e.value.toString()))
        .toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (entries.isEmpty) return cleanPath;
    final qs = entries
        .map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    return '$cleanPath?$qs';
  }

  static String buildFullPath(String path, Map<String, dynamic>? queryParams) {
    return buildCacheKey(path, queryParams);
  }

  static String _cacheFilename(String key) => '${_fnv1aHex(key)}_${key.length}.json';

  static Future<CachedApiEntry?> loadReadCache(String key) async {
    final mem = _readCacheMem[key];
    if (mem != null) return mem;

    try {
      final dir = await _readCacheDir();
      if (dir == null) return null;
      final file = File('${dir.path}/${_cacheFilename(key)}');
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map) {
        final entry = CachedApiEntry.fromJson(Map<String, dynamic>.from(decoded));
        if (entry.key == key) {
          _readCacheMem[key] = entry;
          return entry;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<void> saveReadCache(
    String key,
    Map<String, dynamic> envelope, {
    String? etag,
  }) async {
    final entry = CachedApiEntry(
      key: key,
      envelope: envelope,
      etag: etag,
      savedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _readCacheMem[key] = entry;

    try {
      final dir = await _readCacheDir();
      if (dir == null) return;
      final file = File('${dir.path}/${_cacheFilename(key)}');
      await file.writeAsString(jsonEncode(entry.toJson()), flush: true);
    } catch (_) {}
  }

  static Future<void> invalidateDomainReadCache(String domain) async {
    final prefix = domain == 'profile' ? '/api/auth/me' : '/api/$domain';
    _readCacheMem.removeWhere((k, _) => k.startsWith(prefix));

    try {
      final dir = await _readCacheDir();
      if (dir == null || !await dir.exists()) return;
      await for (final entity in dir.list()) {
        if (entity is File && entity.path.endsWith('.json')) {
          try {
            final decoded = jsonDecode(await entity.readAsString());
            if (decoded is Map &&
                (decoded['key']?.toString() ?? '').startsWith(prefix)) {
              await entity.delete();
            }
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  // ── Cached User Profile (for instant offline startup) ────────────

  static Future<void> saveCachedUser(Map<String, dynamic> userJson) async {
    _cachedUserMem = Map<String, dynamic>.from(userJson);
    try {
      final root = await _rootDir();
      if (root == null) return;
      final file = File('${root.path}/cached_user.json');
      await file.writeAsString(jsonEncode(_cachedUserMem), flush: true);
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> loadCachedUser() async {
    if (_cachedUserMem != null) return _cachedUserMem;
    try {
      final root = await _rootDir();
      if (root == null) return null;
      final file = File('${root.path}/cached_user.json');
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map) {
        _cachedUserMem = Map<String, dynamic>.from(decoded);
        return _cachedUserMem;
      }
    } catch (_) {}
    return null;
  }

  // ── FIFO Outbox Persistence ──────────────────────────────────────

  static Future<List<OfflineMutationOp>> loadOutbox() async {
    if (_outboxMem != null) return List<OfflineMutationOp>.from(_outboxMem!);
    try {
      final root = await _rootDir();
      if (root == null) {
        _outboxMem = [];
        return [];
      }
      final file = File('${root.path}/outbox.json');
      if (!await file.exists()) {
        _outboxMem = [];
        return [];
      }
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        _outboxMem = decoded
            .whereType<Map>()
            .map((e) => OfflineMutationOp.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        return List<OfflineMutationOp>.from(_outboxMem!);
      }
    } catch (_) {}
    _outboxMem = [];
    return [];
  }

  static Future<void> saveOutbox(List<OfflineMutationOp> ops) async {
    _outboxMem = List<OfflineMutationOp>.from(ops);
    try {
      final root = await _rootDir();
      if (root == null) return;
      final file = File('${root.path}/outbox.json');
      await file.writeAsString(
        jsonEncode(ops.map((e) => e.toJson()).toList()),
        flush: true,
      );
    } catch (_) {}
  }

  static Future<OfflineMutationOp> enqueueOutboxOp({
    required String method,
    required String path,
    dynamic body,
    required String domain,
    String? tempId,
  }) async {
    final ops = await loadOutbox();
    final upper = method.toUpperCase();
    final basePath = path.split('?').first;

    // Coalesce consecutive PUT/PATCH updates targeting the exact same resource path
    if ((upper == 'PUT' || upper == 'PATCH') && body is Map) {
      final existingIdx = ops.indexWhere(
        (op) => op.method == upper && op.path.split('?').first == basePath,
      );
      if (existingIdx != -1) {
        final existing = ops[existingIdx];
        if (existing.body is Map) {
          final merged = Map<String, dynamic>.from(existing.body as Map)
            ..addAll(Map<String, dynamic>.from(body));
          existing.body = merged;
          existing.path = path;
          await saveOutbox(ops);
          return existing;
        }
      }
    }

    final op = OfflineMutationOp(
      opId: 'op_${DateTime.now().microsecondsSinceEpoch}_${ops.length}',
      method: upper,
      path: path,
      body: body,
      domain: domain,
      tempId: tempId,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    ops.add(op);
    await saveOutbox(ops);
    return op;
  }

  // ── Persistent Temp-ID -> Server-ID Map ──────────────────────────

  static Future<Map<String, String>> loadIdMap() async {
    if (_idMapMem != null) return Map<String, String>.from(_idMapMem!);
    try {
      final root = await _rootDir();
      if (root == null) {
        _idMapMem = {};
        return {};
      }
      final file = File('${root.path}/id_map.json');
      if (!await file.exists()) {
        _idMapMem = {};
        return {};
      }
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map) {
        final loaded = <String, String>{};
        decoded.forEach((k, v) {
          if (v is String && v.isNotEmpty) {
            loaded[k.toString()] = v;
          }
        });
        _idMapMem = loaded;
        return Map<String, String>.from(loaded);
      }
    } catch (_) {}
    _idMapMem = {};
    return {};
  }

  static Future<void> saveIdMap(Map<String, String> idMap) async {
    final entries = idMap.entries.toList();
    final bounded = entries.length > 500
        ? Map<String, String>.fromEntries(entries.sublist(entries.length - 500))
        : Map<String, String>.from(idMap);
    _idMapMem = bounded;
    try {
      final root = await _rootDir();
      if (root == null) return;
      final file = File('${root.path}/id_map.json');
      await file.writeAsString(jsonEncode(bounded), flush: true);
    } catch (_) {}
  }

  // ── Optimistic Response & Disk Cache Patching ────────────────────

  static String? _extractEntityIdFromPath(String path, String segment) {
    final clean = path.split('?').first;
    final parts = clean.split('/').where((s) => s.isNotEmpty).toList();
    final idx = parts.indexOf(segment);
    if (idx == -1 || idx + 1 >= parts.length) return null;
    return Uri.decodeComponent(parts[idx + 1]);
  }

  static Map<String, dynamic>? _findCachedEntityById(
    String domainPrefix,
    String listKey,
    String entityId,
  ) {
    for (final entry in _readCacheMem.entries) {
      if (!entry.key.startsWith(domainPrefix)) continue;
      final data = entry.value.envelope['data'];
      if (data is! Map) continue;
      final rawList = data[listKey];
      if (rawList is List) {
        for (final item in rawList) {
          if (item is Map && item['id']?.toString() == entityId) {
            return Map<String, dynamic>.from(item);
          }
        }
      }
    }
    return null;
  }

  static Future<List<CachedApiEntry>> _allCachedEntriesForPrefix(
    String prefix,
  ) async {
    final out = <String, CachedApiEntry>{};
    for (final e in _readCacheMem.entries) {
      if (e.key.startsWith(prefix)) {
        out[e.key] = e.value;
      }
    }

    try {
      final dir = await _readCacheDir();
      if (dir != null && await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File && entity.path.endsWith('.json')) {
            try {
              final decoded = jsonDecode(await entity.readAsString());
              if (decoded is Map) {
                final entry =
                    CachedApiEntry.fromJson(Map<String, dynamic>.from(decoded));
                if (entry.key.startsWith(prefix) && !out.containsKey(entry.key)) {
                  out[entry.key] = entry;
                  _readCacheMem[entry.key] = entry;
                }
              }
            } catch (_) {}
          }
        }
      }
    } catch (_) {}

    return out.values.toList();
  }

  static Map<String, dynamic> buildOptimisticEnvelope({
    required String method,
    required String path,
    dynamic body,
    required String tempId,
  }) {
    final cleanPath = path.split('?').first;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final payload =
        body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};

    if (method == 'DELETE') {
      return {
        'ok': true,
        'data': {'deleted': true, 'offlineQueued': true},
      };
    }

    // Planner
    if (cleanPath.startsWith('/api/planner/tasks')) {
      final existingId = method == 'POST'
          ? null
          : _extractEntityIdFromPath(cleanPath, 'tasks');
      final existing = existingId != null
          ? _findCachedEntityById('/api/planner/tasks', 'tasks', existingId)
          : null;
      final merged = <String, dynamic>{
        ...?existing,
        ...payload,
        'id': existingId ?? tempId,
        'updatedAt': nowIso,
        if (existing == null) 'createdAt': nowIso,
      };
      if (payload.containsKey('completed')) {
        final done = payload['completed'] == true;
        merged['completed'] = done;
        merged['status'] = payload['status'] ?? (done ? 'done' : 'todo');
      } else if (payload['status'] == 'done') {
        merged['completed'] = true;
      }
      return {
        'ok': true,
        'data': {'task': merged, 'offlineQueued': true},
      };
    }

    if (cleanPath.startsWith('/api/planner/lists/folders')) {
      final id = _extractEntityIdFromPath(cleanPath, 'folders') ?? tempId;
      return {
        'ok': true,
        'data': {
          'folder': {'id': id, ...payload, 'createdAt': nowIso},
          'offlineQueued': true,
        },
      };
    }

    if (cleanPath.startsWith('/api/planner/lists')) {
      return {
        'ok': true,
        'data': {
          'list': {'id': tempId, ...payload, 'createdAt': nowIso},
          'offlineQueued': true,
        },
      };
    }

    // Mind
    if (cleanPath.startsWith('/api/mind/notes')) {
      final existingId = method == 'POST'
          ? null
          : _extractEntityIdFromPath(cleanPath, 'notes');
      final existing = existingId != null
          ? _findCachedEntityById('/api/mind/notes', 'notes', existingId)
          : null;
      final merged = <String, dynamic>{
        ...?existing,
        ...payload,
        'id': existingId ?? tempId,
        'updatedAt': nowIso,
        if (existing == null) 'createdAt': nowIso,
      };
      return {
        'ok': true,
        'data': {'note': merged, 'offlineQueued': true},
      };
    }

    if (cleanPath.startsWith('/api/mind/folders')) {
      final id = _extractEntityIdFromPath(cleanPath, 'folders') ?? tempId;
      return {
        'ok': true,
        'data': {
          'folder': {'id': id, ...payload, 'createdAt': nowIso},
          'offlineQueued': true,
        },
      };
    }

    if (cleanPath.startsWith('/api/mind/flashcards')) {
      final id = _extractEntityIdFromPath(cleanPath, 'flashcards') ?? tempId;
      return {
        'ok': true,
        'data': {
          'flashcard': {'id': id, ...payload, 'createdAt': nowIso},
          'offlineQueued': true,
        },
      };
    }

    if (cleanPath.startsWith('/api/mind/mcqs')) {
      final id = _extractEntityIdFromPath(cleanPath, 'mcqs') ?? tempId;
      return {
        'ok': true,
        'data': {
          'mcq': {'id': id, ...payload, 'createdAt': nowIso},
          'offlineQueued': true,
        },
      };
    }

    // Finance
    if (cleanPath.startsWith('/api/finance/transactions')) {
      final id = _extractEntityIdFromPath(cleanPath, 'transactions') ?? tempId;
      return {
        'ok': true,
        'data': {
          'transaction': {'id': id, ...payload, 'createdAt': nowIso},
          'offlineQueued': true,
        },
      };
    }
    if (cleanPath.startsWith('/api/finance/accounts')) {
      final id = _extractEntityIdFromPath(cleanPath, 'accounts') ?? tempId;
      return {
        'ok': true,
        'data': {
          'account': {'id': id, ...payload, 'createdAt': nowIso},
          'offlineQueued': true,
        },
      };
    }
    if (cleanPath.startsWith('/api/finance/transfers')) {
      final id = _extractEntityIdFromPath(cleanPath, 'transfers') ?? tempId;
      return {
        'ok': true,
        'data': {
          'transfer': {'id': id, ...payload, 'createdAt': nowIso},
          'offlineQueued': true,
        },
      };
    }
    if (cleanPath.startsWith('/api/finance/budgets')) {
      final id = _extractEntityIdFromPath(cleanPath, 'budgets') ?? tempId;
      return {
        'ok': true,
        'data': {
          'budget': {'id': id, ...payload, 'createdAt': nowIso},
          'offlineQueued': true,
        },
      };
    }
    if (cleanPath.startsWith('/api/finance/savings')) {
      final id = _extractEntityIdFromPath(cleanPath, 'savings') ?? tempId;
      return {
        'ok': true,
        'data': {
          'pot': {'id': id, ...payload, 'createdAt': nowIso},
          'offlineQueued': true,
        },
      };
    }
    if (cleanPath.startsWith('/api/finance/bills')) {
      final id = _extractEntityIdFromPath(cleanPath, 'bills') ?? tempId;
      return {
        'ok': true,
        'data': {
          'bill': {'id': id, ...payload, 'createdAt': nowIso},
          'offlineQueued': true,
        },
      };
    }
    if (cleanPath.startsWith('/api/finance/loans')) {
      final id = _extractEntityIdFromPath(cleanPath, 'loans') ?? tempId;
      return {
        'ok': true,
        'data': {
          'loan': {'id': id, ...payload, 'createdAt': nowIso},
          'offlineQueued': true,
        },
      };
    }

    return {
      'ok': true,
      'data': {'id': tempId, ...payload, 'offlineQueued': true},
    };
  }

  /// Patches cached GET snapshots on disk so offline edits persist across app restarts.
  static Future<void> applyOptimisticCachePatch({
    required String method,
    required String path,
    required Map<String, dynamic> optimisticEnvelope,
  }) async {
    final cleanPath = path.split('?').first;
    final data = optimisticEnvelope['data'];
    if (data is! Map) return;

    if (cleanPath.startsWith('/api/planner/tasks') &&
        !cleanPath.contains('/batch') &&
        !cleanPath.contains('/trash/empty')) {
      final entries = await _allCachedEntriesForPrefix('/api/planner/tasks');
      final taskId = _extractEntityIdFromPath(cleanPath, 'tasks');
      final taskObj = data['task'];

      for (final entry in entries) {
        final env = Map<String, dynamic>.from(entry.envelope);
        final envData = env['data'] is Map
            ? Map<String, dynamic>.from(env['data'] as Map)
            : null;
        if (envData == null || envData['tasks'] is! List) continue;
        final tasks = (envData['tasks'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        if (method == 'DELETE' && taskId != null) {
          tasks.removeWhere((t) => t['id']?.toString() == taskId);
        } else if (method == 'POST' && taskObj is Map && taskId == null) {
          tasks.insert(0, Map<String, dynamic>.from(taskObj));
        } else if (taskObj is Map && taskId != null) {
          final idx = tasks.indexWhere((t) => t['id']?.toString() == taskId);
          if (idx != -1) {
            tasks[idx] = Map<String, dynamic>.from(taskObj);
          }
        }
        envData['tasks'] = tasks;
        envData['total'] = tasks.length;
        env['data'] = envData;
        await saveReadCache(entry.key, env, etag: entry.etag);
      }
      return;
    }

    if (cleanPath.startsWith('/api/mind/notes') &&
        !cleanPath.contains('/batch') &&
        !cleanPath.contains('/trash/empty')) {
      final entries = await _allCachedEntriesForPrefix('/api/mind/notes');
      final noteId = _extractEntityIdFromPath(cleanPath, 'notes');
      final noteObj = data['note'];

      bool isTruthFlag(dynamic v) =>
          v == true || v == 1 || v == '1' || v == 'true';

      for (final entry in entries) {
        final env = Map<String, dynamic>.from(entry.envelope);
        final envData = env['data'] is Map
            ? Map<String, dynamic>.from(env['data'] as Map)
            : null;
        if (envData == null || envData['notes'] is! List) continue;
        final queryParams =
            Uri.tryParse(entry.key)?.queryParameters ?? const <String, String>{};
        final cachedView = (queryParams['view'] ?? 'all').toLowerCase();
        final cachedFolderId = (queryParams['folderId'] ?? '').trim();

        final notes = (envData['notes'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        if (method == 'DELETE' && noteId != null) {
          notes.removeWhere((n) => n['id']?.toString() == noteId);
        } else if (method == 'POST' && noteObj is Map && noteId == null) {
          if (cachedView == 'trash' || cachedView == 'archived') continue;
          final noteFolderId = noteObj['folderId']?.toString().trim() ?? '';
          final noteType = noteObj['noteType']?.toString() ?? 'note';
          var matches = true;
          if (cachedFolderId.isNotEmpty) {
            matches = noteFolderId == cachedFolderId;
          } else {
            switch (cachedView) {
              case 'study':
                matches = noteType == 'study_canvas';
                break;
              case 'notes':
                matches = noteType != 'study_canvas';
                break;
              case 'pinned':
                matches = isTruthFlag(noteObj['isPinned']);
                break;
              case 'important':
                matches = isTruthFlag(noteObj['isImportant']);
                break;
              case 'favorites':
                matches = isTruthFlag(noteObj['isFavorite']);
                break;
            }
          }
          if (!matches) continue;
          notes.insert(0, Map<String, dynamic>.from(noteObj));
        } else if (noteObj is Map && noteId != null) {
          final idx = notes.indexWhere((n) => n['id']?.toString() == noteId);
          final noteFolderId = noteObj['folderId']?.toString().trim() ?? '';
          final movedOutOfFolder =
              cachedFolderId.isNotEmpty && noteFolderId != cachedFolderId;
          if (movedOutOfFolder) {
            if (idx != -1) {
              notes.removeAt(idx);
            } else {
              continue;
            }
          } else if (idx != -1) {
            notes[idx] = Map<String, dynamic>.from(noteObj);
          } else if (cachedFolderId.isNotEmpty &&
              noteFolderId == cachedFolderId &&
              !isTruthFlag(noteObj['isTrashed'])) {
            notes.insert(0, Map<String, dynamic>.from(noteObj));
          } else {
            continue;
          }
        }
        envData['notes'] = notes;
        env['data'] = envData;
        await saveReadCache(entry.key, env, etag: entry.etag);
      }
      return;
    }

    if (cleanPath.startsWith('/api/mind/folders')) {
      final entries = await _allCachedEntriesForPrefix('/api/mind/folders');
      final folderId = _extractEntityIdFromPath(cleanPath, 'folders');
      final folderObj = data['folder'];

      for (final entry in entries) {
        final env = Map<String, dynamic>.from(entry.envelope);
        final envData = env['data'] is Map
            ? Map<String, dynamic>.from(env['data'] as Map)
            : null;
        if (envData == null || envData['folders'] is! List) continue;
        final folders = (envData['folders'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        if (method == 'DELETE' && folderId != null) {
          folders.removeWhere((f) => f['id']?.toString() == folderId);
        } else if (method == 'POST' && folderObj is Map && folderId == null) {
          folders.add(Map<String, dynamic>.from(folderObj));
        } else if (folderObj is Map && folderId != null) {
          final idx = folders.indexWhere((f) => f['id']?.toString() == folderId);
          if (idx != -1) {
            folders[idx] = Map<String, dynamic>.from(folderObj);
          }
        }
        envData['folders'] = folders;
        env['data'] = envData;
        await saveReadCache(entry.key, env, etag: entry.etag);
      }
      return;
    }

    if (cleanPath.startsWith('/api/finance/transactions')) {
      final txId = _extractEntityIdFromPath(cleanPath, 'transactions');
      final txObj = data['transaction'];
      final ledgerEntries = await _allCachedEntriesForPrefix('/api/finance/ledger');
      for (final entry in ledgerEntries) {
        final env = Map<String, dynamic>.from(entry.envelope);
        final envData = env['data'] is Map
            ? Map<String, dynamic>.from(env['data'] as Map)
            : null;
        if (envData == null || envData['transactions'] is! List) continue;
        final txs = (envData['transactions'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        if (method == 'DELETE' && txId != null) {
          txs.removeWhere((t) => t['id']?.toString() == txId);
        } else if (method == 'POST' && txObj is Map) {
          txs.insert(0, Map<String, dynamic>.from(txObj));
        } else if (txObj is Map && txId != null) {
          final idx = txs.indexWhere((t) => t['id']?.toString() == txId);
          if (idx != -1) txs[idx] = Map<String, dynamic>.from(txObj);
        }
        envData['transactions'] = txs;
        env['data'] = envData;
        await saveReadCache(entry.key, env, etag: entry.etag);
      }

      final bootEntries = await _allCachedEntriesForPrefix('/api/finance/bootstrap');
      for (final entry in bootEntries) {
        final env = Map<String, dynamic>.from(entry.envelope);
        final envData = env['data'] is Map
            ? Map<String, dynamic>.from(env['data'] as Map)
            : null;
        final ledgerMap = envData?['ledger'] is Map
            ? Map<String, dynamic>.from(envData!['ledger'] as Map)
            : null;
        if (envData == null || ledgerMap == null || ledgerMap['transactions'] is! List) {
          continue;
        }
        final txs = (ledgerMap['transactions'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        if (method == 'DELETE' && txId != null) {
          txs.removeWhere((t) => t['id']?.toString() == txId);
        } else if (method == 'POST' && txObj is Map) {
          txs.insert(0, Map<String, dynamic>.from(txObj));
        } else if (txObj is Map && txId != null) {
          final idx = txs.indexWhere((t) => t['id']?.toString() == txId);
          if (idx != -1) txs[idx] = Map<String, dynamic>.from(txObj);
        }
        ledgerMap['transactions'] = txs;
        envData['ledger'] = ledgerMap;
        env['data'] = envData;
        await saveReadCache(entry.key, env, etag: entry.etag);
      }
    }
  }

  // ── Diagnostics & Cleanup ────────────────────────────────────────

  static Future<int> estimateCacheSizeBytes() async {
    var total = 0;
    try {
      final root = await _rootDir();
      if (root == null || !await root.exists()) return 0;
      await for (final entity in root.list(recursive: true)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
    } catch (_) {}
    return total;
  }

  static Future<void> clearReadCacheOnly() async {
    _readCacheMem.clear();
    try {
      final dir = await _readCacheDir();
      if (dir != null && await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }

  static Future<void> clearAll() async {
    _readCacheMem.clear();
    _outboxMem = [];
    _idMapMem = {};
    _cachedUserMem = null;
    _ownerUserIdMem = null;
    try {
      final root = await _rootDir();
      if (root != null && await root.exists()) {
        await root.delete(recursive: true);
      }
    } catch (_) {}
  }
}
