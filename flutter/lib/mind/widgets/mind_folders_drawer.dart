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
import '../models/note_item.dart';
import '../providers/mind_providers.dart';
import '../services/mind_share_service.dart';

const Color _kExplorerActiveBlue = Color(0xFF1D63FF);

const List<String> _kFolderColorHexes = [
  '#8b5cf6',
  '#3b82f6',
  '#10b981',
  '#f59e0b',
  '#f43f5e',
  '#06b6d4',
];

Color _parseFolderColor(String raw, Color fallback) {
  final clean = raw.trim().replaceFirst('#', '');
  if (clean.length == 6) {
    final val = int.tryParse('FF$clean', radix: 16);
    if (val != null) return Color(val);
  } else if (clean.length == 8) {
    final val = int.tryParse(clean, radix: 16);
    if (val != null) return Color(val);
  }
  return fallback;
}

bool _isPdfNote(NoteItem note) {
  if (!note.isStudyCanvas) return false;
  final pdfName = note.canvasData?['sourcePdfName']?.toString().trim();
  return pdfName != null && pdfName.isNotEmpty;
}

/// Tree-Line File Explorer Sidebar & Mobile Push Drawer.
/// Renders "All Mind Items", compact smart views, searchable nested folder tree
/// with painted vertical guide lines, colored status dots, inline files/PDFs,
/// quick `+ Subfolder / Subject` and `+ Upload PDF` actions, and Light/Dark toggle.
class MindFoldersDrawer extends ConsumerStatefulWidget {
  const MindFoldersDrawer({
    super.key,
    required this.onClose,
    this.onOpenNote,
    this.onUploadPdfToFolder,
    this.onAddMcqToFolder,
    this.isEmbeddedSidebar = false,
    this.presetSubjects = const [],
    this.onCustomSubject,
  });

  final VoidCallback? onClose;
  final ValueChanged<NoteItem>? onOpenNote;
  final ValueChanged<NoteFolder>? onUploadPdfToFolder;
  final ValueChanged<NoteFolder>? onAddMcqToFolder;
  final bool isEmbeddedSidebar;
  final List<String> presetSubjects;
  final VoidCallback? onCustomSubject;

  @override
  ConsumerState<MindFoldersDrawer> createState() => _MindFoldersDrawerState();
}

