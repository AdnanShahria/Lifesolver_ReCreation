import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/planner_enums.dart';
import '../models/smart_counts.dart';
import '../models/task_list.dart';
import '../providers/planner_providers.dart';
import '../sheets/create_list_sheet.dart';
import 'planner_ui_helpers.dart';

/// Navigation drawer for Planner smart views, custom lists, and archive views.
class PlannerDrawer extends ConsumerWidget {
  const PlannerDrawer({super.key});

  static const List<_SmartViewMeta> _primaryViews = [
    _SmartViewMeta(
      view: SmartView.today,
      icon: LucideIcons.sun,
      color: CyberNoirTheme.amberOrange,
    ),
    _SmartViewMeta(
      view: SmartView.tomorrow,
      icon: LucideIcons.sunrise,
      color: CyberNoirTheme.cyanAccent,
    ),
    _SmartViewMeta(
      view: SmartView.next7Days,
      icon: LucideIcons.calendarDays,
      color: CyberNoirTheme.primaryViolet,
    ),
    _SmartViewMeta(
      view: SmartView.inbox,
      icon: LucideIcons.inbox,
      color: CyberNoirTheme.skyBlue,
    ),
    _SmartViewMeta(
      view: SmartView.all,
      icon: LucideIcons.layers,
      color: CyberNoirTheme.textSecondary,
    ),
    _SmartViewMeta(
      view: SmartView.matrix,
      icon: LucideIcons.layoutGrid,
      color: CyberNoirTheme.emeraldGreen,
    ),
  ];

  static const List<_SmartViewMeta> _archiveViews = [
    _SmartViewMeta(
      view: SmartView.completed,
      icon: LucideIcons.checkSquare,
      color: CyberNoirTheme.emeraldGreen,
    ),
    _SmartViewMeta(
      view: SmartView.wontDo,
      icon: LucideIcons.ban,
      color: CyberNoirTheme.textMuted,
    ),
    _SmartViewMeta(
      view: SmartView.trash,
      icon: LucideIcons.trash2,
      color: CyberNoirTheme.roseRed,
    ),
  ];

  void _selectSmartView(BuildContext context, WidgetRef ref, SmartView view) {
    ref.read(selectedListIdProvider.notifier).state = null;
    ref.read(selectedSmartViewProvider.notifier).state = view;
    ref.read(selectedPlannerDateProvider.notifier).state = null;
    Navigator.of(context).pop();
  }

  void _selectList(BuildContext context, WidgetRef ref, TaskList list) {
    ref.read(selectedListIdProvider.notifier).state = list.id;
    ref.read(selectedPlannerDateProvider.notifier).state = null;
    Navigator.of(context).pop();
  }

