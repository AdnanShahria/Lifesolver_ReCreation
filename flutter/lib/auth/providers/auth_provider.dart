import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../_core/api_client.dart';
import '../../_core/client_config.dart';
import '../../_core/offline/offline_store.dart';
import '../../_core/offline/sync_engine.dart';
import '../../_core/token_storage.dart';
import '../models/app_user.dart';
import '../models/auth_state.dart';
import '../services/auth_api_service.dart';
import '../services/passkey_service.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return TokenStorage();
});

final authApiServiceProvider = Provider<AuthApiService>((ref) {
  return AuthApiService();
});

final passkeyServiceProvider = Provider<PasskeyService>((ref) {
  return PasskeyService();
});

final authProvider = AsyncNotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

/// Manages session bootstrap, credential login/registration, OTP verification,
/// Google Sign-In, onboarding persistence, and 401 auto-logout.
class AuthNotifier extends AsyncNotifier<AuthState> {
  @override
  Future<AuthState> build() async {
    ApiClient.onUnauthorized = () {
      forceLogout();
    };

    final storage = ref.read(tokenStorageProvider);
    final api = ref.read(authApiServiceProvider);

    bool onboardingSeen = false;
    String? token;
    try {
      onboardingSeen = await storage.isOnboardingSeen();
      token = await storage.readToken();
    } catch (_) {
      try {
        await storage.deleteToken();
      } catch (_) {}
      return const AuthState(
        status: AuthStatus.unauthenticated,
        onboardingSeen: false,
      );
    }

    if (token == null) {
      final offlineEnabled =
          await ref.read(passkeyServiceProvider).isOfflineLocalMode();
      if (offlineEnabled) {
        final localUser = const AppUser(
          id: 'local_offline_user',
          name: 'Local Workspace',
          email: 'local@device',
          isVerified: true,
        );
        await OfflineStore.ensureOwner(localUser.id);
        SyncEngine.instance.markOffline();
        return AuthState(
          status: AuthStatus.authenticated,
          user: localUser,
          onboardingSeen: onboardingSeen,
        );
      }
      return AuthState(
        status: AuthStatus.unauthenticated,
        onboardingSeen: onboardingSeen,
      );
    }

    // Offline-first startup: restore cached user / JWT claims immediately without blocking on network.
    final cachedUser = await _restoreOfflineUser(token);
    if (cachedUser != null) {
      await OfflineStore.ensureOwner(cachedUser.id);
      unawaited(_refreshMeInBackground(api, storage, onboardingSeen));
      return AuthState(
        status: AuthStatus.authenticated,
        user: cachedUser,
        onboardingSeen: onboardingSeen,
      );
    }

    try {
      final me = await api.getMe();
      await OfflineStore.ensureOwner(me.user.id);
      await OfflineStore.saveCachedUser(me.user.toJson());
      return AuthState(
        status: AuthStatus.authenticated,
        user: me.user,
        onboardingSeen: onboardingSeen,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await storage.deleteToken();
      } else {
        SyncEngine.instance.markOffline();
      }
      return AuthState(
        status: AuthStatus.unauthenticated,
        onboardingSeen: onboardingSeen,
      );
    } catch (_) {
      SyncEngine.instance.markOffline();
      return AuthState(
        status: AuthStatus.unauthenticated,
        onboardingSeen: onboardingSeen,
      );
    }
  }

  Future<void> _refreshMeInBackground(
    AuthApiService api,
    TokenStorage storage,
    bool onboardingSeen,
  ) async {
    try {
      final me = await api.getMe();
      await OfflineStore.ensureOwner(me.user.id);
      await OfflineStore.saveCachedUser(me.user.toJson());
      SyncEngine.instance.markOnline();
      final current = state.valueOrNull;
      if (current != null && current.status == AuthStatus.authenticated) {
        state = AsyncValue.data(
          AuthState(
            status: AuthStatus.authenticated,
            user: me.user,
            onboardingSeen: current.onboardingSeen,
          ),
        );
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await forceLogout();
      } else {
        SyncEngine.instance.markOffline();
      }
    } catch (_) {
      SyncEngine.instance.markOffline();
    }
  }

