import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../copilot/screens/copilot_screen.dart';
import '../../finance/services/finance_local_cache.dart';
import '../../finance/utils/finance_categories.dart';
import '../../finance/utils/finance_custom_meta.dart';
import '../../planner/providers/quick_add_options_provider.dart';
import '../api_client.dart';
import 'offline_store.dart';
import 'session_state_store.dart';

final syncEngineProvider = ChangeNotifierProvider<SyncEngine>((ref) {
  return SyncEngine.instance;
});

/// Periodic Batched Sync Engine for Flutter.
/// Collects offline/local mutations in [OfflineStore] and flushes up to 25 ops
/// in a single `POST /api/sync/batch` request on a jittered periodic interval,
/// app pause/resume, or manual Sync Now — sending ZERO idle requests when clean.
class SyncEngine extends ChangeNotifier {
  SyncEngine._();

  static final SyncEngine instance = SyncEngine._();

  static const int baseIntervalSeconds = 45;
  static const int remotePollBaseSeconds = 90;
  static const int maxBatchSize = 25;

  bool _initialized = false;
  bool _isOffline = false;
  bool _isSyncing = false;
  int _pendingCount = 0;
  DateTime? _lastSyncedAt;
  String? _lastError;
  Timer? _periodicTimer;
  Timer? _remotePollTimer;
  Future<void> Function(Set<String> domains)? _onDomainsSynced;
  FutureOr<void> Function(Map<String, String> remappedIds)? _onIdsRemapped;
  Future<void> Function()? _onAfterFlush;

  final Map<String, String> _idMap = {};
  final Map<String, String> _lastKnownVersions = {};
  String? _versionsEtag;
  DateTime? _lastVersionCheckAt;

  bool get isOffline => _isOffline;
  bool get isSyncing => _isSyncing;
  int get pendingCount => _pendingCount;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String? get lastError => _lastError;
  int get syncIntervalSeconds => baseIntervalSeconds;

  final Set<String> _pendingDomains = {};

  bool hasPendingForDomain(String domain) => _pendingDomains.contains(domain);

  String resolveServerId(String id) => _idMap[id] ?? id;

  Map<String, String> get idMapSnapshot => Map.unmodifiable(_idMap);

  String replaceKnownTempIdsInString(String value) =>
      _replaceTempIdsInString(value, _idMap);

  dynamic replaceKnownTempIdsInValue(dynamic value) =>
      _replaceTempIdsInValue(value, _idMap);

  static String? resolveDomain(String path) {
    final clean = path.split('?').first;
    if (clean.startsWith('/api/planner/')) return 'planner';
    if (clean.startsWith('/api/mind/')) return 'mind';
    if (clean.startsWith('/api/finance/')) return 'finance';
    if (clean == '/api/auth/profile') return 'profile';
    return null;
  }

  static bool isSyncableMutation(String method, String path, dynamic data) {
    final upper = method.toUpperCase();
    if (upper != 'POST' && upper != 'PUT' && upper != 'PATCH' && upper != 'DELETE') {
      return false;
    }
    if (data is FormData) return false;
    final clean = path.split('?').first;
    if (clean.startsWith('/api/sync') ||
        clean.contains('/summarize') ||
        clean.contains('/ai-') ||
        clean.contains('/import') ||
        clean.contains('/seed') ||
        clean.contains('/orbitmail')) {
      return false;
    }
    return resolveDomain(clean) != null;
  }

  static Set<String> diffVersions(
    Map<String, String> previous,
    Map<String, String> next,
  ) {
    if (previous.isEmpty) return <String>{};
    final changed = <String>{};
    for (final entry in next.entries) {
      final prevVal = previous[entry.key];
      if (prevVal != null && prevVal.isNotEmpty && prevVal != entry.value) {
        changed.add(entry.key);
      }
    }
    return changed;
  }

  void _applyKnownVersions(dynamic rawVersions) {
    if (rawVersions is! Map) return;
    rawVersions.forEach((k, v) {
      if (v is String && v.isNotEmpty) {
        _lastKnownVersions[k.toString()] = v;
      }
    });
  }

