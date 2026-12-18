import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/mind_enums.dart';
import '../models/note_folder.dart';
import '../models/note_item.dart';
import '../providers/mind_providers.dart';
import '../widgets/flashcards_view.dart';
import '../widgets/mind_action_dock.dart';
import '../widgets/mind_bottom_nav_dock.dart';
import '../widgets/mind_folders_drawer.dart';
import '../widgets/mind_top_nav.dart';
import '../widgets/note_masonry_card.dart';
import 'keep_note_editor_screen.dart';
import 'study_canvas_screen.dart';

/// Main Mind & Study Studio Screen combining Google Keep quick notes/checklists,
/// Saber-inspired multi-page handwriting study canvases, nested folders, and SM-2 flashcards.
class MindScreen extends ConsumerStatefulWidget {
  const MindScreen({super.key});

  @override
  ConsumerState<MindScreen> createState() => _MindScreenState();
}

class _MindScreenState extends ConsumerState<MindScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _searchDebounce;
  bool _isSearchOpen = false;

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
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    _menuCtrl.dispose();
    super.dispose();
  }

  void _openMenu() {
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    _menuCtrl.forward();
  }

  void _closeMenu() => _menuCtrl.reverse();

  void _openSearch() {
    HapticFeedback.selectionClick();
    setState(() => _isSearchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  void _closeSearch() {
    _searchDebounce?.cancel();
    _searchCtrl.clear();
    _searchFocusNode.unfocus();
    ref.read(mindSearchQueryProvider.notifier).state = '';
    setState(() => _isSearchOpen = false);
  }

  void _onSearchChanged(String val) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 220), () {
      if (mounted) {
        ref.read(mindSearchQueryProvider.notifier).state = val.trim();
      }
    });
    setState(() {});
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      ref.read(mindNotesProvider.notifier).refresh(),
      ref.read(mindFoldersProvider.notifier).refresh(),
      ref.read(mindFlashcardsProvider.notifier).refresh(),
    ]);
  }

  Future<void> _openNote(NoteItem note) async {
    final selectedIds = ref.read(mindSelectedNoteIdsProvider);
    if (selectedIds.isNotEmpty) {
      _toggleSelectNote(note.id);
      return;
    }
    if (note.isStudyCanvas) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => StudyCanvasScreen(initialNote: note),
        ),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => KeepNoteEditorScreen(initialNote: note),
        ),
      );
    }
  }

  void _toggleSelectNote(String id) {
    HapticFeedback.selectionClick();
    final cur = Set<String>.from(ref.read(mindSelectedNoteIdsProvider));
    if (cur.contains(id)) {
      cur.remove(id);
    } else {
      cur.add(id);
    }
    ref.read(mindSelectedNoteIdsProvider.notifier).state = cur;
  }

  Future<void> _createQuickNote({bool checklist = false}) async {
    final created = await ref.read(mindNotesProvider.notifier).createNote(
          title: '',
          noteType: checklist ? NoteType.checklist : NoteType.note,
          checklist: checklist
              ? [
                  ChecklistItem(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    text: '',
                  ),
                ]
              : null,
        );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KeepNoteEditorScreen(initialNote: created),
      ),
    );
  }

  Future<void> _promptNewStudyCanvas() async {
    final c = FinanceColors.of(context);
    final titleCtrl = TextEditingController();
    final subjectCtrl = TextEditingController();
    PaperPattern selectedPattern = PaperPattern.cornell;

    final confirmed = await FinanceModalSheet.show<bool>(
      context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (_, setSheetState) => FinanceModalSheet(
          title: 'New Study Notebook',
          titleLeading: Icon(LucideIcons.penTool, size: 18, color: c.accent),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Notebook title (e.g. Calculus Ch. 4)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: subjectCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  hintText: 'Subject / Course (optional)',
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'PAPER TEMPLATE',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: c.textTertiary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: PaperPattern.values.map((pattern) {
                  final active = selectedPattern == pattern;
                  return TdPressable(
                    onTap: () => setSheetState(() => selectedPattern = pattern),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: active ? c.accentSoft : c.bgSecondary,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: active ? c.accent : c.borderButton,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            pattern.icon,
                            size: 13,
                            color: active ? c.accent : c.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            pattern.label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: active ? c.accent : c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => Navigator.of(sheetCtx).pop(true),
                  icon: const Icon(LucideIcons.sparkles, size: 16),
                  label: const Text('Open Study Canvas'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final title = titleCtrl.text.trim();
    final subject = subjectCtrl.text.trim();
    titleCtrl.dispose();
    subjectCtrl.dispose();

    if (confirmed != true || !mounted) return;

    final created = await ref.read(mindNotesProvider.notifier).createNote(
          title: title.isEmpty ? 'Untitled Study Notebook' : title,
          noteType: NoteType.studyCanvas,
          paperPattern: selectedPattern,
          studySubject: subject.isEmpty ? null : subject,
          color: MindNoteColor.violet,
        );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudyCanvasScreen(initialNote: created),
      ),
    );
  }

  Future<void> _runBatch(String action) async {
    final ids = ref.read(mindSelectedNoteIdsProvider).toList();
    if (ids.isEmpty) return;
    await ref.read(mindNotesProvider.notifier).batchNotes(
          noteIds: ids,
          action: action,
        );
    ref.read(mindSelectedNoteIdsProvider.notifier).state = <String>{};
  }

  NoteFolder? _findFolder(List<NoteFolder> folders, String? id) {
    if (id == null) return null;
    for (final f in folders) {
      if (f.id == id) return f;
    }
    return null;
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

    final activeView = ref.watch(mindActiveViewProvider);
    final selectedFolderId = ref.watch(mindSelectedFolderIdProvider);
    final layoutMode = ref.watch(mindLayoutModeProvider);
    final selectedIds = ref.watch(mindSelectedNoteIdsProvider);
    final smartInvert = ref.watch(mindSmartInvertProvider);
    final notesAsync = ref.watch(mindNotesProvider);
    final folders = ref.watch(mindFoldersProvider).valueOrNull ?? const <NoteFolder>[];

    final bundle = notesAsync.valueOrNull;
    final notes = bundle?.notes ?? const <NoteItem>[];
    final counts = bundle?.counts ?? const MindCounts();
    final activeFolder = _findFolder(folders, selectedFolderId);
    final isTrashView = selectedFolderId == null && activeView == MindView.trash;

    final mq = MediaQuery.of(context);
    final drawerWidth = math.min(mq.size.width * 0.82, 330.0);
    final bottomSafe = mq.padding.bottom;
    final viewInsetBottom = mq.viewInsets.bottom;
    const bottomNavHeight = 58.0;
    final floatingBottomOffset = bottomSafe > 0 ? bottomSafe + 4.0 : 10.0;
    final actionDockBottom = _isSearchOpen && viewInsetBottom > 0
        ? viewInsetBottom + 10.0
        : bottomNavHeight + floatingBottomOffset + 10.0;
    final bottomClearance = bottomNavHeight + floatingBottomOffset + 78.0;

    final recentStudy = notes
        .where((n) => n.isStudyCanvas && !n.isTrashed && !n.isArchived)
        .take(5)
        .toList();

    final pinnedNotes = notes.where((n) => n.isPinned).toList();
    final otherNotes = notes.where((n) => !n.isPinned).toList();

    final canvasBody = Stack(
      children: [
        SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                child: MindTopNav(
                  activeView: activeView,
                  selectedFolderId: selectedFolderId,
                  selectedFolderName: activeFolder?.name,
                  counts: counts,
                  onSelectView: (v) {
                    ref.read(mindSelectedFolderIdProvider.notifier).state = null;
                    ref.read(mindActiveViewProvider.notifier).state = v;
                    ref.read(mindSelectedNoteIdsProvider.notifier).state = <String>{};
                  },
                  onClearFolder: () {
                    ref.read(mindSelectedFolderIdProvider.notifier).state = null;
                  },
                ),
              ),
              Expanded(
                child: activeView == MindView.flashcards &&
                        selectedFolderId == null
                    ? FlashcardsView(bottomClearance: bottomClearance)
                    : RefreshIndicator(
                        color: c.accent,
                        backgroundColor: c.bgSecondary,
                        onRefresh: _refreshAll,
                        child: notesAsync.when(
                          loading: () => Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: c.accent,
                            ),
                          ),
                          error: (err, _) => ListView(
                            padding: const EdgeInsets.all(24),
                            children: [
                              FinanceGlassCard(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  children: [
                                    Icon(
                                      LucideIcons.wifiOff,
                                      size: 28,
                                      color: c.rose,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Could not sync Mind notes',
                                      style: FinanceTypography.display(
                                        fontSize: 16,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '$err',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: c.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    FilledButton(
                                      onPressed: _refreshAll,
                                      child: const Text('Retry'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          data: (_) {
                            if (notes.isEmpty) {
                              return ListView(
                                padding: EdgeInsets.fromLTRB(
                                  20,
                                  40,
                                  20,
                                  bottomClearance,
                                ),
                                children: [
                                  FinanceGlassCard(
                                    borderRadius: 22,
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                      children: [
                                        Icon(
                                          LucideIcons.brain,
                                          size: 34,
                                          color: c.accent,
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          isTrashView
                                              ? 'Trash is empty'
                                              : 'Your Mind Studio is ready',
                                          style: FinanceTypography.display(
                                            fontSize: 17,
                                            color: c.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          isTrashView
                                              ? 'Deleted notes will appear here.'
                                              : 'Capture quick Google Keep-style notes or open a multi-page Cornell Study Canvas.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: c.textSecondary,
                                          ),
                                        ),
                                        if (!isTrashView) ...[
                                          const SizedBox(height: 16),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              OutlinedButton.icon(
                                                onPressed: () =>
                                                    _createQuickNote(),
                                                icon: const Icon(
                                                  LucideIcons.stickyNote,
                                                  size: 15,
                                                ),
                                                label: const Text('Quick Note'),
                                              ),
                                              const SizedBox(width: 10),
                                              FilledButton.icon(
                                                onPressed: _promptNewStudyCanvas,
                                                icon: const Icon(
                                                  LucideIcons.penTool,
                                                  size: 15,
                                                ),
                                                label: const Text('Study Canvas'),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            }

                            return CustomScrollView(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              slivers: [
                                // Recent Study Notebooks Strip (Saber signature)
                                if (recentStudy.isNotEmpty &&
                                    activeView == MindView.all &&
                                    selectedFolderId == null) ...[
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        14,
                                        6,
                                        14,
                                        6,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'RECENT STUDY NOTEBOOKS',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.85,
                                              color: c.textTertiary,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          SizedBox(
                                            height: 54,
                                            child: ListView.separated(
                                              scrollDirection: Axis.horizontal,
                                              itemCount: recentStudy.length,
                                              separatorBuilder: (_, __) =>
                                                  const SizedBox(width: 8),
                                              itemBuilder: (_, idx) {
                                                final n = recentStudy[idx];
                                                return TdPressable(
                                                  onTap: () => _openNote(n),
                                                  child: FinanceGlassPill(
                                                    borderRadius: 14,
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 12,
                                                      vertical: 8,
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          LucideIcons.penTool,
                                                          size: 14,
                                                          color: c.accent,
                                                        ),
                                                        const SizedBox(width: 8),
                                                        Column(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Text(
                                                              n.title.isEmpty
                                                                  ? 'Notebook'
                                                                  : n.title,
                                                              style: TextStyle(
                                                                fontSize: 12.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: c
                                                                    .textPrimary,
                                                              ),
                                                            ),
                                                            Text(
                                                              '${n.paperPattern.label} · ${n.pageCount}p',
                                                              style: TextStyle(
                                                                fontSize: 10,
                                                                color: c
                                                                    .textTertiary,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],

                                if (pinnedNotes.isNotEmpty) ...[
                                  _sectionHeader('PINNED', c),
                                  _buildNotesSliver(
                                    pinnedNotes,
                                    layoutMode,
                                    selectedIds,
                                    smartInvert,
                                  ),
                                  if (otherNotes.isNotEmpty)
                                    _sectionHeader('OTHERS', c),
                                ],

                                if (otherNotes.isNotEmpty)
                                  _buildNotesSliver(
                                    otherNotes,
                                    layoutMode,
                                    selectedIds,
                                    smartInvert,
                                  ),

                                SliverToBoxAdapter(
                                  child: SizedBox(height: bottomClearance),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),

        // Multi-Select Batch Dock
        if (selectedIds.isNotEmpty)
          Positioned(
            left: 14,
            right: 14,
            bottom: actionDockBottom + 54,
            child: Center(
              child: FinanceGlassPill(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${selectedIds.length} selected',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isTrashView) ...[
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Restore',
                        icon: Icon(LucideIcons.rotateCcw, size: 17, color: c.emerald),
                        onPressed: () => _runBatch('restore'),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Delete Forever',
                        icon: Icon(LucideIcons.trash2, size: 17, color: c.rose),
                        onPressed: () => _runBatch('delete'),
                      ),
                    ] else ...[
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Pin',
                        icon: Icon(LucideIcons.pin, size: 17, color: c.accent),
                        onPressed: () => _runBatch('pin'),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Archive',
                        icon: Icon(LucideIcons.archive, size: 17, color: c.cyan),
                        onPressed: () => _runBatch('archive'),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Move to Trash',
                        icon: Icon(LucideIcons.trash2, size: 17, color: c.rose),
                        onPressed: () => _runBatch('trash'),
                      ),
                    ],
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Clear selection',
                      icon: Icon(LucideIcons.x, size: 16, color: c.textSecondary),
                      onPressed: () {
                        ref.read(mindSelectedNoteIdsProvider.notifier).state =
                            <String>{};
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),

        // Secondary Action Dock
        Positioned(
          left: 0,
          right: 0,
          bottom: actionDockBottom,
          child: MindActionDock(
            layoutMode: layoutMode,
            onToggleLayout: () {
              ref.read(mindLayoutModeProvider.notifier).state =
                  layoutMode == MindLayoutMode.grid
                      ? MindLayoutMode.list
                      : MindLayoutMode.grid;
            },
            onOpenFolders: _openMenu,
            onOpenSearch: _openSearch,
            onNewQuickNote: () => _createQuickNote(checklist: false),
            onNewChecklist: () => _createQuickNote(checklist: true),
            onNewStudyCanvas: _promptNewStudyCanvas,
            isSearchOpen: _isSearchOpen,
            searchController: _searchCtrl,
            searchFocusNode: _searchFocusNode,
            onCloseSearch: _closeSearch,
            onSearchChanged: _onSearchChanged,
            isTrashView: isTrashView,
            hasTrashNotes: notes.isNotEmpty,
            onEmptyTrash: () => ref.read(mindNotesProvider.notifier).emptyTrash(),
          ),
        ),

        // Bottom Floating Pill Dock
        if (!_isSearchOpen || viewInsetBottom == 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: floatingBottomOffset,
            child: const MindBottomNavDock(),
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
            canPop: !_isSearchOpen && selectedIds.isEmpty,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) return;
              if (_menuCtrl.value > 0.1) {
                _closeMenu();
              } else if (_isSearchOpen) {
                _closeSearch();
              } else if (selectedIds.isNotEmpty) {
                ref.read(mindSelectedNoteIdsProvider.notifier).state = <String>{};
              }
            },
            child: AnimatedBuilder(
              animation: _menuAnim,
              builder: (_, child) {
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
                          child: MindFoldersDrawer(onClose: _closeMenu),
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

  Widget _sectionHeader(String label, FinanceColors c) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.85,
            color: c.textTertiary,
          ),
        ),
      ),
    );
  }

  Widget _buildNotesSliver(
    List<NoteItem> items,
    MindLayoutMode layoutMode,
    Set<String> selectedIds,
    bool smartInvert,
  ) {
    if (layoutMode == MindLayoutMode.list) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        sliver: SliverList.separated(
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, idx) {
            final note = items[idx];
            return NoteMasonryCard(
              note: note,
              isSelected: selectedIds.contains(note.id),
              smartInvert: smartInvert,
              onTap: () => _openNote(note),
              onLongPress: () => _toggleSelectNote(note.id),
            );
          },
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      sliver: SliverMasonryGrid.count(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childCount: items.length,
        itemBuilder: (_, idx) {
          final note = items[idx];
          return NoteMasonryCard(
            note: note,
            isSelected: selectedIds.contains(note.id),
            smartInvert: smartInvert,
            onTap: () => _openNote(note),
            onLongPress: () => _toggleSelectNote(note.id),
          );
        },
      ),
    );
  }
}