  Future<AppUser?> _restoreOfflineUser(String token) async {
    final cached = await OfflineStore.loadCachedUser();
    if (cached != null) {
      final u = AppUser.fromJson(cached);
      if (u.id.isNotEmpty) return u;
    }
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final normalized = base64Url.normalize(parts[1]);
      final decoded = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      if (decoded is Map) {
        final sub = decoded['sub']?.toString() ?? '';
        final email = decoded['email']?.toString() ?? '';
        final exp = (decoded['exp'] as num?)?.toInt();
        if (exp != null && exp * 1000 <= DateTime.now().millisecondsSinceEpoch) {
          return null;
        }
        if (sub.isNotEmpty) {
          return AppUser(
            id: sub,
            name: email.contains('@') ? email.split('@').first : 'Member',
            email: email,
            isVerified: true,
          );
        }
      }
    } catch (_) {}
    return null;
  }

  Future<bool> _currentOnboardingSeen() async {
    final existing = state.valueOrNull;
    if (existing != null) return existing.onboardingSeen;
    return ref.read(tokenStorageProvider).isOnboardingSeen();
  }

  Future<void> completeOnboarding() async {
    final storage = ref.read(tokenStorageProvider);
    await storage.setOnboardingSeen(true);
    final current = state.valueOrNull ??
        const AuthState(status: AuthStatus.unauthenticated);
    state = AsyncValue.data(
      current.copyWith(onboardingSeen: true, clearError: true),
    );
  }

  Future<AuthResult> login(String email, String password) async {
    final api = ref.read(authApiServiceProvider);
    final storage = ref.read(tokenStorageProvider);
    final onboardingSeen = await _currentOnboardingSeen();

    try {
      final result = await api.login(email: email, password: password);
      await OfflineStore.ensureOwner(result.user.id);
      await storage.writeToken(result.token);
      await OfflineStore.saveCachedUser(result.user.toJson());
      state = AsyncValue.data(
        AuthState(
          status: AuthStatus.authenticated,
          user: result.user,
          onboardingSeen: onboardingSeen,
        ),
      );
      return result;
    } on ApiException catch (e) {
      state = AsyncValue.data(
        AuthState(
          status: AuthStatus.unauthenticated,
          onboardingSeen: onboardingSeen,
          errorMessage: e.message,
        ),
      );
      rethrow;
    }
  }

  Future<RegisterResult> register(
    String name,
    String email,
    String password,
  ) async {
    final api = ref.read(authApiServiceProvider);
    final storage = ref.read(tokenStorageProvider);
    final onboardingSeen = await _currentOnboardingSeen();

    try {
      final result = await api.register(
        name: name,
        email: email,
        password: password,
      );
      final session = result.session;
      if (session != null &&
          !result.requiresVerification &&
          !result.pendingRegistration) {
        await OfflineStore.ensureOwner(session.user.id);
        await storage.writeToken(session.token);
        await OfflineStore.saveCachedUser(session.user.toJson());
        state = AsyncValue.data(
          AuthState(
            status: AuthStatus.authenticated,
            user: session.user,
            onboardingSeen: onboardingSeen,
          ),
        );
      } else {
        state = AsyncValue.data(
          AuthState(
            status: AuthStatus.unauthenticated,
            onboardingSeen: onboardingSeen,
          ),
        );
      }
      return result;
    } on ApiException catch (e) {
      state = AsyncValue.data(
        AuthState(
          status: AuthStatus.unauthenticated,
          onboardingSeen: onboardingSeen,
          errorMessage: e.message,
        ),
      );
      rethrow;
    }
  }

  Future<void> verifyOtp(String email, String otpCode, String purpose) async {
    final api = ref.read(authApiServiceProvider);
    final storage = ref.read(tokenStorageProvider);
    final onboardingSeen = await _currentOnboardingSeen();
    final session = await api.verifyOtp(
      email: email,
      otpCode: otpCode,
      purpose: purpose,
    );

    if (purpose == 'verification') {
      if (session != null) {
        await OfflineStore.ensureOwner(session.user.id);
        await storage.writeToken(session.token);
        await OfflineStore.saveCachedUser(session.user.toJson());
        state = AsyncValue.data(
          AuthState(
            status: AuthStatus.authenticated,
            user: session.user,
            onboardingSeen: onboardingSeen,
          ),
        );
        return;
      }

      final current = state.valueOrNull;
      final currentUser = current?.user;
      if (current != null && currentUser != null) {
        state = AsyncValue.data(
          current.copyWith(
            user: currentUser.copyWith(isVerified: true),
            clearError: true,
          ),
        );
      }
    }
  }

  Future<void> resendOtp(String email, String purpose) {
    return ref.read(authApiServiceProvider).resendOtp(
          email: email,
          purpose: purpose,
        );
  }

  Future<void> forgotPassword(String email) {
    return ref.read(authApiServiceProvider).forgotPassword(email: email);
  }

  Future<void> resetPassword(
    String email,
    String otpCode,
    String newPassword,
  ) {
    return ref.read(authApiServiceProvider).resetPassword(
          email: email,
          otpCode: otpCode,
          newPassword: newPassword,
        );
  }

  Future<AuthResult?> signInWithGoogle({String mode = 'login'}) async {
    final api = ref.read(authApiServiceProvider);
    final storage = ref.read(tokenStorageProvider);
    final onboardingSeen = await _currentOnboardingSeen();

    try {
      final clientConfig = ref.read(clientConfigProvider).valueOrNull;
      final result = await api.signInWithGoogle(
        clientConfig: clientConfig,
        mode: mode,
      );
      if (result == null) {
        return null;
      }
      await OfflineStore.ensureOwner(result.user.id);
      await storage.writeToken(result.token);
      await OfflineStore.saveCachedUser(result.user.toJson());
      state = AsyncValue.data(
        AuthState(
          status: AuthStatus.authenticated,
          user: result.user,
          onboardingSeen: onboardingSeen,
        ),
      );
      return result;
    } on ApiException catch (e) {
      state = AsyncValue.data(
        AuthState(
          status: AuthStatus.unauthenticated,
          onboardingSeen: onboardingSeen,
          errorMessage: e.message,
        ),
      );
      rethrow;
    }
  }

  Future<void> logout() async {
    await ref.read(authApiServiceProvider).signOutGoogle();
    await forceLogout();
  }

  /// Enters Local Offline Mode immediately with zero remote database required.
  Future<void> enterOfflineMode() async {
    final storage = ref.read(tokenStorageProvider);
    final passkey = ref.read(passkeyServiceProvider);
    await storage.setOnboardingSeen(true);
    await passkey.setOfflineLocalMode(true);
    const localUser = AppUser(
      id: 'local_offline_user',
      name: 'Local Workspace',
      email: 'local@device',
      isVerified: true,
    );
    await OfflineStore.ensureOwner(localUser.id);
    SyncEngine.instance.markOffline();
    state = const AsyncValue.data(
      AuthState(
        status: AuthStatus.authenticated,
        user: localUser,
        onboardingSeen: true,
      ),
    );
  }

  /// Unlocks a previously cached account or local workspace via OS biometrics / passkey.
  Future<bool> unlockWithDevicePasskey() async {
    final passkey = ref.read(passkeyServiceProvider);
    final verified = await passkey.unlockWithDeviceBiometric(
      reason: 'Unlock your LifeSolver workspace',
    );
    if (!verified) return false;

    final storage = ref.read(tokenStorageProvider);
    final onboardingSeen = await _currentOnboardingSeen();
    final token = await storage.readToken();
    if (token != null) {
      final cachedUser = await _restoreOfflineUser(token);
      if (cachedUser != null) {
        await OfflineStore.ensureOwner(cachedUser.id);
        state = AsyncValue.data(
          AuthState(
            status: AuthStatus.authenticated,
            user: cachedUser,
            onboardingSeen: onboardingSeen,
          ),
        );
        return true;
      }
    }

    await enterOfflineMode();
    return true;
  }

  Future<void> forceLogout() async {
    final currentStatus = state.valueOrNull?.status;
    final storage = ref.read(tokenStorageProvider);
    final passkey = ref.read(passkeyServiceProvider);
    try {
      await storage.deleteToken();
      await passkey.setOfflineLocalMode(false);
    } catch (_) {}
    await SyncEngine.instance.resetOnLogout();
    final onboardingSeen = await _currentOnboardingSeen();
    if (currentStatus != AuthStatus.unauthenticated || state.valueOrNull?.user != null) {
      state = AsyncValue.data(
        AuthState(
          status: AuthStatus.unauthenticated,
          onboardingSeen: onboardingSeen,
        ),
      );
    }
  }
}
