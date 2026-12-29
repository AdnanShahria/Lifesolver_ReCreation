import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Device-level Passkey / Biometric quick-unlock & offline-mode helper.
///
/// Uses the existing `local_auth` and `flutter_secure_storage` plugins
/// so users who sign in with Google or email can unlock the app with
/// Face ID, Touch ID, Fingerprint, or Windows Hello without repeatedly
/// going through full login, and can always enter Local Offline Mode
/// even when no remote backend/database is reachable.
class PasskeyService {
  PasskeyService({
    LocalAuthentication? localAuth,
    FlutterSecureStorage? storage,
  })  : _localAuth = localAuth ?? LocalAuthentication(),
        _storage = storage ?? const FlutterSecureStorage();

  final LocalAuthentication _localAuth;
  final FlutterSecureStorage _storage;

  static const String _kPasskeyEnabledKey = 'ls_device_passkey_enabled';
  static const String _kOfflineModeKey = 'ls_offline_local_mode';
  static const String _kPasskeyLabelKey = 'ls_device_passkey_label';

  /// Returns whether the device supports biometric or device-credential unlock.
  Future<bool> isDeviceLockSupported() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return supported || canCheck;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Returns available biometric modalities (gracefully empty on unsupported platforms).
  Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _localAuth.getAvailableBiometrics();
    } on PlatformException {
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// Whether the user has opted into local device passkey / biometric unlock.
  Future<bool> isDevicePasskeyEnabled() async {
    try {
      return await _storage.read(key: _kPasskeyEnabledKey) == '1';
    } catch (_) {
      return false;
    }
  }

  /// Persists the device passkey preference (non-secret flag only).
  Future<void> setDevicePasskeyEnabled(
    bool enabled, {
    String? deviceLabel,
  }) async {
    try {
      if (enabled) {
        await _storage.write(key: _kPasskeyEnabledKey, value: '1');
        if (deviceLabel != null && deviceLabel.trim().isNotEmpty) {
          await _storage.write(
            key: _kPasskeyLabelKey,
            value: deviceLabel.trim(),
          );
        }
      } else {
        await _storage.delete(key: _kPasskeyEnabledKey);
        await _storage.delete(key: _kPasskeyLabelKey);
      }
    } catch (_) {
      // Ignore secure-storage failures on constrained environments
    }
  }

  Future<String?> readDevicePasskeyLabel() async {
    try {
      return await _storage.read(key: _kPasskeyLabelKey);
    } catch (_) {
      return null;
    }
  }

  /// Whether Local Offline Mode was explicitly chosen on this device.
  Future<bool> isOfflineLocalMode() async {
    try {
      return await _storage.read(key: _kOfflineModeKey) == '1';
    } catch (_) {
      return false;
    }
  }

  Future<void> setOfflineLocalMode(bool enabled) async {
    try {
      if (enabled) {
        await _storage.write(key: _kOfflineModeKey, value: '1');
      } else {
        await _storage.delete(key: _kOfflineModeKey);
      }
    } catch (_) {
      // Ignore storage failures
    }
  }

  /// Prompts the user with OS biometric / device credential authentication.
  /// Returns `true` only when the OS confirms user verification.
  Future<bool> unlockWithDeviceBiometric({
    String reason = 'Unlock your LifeSolver workspace',
  }) async {
    final supported = await isDeviceLockSupported();
    if (!supported) return false;

    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
          useErrorDialogs: true,
        ),
      );
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
