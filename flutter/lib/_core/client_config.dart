import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../auth/providers/auth_provider.dart';
import 'api_client.dart';
import 'env.dart';
import 'token_storage.dart';

String? _nonEmptyString(dynamic raw) {
  if (raw == null) return null;
  final str = raw.toString().trim();
  return str.isEmpty ? null : str;
}

bool _flexibleBool(dynamic raw, {bool fallback = false}) {
  if (raw is bool) return raw;
  if (raw is num) return raw != 0;
  if (raw is String) {
    final s = raw.trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
  }
  return fallback;
}

/// Public Google OAuth capabilities returned by `/api/system/client-config`.
class GoogleAuthClientConfig {
  const GoogleAuthClientConfig({
    this.enabled = false,
    this.webClientId,
    this.iosClientId,
    this.androidClientId,
    this.browserOAuthEnabled = false,
    this.browserOAuthPath = '/api/auth/google',
    this.mobileCallbackScheme = 'lifesolver',
  });

  final bool enabled;
  final String? webClientId;
  final String? iosClientId;
  final String? androidClientId;
  final bool browserOAuthEnabled;
  final String browserOAuthPath;
  final String mobileCallbackScheme;

  factory GoogleAuthClientConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const GoogleAuthClientConfig();
    return GoogleAuthClientConfig(
      enabled: _flexibleBool(json['enabled']),
      webClientId: _nonEmptyString(json['webClientId']),
      iosClientId: _nonEmptyString(json['iosClientId']),
      androidClientId: _nonEmptyString(json['androidClientId']),
      browserOAuthEnabled: _flexibleBool(json['browserOAuthEnabled']),
      browserOAuthPath:
          _nonEmptyString(json['browserOAuthPath']) ?? '/api/auth/google',
      mobileCallbackScheme:
          _nonEmptyString(json['mobileCallbackScheme']) ?? 'lifesolver',
    );
  }
}

/// Public module availability flags returned by `/api/system/client-config`.
class MobileFeaturesConfig {
  const MobileFeaturesConfig({
    this.planner = true,
    this.finance = true,
    this.orbitmail = false,
  });

  final bool planner;
  final bool finance;
  final bool orbitmail;

  factory MobileFeaturesConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const MobileFeaturesConfig();
    return MobileFeaturesConfig(
      planner: _flexibleBool(json['planner'], fallback: true),
      finance: _flexibleBool(json['finance'], fallback: true),
      orbitmail: _flexibleBool(json['orbitmail']),
    );
  }
}

/// Public runtime configuration fetched from Cloudflare Worker `/api/system/client-config`.
class MobileClientConfig {
  const MobileClientConfig({
    this.version = '3.2.0',
    this.environment = 'production',
    this.apiBaseUrl = '',
    this.google = const GoogleAuthClientConfig(),
    this.features = const MobileFeaturesConfig(),
    this.loadedFromServer = false,
  });

  final String version;
  final String environment;
  final String apiBaseUrl;
  final GoogleAuthClientConfig google;
  final MobileFeaturesConfig features;
  final bool loadedFromServer;

  factory MobileClientConfig.fallback() {
    return MobileClientConfig(
      apiBaseUrl: Env.apiBaseUrl,
      google: GoogleAuthClientConfig(
        enabled: Env.googleServerClientId.isNotEmpty,
        webClientId:
            Env.googleServerClientId.isNotEmpty ? Env.googleServerClientId : null,
        iosClientId:
            Env.googleIosClientId.isNotEmpty ? Env.googleIosClientId : null,
      ),
      loadedFromServer: false,
    );
  }

  factory MobileClientConfig.fromJson(Map<String, dynamic> json) {
    final authMap = json['auth'] is Map
        ? Map<String, dynamic>.from(json['auth'] as Map)
        : null;
    final googleMap = authMap?['google'] is Map
        ? Map<String, dynamic>.from(authMap!['google'] as Map)
        : null;
    final featuresMap = json['features'] is Map
        ? Map<String, dynamic>.from(json['features'] as Map)
        : null;

    return MobileClientConfig(
      version: _nonEmptyString(json['version']) ?? '3.2.0',
      environment: _nonEmptyString(json['environment']) ?? 'production',
      apiBaseUrl: _nonEmptyString(json['apiBaseUrl']) ?? Env.apiBaseUrl,
      google: GoogleAuthClientConfig.fromJson(googleMap),
      features: MobileFeaturesConfig.fromJson(featuresMap),
      loadedFromServer: true,
    );
  }
}

/// Fetches public client runtime config from the active API server.
class ClientConfigService {
  ClientConfigService({Dio? dio}) : _injectedDio = dio;

  final Dio? _injectedDio;

  Dio get _dio => _injectedDio ?? ApiClient.client;

  Future<MobileClientConfig> fetchConfig() async {
    try {
      return await ApiClient.request(
        () => _dio.get(
          '/api/system/client-config',
          options: Options(
            sendTimeout: const Duration(seconds: 6),
            receiveTimeout: const Duration(seconds: 6),
          ),
        ),
        (data) {
          if (data is Map) {
            return MobileClientConfig.fromJson(
              Map<String, dynamic>.from(data),
            );
          }
          return MobileClientConfig.fallback();
        },
      );
    } catch (_) {
      return MobileClientConfig.fallback();
    }
  }
}

final clientConfigServiceProvider = Provider<ClientConfigService>((ref) {
  return ClientConfigService();
});

final clientConfigProvider =
    AsyncNotifierProvider<ClientConfigNotifier, MobileClientConfig>(
  ClientConfigNotifier.new,
);

/// Manages runtime client config fetched from Cloudflare and debug server switching.
class ClientConfigNotifier extends AsyncNotifier<MobileClientConfig> {
  @override
  Future<MobileClientConfig> build() {
    return ref.watch(clientConfigServiceProvider).fetchConfig();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(
      () => ref.read(clientConfigServiceProvider).fetchConfig(),
    );
  }

  /// Switches the active backend URL in debug/profile builds and clears any
  /// existing session token from the previous server. No-op in release builds.
  Future<void> switchDebugServer(String? url) async {
    if (kReleaseMode) return;
    await ref.read(tokenStorageProvider).writeDevApiBaseUrl(url);
    Env.setDebugApiBaseUrlOverride(url);
    ApiClient.resetClient();
    await ref.read(authProvider.notifier).forceLogout();
    await refresh();
  }
}
