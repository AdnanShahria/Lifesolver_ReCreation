import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../_core/responsive.dart';
import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../home/widgets/desktop_sidebar.dart';
import '../models/focus_enums.dart';
import '../models/focus_settings.dart';
import '../models/focus_stats.dart';
import '../models/focus_timer.dart';
import '../providers/focus_providers.dart';
import '../services/focus_sfx.dart';
import '../sheets/add_record_sheet.dart';
import '../sheets/add_timer_sheet.dart';
import '../sheets/completion_feedback_sheet.dart';
import '../widgets/focus_bottom_nav_dock.dart';
import '../widgets/focus_micro_motion.dart';
import '../widgets/focus_shield_settings_view.dart';
import '../widgets/focus_stats_view.dart';
import '../widgets/focus_timer_stage.dart';
import '../widgets/focus_timers_view.dart';
import '../widgets/focus_top_nav.dart';
import '../widgets/focus_views_drawer.dart';
import 'focus_zen_screen.dart';

/// Main responsive Focus OS screen hosting desktop/tablet embedded sidebar
/// or mobile slide-over drawer, sticky top nav, directional view switcher,
/// floating bottom dock + running mini-bar, and Zen fullscreen overlay.
class FocusScreen extends ConsumerStatefulWidget {
  const FocusScreen({super.key});