  Future<void> _confirmDeleteList(
    BuildContext context,
    WidgetRef ref,
    TaskList list,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: CyberNoirTheme.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: CyberNoirTheme.borderSubtle),
        ),
        title: const Text(
          'Delete list',
          style: TextStyle(color: CyberNoirTheme.textPrimary),
        ),
        content: Text(
          'Delete "${list.name}"? Tasks in this list will also be affected.',
          style: const TextStyle(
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
            child: const Text('Delete list'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(plannerListsProvider.notifier).deleteList(list.id);
      if (context.mounted) {
        showPlannerInfoSnackBar(context, 'Deleted "${list.name}"');
      }
    } catch (err) {
      if (context.mounted) {
        showPlannerErrorSnackBar(
          context,
          err,
          fallback: 'Could not delete list.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeSmartView = ref.watch(selectedSmartViewProvider);
    final activeListId = ref.watch(selectedListIdProvider);
    final listsAsync = ref.watch(plannerListsProvider);
    final bundle = listsAsync.valueOrNull;
    final counts = bundle?.smartCounts ?? const SmartCounts();
    final customLists =
        (bundle?.lists ?? const <TaskList>[]).where((l) => !l.isInbox).toList();

    return Drawer(
      backgroundColor: CyberNoirTheme.surfaceCard,
      surfaceTintColor: Colors.transparent,
      child: SafeArea(
        child: Column(
          children: [
            // Drawer Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: CyberNoirTheme.primaryViolet.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color:
                            CyberNoirTheme.primaryViolet.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Icon(
                      LucideIcons.checkSquare,
                      size: 18,
                      color: CyberNoirTheme.primaryViolet,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Planner',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: CyberNoirTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Tasks & Matrix',
                          style: TextStyle(
                            fontSize: 12,
                            color: CyberNoirTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (counts.overdue > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: CyberNoirTheme.roseRed.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${counts.overdue} late',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                          color: CyberNoirTheme.roseRed,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(color: CyberNoirTheme.borderSubtle, height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                children: [
                  // Primary Smart Views
                  ..._primaryViews.map((meta) {
                    final selected =
                        activeListId == null && activeSmartView == meta.view;
                    final count = counts.countForView(meta.view);
                    return _DrawerNavTile(
                      icon: meta.icon,
                      iconColor: meta.color,
                      label: meta.view.label,
                      count: count,
                      selected: selected,
                      onTap: () => _selectSmartView(context, ref, meta.view),
                    );
                  }),

                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: Divider(
                      color: CyberNoirTheme.borderSubtle,
                      height: 1,
                    ),
                  ),

                  // Custom User Lists Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 2, 4, 4),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Lists',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: CyberNoirTheme.textSecondary,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final created = await CreateListSheet.show(context);
                            if (created != null && context.mounted) {
                              _selectList(context, ref, created);
                            }
                          },
                          style: TextButton.styleFrom(
                            minimumSize: const Size(44, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            foregroundColor: CyberNoirTheme.primaryViolet,
                          ),
                          icon: const Icon(LucideIcons.plus, size: 16),
                          label: const Text(
                            'New list',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (listsAsync.isLoading && bundle == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: CyberNoirTheme.primaryViolet,
                          ),
                        ),
                      ),
                    )
                  else if (listsAsync.hasError && bundle == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Could not load lists.',
                              style: TextStyle(
                                fontSize: 13,
                                color: CyberNoirTheme.textSecondary,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                ref.read(plannerListsProvider.notifier).refresh(),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  else if (customLists.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Text(
                        'No custom lists yet.',
                        style: TextStyle(
                          fontSize: 13,
                          color: CyberNoirTheme.textMuted,
                        ),
                      ),
                    )
                  else
                    ...customLists.map((list) {
                      final selected = activeListId == list.id;
                      final dotColor = parseHexColor(list.color);
                      return _CustomListTile(
                        list: list,
                        dotColor: dotColor,
                        selected: selected,
                        onTap: () => _selectList(context, ref, list),
                        onDelete: () => _confirmDeleteList(context, ref, list),
                      );
                    }),

                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: Divider(
                      color: CyberNoirTheme.borderSubtle,
                      height: 1,
                    ),
                  ),

                  // Archive / Status Smart Views
                  ..._archiveViews.map((meta) {
                    final selected =
                        activeListId == null && activeSmartView == meta.view;
                    final count = counts.countForView(meta.view);
                    return _DrawerNavTile(
                      icon: meta.icon,
                      iconColor: meta.color,
                      label: meta.view.label,
                      count: count,
                      selected: selected,
                      onTap: () => _selectSmartView(context, ref, meta.view),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmartViewMeta {
  const _SmartViewMeta({
    required this.view,
    required this.icon,
    required this.color,
  });

  final SmartView view;
  final IconData icon;
  final Color color;
}

class _DrawerNavTile extends StatelessWidget {
  const _DrawerNavTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected
            ? CyberNoirTheme.primaryViolet.withValues(alpha: 0.16)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 18,
                    color: selected ? CyberNoirTheme.primaryViolet : iconColor,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        color: CyberNoirTheme.textPrimary,
                      ),
                    ),
                  ),
                  if (count > 0)
                    Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: selected
                            ? CyberNoirTheme.primaryViolet
                            : CyberNoirTheme.textSecondary,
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

class _CustomListTile extends StatelessWidget {
  const _CustomListTile({
    required this.list,
    required this.dotColor,
    required this.selected,
    required this.onTap,
    required this.onDelete,
  });

  final TaskList list;
  final Color dotColor;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected
            ? CyberNoirTheme.primaryViolet.withValues(alpha: 0.16)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          onLongPress: onDelete,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Padding(
              padding: const EdgeInsets.only(left: 14, right: 2),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      list.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        color: CyberNoirTheme.textPrimary,
                      ),
                    ),
                  ),
                  if (list.activeCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 2),
                      child: Text(
                        '${list.activeCount}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: selected
                              ? CyberNoirTheme.primaryViolet
                              : CyberNoirTheme.textSecondary,
                        ),
                      ),
                    ),
                  IconButton(
                    onPressed: onDelete,
                    icon: const Icon(
                      LucideIcons.trash2,
                      size: 16,
                      color: CyberNoirTheme.textMuted,
                    ),
                    tooltip: 'Delete list',
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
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
