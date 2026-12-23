import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '_core/offline/session_state_store.dart';
import '_core/offline/sync_engine.dart';
import '_core/router.dart';
import 'finance/theme/finance_theme.dart';
import 'finance/providers/finance_providers.dart';
import 'mind/providers/mind_providers.dart';
import 'mind/services/incoming_intent_service.dart';
import 'mind/services/mind_local_cache.dart';
import 'mind/services/mind_media_sync.dart';
import 'planner/providers/planner_providers.dart';

class LifeSolverApp extends ConsumerStatefulWidget {
  const LifeSolverApp({super.key});

  @override
  ConsumerState<LifeSolverApp> createState() => _LifeSolverAppState();
}

class _LifeSolverAppState extends ConsumerState<LifeSolverApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SyncEngine.instance.init(
      onDomainsSynced: (domains) async {
        if (!mounted) return;
        if (domains.contains('planner')) {
          ref.invalidate(plannerListsProvider);
          ref.invalidate(tasksProvider);
        }
        if (domains.contains('mind')) {
          ref.invalidate(mindTreeNotesProvider);
          ref.invalidate(mindNotesProvider);
          ref.invalidate(mindFoldersProvider);
          ref.invalidate(mindFlashcardsProvider);
          ref.invalidate(mindMcqsProvider);
        }
        if (domains.contains('finance')) {
          ref.invalidate(financeBootstrapProvider);
          ref.invalidate(accountsProvider);
          ref.invalidate(ledgerProvider);
          ref.invalidate(budgetsProvider);
          ref.invalidate(savingsProvider);
          ref.invalidate(billsProvider);
          ref.invalidate(loansProvider);
          ref.invalidate(financeAnalyticsProvider);
        }
      },
      onIdsRemapped: (remappedIds) async {
        if (remappedIds.isEmpty) return;
        for (final entry in remappedIds.entries) {
          await MindLocalCache.remapNoteId(entry.key, entry.value);
        }
        if (!mounted) return;
        final selectedFolderId = ref.read(mindSelectedFolderIdProvider);
        if (selectedFolderId != null &&
            remappedIds.containsKey(selectedFolderId)) {
          ref.read(mindSelectedFolderIdProvider.notifier).state =
              remappedIds[selectedFolderId];
        }
        final activeNoteId = ref.read(mindActiveNoteIdProvider);
        if (activeNoteId != null && remappedIds.containsKey(activeNoteId)) {
          ref.read(mindActiveNoteIdProvider.notifier).state =
              remappedIds[activeNoteId];
        }
        final openNoteId = SessionStateStore.cached.openNoteId;
        if (openNoteId != null && remappedIds.containsKey(openNoteId)) {
          SessionStateStore.update(openNoteId: remappedIds[openNoteId]);
        }
      },
      onAfterFlush: () => MindMediaSyncWorker.instance.drainQueue(),
    );

    IncomingIntentService.init(
      onFilesReceived: (files) {
        if (!mounted || files.isEmpty) return;
        ref.read(incomingSharedFilesProvider.notifier).state = [
          ...ref.read(incomingSharedFilesProvider),
          ...files,
        ];
        // Automatically navigate to Mind Mode when files are opened with LifeSolver
        try {
          ref.read(routerProvider).go('/mind');
        } catch (_) {}
      },
    );
  }

  @override
  void didHaveMemoryPressure() {
    super.didHaveMemoryPressure();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      unawaited(SessionStateStore.saveNow());
      SyncEngine.instance.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      SyncEngine.instance.onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(financeThemeModeProvider);
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final effectiveBrightness = switch (themeMode) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => platformBrightness,
    };
    final isDark = effectiveBrightness == Brightness.dark;
    final lightTheme = FinanceTheme.build(Brightness.light);
    final darkTheme = FinanceTheme.build(Brightness.dark);
    final bgColor = isDark
        ? darkTheme.scaffoldBackgroundColor
        : lightTheme.scaffoldBackgroundColor;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: bgColor,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: bgColor,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
      child: MaterialApp.router(
        title: 'LifeSolver',
        restorationScopeId: 'app',
        debugShowCheckedModeBanner: false,
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: themeMode,
        routerConfig: router,
        builder: (context, child) {
          return Stack(
            children: [
              if (child != null) child,
              const _FloatingSyncStatusPill(),
            ],
          );
        },
      ),
    );
  }
}

class _FloatingSyncStatusPill extends ConsumerStatefulWidget {
  const _FloatingSyncStatusPill();

  @override
  ConsumerState<_FloatingSyncStatusPill> createState() =>
      _FloatingSyncStatusPillState();
}

class _FloatingSyncStatusPillState
    extends ConsumerState<_FloatingSyncStatusPill> {
  bool _visible = false;
  String _lastLabel = '';
  Timer? _hideTimer;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(syncEngineProvider);
    final show = sync.isOffline && sync.pendingCount > 0;
    final label = 'You are offline. Your changes are saved and will sync automatically.';

    if (show && label != _lastLabel) {
      _lastLabel = label;
      _visible = true;
      _hideTimer?.cancel();
      _hideTimer = Timer(const Duration(seconds: 5), () {
        if (mounted) setState(() => _visible = false);
      });
    } else if (!show) {
      _lastLabel = '';
      _visible = false;
    }
    if (!show || !_visible) return const SizedBox.shrink();

    final c = FinanceColors.of(context);
    return Positioned(
      left: 16,
      right: 16,
      top: MediaQuery.paddingOf(context).top + 6,
      child: IgnorePointer(
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: c.bgPrimary.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.amber.withValues(alpha: 0.5)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.wifiOff, size: 14, color: c.amber),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}