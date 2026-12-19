import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '_core/env.dart';
import '_core/offline/session_state_store.dart';
import '_core/theme.dart';
import '_core/token_storage.dart';
import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SessionStateStore.load();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: CyberNoirTheme.bgRoot,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: CyberNoirTheme.bgRoot,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  if (!kReleaseMode) {
    try {
      final savedUrl = await TokenStorage().readDevApiBaseUrl();
      if (savedUrl != null && savedUrl.isNotEmpty) {
        Env.setDebugApiBaseUrlOverride(savedUrl);
      }
    } catch (_) {
      // Ignore secure-storage errors on startup; Env defaults remain intact.
    }
  }
  runApp(
    const ProviderScope(
      child: LifeSolverApp(),
    ),
  );
}
