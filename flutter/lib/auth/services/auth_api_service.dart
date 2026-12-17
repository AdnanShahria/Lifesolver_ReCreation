import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../_core/api_client.dart';
import '../../_core/client_config.dart';
import '../../_core/env.dart';
import '../models/app_user.dart';

/// Thrown when an interactive sign-in flow (such as Google) is dismissed by the user.
class AuthCancelledException implements Exception {
  const AuthCancelledException([this.message = 'Sign-in was cancelled.']);
  final String message;

  @override
  String toString() => message;
}

/// Response payload from login, register, and Google token exchange endpoints.
class AuthResult {
  const AuthResult({
    required this.token,
    required this.user,
    this.requiresVerification = false,
    this.emailDispatched = true,
    this.message,
    this.settings,
    this.subscription,
  });

  final String token;
  final AppUser user;
  final bool requiresVerification;
  final bool emailDispatched;
  final String? message;
  final Map<String, dynamic>? settings;
  final Map<String, dynamic>? subscription;

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    final userMap = rawUser is Map
        ? Map<String, dynamic>.from(rawUser)
        : <String, dynamic>{};

    final rawReqVer = json['requiresVerification'];
    final bool reqVer;
    if (rawReqVer is bool) {
      reqVer = rawReqVer;
    } else if (rawReqVer is num) {
      reqVer = rawReqVer != 0;
    } else if (rawReqVer is String) {
      final s = rawReqVer.trim().toLowerCase();
      reqVer = s == 'true' || s == '1';
    } else {
      reqVer = false;
    }

    final token = json['token']?.toString().trim() ?? '';
    if (token.isEmpty) {
      throw const ApiException(
        code: 'INVALID_RESPONSE',
        message: 'Authentication response missing session token.',
      );
    }

    final rawEmailDispatched = json['emailDispatched'];
    final bool emailDispatched = rawEmailDispatched is bool
        ? rawEmailDispatched
        : (rawEmailDispatched is num ? rawEmailDispatched != 0 : true);

    return AuthResult(
      token: token,
      user: AppUser.fromJson(userMap),
      requiresVerification: reqVer,
      emailDispatched: emailDispatched,
      message: json['message']?.toString(),
      settings: json['settings'] is Map
          ? Map<String, dynamic>.from(json['settings'] as Map)
          : null,
      subscription: json['subscription'] is Map
          ? Map<String, dynamic>.from(json['subscription'] as Map)
          : null,
    );
  }
}

/// Response payload from `/api/auth/register`.
///
/// With strict OTP-before-account-creation, [session] is `null` and
/// [pendingRegistration] / [requiresVerification] are `true` until the 6-digit
/// OTP is verified via `/api/auth/verify-otp`.
class RegisterResult {
  const RegisterResult({
    this.session,
    required this.email,
    this.requiresVerification = true,
    this.pendingRegistration = true,
    this.emailDispatched = true,
    this.message,
  });

  final AuthResult? session;
  final String email;
  final bool requiresVerification;
  final bool pendingRegistration;
  final bool emailDispatched;
  final String? message;

  static bool _parseBool(dynamic raw, {required bool fallback}) {
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    if (raw is String) {
      final s = raw.trim().toLowerCase();
      if (s == 'true' || s == '1') return true;
      if (s == 'false' || s == '0') return false;
    }
    return fallback;
  }

  factory RegisterResult.fromJson(
    Map<String, dynamic> json, {
    required String fallbackEmail,
  }) {
    final token = json['token']?.toString().trim() ?? '';
    final session = token.isNotEmpty ? AuthResult.fromJson(json) : null;
    final pending = _parseBool(
      json['pendingRegistration'],
      fallback: session == null,
    );
    final reqVer = _parseBool(
      json['requiresVerification'],
      fallback: session == null || pending,
    );
    final emailDispatched = _parseBool(
      json['emailDispatched'],
      fallback: true,
    );
    final parsedEmail = json['email']?.toString().trim();

    return RegisterResult(
      session: session,
      email: (parsedEmail != null && parsedEmail.isNotEmpty)
          ? parsedEmail
          : fallbackEmail.trim(),
      requiresVerification: reqVer,
      pendingRegistration: pending,
      emailDispatched: emailDispatched,
      message: json['message']?.toString(),
    );
  }
}

/// Response payload from `GET /api/auth/me`.
class MeResult {
  const MeResult({
    required this.user,
    this.settings,
    this.subscription,
  });

  final AppUser user;
  final Map<String, dynamic>? settings;
  final Map<String, dynamic>? subscription;

  factory MeResult.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    final userMap = rawUser is Map
        ? Map<String, dynamic>.from(rawUser)
        : <String, dynamic>{};

    return MeResult(
      user: AppUser.fromJson(userMap),
      settings: json['settings'] is Map
          ? Map<String, dynamic>.from(json['settings'] as Map)
          : null,
      subscription: json['subscription'] is Map
          ? Map<String, dynamic>.from(json['subscription'] as Map)
          : null,
    );
  }
}