  Future<Set<String>> checkRemoteVersions({bool force = false}) async {
    if (_isOffline) return <String>{};
    final now = DateTime.now();
    if (!force &&
        _lastVersionCheckAt != null &&
        now.difference(_lastVersionCheckAt!).inSeconds < 15) {
      return <String>{};
    }
    _lastVersionCheckAt = now;

    try {
      final response = await ApiClient.client.get(
        '/api/sync/versions',
        options: Options(
          headers: {
            if (_versionsEtag != null) 'If-None-Match': _versionsEtag!,
          },
          validateStatus: (status) =>
              status != null && (status == 200 || status == 304),
          extra: {
            'bypassOfflineQueue': true,
            'bypassOfflineCache': true,
          },
        ),
      );

      if (response.statusCode == 304 || response.statusCode != 200) {
        return <String>{};
      }

      final nextEtag = response.headers.value('etag');
      if (nextEtag != null && nextEtag.isNotEmpty) {
        _versionsEtag = nextEtag;
      }

      final body = response.data;
      final versionsRaw = (body is Map && body['data'] is Map)
          ? (body['data'] as Map)['versions']
          : (body is Map ? body['versions'] : null);
      if (versionsRaw is! Map) return <String>{};

      final nextMap = <String, String>{};
      versionsRaw.forEach((k, v) {
        if (v is String && v.isNotEmpty) {
          nextMap[k.toString()] = v;
        }
      });

      final changed = diffVersions(_lastKnownVersions, nextMap);
      _lastKnownVersions.addAll(nextMap);

      if (changed.isNotEmpty) {
        for (final domain in changed) {
          await OfflineStore.invalidateDomainReadCache(domain);
        }
        await _onDomainsSynced?.call(changed);
      }

      return changed;
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> init({
    Future<void> Function(Set<String> domains)? onDomainsSynced,
    FutureOr<void> Function(Map<String, String> remappedIds)? onIdsRemapped,
    Future<void> Function()? onAfterFlush,
  }) async {
    if (onDomainsSynced != null) {
      _onDomainsSynced = onDomainsSynced;
    }
    if (onIdsRemapped != null) {
      _onIdsRemapped = onIdsRemapped;
    }
    if (onAfterFlush != null) {
      _onAfterFlush = onAfterFlush;
    }
    if (_initialized) return;
    _initialized = true;

    final loadedIdMap = await OfflineStore.loadIdMap();
    _idMap
      ..clear()
      ..addAll(loadedIdMap);

    final outbox = await OfflineStore.loadOutbox();
    _syncPendingMeta(outbox);
    _startPeriodicTimer();
    _startRemotePollTimer();

    if (_pendingCount > 0) {
      unawaited(flushBatch().then((_) => checkRemoteVersions(force: true)));
    } else {
      unawaited(checkRemoteVersions(force: true));
    }
  }

  void setOnDomainsSynced(
    Future<void> Function(Set<String> domains)? callback,
  ) {
    _onDomainsSynced = callback;
  }

  void setOnIdsRemapped(
    FutureOr<void> Function(Map<String, String> remappedIds)? callback,
  ) {
    _onIdsRemapped = callback;
  }

  void _syncPendingMeta(List<OfflineMutationOp> ops) {
    _pendingCount = ops.length;
    _pendingDomains
      ..clear()
      ..addAll(ops.map((e) => e.domain));
    notifyListeners();
  }

  void _startPeriodicTimer() {
    _periodicTimer?.cancel();
    final jitter = Random().nextInt(11); // 45–55s prevents thundering herd
    _periodicTimer = Timer.periodic(
      Duration(seconds: baseIntervalSeconds + jitter),
      (_) {
        if (_pendingCount > 0 && !_isSyncing) {
          unawaited(flushBatch());
        } else if (!_isOffline && !_isSyncing && _onAfterFlush != null) {
          unawaited(_onAfterFlush!());
        }
      },
    );
  }

  void _startRemotePollTimer() {
    _remotePollTimer?.cancel();
    final jitter = Random().nextInt(16); // 90–105s foreground multi-device poll
    _remotePollTimer = Timer.periodic(
      Duration(seconds: remotePollBaseSeconds + jitter),
      (_) {
        if (!_isOffline && !_isSyncing) {
          unawaited(checkRemoteVersions());
        }
      },
    );
  }

  void markOffline() {
    if (!_isOffline) {
      _isOffline = true;
      notifyListeners();
    }
  }

  void markOnline() {
    final wasOffline = _isOffline;
    if (_isOffline) {
      _isOffline = false;
      notifyListeners();
    }
    if (wasOffline && !_isSyncing) {
      if (_pendingCount > 0) {
        unawaited(flushBatch().then((_) => checkRemoteVersions(force: true)));
      } else {
        unawaited(checkRemoteVersions());
      }
    }
  }

  Future<Map<String, dynamic>> enqueueMutation({
    required String method,
    required String path,
    dynamic body,
  }) async {
    final resolvedPath = _replaceTempIdsInString(path, _idMap);
    final resolvedBody = _replaceTempIdsInValue(body, _idMap);
    final domain = resolveDomain(resolvedPath) ?? 'planner';
    final tempId = method.toUpperCase() == 'POST'
        ? 'offline_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(9999)}'
        : null;

    await OfflineStore.enqueueOutboxOp(
      method: method,
      path: resolvedPath,
      body: resolvedBody,
      domain: domain,
      tempId: tempId,
    );

    final outbox = await OfflineStore.loadOutbox();
    _syncPendingMeta(outbox);

    final envelope = OfflineStore.buildOptimisticEnvelope(
      method: method,
      path: resolvedPath,
      body: resolvedBody,
      tempId: tempId ?? 'updated',
    );
    await OfflineStore.applyOptimisticCachePatch(
      method: method,
      path: resolvedPath,
      optimisticEnvelope: envelope,
    );

    return envelope;
  }

  String _replaceTempIdsInString(String value, Map<String, String> idMap) {
    var out = value;
    for (final entry in idMap.entries) {
      if (out.contains(entry.key)) {
        out = out.replaceAll(entry.key, entry.value);
      }
    }
    return out;
  }

  dynamic _replaceTempIdsInValue(dynamic value, Map<String, String> idMap) {
    if (idMap.isEmpty || value == null) return value;
    if (value is String) return _replaceTempIdsInString(value, idMap);
    if (value is List) {
      return value.map((e) => _replaceTempIdsInValue(e, idMap)).toList();
    }
    if (value is Map) {
      final out = <String, dynamic>{};
      value.forEach((k, v) {
        out[k.toString()] = _replaceTempIdsInValue(v, idMap);
      });
      return out;
    }
    return value;
  }

  Future<int> flushBatch() async {
    if (_isSyncing) return 0;

    final queue = await OfflineStore.loadOutbox();
    if (queue.isEmpty) {
      _syncPendingMeta(queue);
      return 0;
    }

    _isSyncing = true;
    _lastError = null;
    notifyListeners();

    final idMap = Map<String, String>.from(_idMap);
    final newlyMapped = <String, String>{};
    final touchedDomains = <String>{};
    var totalSynced = 0;

    try {
      while (queue.isNotEmpty) {
        final slice = queue.take(maxBatchSize).toList();
        final operationsPayload = slice
            .map((op) => {
                  'opId': op.opId,
                  'method': op.method,
                  'path': _replaceTempIdsInString(op.path, idMap),
                  if (op.body != null)
                    'body': _replaceTempIdsInValue(op.body, idMap),
                  if (op.tempId != null) 'tempId': op.tempId,
                })
            .toList();

        try {
          final response = await ApiClient.client.post(
            '/api/sync/batch',
            data: {'operations': operationsPayload},
            options: Options(extra: {'bypassOfflineQueue': true}),
          );

          final raw = response.data;
          if (raw is! Map || raw['ok'] != true || raw['data'] is! Map) {
            _lastError = 'Invalid batch sync response';
            break;
          }

          _isOffline = false;
          final data = Map<String, dynamic>.from(raw['data'] as Map);
          _applyKnownVersions(data['versions']);
          final serverIdMap = data['idMap'];
          if (serverIdMap is Map) {
            serverIdMap.forEach((k, v) {
              if (v is String && v.isNotEmpty) {
                final key = k.toString();
                idMap[key] = v;
                _idMap[key] = v;
                newlyMapped[key] = v;
              }
            });
          }

          final results = data['results'] is List
              ? (data['results'] as List).whereType<Map>().toList()
              : const <Map>[];

          var stop = false;
          for (var i = 0; i < slice.length; i++) {
            final op = slice[i];
            final r = i < results.length ? results[i] : null;
            final ok = r?['ok'] == true;
            final status = (r?['status'] as num?)?.toInt() ?? 500;

            if (ok) {
              final serverId = r?['serverId']?.toString();
              if (op.tempId != null && serverId != null && serverId.isNotEmpty) {
                idMap[op.tempId!] = serverId;
                _idMap[op.tempId!] = serverId;
                newlyMapped[op.tempId!] = serverId;
              }
              queue.removeAt(0);
              totalSynced += 1;
              touchedDomains.add(op.domain);
            } else if (status == 401) {
              _lastError = 'Session expired. Sign in to sync.';
              stop = true;
              break;
            } else if (status >= 500) {
              op.retries += 1;
              op.lastError = r?['error']?.toString() ?? 'Server error ($status)';
              _lastError = op.lastError;
              if (op.retries >= 5) {
                queue.removeAt(0);
              }
              stop = true;
              break;
            } else {
              // Drop non-retryable 4xx so the batch queue never stalls
              queue.removeAt(0);
              _lastError = r?['error']?.toString() ?? 'Skipped invalid item ($status)';
            }
          }

          if (stop) break;
        } on DioException catch (e) {
          final st = e.response?.statusCode;
          if (st == 401) {
            _lastError = 'Session expired. Sign in to sync.';
          } else if (e.type == DioExceptionType.connectionError ||
              e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.receiveTimeout ||
              e.type == DioExceptionType.sendTimeout ||
              st == null) {
            _isOffline = true;
            _lastError = 'Offline — changes saved locally';
          } else {
            _lastError = 'Sync deferred (HTTP $st)';
          }
          break;
        } catch (e) {
          _lastError = e.toString();
          break;
        }
      }

      // Rewrite any remaining queued items with discovered server IDs
      if (idMap.isNotEmpty && queue.isNotEmpty) {
        for (final rem in queue) {
          rem.path = _replaceTempIdsInString(rem.path, idMap);
          rem.body = _replaceTempIdsInValue(rem.body, idMap);
        }
      }

      if (newlyMapped.isNotEmpty) {
        await OfflineStore.saveIdMap(_idMap);
        await _onIdsRemapped?.call(Map<String, String>.from(newlyMapped));
      }

      await OfflineStore.saveOutbox(queue);
      _syncPendingMeta(queue);

      if (totalSynced > 0) {
        _lastSyncedAt = DateTime.now();
        for (final d in touchedDomains) {
          await OfflineStore.invalidateDomainReadCache(d);
        }
        await _onDomainsSynced?.call(touchedDomains);
      }

      if (!_isOffline && _onAfterFlush != null) {
        unawaited(_onAfterFlush!());
      }

      return totalSynced;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  void onAppPaused() {
    _remotePollTimer?.cancel();
    _remotePollTimer = null;
    if (_pendingCount > 0 && !_isOffline && !_isSyncing) {
      unawaited(flushBatch());
    }
  }

  void onAppResumed() {
    _startPeriodicTimer();
    _startRemotePollTimer();
    if (_pendingCount > 0 && !_isSyncing) {
      unawaited(flushBatch().then((_) => checkRemoteVersions(force: true)));
    } else if (!_isSyncing) {
      unawaited(checkRemoteVersions());
      if (!_isOffline && _onAfterFlush != null) {
        unawaited(_onAfterFlush!());
      }
    }
  }

  Future<void> resetOnLogout() async {
    _periodicTimer?.cancel();
    _remotePollTimer?.cancel();
    _remotePollTimer = null;
    _isOffline = false;
    _isSyncing = false;
    _pendingCount = 0;
    _pendingDomains.clear();
    _idMap.clear();
    _lastKnownVersions.clear();
    _versionsEtag = null;
    _lastVersionCheckAt = null;
    _lastSyncedAt = null;
    _lastError = null;
    final previousUserId = OfflineStore.ownerUserId;
    await OfflineStore.clearAll();
    await SessionStateStore.clear();
    if (previousUserId != null && previousUserId.isNotEmpty) {
      await FinanceLocalCache.clearForUser(previousUserId);
    } else {
      await FinanceLocalCache.clearAll();
    }
    CopilotScreen.resetCache();
    FinanceCustomMetaStore.reset();
    FinanceCategoryUtils.reset();
    QuickAddOptionsNotifier.reset();
    notifyListeners();
  }
}
