import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/mind_enums.dart';
import '../models/note_folder.dart';
import '../providers/mind_providers.dart';

/// Push-canvas side drawer matching `PlannerViewsDrawer` with Saber-style
/// unlimited nested study folders, smart views, and Light/Dark toggle.
class MindFoldersDrawer extends ConsumerWidget {
  const MindFoldersDrawer({super.key, required this.onClose});

  final VoidCallback onClose;

  Future<void> _promptCreateFolder(
    BuildContext context,
    WidgetRef ref, {
    String? parentFolderId,
    String? parentName,
  }) async {
    final c = FinanceColors.of(context);
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: c.bgPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          parentName != null ? 'Subfolder in "$parentName"' : 'New Study Folder',
          style: FinanceTypography.display(fontSize: 15.5, color: c.textPrimary),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            hintText: 'e.g. Semester 4, Calculus, Physics...',
          ),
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

    await ref.read(mindFoldersProvider.notifier).createFolder(
          name: name,
          parentFolderId: parentFolderId,
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final activeView = ref.watch(mindActiveViewProvider);
    final activeFolderId = ref.watch(mindSelectedFolderIdProvider);
    final folders = ref.watch(mindFoldersProvider).valueOrNull ?? const <NoteFolder>[];
    final counts = ref.watch(mindNotesProvider).valueOrNull?.counts ?? const MindCounts();
    final themeMode = ref.watch(financeThemeModeProvider);
    final isDark = themeMode == ThemeMode.dark;

    // Group folders by parentFolderId for recursive nested tree rendering
    final childrenByParent = <String?, List<NoteFolder>>{};
    for (final f in folders) {
      childrenByParent.putIfAbsent(f.parentFolderId, () => []).add(f);
    }

    return Container(
      color: c.canvasBg,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'MIND & STUDY',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.85,
                            color: c.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${counts.all} active notes · ${counts.study} canvases',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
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
                  for (final v in MindView.values)
                    _buildViewTile(
                      c: c,
                      view: v,
                      count: counts.countForView(v),
                      isActive: activeFolderId == null && activeView == v,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(mindSelectedFolderIdProvider.notifier).state = null;
                        ref.read(mindActiveViewProvider.notifier).state = v;
                        onClose();
                      },
                    ),

                  const SizedBox(height: 10),
                  Divider(height: 1, color: c.separator),
                  const SizedBox(height: 10),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'NESTED STUDY FOLDERS',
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
                                Icon(LucideIcons.folderPlus, size: 13, color: c.accent),
                                const SizedBox(width: 4),
                                Text(
                                  'Folder',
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

                  for (final root in childrenByParent[null] ?? const <NoteFolder>[])
                    _NestedFolderNode(
                      folder: root,
                      depth: 0,
                      childrenByParent: childrenByParent,
                      activeFolderId: activeFolderId,
                      c: c,
                      onSelect: (f) {
                        HapticFeedback.selectionClick();
                        ref.read(mindSelectedFolderIdProvider.notifier).state = f.id;
                        onClose();
                      },
                      onToggleCollapse: (f) =>
                          ref.read(mindFoldersProvider.notifier).toggleCollapse(f),
                      onAddSubfolder: (f) => _promptCreateFolder(
                        context,
                        ref,
                        parentFolderId: f.id,
                        parentName: f.name,
                      ),
                      onDelete: (f) =>
                          ref.read(mindFoldersProvider.notifier).deleteFolder(f.id),
                    ),

                  if ((childrenByParent[null] ?? const []).isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        'Create nested folders by subject or semester.',
                        style: TextStyle(fontSize: 12, color: c.textTertiary),
                      ),
                    ),

                  const SizedBox(height: 14),
                  Divider(height: 1, color: c.separator),
                  const SizedBox(height: 12),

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
                    onChanged: (m) =>
                        ref.read(financeThemeModeProvider.notifier).setMode(m),
                  ),
                ],
              ),
            ),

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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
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
                      Text(
                        'Back to LifeSolver Hub',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewTile({
    required FinanceColors c,
    required MindView view,
    required int count,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final icon = switch (view) {
      MindView.all => LucideIcons.layers,
      MindView.notes => LucideIcons.stickyNote,
      MindView.study => LucideIcons.penTool,
      MindView.flashcards => LucideIcons.sparkles,
      MindView.pinned => LucideIcons.pin,
      MindView.archived => LucideIcons.archive,
      MindView.trash => LucideIcons.trash2,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: TdPressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: isActive ? c.bgSecondary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive ? c.borderButton : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: isActive ? c.accent : c.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  view.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                    color: isActive ? c.textPrimary : c.textSecondary,
                  ),
                ),
              ),
              if (count > 0)
                Text(
                  '$count',
                  style: FinanceTypography.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isActive ? c.accent : c.textTertiary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NestedFolderNode extends StatelessWidget {
  const _NestedFolderNode({
    required this.folder,
    required this.depth,
    required this.childrenByParent,
    required this.activeFolderId,
    required this.c,
    required this.onSelect,
    required this.onToggleCollapse,
    required this.onAddSubfolder,
    required this.onDelete,
  });

  final NoteFolder folder;
  final int depth;
  final Map<String?, List<NoteFolder>> childrenByParent;
  final String? activeFolderId;
  final FinanceColors c;
  final ValueChanged<NoteFolder> onSelect;
  final ValueChanged<NoteFolder> onToggleCollapse;
  final ValueChanged<NoteFolder> onAddSubfolder;
  final ValueChanged<NoteFolder> onDelete;

  @override
  Widget build(BuildContext context) {
    final children = childrenByParent[folder.id] ?? const <NoteFolder>[];
    final isActive = activeFolderId == folder.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(left: depth * 14.0, bottom: 2),
          child: TdPressable(
            onTap: () => onSelect(folder),
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 7, 4, 7),
              decoration: BoxDecoration(
                color: isActive ? c.bgSecondary : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: isActive ? c.borderButton : Colors.transparent,
                ),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: children.isNotEmpty
                        ? () => onToggleCollapse(folder)
                        : null,
                    child: Icon(
                      children.isEmpty
                          ? LucideIcons.folder
                          : (folder.isCollapsed
                              ? LucideIcons.folder
                              : LucideIcons.folderOpen),
                      size: 15,
                      color: isActive ? c.accent : c.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      folder.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                        color: isActive ? c.textPrimary : c.textSecondary,
                      ),
                    ),
                  ),
                  if (folder.noteCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Text(
                        '${folder.noteCount}',
                        style: FinanceTypography.mono(
                          fontSize: 10.5,
                          color: c.textTertiary,
                        ),
                      ),
                    ),
                  GestureDetector(
                    onTap: () => onAddSubfolder(folder),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        LucideIcons.folderPlus,
                        size: 13,
                        color: c.textTertiary,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => onDelete(folder),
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
        ),
        if (!folder.isCollapsed)
          for (final child in children)
            _NestedFolderNode(
              folder: child,
              depth: depth + 1,
              childrenByParent: childrenByParent,
              activeFolderId: activeFolderId,
              c: c,
              onSelect: onSelect,
              onToggleCollapse: onToggleCollapse,
              onAddSubfolder: onAddSubfolder,
              onDelete: onDelete,
            ),
      ],
    );
  }
}
