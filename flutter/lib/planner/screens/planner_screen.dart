import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../_core/responsive.dart';
import '../../_core/tutorial/tutorial_models.dart';
import '../../_core/tutorial/tutorial_overlay.dart';
import '../../_core/tutorial/tutorial_provider.dart';
import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/planner_enums.dart';
import '../models/smart_counts.dart';
import '../models/task.dart';
import '../models/task_list.dart';
import '../providers/planner_providers.dart';
import '../services/planner_api_service.dart';
import '../sheets/quick_add_task_sheet.dart';
import '../widgets/eisenhower_matrix_view.dart';
import '../widgets/planner_action_dock.dart';
import '../widgets/planner_bottom_nav_dock.dart';
import '../widgets/planner_desktop_header.dart';
import '../widgets/planner_library_primitives.dart';
import '../widgets/planner_rollable_calendar.dart';
import '../widgets/planner_top_nav.dart';
import '../widgets/planner_ui_helpers.dart';
import '../widgets/planner_views_drawer.dart';
import '../widgets/task_kanban_view.dart';
import '../widgets/task_list_view.dart';
import 'quick_add_settings_screen.dart';
import 'task_detail_screen.dart';

/// Main Planner workspace rebuilt on the Finance Design System shell:
/// sticky top smart-view capsule (`PlannerTopNav`), inline `PlannerRollableCalendar`,
/// push-canvas `PlannerViewsDrawer` for Lists & Folders, secondary bottom
/// `PlannerActionDock` with inline thumb-reach search, and `PlannerBottomNavDock`.
class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key});

  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _searchDebounce;

  bool _isSearchOpen = false;
  bool _isEmptyingTrash = false;
  bool _isBatchBusy = false;
  bool _isSecondarySidebarCollapsed = false;
  bool _tutorialTriggered = false;
  String? _selectedTaskId;

  late final AnimationController _menuCtrl;
  late final Animation<double> _menuAnim;

  @override
  void initState() {
    super.initState();
    _menuCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _menuAnim = CurvedAnimation(
      parent: _menuCtrl,
      curve: const Cubic(0.16, 1, 0.3, 1),
    );

    final existingQuery = ref.read(plannerSearchProvider);
    if (existingQuery.isNotEmpty) {
      _searchController.text = existingQuery;
      _isSearchOpen = true;
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _menuCtrl.dispose();
    super.dispose();
  }

  void _openMenu() {
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    _menuCtrl.forward();
  }

  void _closeMenu() {
    _menuCtrl.reverse();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 220), () {
      if (mounted) {
        ref.read(plannerSearchProvider.notifier).state = value.trim();
      }
    });
    setState(() {});
  }

  void _openSearch() {
    HapticFeedback.selectionClick();
    setState(() => _isSearchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _searchFocusNode.requestFocus();
      }
    });
  }

  void _closeSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    _searchFocusNode.unfocus();
    ref.read(plannerSearchProvider.notifier).state = '';
    setState(() => _isSearchOpen = false);
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      ref.read(tasksProvider.notifier).refresh(),
      ref.read(plannerListsProvider.notifier).refresh(),
    ]);
  }

  TaskList? _resolveActiveList(
    PlannerListsBundle? bundle,
    String? selectedListId,
    SmartView smartView,
  ) {
    if (bundle == null) return null;
    if (selectedListId != null) {
      for (final list in bundle.lists) {
        if (list.id == selectedListId) return list;
      }
      return null;
    }
    if (smartView == SmartView.inbox) {
      for (final list in bundle.lists) {
        if (list.isInbox || list.id == bundle.inboxId) return list;
      }
    }
    return null;
  }

  List<Task> _filterByDate(List<Task> tasks, String? selectedDate) {
    if (selectedDate == null || selectedDate.isEmpty) return tasks;
    return tasks.where((task) {
      final raw = task.dueDate;
      if (raw == null || raw.isEmpty) return false;
      final normalized = raw.length >= 10 ? raw.substring(0, 10) : raw;
      return normalized == selectedDate;
    }).toList();
  }

  Set<String> _extractDatesWithTasks(List<Task> tasks) {
    final dates = <String>{};
    for (final task in tasks) {
      if (task.status == TaskStatus.trashed) continue;
      final raw = task.dueDate;
      if (raw != null && raw.length >= 10) {
        dates.add(raw.substring(0, 10));
      }
    }
    return dates;
  }

  String _shiftMonthKey(String monthKey, int deltaMonths) {
    final parts = monthKey.split('-');
    final year = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? DateTime.now().year;
    final month = int.tryParse(parts.length > 1 ? parts[1] : '') ?? DateTime.now().month;
    final shifted = DateTime(year, month + deltaMonths, 1);
    return '${shifted.year}-${shifted.month.toString().padLeft(2, '0')}';
  }

  Future<void> _openQuickAdd() async {
    final selectedListId = ref.read(selectedListIdProvider);
    final smartView = ref.read(selectedSmartViewProvider);
    final selectedDate = ref.read(selectedPlannerDateProvider);
    final bundle = ref.read(plannerListsProvider).valueOrNull;

    String? initialDueDate = selectedDate;
    if (initialDueDate == null && selectedListId == null) {
      if (smartView == SmartView.today) {
        initialDueDate = PlannerApiService.formatTodayIso();
      } else if (smartView == SmartView.tomorrow) {
        final tmrw = DateTime.now().add(const Duration(days: 1));
        initialDueDate = DateFormat('yyyy-MM-dd').format(tmrw);
      }
    }

    String? resolvedListId = selectedListId;
    if (resolvedListId == null && smartView == SmartView.inbox) {
      resolvedListId = bundle?.inboxId;
    }

    final created = await QuickAddTaskSheet.show(
      context,
      initialDueDate: initialDueDate,
      initialListId: resolvedListId,
    );

    if (created != null && mounted) {
      ref.read(tasksProvider.notifier).refresh();
    }
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const QuickAddSettingsScreen(),
      ),
    );
  }

  Future<void> _confirmEmptyTrash() async {
    final c = FinanceColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: c.bgSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: c.glassCardBorder),
        ),
        title: Text(
          'Empty trash',
          style: FinanceTypography.display(fontSize: 17, color: c.textPrimary),
        ),
        content: Text(
          'Permanently delete all tasks in Trash? This action cannot be undone.',
          style: FinanceTypography.body(fontSize: 14, color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: c.rose,
              foregroundColor: Colors.white,
            ),
            child: const Text('Empty trash'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted || _isEmptyingTrash) return;
    setState(() => _isEmptyingTrash = true);
    try {
      final count = await ref.read(tasksProvider.notifier).emptyTrash();
      if (!mounted) return;
      setState(() => _isEmptyingTrash = false);
      showPlannerInfoSnackBar(
        context,
        count > 0 ? 'Emptied $count trashed tasks' : 'Trash emptied',
      );
    } catch (err) {
      if (!mounted) return;
      setState(() => _isEmptyingTrash = false);
      showPlannerErrorSnackBar(
        context,
        err,
        fallback: 'Could not empty trash.',
      );
    }
  }

  Future<void> _runBatch(String action, {Map<String, dynamic>? data}) async {
    final selectedIds = ref.read(selectedPlannerTaskIdsProvider).toList();
    if (selectedIds.isEmpty || _isBatchBusy) return;
    setState(() => _isBatchBusy = true);
    try {
      await ref
          .read(tasksProvider.notifier)
          .batchTasks(taskIds: selectedIds, action: action, data: data);
      if (!mounted) return;
      ref.read(selectedPlannerTaskIdsProvider.notifier).state = <String>{};
      setState(() => _isBatchBusy = false);
      showPlannerInfoSnackBar(context, 'Updated ${selectedIds.length} tasks');
    } catch (err) {
      if (!mounted) return;
      setState(() => _isBatchBusy = false);
      showPlannerErrorSnackBar(
        context,
        err,
        fallback: 'Could not update selected tasks.',
      );
    }
  }

  void _openTaskDetail(Task task, {bool splitPanel = false}) {
    if (splitPanel) {
      setState(() {
        _selectedTaskId = _selectedTaskId == task.id ? null : task.id;
      });
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TaskDetailScreen(initialTask: task),
      ),
    );
  }

  Future<void> _inlineQuickAdd(String title) async {
    final selectedListId = ref.read(selectedListIdProvider);
    final smartView = ref.read(selectedSmartViewProvider);
    final selectedDate = ref.read(selectedPlannerDateProvider);
    final dueDate = selectedDate ??
        (selectedListId == null && smartView == SmartView.today
            ? PlannerApiService.formatTodayIso()
            : selectedListId == null && smartView == SmartView.tomorrow
                ? DateFormat('yyyy-MM-dd').format(
                    DateTime.now().add(const Duration(days: 1)),
                  )
                : null);
    try {
      await ref.read(tasksProvider.notifier).createTask(
            CreateTaskInput(
              title: title,
              listId: selectedListId,
              dueDate: dueDate,
              priority: PriorityLevel.none,
            ),
          );
    } catch (err) {
      if (mounted) {
        showPlannerErrorSnackBar(context, err, fallback: 'Could not create task.');
      }
    }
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
    final financeTheme = FinanceTheme.build(effectiveBrightness);
    final c = financeTheme.extension<FinanceColors>()!;

    final smartView = ref.watch(selectedSmartViewProvider);
    final selectedListId = ref.watch(selectedListIdProvider);
    final selectedDate = ref.watch(selectedPlannerDateProvider);
    final monthKey = ref.watch(selectedPlannerMonthProvider);
    final viewMode = ref.watch(plannerViewModeProvider);
    final searchQuery = ref.watch(plannerSearchProvider);
    final selectedTaskIds = ref.watch(selectedPlannerTaskIdsProvider);
    final tutorialHydrated =
        ref.watch(appTutorialProvider.select((t) => t.hydrated));
    if (tutorialHydrated && !_tutorialTriggered) {
      _tutorialTriggered = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(appTutorialProvider.notifier)
              .maybeStartForFirstVisit(TutorialModule.planner);
        }
      });
    }
    final listsAsync = ref.watch(plannerListsProvider);
    final tasksAsync = ref.watch(tasksProvider);

    final bundle = listsAsync.valueOrNull;
    final counts = bundle?.smartCounts ?? const SmartCounts();
    final activeList = _resolveActiveList(bundle, selectedListId, smartView);
    final isTrashView = selectedListId == null && smartView == SmartView.trash;
    final showCalendar = selectedListId != null ||
        (smartView != SmartView.trash &&
            smartView != SmartView.completed &&
            smartView != SmartView.wontDo);

    final rawTasks = tasksAsync.valueOrNull ?? const <Task>[];
    final filteredTasks = _filterByDate(rawTasks, selectedDate);
    final datesWithTasks = _extractDatesWithTasks(rawTasks);
    final pendingCount = filteredTasks
        .where(
          (t) =>
              !t.completed &&
              t.status != TaskStatus.done &&
              t.status != TaskStatus.trashed,
        )
        .length;
    final doneCount = filteredTasks
        .where((t) => t.completed || t.status == TaskStatus.done)
        .length;

    final mq = MediaQuery.of(context);
    final screenWidth = mq.size.width;
    final isTablet = isTabletOrDesktop(context);
    final isFullDesktop = isWideDesktop(context);
    final drawerWidth = math.min(screenWidth * 0.82, 330.0);
    final bottomSafe = mq.padding.bottom;
    final viewInsetBottom = mq.viewInsets.bottom;
    const bottomNavHeight = 58.0;
    final floatingBottomOffset = bottomSafe > 0 ? bottomSafe + 4.0 : 10.0;
    final actionDockBottom = _isSearchOpen && viewInsetBottom > 0
        ? viewInsetBottom + 10.0
        : (isTablet
            ? floatingBottomOffset + 6.0
            : bottomNavHeight + floatingBottomOffset + 10.0);
    final bottomClearance = isFullDesktop
        ? (selectedTaskIds.isNotEmpty ? 96.0 : 28.0)
        : (isTablet
            ? floatingBottomOffset + (selectedTaskIds.isNotEmpty ? 132.0 : 76.0)
            : bottomNavHeight +
                floatingBottomOffset +
                (selectedTaskIds.isNotEmpty ? 132.0 : 76.0));

    final todayIso = PlannerApiService.formatTodayIso();
    final activeMeta = PlannerViewMeta.all.firstWhere(
      (m) => m.view == smartView,
      orElse: () => PlannerViewMeta.all.first,
    );
    final headerTitle = activeList?.name ?? activeMeta.label;
    final headerAccent = c.isDark ? activeMeta.darkAccent : activeMeta.lightAccent;
    Task? splitSelectedTask;
    if (isFullDesktop && _selectedTaskId != null) {
      for (final t in rawTasks) {
        if (t.id == _selectedTaskId) {
          splitSelectedTask = t;
          break;
        }
      }
    }

    final canvasBody = Stack(
      children: [
        SafeArea(
          bottom: false,
          child: Column(
            children: [
              if (isFullDesktop)
                PlannerDesktopHeader(
                  title: headerTitle,
                  icon: activeMeta.icon,
                  accent: headerAccent,
                  activeCount: pendingCount,
                  doneCount: doneCount,
                  viewMode: viewMode,
                  onChangeViewMode: (mode) {
                    ref.read(plannerViewModeProvider.notifier).state = mode;
                  },
                  onOpenGuide: () => showModuleTutorialSheet(
                    context,
                    ref,
                    preferredModule: TutorialModule.planner,
                  ),
                  onOpenSearch: _openSearch,
                  onAddTask: () => _openQuickAdd(),
                  isTrashView: isTrashView,
                  hasTrashTasks: filteredTasks.isNotEmpty,
                  onEmptyTrash: _confirmEmptyTrash,
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: PlannerTopNav(
                          activeView: smartView,
                          selectedListId: selectedListId,
                          selectedListName: activeList?.name,
                          counts: counts,
                          onSelectView: (view) {
                            ref.read(selectedListIdProvider.notifier).state = null;
                            ref.read(selectedSmartViewProvider.notifier).state = view;
                            ref.read(selectedPlannerDateProvider.notifier).state = null;
                            ref.read(selectedPlannerTaskIdsProvider.notifier).state = <String>{};
                          },
                          onClearList: () {
                            ref.read(selectedListIdProvider.notifier).state = null;
                            ref.read(selectedPlannerTaskIdsProvider.notifier).state = <String>{};
                          },
                          onQuickAdd: null,
                        ),
                      ),
                      const SizedBox(width: 6),
                      TdPressable(
                        onTap: () => showModuleTutorialSheet(
                          context,
                          ref,
                          preferredModule: TutorialModule.planner,
                        ),
                        child: Tooltip(
                          message: 'Planner Guide',
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: c.bgSecondary,
                              border: Border.all(color: c.borderButton),
                            ),
                            child: Icon(
                              LucideIcons.circleHelp,
                              size: 16,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: Stack(
                  children: [
                    // Subtle Finance ambient gradient glow
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: const Alignment(0.75, -0.85),
                              radius: 1.35,
                              colors: [
                                c.accent.withValues(alpha: c.isDark ? 0.08 : 0.06),
                                c.canvasBg.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Column(
                      children: [
                        if (isFullDesktop &&
                            viewMode == PlannerViewMode.list &&
                            !isTrashView)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 960),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    PlannerInsightsBar(
                                      tasks: rawTasks,
                                      onSelectSmartView: (v) {
                                        ref.read(selectedListIdProvider.notifier).state = null;
                                        ref.read(selectedSmartViewProvider.notifier).state = v;
                                        ref.read(selectedPlannerDateProvider.notifier).state = null;
                                      },
                                      onOpenMatrix: () {
                                        ref.read(plannerViewModeProvider.notifier).state =
                                            PlannerViewMode.matrix;
                                      },
                                    ),
                                    const SizedBox(height: 10),
                                    PlannerInlineQuickAdd(onSubmit: _inlineQuickAdd),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else if (viewMode == PlannerViewMode.list && showCalendar)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 0, 10, 2),
                            child: PlannerRollableCalendar(
                              monthKey: monthKey,
                              selectedDate: selectedDate,
                              datesWithTasks: datesWithTasks,
                              todayIso: todayIso,
                              pendingCount: pendingCount,
                              doneCount: doneCount,
                              onPrevMonth: () {
                                ref.read(selectedPlannerMonthProvider.notifier).state =
                                    _shiftMonthKey(monthKey, -1);
                              },
                              onNextMonth: () {
                                ref.read(selectedPlannerMonthProvider.notifier).state =
                                    _shiftMonthKey(monthKey, 1);
                              },
                              onSelectDate: (iso) {
                                final current = ref.read(selectedPlannerDateProvider);
                                if (current == iso) {
                                  ref.read(selectedPlannerDateProvider.notifier).state =
                                      null;
                                } else {
                                  ref.read(selectedPlannerDateProvider.notifier).state =
                                      iso;
                                  ref.read(selectedPlannerMonthProvider.notifier).state =
                                      iso.substring(0, 7);
                                }
                              },
                              onClearDate: () {
                                ref.read(selectedPlannerDateProvider.notifier).state =
                                    null;
                              },
                            ),
                          ),
                        Expanded(
                          child: RefreshIndicator(
                            color: c.accent,
                            backgroundColor: c.bgSecondary,
                            onRefresh: _refreshAll,
                            child: tasksAsync.when(
                              loading: () => Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: c.accent,
                                ),
                              ),
                              error: (err, _) => _PlannerErrorView(
                                message: err.toString(),
                                onRetry: _refreshAll,
                              ),
                              data: (_) {
                                return AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  child: switch (viewMode) {
                                    PlannerViewMode.list => TaskListView(
                                        key: ValueKey('list-${selectedListId ?? smartView.apiValue}'),
                                        tasks: rawTasks,
                                        isTrashView: isTrashView,
                                        activeList: activeList,
                                        onQuickAdd: () => _openQuickAdd(),
                                        bottomClearance: bottomClearance,
                                        isDesktopCards: isTablet,
                                        selectedTaskId: splitSelectedTask?.id,
                                        onSelectTask: isFullDesktop
                                            ? (t) => _openTaskDetail(t, splitPanel: true)
                                            : null,
                                      ),
                                    PlannerViewMode.kanban => Padding(
                                        key: const ValueKey('kanban'),
                                        padding: EdgeInsets.only(bottom: bottomClearance),
                                        child: TaskKanbanView(tasks: rawTasks),
                                      ),
                                    PlannerViewMode.matrix => Padding(
                                        key: const ValueKey('matrix'),
                                        padding: EdgeInsets.only(bottom: bottomClearance),
                                        child: EisenhowerMatrixView(tasks: filteredTasks),
                                      ),
                                  },
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Inline Search Backdrop & Live Results Card
        if (_isSearchOpen) ...[
          Positioned.fill(
            child: GestureDetector(
              onTap: _closeSearch,
              child: Container(
                color: Colors.black.withValues(alpha: c.isDark ? 0.48 : 0.25),
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: actionDockBottom + 56,
            child: _InlinePlannerSearchPanel(
              query: searchQuery.isNotEmpty
                  ? searchQuery
                  : _searchController.text.trim(),
              tasks: rawTasks,
              lists: bundle?.lists ?? const <TaskList>[],
              onSelectTask: (task) {
                _closeSearch();
                _openTaskDetail(task);
              },
              onSelectList: (list) {
                _closeSearch();
                ref.read(selectedListIdProvider.notifier).state = list.id;
                ref.read(selectedPlannerDateProvider.notifier).state = null;
              },
            ),
          ),
        ],

        // Bencho Batch Multi-Select Dock (floats above docks when active)
        if (selectedTaskIds.isNotEmpty && !_isSearchOpen)
          Positioned(
            left: 14,
            right: 14,
            bottom: actionDockBottom + 62,
            child: Center(
              child: BenchoBatchDock(
                selectedCount: selectedTaskIds.length,
                isPending: _isBatchBusy,
                onCompleteAll: () => _runBatch('complete'),
                onRescheduleToday: () => _runBatch(
                  'move',
                  data: {'dueDate': PlannerApiService.formatTodayIso()},
                ),
                onRescheduleTomorrow: () {
                  final tmrw = DateFormat('yyyy-MM-dd').format(
                    DateTime.now().add(const Duration(days: 1)),
                  );
                  _runBatch('move', data: {'dueDate': tmrw});
                },
                onSetPriority: (prio) => _runBatch(
                  'priority',
                  data: {'priority': prio.apiValue},
                ),
                onDeleteSelected: () => _runBatch('delete'),
                onClearSelection: () {
                  ref.read(selectedPlannerTaskIdsProvider.notifier).state =
                      <String>{};
                },
              ),
            ),
          ),

        // Secondary Bottom Action Dock (hidden on wide desktop which has PlannerDesktopHeader)
        if (!isFullDesktop || _isSearchOpen)
          Positioned(
            left: 12,
            right: 12,
            bottom: actionDockBottom,
            child: PlannerActionDock(
              viewMode: viewMode,
              showMenuButton: !isFullDesktop,
              onChangeViewMode: (mode) {
                ref.read(plannerViewModeProvider.notifier).state = mode;
              },
              onOpenSidebar: _openMenu,
              onOpenSearch: _openSearch,
              onOpenSettings: _openSettings,
              onAddTask: () => _openQuickAdd(),
              isSearchOpen: _isSearchOpen,
              searchController: _searchController,
              searchFocusNode: _searchFocusNode,
              onCloseSearch: _closeSearch,
              onSearchChanged: _onSearchChanged,
              isTrashView: isTrashView,
              hasTrashTasks: filteredTasks.isNotEmpty,
              onEmptyTrash: _confirmEmptyTrash,
            ),
          ),

        // Main Finance-Parity Bottom Navigation Pill (phones only; tablets use DesktopSidebar in AppShell)
        if (!isTablet && (!_isSearchOpen || viewInsetBottom == 0))
          Positioned(
            left: 0,
            right: 0,
            bottom: floatingBottomOffset,
            child: const PlannerBottomNavDock(),
          ),
      ],
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: effectiveBrightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Theme(
        data: financeTheme,
        child: Scaffold(
          backgroundColor: c.canvasBg,
          resizeToAvoidBottomInset: false,
          body: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) return;
              if (_menuCtrl.value > 0.1) {
                _closeMenu();
              } else if (_isSearchOpen) {
                _closeSearch();
              } else if (selectedTaskIds.isNotEmpty) {
                ref.read(selectedPlannerTaskIdsProvider.notifier).state = <String>{};
              } else {
                context.go('/home');
              }
            },
            child: isFullDesktop
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!_isSecondarySidebarCollapsed)
                        SizedBox(
                          width: 228,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: c.separator),
                              ),
                            ),
                            child: Column(
                              children: [
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                                    child: IconButton(
                                      tooltip: 'Collapse Sidebar',
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(
                                        LucideIcons.panelLeftClose,
                                        size: 17,
                                        color: c.textSecondary,
                                      ),
                                      onPressed: () => setState(
                                        () => _isSecondarySidebarCollapsed = true,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: PlannerViewsDrawer(
                                    isDocked: true,
                                    onClose: () {},
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Container(
                          width: 38,
                          decoration: BoxDecoration(
                            color: c.bgPrimary,
                            border: Border(
                              right: BorderSide(color: c.separator),
                            ),
                          ),
                          child: SafeArea(
                            bottom: false,
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: IconButton(
                                  tooltip: 'Expand Sidebar',
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    LucideIcons.panelLeftOpen,
                                    size: 17,
                                    color: c.textPrimary,
                                  ),
                                  onPressed: () => setState(
                                    () => _isSecondarySidebarCollapsed = false,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      Expanded(child: canvasBody),
                      if (splitSelectedTask != null)
                        Container(
                          width: 380,
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(color: c.separator),
                            ),
                          ),
                          child: TaskDetailScreen(
                            key: ValueKey('detail_${splitSelectedTask.id}'),
                            initialTask: splitSelectedTask,
                            isEmbedded: true,
                            onClose: () =>
                                setState(() => _selectedTaskId = null),
                          ),
                        ),
                    ],
                  )
                : AnimatedBuilder(
              animation: _menuAnim,
              builder: (context, child) {
                final t = _menuAnim.value;
                final isMenuVisible = t > 0.001;
                final canvasScale = 1.0 - 0.10 * t;
                final canvasTranslateX = drawerWidth * t;
                final canvasRadius = 28.0 * t;

                return Stack(
                  children: [
                    if (isMenuVisible)
                      Positioned(
                        left: -24.0 * (1.0 - t),
                        top: 0,
                        bottom: 0,
                        width: drawerWidth,
                        child: Opacity(
                          opacity: t.clamp(0.0, 1.0),
                          child: PlannerViewsDrawer(onClose: _closeMenu),
                        ),
                      ),
                    Transform.translate(
                      offset: Offset(canvasTranslateX, 0),
                      child: Transform.scale(
                        scale: canvasScale,
                        alignment: Alignment.centerLeft,
                        child: Container(
                          decoration: BoxDecoration(
                            color: c.canvasBg,
                            borderRadius: BorderRadius.circular(canvasRadius),
                            border: t > 0.02
                                ? Border.all(
                                    color: c.glassCardBorder.withValues(
                                      alpha: t.clamp(0.0, 1.0),
                                    ),
                                  )
                                : null,
                            boxShadow: t > 0.02
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.50 * t),
                                      blurRadius: 34,
                                      offset: const Offset(-10, 8),
                                    ),
                                  ]
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(canvasRadius),
                            child: Stack(
                              children: [
                                child!,
                                if (t > 0.05)
                                  Positioned.fill(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: _closeMenu,
                                      onHorizontalDragEnd: (details) {
                                        if ((details.primaryVelocity ?? 0) < -150) {
                                          _closeMenu();
                                        }
                                      },
                                      child: Container(
                                        color: Colors.black.withValues(
                                          alpha: 0.14 * t,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
              child: canvasBody,
            ),
          ),
        ),
      ),
    );
  }
}

class _InlinePlannerSearchPanel extends StatelessWidget {
  const _InlinePlannerSearchPanel({
    required this.query,
    required this.tasks,
    required this.lists,
    required this.onSelectTask,
    required this.onSelectList,
  });

  final String query;
  final List<Task> tasks;
  final List<TaskList> lists;
  final ValueChanged<Task> onSelectTask;
  final ValueChanged<TaskList> onSelectList;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final q = query.trim().toLowerCase();

    final matchingLists = q.isEmpty
        ? lists.take(4).toList()
        : lists.where((l) => l.name.toLowerCase().contains(q)).take(4).toList();

    final matchingTasks = (q.isEmpty
            ? tasks
            : tasks.where((t) {
                return t.title.toLowerCase().contains(q) ||
                    t.notes.toLowerCase().contains(q) ||
                    t.tags.any((tag) => tag.toLowerCase().contains(q));
              }))
        .take(6)
        .toList();

    return TdPopoverReveal(
      alignment: Alignment.bottomCenter,
      translateY: 12,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 330),
        child: FinanceGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(14),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.search, size: 14, color: c.accent),
                    const SizedBox(width: 6),
                    Text(
                      q.isEmpty ? 'Quick Jump & Recent' : 'Search Results',
                      style: FinanceTypography.body(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: c.textTertiary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${matchingTasks.length} tasks',
                      style: FinanceTypography.mono(
                        fontSize: 11,
                        color: c.textTertiary,
                      ),
                    ),
                  ],
                ),
                if (matchingLists.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: matchingLists.map((list) {
                      final color = parseHexColor(list.color);
                      return TdPressable(
                        onTap: () => onSelectList(list),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: c.bgSecondary,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.borderButton),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                list.name,
                                style: FinanceTypography.body(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 10),
                if (matchingTasks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Center(
                      child: Text(
                        q.isEmpty
                            ? 'Type to filter tasks, notes, tags, or lists'
                            : 'No matching tasks for "$query"',
                        style: FinanceTypography.body(
                          fontSize: 13,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  )
                else
                  ...matchingTasks.map((task) {
                    final prioColor = priorityColor(task.priority);
                    final due = formatDueDateDisplay(
                      task.dueDate,
                      dueTime: task.dueTime,
                    );
                    return TdPressable(
                      onTap: () => onSelectTask(task),
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: prioColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                task.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: FinanceTypography.body(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                            if (due.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Text(
                                due,
                                style: FinanceTypography.mono(
                                  fontSize: 11,
                                  color: c.textTertiary,
                                ),
                              ),
                            ],
                            const SizedBox(width: 4),
                            Icon(
                              LucideIcons.chevronRight,
                              size: 14,
                              color: c.textTertiary,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlannerErrorView extends StatelessWidget {
  const _PlannerErrorView({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: FinanceGlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.alertCircle, size: 30, color: c.rose),
              const SizedBox(height: 12),
              Text(
                'Could not load tasks',
                style: FinanceTypography.display(fontSize: 16, color: c.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: FinanceTypography.body(fontSize: 12.5, color: c.textSecondary),
              ),
              const SizedBox(height: 16),
              BoardButton(
                variant: 'primary',
                leadingIcon: LucideIcons.rotateCcw,
                label: 'Retry',
                onPressed: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
