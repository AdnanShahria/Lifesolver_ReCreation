import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure key-value persistence for JWT auth tokens and onboarding state.
class TokenStorage {
  TokenStorage({FlutterSecureStorage? storage})
    : _storage = storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.unlocked_this_device,
            ),
          );

  static const String jwtTokenKey = 'jwt_token';
  static const String onboardingSeenKey = 'onboarding_seen';
  static const String devApiBaseUrlKey = 'dev_api_base_url';

  final FlutterSecureStorage _storage;

  Future<String?> readToken() async {
    final token = await _storage.read(key: jwtTokenKey);
    if (token == null || token.isEmpty) {
      return null;
    }
    return token;
  }

  Future<void> writeToken(String token) async {
    await _storage.write(key: jwtTokenKey, value: token);
  }

  Future<void> deleteToken() async {
    await _storage.delete(key: jwtTokenKey);
  }

  Future<bool> isOnboardingSeen() async {
    final value = await _storage.read(key: onboardingSeenKey);
    return value == 'true';
  }

  Future<void> setOnboardingSeen(bool seen) async {
    await _storage.write(
      key: onboardingSeenKey,
      value: seen ? 'true' : 'false',
    );
  }

  /// Reads the debug/profile API URL override (always returns `null` in release).
  Future<String?> readDevApiBaseUrl() async {
    if (kReleaseMode) return null;
    final value = await _storage.read(key: devApiBaseUrlKey);
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return value.trim();
  }

  /// Persists or clears the debug/profile API URL override (no-op in release).
  Future<void> writeDevApiBaseUrl(String? url) async {
    if (kReleaseMode) return;
    final trimmed = url?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      await _storage.delete(key: devApiBaseUrlKey);
      return;
    }
    await _storage.write(key: devApiBaseUrlKey, value: trimmed);
  }
}
