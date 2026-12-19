import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/planner_enums.dart';
import '../models/smart_counts.dart';
import '../models/task_list.dart';
import '../providers/planner_providers.dart';
import '../screens/quick_add_settings_screen.dart';
import '../sheets/create_list_sheet.dart';
import 'planner_top_nav.dart';
import 'planner_ui_helpers.dart';

/// Push-canvas side navigation drawer matching `FinanceViewsDrawer` 1:1,
/// featuring Smart Views, Folders & Lists, Quick Add Settings, and Light/Dark theme switch.
class PlannerViewsDrawer extends ConsumerWidget {
  final VoidCallback onClose;
  final bool isDocked;

  const PlannerViewsDrawer({
    super.key,
    required this.onClose,
    this.isDocked = false,
  });

  void _selectSmartView(WidgetRef ref, SmartView view) {
    HapticFeedback.selectionClick();
    ref.read(selectedListIdProvider.notifier).state = null;
    ref.read(selectedSmartViewProvider.notifier).state = view;
    ref.read(selectedPlannerDateProvider.notifier).state = null;
    if (view == SmartView.matrix) {
      ref.read(plannerViewModeProvider.notifier).state = PlannerViewMode.matrix;
    } else if (ref.read(plannerViewModeProvider) == PlannerViewMode.matrix) {
      ref.read(plannerViewModeProvider.notifier).state = PlannerViewMode.list;
    }
    onClose();
  }

  void _selectList(WidgetRef ref, TaskList list) {
    HapticFeedback.selectionClick();
    ref.read(selectedListIdProvider.notifier).state = list.id;
    ref.read(selectedPlannerDateProvider.notifier).state = null;
    onClose();
  }

  Future<void> _promptCreateFolder(BuildContext context, WidgetRef ref) async {
    final c = FinanceColors.of(context);
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: c.bgPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'New Folder',
          style: FinanceTypography.display(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: c.textPrimary,
          ),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Folder name (e.g. Work)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          BoardButton(
            label: 'Create',
            height: 36,
            onPressed: () => Navigator.of(dlgCtx).pop(ctrl.text.trim()),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty) return;
    try {
      await ref.read(plannerListsProvider.notifier).createFolder(name: name);
    } catch (err) {
      if (context.mounted) {
        showPlannerErrorSnackBar(context, err, fallback: 'Could not create folder.');
      }
    }
  }

