import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '_core/env.dart';
import '_core/token_storage.dart';
import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
