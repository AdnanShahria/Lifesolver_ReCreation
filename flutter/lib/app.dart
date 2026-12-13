import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '_core/router.dart';
import '_core/theme.dart';

class LifeSolverApp extends ConsumerWidget {
  const LifeSolverApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'LifeSolver OS',
      debugShowCheckedModeBanner: false,
      theme: CyberNoirTheme.darkTheme,
      routerConfig: router,
    );
  }
}
