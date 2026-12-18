import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '_core/offline/sync_engine.dart';
import '_core/router.dart';
import '_core/theme.dart';
import 'finance/providers/finance_providers.dart';
import 'mind/providers/mind_providers.dart';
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
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      SyncEngine.instance.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      SyncEngine.instance.onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: CyberNoirTheme.bgRoot,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: CyberNoirTheme.bgRoot,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: MaterialApp.router(
        title: 'LifeSolver',
        debugShowCheckedModeBanner: false,
        theme: CyberNoirTheme.darkTheme,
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

class _FloatingSyncStatusPill extends ConsumerWidget {
  const _FloatingSyncStatusPill();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncEngineProvider);
    if (!sync.isOffline && sync.pendingCount == 0 && !sync.isSyncing) {
      return const SizedBox.shrink();
    }

    final isOffline = sync.isOffline;
    final accentColor =
        isOffline ? CyberNoirTheme.amberOrange : CyberNoirTheme.cyan400;

    final String label;
    if (isOffline) {
      label = sync.pendingCount > 0
          ? 'Offline · ${sync.pendingCount} saved locally'
          : 'Offline · Local cache';
    } else if (sync.isSyncing) {
      label = 'Syncing ${sync.pendingCount} batched...';
    } else {
      label = '${sync.pendingCount} queued · Tap to sync';
    }

    return Positioned(
      left: 0,
      right: 0,
      top: MediaQuery.paddingOf(context).top + 6,
      child: IgnorePointer(
        ignoring: isOffline || sync.isSyncing || sync.pendingCount == 0,
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: (!isOffline && !sync.isSyncing && sync.pendingCount > 0)
                  ? () => SyncEngine.instance.flushBatch()
                  : null,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: CyberNoirTheme.surfaceCard.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.45),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isOffline
                          ? LucideIcons.wifiOff
                          : LucideIcons.refreshCw,
                      size: 13,
                      color: accentColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: CyberNoirTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