class _MindFoldersDrawerState extends ConsumerState<MindFoldersDrawer> {
  final TextEditingController _filterCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _filterCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _promptCreateFolder(
    BuildContext context, {
    String? parentFolderId,
    String? parentName,
    String dialogTitle = 'New Study Folder',
    String hintText = 'e.g. University, Second Term, Calculus...',
  }) async {
    final capturedTheme = Theme.of(context);
    final c = FinanceColors.of(context);
    final ctrl = TextEditingController();
    String selectedColor = _kFolderColorHexes[
        parentFolderId == null ? 1 : 0];
    String? chosenParentId = parentFolderId;
    final allFolders =
        ref.read(mindFoldersProvider).valueOrNull ?? const <NoteFolder>[];

    final result = await showDialog<({String name, String color, String? parentId})>(
      context: context,
      builder: (dlgCtx) => Theme(
        data: capturedTheme,
        child: StatefulBuilder(
          builder: (sbCtx, setDlgState) => AlertDialog(
            backgroundColor: c.bgPrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: Text(
              parentName != null ? 'Subfolder in "$parentName"' : dialogTitle,
              style: FinanceTypography.display(
                fontSize: 15.5,
                color: c.textPrimary,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(hintText: hintText),
                ),
                if (parentFolderId == null && allFolders.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'PARENT FOLDER (OPTIONAL)',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                      color: c.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String?>(
                    initialValue: chosenParentId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Top-level (Root)'),
                      ),
                      for (final f in allFolders)
                        DropdownMenuItem<String?>(
                          value: f.id,
                          child: Text(
                            f.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (val) =>
                        setDlgState(() => chosenParentId = val),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'STATUS DOT COLOR',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: c.textTertiary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final hex in _kFolderColorHexes)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () =>
                              setDlgState(() => selectedColor = hex),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: _parseFolderColor(hex, c.accent),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selectedColor == hex
                                    ? Colors.white
                                    : Colors.transparent,
                                width: 2.2,
                              ),
                              boxShadow: selectedColor == hex
                                  ? [
                                      BoxShadow(
                                        color: _parseFolderColor(hex, c.accent)
                                            .withValues(alpha: 0.55),
                                        blurRadius: 8,
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dlgCtx).pop(),
                child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
              ),
              BoardButton(
                label: 'Create',
                height: 36,
                onPressed: () => Navigator.of(dlgCtx).pop((
                  name: ctrl.text.trim(),
                  color: selectedColor,
                  parentId: chosenParentId,
                )),
              ),
            ],
          ),
        ),
      ),
    );
    ctrl.dispose();
    if (result == null || result.name.isEmpty || !mounted) return;

    await ref.read(mindFoldersProvider.notifier).createFolder(
          name: result.name,
          parentFolderId: result.parentId,
          color: result.color,
        );
  }

  Future<void> _confirmDeleteFolder(
    BuildContext context,
    NoteFolder folder,
  ) async {
    final capturedTheme = Theme.of(context);
    final c = FinanceColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => Theme(
        data: capturedTheme,
        child: AlertDialog(
          backgroundColor: c.bgPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            'Delete "${folder.name}"?',
            style: FinanceTypography.display(
              fontSize: 15.5,
              color: c.textPrimary,
            ),
          ),
          content: Text(
            'Subfolders and notes inside will be moved up one level safely.',
            style: TextStyle(fontSize: 13, color: c.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(false),
              child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: c.rose),
              onPressed: () => Navigator.of(dlgCtx).pop(true),
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(mindFoldersProvider.notifier).deleteFolder(folder.id);
    }
  }

  bool _folderMatchesQuery(
    NoteFolder folder,
    String query,
    Map<String?, List<NoteFolder>> childrenByParent,
    Map<String, List<NoteItem>> notesByFolder,
  ) {
    if (query.isEmpty) return true;
    if (folder.name.toLowerCase().contains(query)) return true;
    final directNotes = notesByFolder[folder.id] ?? const <NoteItem>[];
    for (final n in directNotes) {
      if (_noteMatchesQuery(n, query)) return true;
    }
    final children = childrenByParent[folder.id] ?? const <NoteFolder>[];
    for (final child in children) {
      if (_folderMatchesQuery(child, query, childrenByParent, notesByFolder)) {
        return true;
      }
    }
    return false;
  }

  bool _noteMatchesQuery(NoteItem note, String query) {
    if (query.isEmpty) return true;
    if (note.title.toLowerCase().contains(query)) return true;
    if (note.studySubject != null &&
        note.studySubject!.toLowerCase().contains(query)) {
      return true;
    }
    final pdfName = note.canvasData?['sourcePdfName']?.toString().toLowerCase();
    if (pdfName != null && pdfName.contains(query)) return true;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final activeView = ref.watch(mindActiveViewProvider);
    final activeFolderId = ref.watch(mindSelectedFolderIdProvider);
    final activeNoteId = ref.watch(mindActiveNoteIdProvider);
    final selectedSubject = ref.watch(mindSelectedSubjectProvider);
    final folders =
        ref.watch(mindFoldersProvider).valueOrNull ?? const <NoteFolder>[];
    final bundle = ref.watch(mindNotesProvider).valueOrNull;
    final counts = bundle?.counts ?? const MindCounts();
    final treeNotes = ref.watch(mindTreeNotesProvider).valueOrNull ??
        (bundle?.notes ?? const <NoteItem>[]);
    final themeMode = ref.watch(financeThemeModeProvider);
    final isDark = c.isDark;

    final query = _filterCtrl.text.trim().toLowerCase();

    // Group folders by parentFolderId for recursive nested tree rendering
    final childrenByParent = <String?, List<NoteFolder>>{};
    for (final f in folders) {
      childrenByParent.putIfAbsent(f.parentFolderId, () => []).add(f);
    }

    // Group active non-trashed notes by folderId
    final notesByFolder = <String, List<NoteItem>>{};
    for (final n in treeNotes) {
      if (n.isTrashed || n.isArchived) continue;
      final fid = n.folderId;
      if (fid != null && fid.isNotEmpty) {
        notesByFolder.putIfAbsent(fid, () => []).add(n);
      }
    }

    final rootFolders = (childrenByParent[null] ?? const <NoteFolder>[])
        .where(
          (f) => _folderMatchesQuery(
            f,
            query,
            childrenByParent,
            notesByFolder,
          ),
        )
        .toList();

    final isAllActive = activeFolderId == null &&
        activeNoteId == null &&
        activeView == MindView.all;

    final sidebarBg = isDark
        ? (widget.isEmbeddedSidebar
            ? const Color(0xFF0A0D14)
            : const Color(0xFF0B0E17))
        : c.canvasBg;

    return Container(
      decoration: BoxDecoration(
        color: sidebarBg,
        border: widget.isEmbeddedSidebar
            ? Border(
                right: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : c.separator,
                ),
              )
            : null,
      ),
      child: SafeArea(
        right: !widget.isEmbeddedSidebar,
        child: Column(
          children: [
            // ── Explorer Header ─────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: _kExplorerActiveBlue.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _kExplorerActiveBlue.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Icon(
                      LucideIcons.brain,
                      size: 15,
                      color: Color(0xFF60A5FA),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'MIND EXPLORER',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                            color: isDark
                                ? const Color(0xFFE2E8F0)
                                : c.textPrimary,
                          ),
                        ),
                        Text(
                          '${counts.all} items · ${counts.study} canvases',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFF60A5FA)
                                : c.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!widget.isEmbeddedSidebar && widget.onClose != null)
                    TdPressable(
                      onTap: widget.onClose!,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : c.bgSecondary,
                        ),
                        child: Icon(
                          LucideIcons.x,
                          size: 14,
                          color: isDark ? Colors.white : c.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // ── Search / Filter Input ───────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : c.bgPrimary,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.10)
                        : c.borderButton,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.search,
                      size: 13.5,
                      color: isDark
                          ? const Color(0xFF94A3B8)
                          : c.textTertiary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: TextField(
                        controller: _filterCtrl,
                        onChanged: (_) => setState(() {}),
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white : c.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Jump or filter folders/files...',
                          hintStyle: TextStyle(
                            fontSize: 11.5,
                            color: isDark
                                ? const Color(0xFF64748B)
                                : c.textTertiary,
                          ),
                          isDense: true,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                    if (_filterCtrl.text.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          _filterCtrl.clear();
                          setState(() {});
                        },
                        child: Icon(
                          LucideIcons.x,
                          size: 13,
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : c.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),
            ),

            Expanded(
              child: Scrollbar(
                controller: _scrollCtrl,
                thumbVisibility: false,
                child: ListView(
                  controller: _scrollCtrl,
                  primary: false,
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(10, 2, 10, 14),
                  children: [
                  // ── All Mind Items Hero Pill (#1D63FF active) ─────
                  TdPressable(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(mindSelectedFolderIdProvider.notifier).state =
                          null;
                      ref.read(mindActiveNoteIdProvider.notifier).state = null;
                      ref.read(mindActiveViewProvider.notifier).state =
                          MindView.all;
                      ref.read(mindSelectedNoteIdsProvider.notifier).state =
                          <String>{};
                      if (!widget.isEmbeddedSidebar) widget.onClose?.call();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: isAllActive
                            ? _kExplorerActiveBlue
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.04)
                                : c.bgSecondary),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isAllActive
                              ? _kExplorerActiveBlue
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : c.borderButton),
                        ),
                        boxShadow: isAllActive
                            ? [
                                BoxShadow(
                                  color: _kExplorerActiveBlue.withValues(
                                    alpha: 0.34,
                                  ),
                                  blurRadius: 12,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.layers,
                            size: 15,
                            color: isAllActive
                                ? Colors.white
                                : (isDark
                                    ? const Color(0xFF93C5FD)
                                    : c.accent),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'All Mind Items',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: isAllActive
                                    ? Colors.white
                                    : (isDark
                                        ? Colors.white
                                        : c.textPrimary),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isAllActive
                                  ? Colors.white.withValues(alpha: 0.22)
                                  : (isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : c.bgTertiary),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${counts.all}',
                              style: FinanceTypography.mono(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: isAllActive
                                    ? Colors.white
                                    : (isDark
                                        ? const Color(0xFFCBD5E1)
                                        : c.textSecondary),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  // ── Compact Smart Views Grid ──────────────────────
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (final v in MindView.values)
                        if (v != MindView.all)
                          _buildSmartViewChip(
                            c: c,
                            isDark: isDark,
                            view: v,
                            count: counts.countForView(v),
                            isActive: activeFolderId == null &&
                                activeNoteId == null &&
                                activeView == v,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ref
                                  .read(mindSelectedFolderIdProvider.notifier)
                                  .state = null;
                              ref
                                  .read(mindActiveNoteIdProvider.notifier)
                                  .state = null;
                              ref.read(mindActiveViewProvider.notifier).state =
                                  v;
                              ref
                                  .read(mindSelectedNoteIdsProvider.notifier)
                                  .state = <String>{};
                              if (!widget.isEmbeddedSidebar) {
                                widget.onClose?.call();
                              }
                            },
                          ),
                    ],
                  ),

                  // ── Study Subject Presets + Add Subject ───────────
                  if (widget.presetSubjects.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Divider(
                      height: 1,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : c.separator,
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'SUBJECTS',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: isDark
                                  ? const Color(0xFF94A3B8)
                                  : c.textTertiary,
                            ),
                          ),
                        ),
                        TdPressable(
                          onTap: () => _promptCreateFolder(
                            context,
                            dialogTitle: 'Add Subject Category',
                            hintText: 'e.g. Calculus, Physics, Anatomy...',
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: c.emerald.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: c.emerald.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.plus,
                                  size: 11,
                                  color: c.emerald,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  'Add Subject',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.emerald,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        for (final s in widget.presetSubjects)
                          _subjectPill(
                            c: c,
                            isDark: isDark,
                            label: s,
                            isActive: selectedSubject == s &&
                                activeView == MindView.study,
                            onTap: () {
                              ref
                                  .read(mindSelectedSubjectProvider.notifier)
                                  .state = s;
                              ref
                                  .read(mindSelectedFolderIdProvider.notifier)
                                  .state = null;
                              ref
                                  .read(mindActiveNoteIdProvider.notifier)
                                  .state = null;
                              ref.read(mindActiveViewProvider.notifier).state =
                                  MindView.study;
                              if (!widget.isEmbeddedSidebar) {
                                widget.onClose?.call();
                              }
                            },
                          ),
                        if (widget.onCustomSubject != null)
                          _subjectPill(
                            c: c,
                            isDark: isDark,
                            label: 'Filter...',
                            isActive: selectedSubject != null &&
                                !widget.presetSubjects.contains(selectedSubject),
                            onTap: () {
                              ref
                                  .read(mindSelectedFolderIdProvider.notifier)
                                  .state = null;
                              ref.read(mindActiveViewProvider.notifier).state =
                                  MindView.study;
                              widget.onCustomSubject!();
                            },
                          ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 11),
                  Divider(
                    height: 1,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : c.separator,
                  ),
                  const SizedBox(height: 10),

                  // ── Nested Folder Tree Header ─────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'FOLDERS & FILES',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.75,
                              color: isDark
                                  ? const Color(0xFF94A3B8)
                                  : c.textTertiary,
                            ),
                          ),
                        ),
                        TdPressable(
                          onTap: () => _promptCreateFolder(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _kExplorerActiveBlue.withValues(
                                alpha: 0.16,
                              ),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _kExplorerActiveBlue.withValues(
                                  alpha: 0.38,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.folderPlus,
                                  size: 12.5,
                                  color: isDark
                                      ? const Color(0xFF60A5FA)
                                      : _kExplorerActiveBlue,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Folder',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? const Color(0xFF93C5FD)
                                        : _kExplorerActiveBlue,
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

                  for (final root in rootFolders)
                    _TreeFolderNode(
                      folder: root,
                      childrenByParent: childrenByParent,
                      notesByFolder: notesByFolder,
                      activeFolderId: activeFolderId,
                      activeNoteId: activeNoteId,
                      searchQuery: query,
                      c: c,
                      isDark: isDark,
                      folderMatchesQuery: _folderMatchesQuery,
                      noteMatchesQuery: _noteMatchesQuery,
                      onSelectFolder: (f) {
                        HapticFeedback.selectionClick();
                        ref.read(mindActiveNoteIdProvider.notifier).state =
                            null;
                        ref.read(mindSelectedFolderIdProvider.notifier).state =
                            f.id;
                        if (!widget.isEmbeddedSidebar) widget.onClose?.call();
                      },
                      onSelectNote: (n) {
                        HapticFeedback.selectionClick();
                        ref.read(mindActiveNoteIdProvider.notifier).state =
                            n.id;
                        if (n.folderId != null) {
                          ref
                              .read(mindSelectedFolderIdProvider.notifier)
                              .state = n.folderId;
                        }
                        if (!widget.isEmbeddedSidebar) widget.onClose?.call();
                        widget.onOpenNote?.call(n);
                      },
                      onToggleCollapse: (f) => ref
                          .read(mindFoldersProvider.notifier)
                          .toggleCollapse(f),
                      onAddSubfolder: (f) => _promptCreateFolder(
                        context,
                        parentFolderId: f.id,
                        parentName: f.name,
                      ),
                      onUploadPdf: widget.onUploadPdfToFolder == null
                          ? null
                          : (f) {
                              if (!widget.isEmbeddedSidebar) {
                                widget.onClose?.call();
                              }
                              widget.onUploadPdfToFolder!(f);
                            },
                      onAddMcq: widget.onAddMcqToFolder == null
                          ? null
                          : (f) {
                              if (!widget.isEmbeddedSidebar) {
                                widget.onClose?.call();
                              }
                              widget.onAddMcqToFolder!(f);
                            },
                      onDeleteFolder: (f) => _confirmDeleteFolder(context, f),
                      onShareFolder: (f) async {
                        final ok = await MindShareService.shareFolder(
                          folder: f,
                          allFolders: folders,
                          allNotes: treeNotes,
                        );
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            const SnackBar(
                              content: Text('Could not share folder on this device.'),
                            ),
                          );
                        }
                      },
                      onShareNote: (n) async {
                        final ok = await MindShareService.shareNote(n);
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            const SnackBar(
                              content: Text('Could not share file on this device.'),
                            ),
                          );
                        }
                      },
                    ),

                  if (rootFolders.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      child: Text(
                        query.isNotEmpty
                            ? 'No folders or files match "$query".'
                            : 'Create nested folders (e.g. University -> Second Term -> Calculus).',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : c.textTertiary,
                        ),
                      ),
                    ),

                  if (!widget.isEmbeddedSidebar) ...[
                    const SizedBox(height: 14),
                    Divider(
                      height: 1,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : c.separator,
                    ),
                    const SizedBox(height: 10),

                    Text(
                      'APPEARANCE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : c.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 7),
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
                ],
                ),
              ),
            ),

            if (!widget.isEmbeddedSidebar) ...[
              Divider(
                height: 1,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : c.separator,
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: TdPressable(
                  onTap: () {
                    widget.onClose?.call();
                    context.go('/home');
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : c.bgSecondary,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.10)
                            : c.borderButton,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isDark ? LucideIcons.layoutGrid : LucideIcons.arrowLeft,
                          size: 14,
                          color: isDark ? Colors.white : c.textPrimary,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            'Back to LifeSolver Hub',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : c.textPrimary,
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

  Widget _subjectPill({
    required FinanceColors c,
    required bool isDark,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return TdPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4.5),
        decoration: BoxDecoration(
          color: isActive
              ? _kExplorerActiveBlue
              : (isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : c.bgPrimary),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isActive
                ? _kExplorerActiveBlue
                : (isDark
                    ? Colors.white.withValues(alpha: 0.10)
                    : c.borderButton),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
            color: isActive
                ? Colors.white
                : (isDark ? const Color(0xFFE2E8F0) : c.textSecondary),
          ),
        ),
      ),
    );
  }

  Widget _buildSmartViewChip({
    required FinanceColors c,
    required bool isDark,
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
      MindView.mcq => LucideIcons.listChecks,
      MindView.important => LucideIcons.bookmarkCheck,
      MindView.pinned => LucideIcons.pin,
      MindView.archived => LucideIcons.archive,
      MindView.trash => LucideIcons.trash2,
    };

    return TdPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 5.5),
        decoration: BoxDecoration(
          color: isActive
              ? _kExplorerActiveBlue
              : (isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : c.bgSecondary),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isActive
                ? _kExplorerActiveBlue
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : c.borderButton),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 12.5,
              color: isActive
                  ? Colors.white
                  : (isDark ? const Color(0xFF94A3B8) : c.textSecondary),
            ),
            const SizedBox(width: 5),
            Text(
              view.label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive
                    ? Colors.white
                    : (isDark ? const Color(0xFFE2E8F0) : c.textSecondary),
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 4),
              Text(
                '$count',
                style: FinanceTypography.mono(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: isActive
                      ? Colors.white.withValues(alpha: 0.85)
                      : (isDark ? const Color(0xFF60A5FA) : c.textTertiary),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TreeFolderNode extends StatelessWidget {
  const _TreeFolderNode({
    required this.folder,
    required this.childrenByParent,
    required this.notesByFolder,
    required this.activeFolderId,
    required this.activeNoteId,
    required this.searchQuery,
    required this.c,
    required this.isDark,
    required this.folderMatchesQuery,
    required this.noteMatchesQuery,
    required this.onSelectFolder,
    required this.onSelectNote,
    required this.onToggleCollapse,
    required this.onAddSubfolder,
    this.onUploadPdf,
    this.onAddMcq,
    required this.onDeleteFolder,
    this.onShareFolder,
    this.onShareNote,
  });

  final NoteFolder folder;
  final Map<String?, List<NoteFolder>> childrenByParent;
  final Map<String, List<NoteItem>> notesByFolder;
  final String? activeFolderId;
  final String? activeNoteId;
  final String searchQuery;
  final FinanceColors c;
  final bool isDark;
  final bool Function(
    NoteFolder,
    String,
    Map<String?, List<NoteFolder>>,
    Map<String, List<NoteItem>>,
  ) folderMatchesQuery;
  final bool Function(NoteItem, String) noteMatchesQuery;
  final ValueChanged<NoteFolder> onSelectFolder;
  final ValueChanged<NoteItem> onSelectNote;
  final ValueChanged<NoteFolder> onToggleCollapse;
  final ValueChanged<NoteFolder> onAddSubfolder;
  final ValueChanged<NoteFolder>? onUploadPdf;
  final ValueChanged<NoteFolder>? onAddMcq;
  final ValueChanged<NoteFolder> onDeleteFolder;
  final ValueChanged<NoteFolder>? onShareFolder;
  final ValueChanged<NoteItem>? onShareNote;

  @override
  Widget build(BuildContext context) {
    final allChildFolders = childrenByParent[folder.id] ?? const <NoteFolder>[];
    final childFolders = searchQuery.isEmpty
        ? allChildFolders
        : allChildFolders
            .where(
              (f) => folderMatchesQuery(
                f,
                searchQuery,
                childrenByParent,
                notesByFolder,
              ),
            )
            .toList();

    final allDirectNotes = notesByFolder[folder.id] ?? const <NoteItem>[];
    final directNotes = searchQuery.isEmpty
        ? allDirectNotes
        : allDirectNotes
            .where((n) => noteMatchesQuery(n, searchQuery))
            .toList();

    final hasChildren = childFolders.isNotEmpty || directNotes.isNotEmpty;
    final isExpanded = searchQuery.isNotEmpty || !folder.isCollapsed;
    final isActive = activeFolderId == folder.id && activeNoteId == null;
    final statusDotColor = _parseFolderColor(folder.color, c.accent);
    final displayCount = allDirectNotes.isNotEmpty
        ? allDirectNotes.length
        : folder.noteCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: GestureDetector(
            onLongPress: () => onDeleteFolder(folder),
            child: TdPressable(
              onTap: () => onSelectFolder(folder),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding: const EdgeInsets.fromLTRB(6, 7.5, 4, 7.5),
                decoration: BoxDecoration(
                  color: isActive ? _kExplorerActiveBlue : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: isActive
                      ? [
                          BoxShadow(
                            color: _kExplorerActiveBlue.withValues(alpha: 0.28),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  children: [
                    // Expand/collapse chevron
                    GestureDetector(
                      onTap: () => onToggleCollapse(folder),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          isExpanded
                              ? LucideIcons.chevronDown
                              : LucideIcons.chevronRight,
                          size: 15,
                          color: isActive
                              ? Colors.white
                              : (hasChildren
                                  ? (isDark
                                      ? const Color(0xFF94A3B8)
                                      : c.textSecondary)
                                  : (isDark
                                      ? const Color(0xFF475569)
                                      : c.textTertiary)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    // Colored status dot (●)
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: isActive ? Colors.white : statusDotColor,
                        shape: BoxShape.circle,
                        boxShadow: isActive
                            ? null
                            : [
                                BoxShadow(
                                  color: statusDotColor.withValues(alpha: 0.45),
                                  blurRadius: 4,
                                ),
                              ],
                      ),
                    ),
                    const SizedBox(width: 7),
                    // Folder icon
                    Icon(
                      isExpanded && hasChildren
                          ? LucideIcons.folderOpen
                          : LucideIcons.folder,
                      size: 17.5,
                      color: isActive
                          ? Colors.white
                          : (isDark
                              ? const Color(0xFFCBD5E1)
                              : c.textSecondary),
                    ),
                    const SizedBox(width: 7),
                    // Folder label
                    Expanded(
                      child: Text(
                        folder.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              isActive ? FontWeight.w700 : FontWeight.w600,
                          color: isActive
                              ? Colors.white
                              : (isDark ? Colors.white : c.textPrimary),
                        ),
                      ),
                    ),
                    if (folder.mcqCount > 0)
                      Container(
                        margin: const EdgeInsets.only(right: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5.5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: isActive
                              ? Colors.white.withValues(alpha: 0.22)
                              : c.indigo.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${folder.mcqCount}Q',
                          style: FinanceTypography.mono(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: isActive ? Colors.white : c.indigo,
                          ),
                        ),
                      ),
                    if (displayCount > 0)
                      Container(
                        margin: const EdgeInsets.only(right: 2),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: isActive
                              ? Colors.white.withValues(alpha: 0.22)
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : c.bgTertiary),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$displayCount',
                          style: FinanceTypography.mono(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: isActive
                                ? Colors.white
                                : (isDark
                                    ? const Color(0xFFCBD5E1)
                                    : c.textSecondary),
                          ),
                        ),
                      ),
                    PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      tooltip: 'Folder actions',
                      color: isDark ? const Color(0xFF121826) : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: c.borderButton),
                      ),
                      icon: Icon(
                        LucideIcons.ellipsisVertical,
                        size: 15,
                        color: isActive
                            ? Colors.white.withValues(alpha: 0.9)
                            : (isDark
                                ? const Color(0xFF94A3B8)
                                : c.textTertiary),
                      ),
                      onSelected: (action) {
                        if (action == 'subfolder') {
                          onAddSubfolder(folder);
                        } else if (action == 'pdf') {
                          onUploadPdf?.call(folder);
                        } else if (action == 'mcq') {
                          onAddMcq?.call(folder);
                        } else if (action == 'share') {
                          onShareFolder?.call(folder);
                        } else if (action == 'delete') {
                          onDeleteFolder(folder);
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'subfolder',
                          child: Row(
                            children: [
                              Icon(LucideIcons.folderPlus, size: 14),
                              SizedBox(width: 8),
                              Text('New Subfolder', style: TextStyle(fontSize: 13)),
                            ],
                          ),
                        ),
                        if (onUploadPdf != null)
                          const PopupMenuItem(
                            value: 'pdf',
                            child: Row(
                              children: [
                                Icon(LucideIcons.fileUp, size: 14),
                                SizedBox(width: 8),
                                Text('Import Files (Any)', style: TextStyle(fontSize: 13)),
                              ],
                            ),
                          ),
                        if (onAddMcq != null)
                          const PopupMenuItem(
                            value: 'mcq',
                            child: Row(
                              children: [
                                Icon(LucideIcons.checkCircle2, size: 14),
                                SizedBox(width: 8),
                                Text('Add MCQ Here', style: TextStyle(fontSize: 13)),
                              ],
                            ),
                          ),
                        if (onShareFolder != null)
                          const PopupMenuItem(
                            value: 'share',
                            child: Row(
                              children: [
                                Icon(LucideIcons.share2, size: 14),
                                SizedBox(width: 8),
                                Text('Share Folder', style: TextStyle(fontSize: 13)),
                              ],
                            ),
                          ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(LucideIcons.trash2, size: 14, color: c.rose),
                              const SizedBox(width: 8),
                              Text(
                                'Delete Folder',
                                style: TextStyle(fontSize: 13, color: c.rose),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Expanded children (subfolders + files) connected by vertical 1px guide line
        if (isExpanded && hasChildren)
          Container(
            margin: const EdgeInsets.only(left: 11, bottom: 3),
            padding: const EdgeInsets.only(left: 8),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.14)
                      : c.separator,
                  width: 1.2,
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final child in childFolders)
                  _TreeFolderNode(
                    folder: child,
                    childrenByParent: childrenByParent,
                    notesByFolder: notesByFolder,
                    activeFolderId: activeFolderId,
                    activeNoteId: activeNoteId,
                    searchQuery: searchQuery,
                    c: c,
                    isDark: isDark,
                    folderMatchesQuery: folderMatchesQuery,
                    noteMatchesQuery: noteMatchesQuery,
                    onSelectFolder: onSelectFolder,
                    onSelectNote: onSelectNote,
                    onToggleCollapse: onToggleCollapse,
                    onAddSubfolder: onAddSubfolder,
                    onUploadPdf: onUploadPdf,
                    onAddMcq: onAddMcq,
                    onDeleteFolder: onDeleteFolder,
                    onShareFolder: onShareFolder,
                    onShareNote: onShareNote,
                  ),
                for (final note in directNotes)
                  _TreeFileRow(
                    note: note,
                    isActive: activeNoteId == note.id,
                    c: c,
                    isDark: isDark,
                    onTap: () => onSelectNote(note),
                    onShare: onShareNote == null ? null : () => onShareNote!(note),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TreeFileRow extends StatelessWidget {
  const _TreeFileRow({
    required this.note,
    required this.isActive,
    required this.c,
    required this.isDark,
    required this.onTap,
    this.onShare,
  });

  final NoteItem note;
  final bool isActive;
  final FinanceColors c;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final isPdf = _isPdfNote(note);
    final isStudy = note.isStudyCanvas;
    final isChecklist = note.noteType == NoteType.checklist;

    final IconData icon;
    final Color iconColor;
    if (isPdf) {
      icon = LucideIcons.fileText;
      iconColor = const Color(0xFFF43F5E);
    } else if (isStudy) {
      icon = LucideIcons.penTool;
      iconColor = const Color(0xFFA78BFA);
    } else if (isChecklist) {
      icon = LucideIcons.checkSquare;
      iconColor = const Color(0xFF34D399);
    } else {
      icon = LucideIcons.file;
      iconColor = const Color(0xFF38BDF8);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: TdPressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
          decoration: BoxDecoration(
            color: isActive ? _kExplorerActiveBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: _kExplorerActiveBlue.withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: isActive ? Colors.white : iconColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  note.title.trim().isEmpty ? 'Untitled' : note.title.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    color: isActive
                        ? Colors.white
                        : (isDark ? const Color(0xFFE2E8F0) : c.textPrimary),
                  ),
                ),
              ),
              if (isPdf)
                Container(
                  margin: const EdgeInsets.only(left: 5),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5.5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? Colors.white.withValues(alpha: 0.22)
                        : const Color(0xFFF43F5E).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: isActive
                          ? Colors.white.withValues(alpha: 0.4)
                          : const Color(0xFFF43F5E).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    'PDF',
                    style: FinanceTypography.mono(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: isActive
                          ? Colors.white
                          : const Color(0xFFFDA4AF),
                    ),
                  ),
                ),
              if (onShare != null)
                Tooltip(
                  message: 'Share file',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onShare,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6, right: 2, top: 2, bottom: 2),
                      child: Icon(
                        LucideIcons.share2,
                        size: 13.5,
                        color: isActive
                            ? Colors.white.withValues(alpha: 0.9)
                            : (isDark
                                ? const Color(0xFF94A3B8)
                                : c.textTertiary),
                      ),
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