  @override
  ConsumerState<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends ConsumerState<FocusScreen> {
  static const List<FocusViewTab> _viewOrder = [
    FocusViewTab.stage,
    FocusViewTab.timers,
    FocusViewTab.statistics,
    FocusViewTab.records,
    FocusViewTab.shield,
    FocusViewTab.settings,
  ];

  bool _isTabletSidebarVisible = true;
  String? _shownReceiptSessionId;

  Brightness? _cachedBrightness;
  ThemeData? _cachedTheme;

  ThemeData _resolveTheme(Brightness brightness) {
    if (_cachedTheme != null && _cachedBrightness == brightness) {
      return _cachedTheme!;
    }
    _cachedBrightness = brightness;
    _cachedTheme = FinanceTheme.build(brightness);
    return _cachedTheme!;
  }

  void _navigateTab(FocusViewTab nextTab) {
    final current = ref.read(focusActiveTabProvider);
    if (nextTab == current) return;
    final prevIdx = _viewOrder.indexOf(current);
    final nextIdx = _viewOrder.indexOf(nextTab);
    final dir = nextIdx >= prevIdx ? 1 : -1;
    ref.read(focusTabDirectionProvider.notifier).state = dir;
    FocusSfx.instance.playSwoosh();
    ref.read(focusActiveTabProvider.notifier).state = nextTab;
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      ref.read(focusTimersProvider.notifier).refresh(),
      ref.read(focusSessionsProvider.notifier).refresh(),
      ref.read(focusSettingsProvider.notifier).refresh(),
      ref.refresh(focusStatsProvider.future),
    ]);
  }

  void _launchTimer(FocusTimer timer) {
    final engineState = ref.read(focusEngineProvider);
    final engine = ref.read(focusEngineProvider.notifier);
    if (engineState.phase == EnginePhase.idle) {
      engine.startSession(overrideTimer: timer);
    } else {
      engine.selectTimer(timer);
    }
    _navigateTab(FocusViewTab.stage);
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(financeThemeModeProvider);
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final effectiveBrightness = switch (themeMode) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => platformBrightness,
    };
    final financeTheme = _resolveTheme(effectiveBrightness);
    final c = financeTheme.extension<FinanceColors>()!;

    final activeTab = ref.watch(focusActiveTabProvider);
    final direction = ref.watch(focusTabDirectionProvider);
    final stats =
        ref.watch(focusStatsProvider).valueOrNull ?? const FocusStatsResponse();
    final settings =
        ref.watch(focusSettingsProvider).valueOrNull ?? const FocusSettings();
    final engineState = ref.watch(focusEngineProvider);

    // Trigger post-session completion receipt sheet once per session
    ref.listen<CompletedSessionReceipt?>(
      focusEngineProvider.select((s) => s.completionReceipt),
      (prev, next) {
        if (next != null && next.session.id != _shownReceiptSessionId) {
          _shownReceiptSessionId = next.session.id;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            CompletionFeedbackSheet.show(context, receipt: next).then((_) {
              if (!mounted) return;
              final currentReceipt =
                  ref.read(focusEngineProvider).completionReceipt;
              if (currentReceipt?.session.id == next.session.id) {
                ref
                    .read(focusEngineProvider.notifier)
                    .dismissCompletionReceipt();
              }
            });
          });
        }
      },
    );

    final mq = MediaQuery.of(context);
    final isTablet = isTabletOrDesktop(context);
    final isWide = isWideDesktop(context);
    final bottomSafe = mq.padding.bottom;
    final floatingBottomOffset = bottomSafe > 0 ? bottomSafe + 4.0 : 10.0;
    final hasMiniBar = engineState.phase != EnginePhase.idle &&
        activeTab != FocusViewTab.stage;
    final bottomClearance = isTablet
        ? floatingBottomOffset + (hasMiniBar ? 68.0 : 24.0)
        : 58.0 + floatingBottomOffset + (hasMiniBar ? 74.0 : 22.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: c.canvasBg,
        statusBarIconBrightness: c.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: c.isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: c.canvasBg,
        systemNavigationBarIconBrightness:
            c.isDark ? Brightness.light : Brightness.dark,
      ),
      child: Theme(
        data: financeTheme,
        child: Builder(
          builder: (themedCtx) {
            final viewBody = switch (activeTab) {
              FocusViewTab.stage => FocusTimerStage(
                  todayMinutes: stats.kpis.todayFocusMinutes,
                  streakDays: stats.kpis.currentStreakDays,
                  onOpenNewTimer: () => AddTimerSheet.show(themedCtx),
                  onNavigateTab: _navigateTab,
                ),
              FocusViewTab.timers => FocusTimersView(
                  onNewTimer: () => AddTimerSheet.show(themedCtx),
                  onEditTimer: (t) =>
                      AddTimerSheet.show(themedCtx, editingTimer: t),
                  onOpenAddRecord: (timerId) =>
                      AddRecordSheet.show(themedCtx, defaultTimerId: timerId),
                  onStartTimerOnStage: _launchTimer,
                ),
              FocusViewTab.statistics || FocusViewTab.records => FocusStatsView(
                  mode: activeTab,
                  onOpenAddRecord: () => AddRecordSheet.show(themedCtx),
                ),
              FocusViewTab.shield || FocusViewTab.settings =>
                FocusShieldSettingsView(section: activeTab),
            };

            final mainWorkspace = Stack(
              children: [
                Column(
                  children: [
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                        child: FocusTopNav(
                          activeTab: activeTab,
                          strictModeActive: settings.strictMode,
                          showMenuButton: !isWide,
                          onSelectTab: _navigateTab,
                          onOpenDrawer: isWide
                              ? () {
                                  FocusSfx.instance.playTick();
                                  setState(
                                    () => _isTabletSidebarVisible =
                                        !_isTabletSidebarVisible,
                                  );
                                }
                              : () {
                                  FocusSfx.instance.playSwoosh();
                                  FocusViewsDrawer.show(
                                    themedCtx,
                                    activeTab: activeTab,
                                    onSelectTab: _navigateTab,
                                    todayMinutes: stats.kpis.todayFocusMinutes,
                                    streakDays: stats.kpis.currentStreakDays,
                                    onNewTimer: () =>
                                        AddTimerSheet.show(themedCtx),
                                    onLaunchTimer: _launchTimer,
                                  );
                                },
                          onOpenZen: () => ref
                              .read(focusEngineProvider.notifier)
                              .setZenFullscreen(true),
                          onNewTimer: () => AddTimerSheet.show(themedCtx),
                        ),
                      ),
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        color: c.accent,
                        backgroundColor: c.bgSecondary,
                        onRefresh: _refreshAll,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: EdgeInsets.fromLTRB(
                            12,
                            8,
                            12,
                            bottomClearance,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 960),
                              child: FocusDirectionalSwitcher(
                                viewKey: activeTab.apiValue,
                                direction: direction,
                                child: viewBody,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Floating Pill Bottom Nav Dock (phones only; tablets use DesktopSidebar)
                if (!isTablet)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: floatingBottomOffset,
                    child: FocusBottomNavDock(
                      activeTab: activeTab,
                      onJumpToStage: () => _navigateTab(FocusViewTab.stage),
                    ),
                  ),
              ],
            );

            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) return;
                if (engineState.isZenFullscreen) {
                  ref.read(focusEngineProvider.notifier).setZenFullscreen(false);
                  return;
                }
                final router = GoRouter.maybeOf(context);
                if (router == null) {
                  Navigator.of(context).maybePop();
                } else if (router.canPop()) {
                  router.pop();
                } else {
                  router.go('/home');
                }
              },
              child: Scaffold(
                backgroundColor: c.canvasBg,
                resizeToAvoidBottomInset: false,
                body: Stack(
                  children: [
                    if (isTablet)
                      Row(
                        children: [
                          const DesktopSidebar(currentVertical: 'focus'),
                          if (isWide && _isTabletSidebarVisible)
                            SizedBox(
                              width: 248,
                              child: FocusViewsDrawer(
                                activeTab: activeTab,
                                isEmbeddedSidebar: true,
                                todayMinutes: stats.kpis.todayFocusMinutes,
                                streakDays: stats.kpis.currentStreakDays,
                                onSelectTab: _navigateTab,
                                onNewTimer: () => AddTimerSheet.show(themedCtx),
                                onLaunchTimer: _launchTimer,
                              ),
                            ),
                          Expanded(child: mainWorkspace),
                        ],
                      )
                    else
                      mainWorkspace,

                    // Zen Fullscreen Overlay
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: const Cubic(0.16, 1, 0.3, 1),
                      switchOutCurve: Curves.easeIn,
                      child: engineState.isZenFullscreen
                          ? const FocusZenScreen(key: ValueKey('zen-open'))
                          : const SizedBox.shrink(key: ValueKey('zen-closed')),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
