import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;

/// Build-time and debug-runtime environment configuration.
///
/// Works out-of-the-box with zero `--dart-define` flags:
/// - **Release builds** automatically point to [productionApiBaseUrl] (or an
///   explicit `https://` `API_BASE_URL` supplied via `--dart-define`).
/// - **Debug/profile builds** default to the local Wrangler Worker (`:8788`),
///   or can target Cloudflare production via `--dart-define=USE_PROD_API=true`
///   or the in-app Debug Server Switcher.
class Env {
  Env._();

  static const String productionApiBaseUrl = 'https://lifesolver.orbitsaas.cloud';

  static const String _definedApiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const bool _useProdApi = bool.fromEnvironment('USE_PROD_API');

  static String? _debugApiBaseUrlOverride;

  /// Normalizes a base URL by trimming whitespace and trailing slashes.
  static String _normalizeUrl(String raw) {
    var trimmed = raw.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Sets a debug/profile runtime API server override (no-op in release builds).
  static void setDebugApiBaseUrlOverride(String? url) {
    if (kReleaseMode) return;
    if (url == null || url.trim().isEmpty) {
      _debugApiBaseUrlOverride = null;
      return;
    }
    _debugApiBaseUrlOverride = _normalizeUrl(url);
  }

  /// Current debug/profile override, or `null` when using defaults.
  static String? get debugApiBaseUrlOverride =>
      kReleaseMode ? null : _debugApiBaseUrlOverride;

  /// Default local Wrangler dev server URL (`10.0.2.2:8788` on Android emulator,
  /// `localhost:8788` on iOS simulator / desktop / web).
  static String get localDevApiBaseUrl {
    if (!kIsWeb && Platform.isAndroid) {
      return 'http://10.0.2.2:8788';
    }
    return 'http://localhost:8788';
  }

  /// Active base URL for the LifeSolver Hono Worker API.
  static String get apiBaseUrl {
    if (_definedApiBaseUrl.isNotEmpty) {
      final normalized = _normalizeUrl(_definedApiBaseUrl);
      if (kReleaseMode) {
        final uri = Uri.tryParse(normalized);
        if (uri == null ||
            uri.scheme.toLowerCase() != 'https' ||
            uri.host.isEmpty) {
          throw StateError(
            'Release builds require an HTTPS API_BASE_URL via --dart-define.',
          );
        }
      }
      return normalized;
    }
    if (kReleaseMode) {
      return productionApiBaseUrl;
    }
    final override = _debugApiBaseUrlOverride;
    if (override != null && override.isNotEmpty) {
      return override;
    }
    if (_useProdApi) {
      return productionApiBaseUrl;
    }
    return localDevApiBaseUrl;
  }

  /// Whether the app currently points to the Cloudflare production HTTPS origin.
  static bool get isUsingProductionServer {
    final active = apiBaseUrl;
    return active == productionApiBaseUrl || active.startsWith('https://');
  }

  /// Optional compile-time Web OAuth client ID override. Normally loaded
  /// automatically from `/api/system/client-config`.
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  /// Optional compile-time iOS OAuth client ID override. Normally loaded
  /// automatically from `/api/system/client-config`.
  static const String googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
  );
}
