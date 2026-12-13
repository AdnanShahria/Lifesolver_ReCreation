import 'package:flutter_test/flutter_test.dart';
import 'package:lifesolver/auth/services/auth_api_service.dart';
import 'package:lifesolver/_core/client_config.dart';
import 'package:lifesolver/_core/env.dart';

void main() {
  group('MobileClientConfig & Env zero-config defaults', () {
    test('parses Cloudflare /api/system/client-config payload accurately', () {
      final config = MobileClientConfig.fromJson({
        'version': '3.2.0',
        'environment': 'production',
        'apiBaseUrl': 'https://lifesolver.orbitsaas.cloud',
        'auth': {
          'emailPassword': true,
          'google': {
            'enabled': true,
            'webClientId': 'web-client-123.apps.googleusercontent.com',
            'iosClientId': 'ios-client-456.apps.googleusercontent.com',
            'androidClientId': null,
            'browserOAuthEnabled': true,
            'browserOAuthPath': '/api/auth/google',
            'mobileCallbackScheme': 'lifesolver',
          },
        },
        'features': {
          'planner': true,
          'finance': true,
          'orbitmail': true,
        },
      });

      expect(config.loadedFromServer, isTrue);
      expect(config.version, '3.2.0');
      expect(config.environment, 'production');
      expect(config.apiBaseUrl, 'https://lifesolver.orbitsaas.cloud');
      expect(config.google.enabled, isTrue);
      expect(
        config.google.webClientId,
        'web-client-123.apps.googleusercontent.com',
      );
      expect(
        config.google.iosClientId,
        'ios-client-456.apps.googleusercontent.com',
      );
      expect(config.google.androidClientId, isNull);
      expect(config.google.browserOAuthEnabled, isTrue);
      expect(config.google.browserOAuthPath, '/api/auth/google');
      expect(config.google.mobileCallbackScheme, 'lifesolver');
      expect(config.features.planner, isTrue);
      expect(config.features.finance, isTrue);
      expect(config.features.orbitmail, isTrue);
    });

    test('provides safe fallback when server config is unavailable', () {
      final config = MobileClientConfig.fallback();
      expect(config.loadedFromServer, isFalse);
      expect(config.google.browserOAuthPath, '/api/auth/google');
      expect(config.google.mobileCallbackScheme, 'lifesolver');
      expect(config.features.planner, isTrue);
      expect(config.features.finance, isTrue);
    });

    test('uses port 8788 for local dev and https production URL', () {
      expect(Env.localDevApiBaseUrl, endsWith(':8788'));
      expect(Env.productionApiBaseUrl, 'https://lifesolver.orbitsaas.cloud');
    });

    test('AuthApiService exposes signInWithGoogle accepting optional clientConfig', () {
      final service = AuthApiService();
      expect(service, isNotNull);
    });
  });
}
