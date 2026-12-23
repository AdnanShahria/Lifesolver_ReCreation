import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Instant local cache for Finance tabs using an in-memory layer backed by
/// [FlutterSecureStorage] so reads and optimistic writes complete in <1ms.
class FinanceLocalCache {
  FinanceLocalCache._();

  static const _storage = FlutterSecureStorage();
  static const _prefix = 'lifesolver_finance_cache_v1_';
  static final Map<String, dynamic> _memory = {};

  static String _fullKey(String userId, String key) => '$_prefix${userId}_$key';

  static String makeTempId(String prefix) =>
      'temp_${prefix}_${DateTime.now().microsecondsSinceEpoch}';

  /// Synchronously reads from the in-memory cache if available.
  static T? readSync<T>(String userId, String key) {
    final fullKey = _fullKey(userId, key);
    final val = _memory[fullKey];
    if (val is T) return val;
    return null;
  }

  /// Reads from memory first, falling back to [FlutterSecureStorage].
  static Future<T?> read<T>(
    String userId,
    String key,
    T Function(dynamic json) fromJson,
  ) async {
    final fullKey = _fullKey(userId, key);
    final mem = _memory[fullKey];
    if (mem is T) return mem;
    try {
      final raw = await _storage.read(key: fullKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      final parsed = fromJson(decoded);
      _memory[fullKey] = parsed;
      return parsed;
    } catch (_) {
      return null;
    }
  }

  /// Writes to memory synchronously and persists to [FlutterSecureStorage]
  /// without blocking the UI thread.
  static void write<T>(
    String userId,
    String key,
    T value,
    dynamic Function(T value) toJson,
  ) {
    final fullKey = _fullKey(userId, key);
    _memory[fullKey] = value;
    unawaited(_persist(fullKey, toJson(value)));
  }

  static Future<void> _persist(String fullKey, dynamic jsonValue) async {
    try {
      await _storage.write(key: fullKey, value: jsonEncode(jsonValue));
    } catch (_) {
      // Ignore storage write errors in restricted environments
    }
  }

  /// Removes all cached Finance entries belonging to a specific [userId].
  static Future<void> clearForUser(String userId) async {
    final userPrefix = '$_prefix${userId}_';
    _memory.removeWhere((k, _) => k.startsWith(userPrefix));
    try {
      final all = await _storage.readAll();
      for (final key in all.keys) {
        if (key.startsWith(userPrefix)) {
          await _storage.delete(key: key);
        }
      }
    } catch (_) {}
  }

  /// Clears all cached Finance entries across all users from memory and storage.
  static Future<void> clearAll() async {
    _memory.clear();
    try {
      final all = await _storage.readAll();
      for (final key in all.keys) {
        if (key.startsWith(_prefix)) {
          await _storage.delete(key: key);
        }
      }
    } catch (_) {}
  }
}
