part of '../mind_folders_drawer.dart';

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

