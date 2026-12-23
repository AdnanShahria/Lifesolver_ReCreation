import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// App-wide UI language preference ('en' | 'bn'), persisted in secure storage.
class AppLanguageNotifier extends Notifier<String> {
  static const String _storageKey = 'lifesolver_app_language_v1';
  static const _storage = FlutterSecureStorage();
  static const List<String> supportedCodes = ['en', 'bn'];

  @override
  String build() {
    _hydrate();
    return 'en';
  }

  Future<void> _hydrate() async {
    try {
      final saved = await _storage.read(key: _storageKey);
      if (saved != null && supportedCodes.contains(saved)) {
        state = saved;
      }
    } catch (_) {}
  }

  Future<void> setLanguage(String code) async {
    if (!supportedCodes.contains(code)) return;
    if (state == code) return;
    state = code;
    try {
      await _storage.write(key: _storageKey, value: code);
    } catch (_) {}
  }

  Future<void> toggle() async {
    await setLanguage(state == 'bn' ? 'en' : 'bn');
  }
}

final appLanguageProvider = NotifierProvider<AppLanguageNotifier, String>(
  AppLanguageNotifier.new,
);

/// Helper to pick English or Bengali string cleanly from current language code.
String trLang(String lang, {required String en, required String bn}) =>
    lang == 'bn' ? bn : en;
