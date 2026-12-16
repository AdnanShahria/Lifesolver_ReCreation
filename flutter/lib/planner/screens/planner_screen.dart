import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/planner_enums.dart';
import '../models/task.dart';
import '../models/task_list.dart';
import '../providers/planner_providers.dart';
import '../sheets/quick_add_task_sheet.dart';
import '../widgets/eisenhower_matrix_view.dart';
import '../widgets/planner_drawer.dart';
import '../widgets/planner_ui_helpers.dart';
import '../widgets/task_kanban_view.dart';
import '../widgets/task_list_view.dart';

/// Main Planner workspace screen hosting smart views, lists, List, Kanban, and Matrix modes.
class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key});

  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  bool _isSearching = false;
  bool _isEmptyingTrash = false;

  @override
  void initState() {
    super.initState();
    final existingQuery = ref.read(plannerSearchProvider);
    if (existingQuery.isNotEmpty) {
      _searchController.text = existingQuery;
      _isSearching = true;
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        ref.read(plannerSearchProvider.notifier).state = value.trim();
      }
    });
    setState(() {});
  }

  void _openSearch() {
    setState(() => _isSearching = true);
  }

  void _clearOrCloseSearch() {
    _searchDebounce?.cancel();
    if (_searchController.text.isNotEmpty) {
      _searchController.clear();
      ref.read(plannerSearchProvider.notifier).state = '';
      setState(() {});
      return;
    }
    ref.read(plannerSearchProvider.notifier).state = '';
    setState(() => _isSearching = false);
  }

  void _closeSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    ref.read(plannerSearchProvider.notifier).state = '';
    setState(() => _isSearching = false);
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      ref.read(tasksProvider.notifier).refresh(),
      ref.read(plannerListsProvider.notifier).refresh(),
    ]);
  }

  Future<void> _confirmEmptyTrash() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: CyberNoirTheme.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: CyberNoirTheme.borderSubtle),
        ),
        title: const Text(
          'Empty trash',
          style: TextStyle(color: CyberNoirTheme.textPrimary),
        ),
        content: const Text(
          'Permanently delete all tasks in Trash? This action cannot be undone.',
          style: TextStyle(
            fontSize: 14,
            color: CyberNoirTheme.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: CyberNoirTheme.roseRed,
              foregroundColor: CyberNoirTheme.textPrimary,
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

  @override
  Widget build(BuildContext context) {
    final smartView = ref.watch(selectedSmartViewProvider);
    final selectedListId = ref.watch(selectedListIdProvider);
    final viewMode = ref.watch(plannerViewModeProvider);
    final listsBundle = ref.watch(plannerListsProvider).valueOrNull;
    final tasksAsync = ref.watch(tasksProvider);

    final activeList = _resolveActiveList(listsBundle, selectedListId, smartView);
    final isTrashView = selectedListId == null && smartView == SmartView.trash;
    final isMatrixSmartView =
        selectedListId == null && smartView == SmartView.matrix;

    final effectiveMode = isTrashView
        ? PlannerViewMode.list
        : isMatrixSmartView
            ? PlannerViewMode.matrix
            : viewMode;

    final titleText = selectedListId != null
        ? (activeList?.name ?? 'List')
        : smartView.label;

    final tasks = tasksAsync.valueOrNull ?? const <Task>[];

    return Scaffold(
      backgroundColor: CyberNoirTheme.bgRoot,
      drawer: const PlannerDrawer(),
      appBar: AppBar(
        backgroundColor: CyberNoirTheme.bgRoot,
        surfaceTintColor: Colors.transparent,
        titleSpacing: _isSearching ? 4 : 8,
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _onSearchChanged,
                onSubmitted: (val) {
                  _searchDebounce?.cancel();
                  ref.read(plannerSearchProvider.notifier).state = val.trim();
                },
                style: const TextStyle(
                  fontSize: 16,
                  color: CyberNoirTheme.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Search tasks...',
                  hintStyle: const TextStyle(
                    fontSize: 16,
                    color: CyberNoirTheme.textMuted,
                  ),
                  border: InputBorder.none,
                  suffixIcon: IconButton(
                    onPressed: _clearOrCloseSearch,
                    icon: const Icon(
                      LucideIcons.x,
                      size: 18,
                      color: CyberNoirTheme.textSecondary,
                    ),
                    tooltip: 'Clear search',
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                  ),
                ),
              )
            : Row(
                children: [
                  if (selectedListId != null && activeList != null) ...[
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: parseHexColor(activeList.color),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      titleText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: CyberNoirTheme.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
        actions: [
          if (_isSearching)
            IconButton(
              onPressed: _closeSearch,
              icon: const Icon(
                LucideIcons.check,
                size: 20,
                color: CyberNoirTheme.primaryViolet,
              ),
              tooltip: 'Done searching',
              constraints: const BoxConstraints(
                minWidth: 44,
                minHeight: 44,
              ),
            )
          else ...[
            IconButton(
              onPressed: _openSearch,
              icon: const Icon(
                LucideIcons.search,
                size: 20,
                color: CyberNoirTheme.textSecondary,
              ),
              tooltip: 'Search tasks',
              constraints: const BoxConstraints(
                minWidth: 44,
                minHeight: 44,
              ),
            ),
            if (isTrashView && tasks.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TextButton(
                  onPressed: _isEmptyingTrash ? null : _confirmEmptyTrash,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    foregroundColor: CyberNoirTheme.roseRed,
                  ),
                  child: _isEmptyingTrash
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: CyberNoirTheme.roseRed,
                          ),
                        )
                      : const Text(
                          'Empty trash',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              )
            else if (!isTrashView && !isMatrixSmartView)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _ViewModeSwitcher(
                  mode: effectiveMode,
                  onChanged: (next) {
                    ref.read(plannerViewModeProvider.notifier).state = next;
                  },
                ),
              ),
          ],
        ],
      ),
      floatingActionButton: isTrashView
          ? null
          : FloatingActionButton(
              onPressed: () => QuickAddTaskSheet.show(
                context,
                initialPriority: effectiveMode == PlannerViewMode.matrix
                    ? PriorityLevel.urgent
                    : null,
              ),
              tooltip: 'New task',
              backgroundColor: CyberNoirTheme.primaryViolet,
              foregroundColor: CyberNoirTheme.textPrimary,
              child: const Icon(LucideIcons.plus, size: 22),
            ),
      body: RefreshIndicator(
        color: CyberNoirTheme.primaryViolet,
        backgroundColor: CyberNoirTheme.surfaceCardElevated,
        onRefresh: _refreshAll,
        child: _buildBody(
          context,
          tasksAsync: tasksAsync,
          tasks: tasks,
          isTrashView: isTrashView,
          effectiveMode: effectiveMode,
          activeList: activeList,
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required AsyncValue<List<Task>> tasksAsync,
    required List<Task> tasks,
    required bool isTrashView,
    required PlannerViewMode effectiveMode,
    required TaskList? activeList,
  }) {
    if (tasksAsync.isLoading && !tasksAsync.hasValue) {
      return const _PlannerSkeletonList();
    }

    if (tasksAsync.hasError && !tasksAsync.hasValue) {
      final errorMessage = formatPlannerErrorMessage(
        tasksAsync.error!,
        fallback: 'Unable to load tasks.',
      );
      return LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: CyberNoirTheme.surfaceCard,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: CyberNoirTheme.roseRed.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          LucideIcons.alertTriangle,
                          size: 28,
                          color: CyberNoirTheme.roseRed,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Could not load tasks',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: CyberNoirTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          errorMessage,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            color: CyberNoirTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 44,
                          child: FilledButton.icon(
                            onPressed: _refreshAll,
                            style: FilledButton.styleFrom(
                              backgroundColor: CyberNoirTheme.primaryViolet,
                              foregroundColor: CyberNoirTheme.textPrimary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(LucideIcons.refreshCw, size: 16),
                            label: const Text('Retry'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    }

    switch (effectiveMode) {
      case PlannerViewMode.list:
        return TaskListView(
          tasks: tasks,
          isTrashView: isTrashView,
          activeList: activeList,
          onQuickAdd: isTrashView ? null : () => QuickAddTaskSheet.show(context),
        );
      case PlannerViewMode.kanban:
        return LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: SizedBox(
                height: constraints.maxHeight,
                child: TaskKanbanView(tasks: tasks),
              ),
            );
          },
        );
      case PlannerViewMode.matrix:
        return EisenhowerMatrixView(tasks: tasks);
    }
  }
}

class _ViewModeSwitcher extends StatelessWidget {
  const _ViewModeSwitcher({
    required this.mode,
    required this.onChanged,
  });

  final PlannerViewMode mode;
  final ValueChanged<PlannerViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: CyberNoirTheme.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CyberNoirTheme.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ModeSegmentButton(
            icon: LucideIcons.list,
            tooltip: 'List view',
            selected: mode == PlannerViewMode.list,
            onTap: () => onChanged(PlannerViewMode.list),
          ),
          _ModeSegmentButton(
            icon: LucideIcons.columns,
            tooltip: 'Kanban view',
            selected: mode == PlannerViewMode.kanban,
            onTap: () => onChanged(PlannerViewMode.kanban),
          ),
          _ModeSegmentButton(
            icon: LucideIcons.layoutGrid,
            tooltip: 'Matrix view',
            selected: mode == PlannerViewMode.matrix,
            onTap: () => onChanged(PlannerViewMode.matrix),
          ),
        ],
      ),
    );
  }
}

class _ModeSegmentButton extends StatelessWidget {
  const _ModeSegmentButton({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? CyberNoirTheme.primaryViolet.withValues(alpha: 0.2)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 17,
              color: selected
                  ? CyberNoirTheme.primaryViolet
                  : CyberNoirTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlannerSkeletonList extends StatelessWidget {
  const _PlannerSkeletonList();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: 6,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        return Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: CyberNoirTheme.surfaceCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: CyberNoirTheme.borderSubtle),
          ),
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: CyberNoirTheme.borderSubtle,
                    width: 2,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      height: 14,
                      width: index.isEven ? 190 : 145,
                      decoration: BoxDecoration(
                        color: CyberNoirTheme.surfaceCardElevated,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 10,
                      width: 88,
                      decoration: BoxDecoration(
                        color: CyberNoirTheme.surfaceCardElevated,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