/// API client for `/api/auth/*` endpoints and Google Sign-In (native + Cloudflare PKCE).
class AuthApiService {
  AuthApiService({
    Dio? dio,
    GoogleSignIn? googleSignIn,
    ClientConfigService? configService,
  })  : _injectedDio = dio,
        _googleSignIn = googleSignIn,
        _configService = configService;

  final Dio? _injectedDio;
  final GoogleSignIn? _googleSignIn;
  final ClientConfigService? _configService;

  Dio get _dio => _injectedDio ?? ApiClient.client;

  static Map<String, dynamic> _requireMap(dynamic data) {
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    throw const ApiException(
      code: 'INVALID_RESPONSE',
      message: 'Unexpected response format from server.',
    );
  }

  GoogleSignIn _resolveGoogleSignIn({
    String? webClientId,
    String? iosClientId,
  }) {
    final injected = _googleSignIn;
    if (injected != null) return injected;
    return GoogleSignIn(
      scopes: const ['email', 'profile'],
      serverClientId:
          (webClientId != null && webClientId.isNotEmpty) ? webClientId : null,
      clientId: !kIsWeb &&
              Platform.isIOS &&
              iosClientId != null &&
              iosClientId.isNotEmpty
          ? iosClientId
          : null,
    );
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/auth/login',
        data: {
          'email': email.trim(),
          'password': password,
        },
      ),
      (data) => AuthResult.fromJson(_requireMap(data)),
    );
  }

  Future<RegisterResult> register({
    required String name,
    required String email,
    required String password,
  }) {
    final normalizedEmail = email.trim();
    return ApiClient.request(
      () => _dio.post(
        '/api/auth/register',
        data: {
          'name': name.trim(),
          'email': normalizedEmail,
          'password': password,
        },
      ),
      (data) => RegisterResult.fromJson(
        _requireMap(data),
        fallbackEmail: normalizedEmail,
      ),
    );
  }

  Future<AuthResult?> verifyOtp({
    required String email,
    required String otpCode,
    required String purpose,
  }) {
    return ApiClient.request<AuthResult?>(
      () => _dio.post(
        '/api/auth/verify-otp',
        data: {
          'email': email.trim(),
          'otpCode': otpCode.trim(),
          'purpose': purpose,
        },
      ),
      (data) {
        final map = _requireMap(data);
        final token = map['token']?.toString().trim() ?? '';
        if (token.isNotEmpty) {
          return AuthResult.fromJson(map);
        }
        return null;
      },
    );
  }

  Future<void> resendOtp({
    required String email,
    required String purpose,
  }) {
    return ApiClient.request<void>(
      () => _dio.post(
        '/api/auth/resend-otp',
        data: {
          'email': email.trim(),
          'purpose': purpose,
        },
      ),
      (_) {},
    );
  }

  Future<void> forgotPassword({required String email}) {
    return ApiClient.request<void>(
      () => _dio.post(
        '/api/auth/forgot-password',
        data: {'email': email.trim()},
      ),
      (_) {},
    );
  }

  Future<void> resetPassword({
    required String email,
    required String otpCode,
    required String newPassword,
  }) {
    return ApiClient.request<void>(
      () => _dio.post(
        '/api/auth/reset-password',
        data: {
          'email': email.trim(),
          'otpCode': otpCode.trim(),
          'newPassword': newPassword,
        },
      ),
      (_) {},
    );
  }

  Future<MeResult> getMe() {
    return ApiClient.request(
      () => _dio.get('/api/auth/me'),
      (data) => MeResult.fromJson(_requireMap(data)),
    );
  }

  /// Signs in with Google using Cloudflare-served runtime config.
  ///
  /// Attempts native [GoogleSignIn] first when platform IDs are configured,
  /// and automatically falls back to Cloudflare's browser PKCE flow
  /// (`/api/auth/google?client=mobile`) if native Play Services/SHA-1 is not set up.
  /// Returns `null` if the user cancels.
  Future<AuthResult?> signInWithGoogle({
    MobileClientConfig? clientConfig,
    String mode = 'login',
  }) async {
    final config = (clientConfig != null && clientConfig.loadedFromServer)
        ? clientConfig
        : await (_configService ?? ClientConfigService(dio: _injectedDio))
            .fetchConfig();

    final webClientId = config.google.webClientId ??
        (Env.googleServerClientId.isNotEmpty ? Env.googleServerClientId : null);
    final iosClientId = config.google.iosClientId ??
        (Env.googleIosClientId.isNotEmpty ? Env.googleIosClientId : null);

    if (!config.loadedFromServer &&
        webClientId == null &&
        !config.google.browserOAuthEnabled) {
      throw ApiException(
        code: 'SERVER_UNREACHABLE',
        message: kReleaseMode
            ? 'Unable to reach LifeSolver server. Check your internet connection and try again.'
            : 'Cannot reach ${Env.apiBaseUrl}. Tap the server badge above and switch to Cloudflare Production to use Google Sign-In.',
      );
    }

    if (!config.google.enabled &&
        webClientId == null &&
        !config.google.browserOAuthEnabled) {
      throw const ApiException(
        code: 'GOOGLE_NOT_CONFIGURED',
        message:
            'Google Sign-In is not configured on the server. Add GOOGLE_CLIENT_ID in Cloudflare Secrets.',
      );
    }

    // Only attempt native GoogleSignIn when the platform OAuth client ID is
    // explicitly configured; otherwise go straight to Cloudflare PKCE browser flow
    // to avoid Android ApiException: 10 (DEVELOPER_ERROR).
    final canTryNative = _googleSignIn != null ||
        (!kIsWeb &&
            webClientId != null &&
            ((Platform.isAndroid && config.google.androidClientId != null) ||
                (Platform.isIOS && iosClientId != null)));

    if (canTryNative) {
      final googleSignIn = _resolveGoogleSignIn(
        webClientId: webClientId,
        iosClientId: iosClientId,
      );
      GoogleSignInAccount? account;
      var nativeErrored = false;

      try {
        account = await googleSignIn.signIn();
      } on PlatformException catch (e) {
        if (e.code == 'sign_in_canceled' || e.code == 'canceled') {
          return null;
        }
        if (!config.google.browserOAuthEnabled) {
          throw const ApiException(
            code: 'GOOGLE_SIGN_IN_FAILED',
            message: 'Google Sign-In failed. Please try again.',
          );
        }
        nativeErrored = true;
      } catch (_) {
        if (!config.google.browserOAuthEnabled) {
          throw const ApiException(
            code: 'GOOGLE_SIGN_IN_FAILED',
            message: 'Google Sign-In failed. Please try again.',
          );
        }
        nativeErrored = true;
      }

      if (!nativeErrored) {
        if (account == null) {
          return null;
        }
        final auth = await account.authentication;
        final idToken = auth.idToken;
        if (idToken != null && idToken.isNotEmpty) {
          return ApiClient.request(
            () => _dio.post(
              '/api/auth/google/token',
              data: {'credential': idToken},
            ),
            (data) => AuthResult.fromJson(_requireMap(data)),
          );
        }
        if (!config.google.browserOAuthEnabled) {
          throw const ApiException(
            code: 'GOOGLE_TOKEN_MISSING',
            message: 'Google Sign-In did not return an ID token.',
          );
        }
      }
    }

    if (config.google.browserOAuthEnabled) {
      return _signInWithGoogleBrowser(config, mode: mode);
    }

    throw const ApiException(
      code: 'GOOGLE_SIGN_IN_FAILED',
      message: 'Google Sign-In is unavailable on this device.',
    );
  }

  Future<AuthResult?> _signInWithGoogleBrowser(
    MobileClientConfig config, {
    String mode = 'login',
  }) async {
    final baseUri = Uri.parse('${Env.apiBaseUrl}${config.google.browserOAuthPath}');
    final authUri = baseUri.replace(
      queryParameters: {
        'client': 'mobile',
        'mode': mode == 'register' ? 'register' : 'login',
      },
    );

    final String callbackUrl;
    try {
      callbackUrl = await FlutterWebAuth2.authenticate(
        url: authUri.toString(),
        callbackUrlScheme: config.google.mobileCallbackScheme,
        options: const FlutterWebAuth2Options(
          intentFlags: ephemeralIntentFlags,
        ),
      );
    } on PlatformException catch (e) {
      final upper = e.code.toUpperCase();
      if (upper == 'CANCELED' || upper == 'CANCELLED') {
        return null;
      }
      throw const ApiException(
        code: 'GOOGLE_SIGN_IN_FAILED',
        message: 'Google Sign-In could not be completed. Please try again.',
      );
    }

    final callbackUri = Uri.tryParse(callbackUrl);
    final oauthError = callbackUri?.queryParameters['oauth_error'];
    if (oauthError != null && oauthError.isNotEmpty) {
      throw ApiException(
        code: oauthError.toUpperCase(),
        message: _mapOAuthError(oauthError),
      );
    }

    final oauthCode = callbackUri?.queryParameters['oauth_code'];
    if (oauthCode == null || oauthCode.isEmpty) {
      throw const ApiException(
        code: 'OAUTH_CODE_MISSING',
        message: 'Google Sign-In did not return an authorization code.',
      );
    }

    return ApiClient.request(
      () => _dio.post(
        '/api/auth/google/exchange',
        data: {'oauthCode': oauthCode},
      ),
      (data) => AuthResult.fromJson(_requireMap(data)),
    );
  }

  static String _mapOAuthError(String code) {
    switch (code) {
      case 'google_not_configured':
        return 'Google Sign-In is not configured on the server.';
      case 'unverified_google_email':
        return 'Your Google account email is not verified.';
      case 'access_denied':
        return 'Google Sign-In permission was denied.';
      default:
        return 'Google Sign-In failed. Please try again.';
    }
  }

  Future<void> signOutGoogle() async {
    try {
      await _resolveGoogleSignIn().signOut();
    } catch (_) {
      // Ignore Google Sign-In cleanup failures on logout.
    }
  }
}