  Future<void> _confirmDeleteList(
    BuildContext context,
    WidgetRef ref,
    TaskList list,
  ) async {
    final c = FinanceColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: c.bgPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Delete list?',
          style: FinanceTypography.display(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: c.textPrimary,
          ),
        ),
        content: Text(
          'Delete "${list.name}"? Tasks will be moved to Inbox.',
          style: TextStyle(fontSize: 13.5, color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: Text(
              'Delete',
              style: TextStyle(color: c.rose, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await ref.read(plannerListsProvider.notifier).deleteList(list.id);
      } catch (err) {
        if (context.mounted) {
          showPlannerErrorSnackBar(context, err, fallback: 'Could not delete list.');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final activeSmartView = ref.watch(selectedSmartViewProvider);
    final activeListId = ref.watch(selectedListIdProvider);
    final bundle = ref.watch(plannerListsProvider).valueOrNull;
    final counts = bundle?.smartCounts ?? const SmartCounts();
    final folders = bundle?.folders ?? const <TaskFolder>[];
    final customLists =
        (bundle?.lists ?? const <TaskList>[]).where((l) => !l.isInbox).toList();
    final themeMode = ref.watch(financeThemeModeProvider);
    final isDark = themeMode == ThemeMode.dark;

    final listsByFolder = <String?, List<TaskList>>{};
    for (final list in customLists) {
      listsByFolder.putIfAbsent(list.folderId, () => []).add(list);
    }

    return Container(
      color: c.canvasBg,
      child: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PLANNER VIEWS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.85,
                            color: c.textTertiary,
                          ),
                        ),
                        if (counts.overdue > 0) ...[
                          const SizedBox(height: 2),
                          Text(
                            '${counts.overdue} overdue tasks',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: c.rose,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!isDocked)
                    TdPressable(
                      onTap: onClose,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.bgSecondary,
                        ),
                        child: Icon(LucideIcons.x, size: 15, color: c.textSecondary),
                      ),
                    ),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(10),
                children: [
                  // Smart Views
                  ...PlannerViewMeta.all.map((meta) {
                    final isActive =
                        activeListId == null && activeSmartView == meta.view;
                    final count = counts.countForView(meta.view);
                    final accent = c.isDark ? meta.darkAccent : meta.lightAccent;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: TdPressable(
                        onTap: () => _selectSmartView(ref, meta.view),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isActive ? c.bgSecondary : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isActive
                                  ? c.borderButton
                                  : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                meta.icon,
                                size: 16,
                                color: isActive ? accent : c.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  meta.view.label,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isActive
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: isActive
                                        ? c.textPrimary
                                        : c.textSecondary,
                                  ),
                                ),
                              ),
                              if (count > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: meta.view == SmartView.trash
                                        ? c.roseSoft
                                        : c.bgPrimary,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: c.separator),
                                  ),
                                  child: Text(
                                    '$count',
                                    style: FinanceTypography.mono(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: meta.view == SmartView.trash
                                          ? c.rose
                                          : c.textSecondary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),

                  const SizedBox(height: 10),
                  Divider(height: 1, color: c.separator),
                  const SizedBox(height: 10),

                  // Lists & Folders Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'LISTS & FOLDERS',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.8,
                              color: c.textTertiary,
                            ),
                          ),
                        ),
                        TdPressable(
                          onTap: () => _promptCreateFolder(context, ref),
                          child: Tooltip(
                            message: 'New Folder',
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: c.bgSecondary,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: c.borderButton),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.folderPlus,
                                    size: 13,
                                    color: c.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Folder',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        TdPressable(
                          onTap: () async {
                            final created = await CreateListSheet.show(context);
                            if (created != null) {
                              _selectList(ref, created);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: c.accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.plus,
                                  size: 13,
                                  color: c.accent,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  'List',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: c.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Folders + Nested Lists
                  for (final folder in folders) ...[
                    _FolderGroupWidget(
                      folder: folder,
                      lists: listsByFolder[folder.id] ?? const [],
                      activeListId: activeListId,
                      c: c,
                      onToggleCollapse: () => ref
                          .read(plannerListsProvider.notifier)
                          .toggleFolderCollapse(folder),
                      onSelectList: (l) => _selectList(ref, l),
                      onDeleteList: (l) => _confirmDeleteList(context, ref, l),
                    ),
                  ],

                  // Ungrouped Custom Lists
                  for (final list in listsByFolder[null] ?? const <TaskList>[])
                    _SidebarListTile(
                      list: list,
                      isActive: activeListId == list.id,
                      c: c,
                      onTap: () => _selectList(ref, list),
                      onDelete: () => _confirmDeleteList(context, ref, list),
                    ),

                  if (folders.isEmpty && customLists.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      child: Text(
                        'No custom lists or folders yet.',
                        style: TextStyle(fontSize: 12, color: c.textTertiary),
                      ),
                    ),

                  const SizedBox(height: 12),
                  Divider(height: 1, color: c.separator),
                  const SizedBox(height: 12),

                  // Appearance (phone drawer only; tablet uses DesktopSidebar) & Quick Add Settings
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!isDocked) ...[
                          Text(
                            'APPEARANCE',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.8,
                              color: c.textTertiary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          BoardSegmentedControl<ThemeMode>(
                            value: themeMode,
                            items: const [
                              (
                                value: ThemeMode.light,
                                label: 'Light',
                                icon: LucideIcons.sun,
                                activeColor: null,
                              ),
                              (
                                value: ThemeMode.dark,
                                label: 'Dark',
                                icon: LucideIcons.moon,
                                activeColor: null,
                              ),
                            ],
                            onChanged: (m) => ref
                                .read(financeThemeModeProvider.notifier)
                                .setMode(m),
                          ),
                          const SizedBox(height: 12),
                        ],
                        TdPressable(
                          onTap: () {
                            onClose();
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const QuickAddSettingsScreen(),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: c.bgSecondary,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: c.borderButton),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.slidersHorizontal,
                                  size: 15,
                                  color: c.accent,
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    'Quick Add & Templates',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                                Icon(
                                  LucideIcons.chevronRight,
                                  size: 14,
                                  color: c.textTertiary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Back to Home Hub footer (phone drawer only; tablet uses DesktopSidebar)
            if (!isDocked) ...[
              Divider(height: 1, color: c.separator),
              Padding(
                padding: const EdgeInsets.all(12),
                child: TdPressable(
                  onTap: () {
                    onClose();
                    context.go('/home');
                  },
                  child: Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: c.bgSecondary,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.borderButton),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isDark ? LucideIcons.layoutGrid : LucideIcons.arrowLeft,
                          size: 15,
                          color: c.textPrimary,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Back to LifeSolver Hub',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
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
            ],
          ],
        ),
      ),
    );
  }
}

class _FolderGroupWidget extends StatelessWidget {
  final TaskFolder folder;
  final List<TaskList> lists;
  final String? activeListId;
  final FinanceColors c;
  final VoidCallback onToggleCollapse;
  final ValueChanged<TaskList> onSelectList;
  final ValueChanged<TaskList> onDeleteList;

  const _FolderGroupWidget({
    required this.folder,
    required this.lists,
    required this.activeListId,
    required this.c,
    required this.onToggleCollapse,
    required this.onSelectList,
    required this.onDeleteList,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TdPressable(
          onTap: onToggleCollapse,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              children: [
                Icon(
                  folder.isCollapsed
                      ? LucideIcons.folder
                      : LucideIcons.folderOpen,
                  size: 14,
                  color: c.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    folder.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                Icon(
                  folder.isCollapsed
                      ? LucideIcons.chevronRight
                      : LucideIcons.chevronDown,
                  size: 14,
                  color: c.textTertiary,
                ),
              ],
            ),
          ),
        ),
        TdSectionCollapse(
          expanded: !folder.isCollapsed,
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Column(
              children: [
                for (final list in lists)
                  _SidebarListTile(
                    list: list,
                    isActive: activeListId == list.id,
                    c: c,
                    onTap: () => onSelectList(list),
                    onDelete: () => onDeleteList(list),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SidebarListTile extends StatelessWidget {
  final TaskList list;
  final bool isActive;
  final FinanceColors c;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _SidebarListTile({
    required this.list,
    required this.isActive,
    required this.c,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final dotColor = parseHexColor(list.color);
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: TdPressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
          decoration: BoxDecoration(
            color: isActive ? c.bgSecondary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive ? c.borderButton : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  list.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                    color: isActive ? c.textPrimary : c.textSecondary,
                  ),
                ),
              ),
              if (list.activeCount > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    '${list.activeCount}',
                    style: FinanceTypography.mono(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isActive ? c.accent : c.textTertiary,
                    ),
                  ),
                ),
              GestureDetector(
                onTap: onDelete,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    LucideIcons.trash2,
                    size: 13,
                    color: c.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
