import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:printing/printing.dart';

import '../../_core/offline/session_state_store.dart';
import '../../_core/offline/sync_engine.dart';
import '../../_core/responsive.dart';
import '../../_core/tutorial/tutorial_models.dart';
import '../../_core/tutorial/tutorial_overlay.dart';
import '../../_core/tutorial/tutorial_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../../focus/widgets/study_focus_corner_prompt.dart';
import '../canvas/study_canvas_thumbnail.dart';
import '../models/flashcard.dart';
import '../models/mcq_item.dart';
import '../models/mind_enums.dart';
import '../models/note_folder.dart';
import '../models/note_item.dart';
import '../models/study_canvas_models.dart';
import '../providers/mind_providers.dart';
import '../services/incoming_intent_service.dart';
import '../services/mind_file_importer.dart';
import '../services/mind_local_cache.dart';
import '../services/mind_media_sync.dart';
import '../widgets/flashcards_view.dart';
import '../widgets/important_hub_view.dart';
import '../widgets/mcq_vault_view.dart';
import '../widgets/mind_action_dock.dart';
import '../widgets/mind_bottom_nav_dock.dart';
import '../widgets/mind_folders_drawer.dart';
import '../widgets/mind_top_nav.dart';
import '../widgets/mind_ui_library.dart';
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
  static const List<String> _studyPresetSubjects = [
    'Mathematics',
    'Physics',
    'CS & AI',
    'Biology',
    'Chemistry',
    'Exam Prep',
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _searchDebounce;
  bool _isSearchOpen = false;
  bool _isTabletSidebarVisible = true;
  bool _restoredOpenNote = false;
  double _mindDragStartX = 0.0;
  String _folderSubTab = 'all'; // 'all' | 'notes' | 'mcqs'
  String _pinnedFilter = 'all'; // 'all' | 'pdf' | 'study' | 'notes' | 'checklists'

  late final AnimationController _menuCtrl;
  late final Animation<double> _menuAnim;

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_maybeRestoreOpenNote());
      ref
          .read(appTutorialProvider.notifier)
          .maybeStartForFirstVisit(TutorialModule.mind);
      final pending = ref.read(incomingSharedFilesProvider);
      if (pending.isNotEmpty) {
        unawaited(_consumeIncomingSharedFiles(pending));
      }
    });
  }

  bool _isHandlingIncomingFiles = false;

  Future<void> _consumeIncomingSharedFiles(
    List<MindImportFileEntry> files,
  ) async {
    if (_isHandlingIncomingFiles || files.isEmpty || !mounted) return;
    _isHandlingIncomingFiles = true;
    ref.read(incomingSharedFilesProvider.notifier).state = const [];

    try {
      await _importEntriesWithProgress(
        files,
        openFirstWhenDone: true,
      );
    } finally {
      _isHandlingIncomingFiles = false;
    }
  }

  Future<void> _importEntriesWithProgress(
    List<MindImportFileEntry> entries, {
    NoteFolder? targetFolder,
    bool openFirstWhenDone = true,
  }) async {
    if (entries.isEmpty || !mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final effectiveBrightness = switch (ref.read(financeThemeModeProvider)) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final theme = _resolveTheme(effectiveBrightness);
    final c = theme.extension<FinanceColors>()!;

    final progressText = ValueNotifier<String>(
      entries.length == 1
          ? 'Importing ${entries.first.name}...'
          : 'Importing ${entries.length} files...',
    );
    bool progressOpen = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dlgCtx) => Theme(
        data: theme,
        child: AlertDialog(
          backgroundColor: c.bgPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          content: Row(
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: c.accent,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: ValueListenableBuilder<String>(
                  valueListenable: progressText,
                  builder: (_, label, __) => Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ).then((_) => progressOpen = false);

    void dismissProgress() {
      if (progressOpen && mounted) {
        progressOpen = false;
        Navigator.of(context, rootNavigator: true).pop();
      }
    }

    try {
      final res = await MindFileImporter.importMultipleFiles(
        ref,
        entries,
        targetFolder: targetFolder,
        onProgress: (msg) => progressText.value = msg,
      );
      dismissProgress();
      progressText.dispose();
      if (!mounted) return;

      ref.invalidate(mindNotesProvider);
      ref.invalidate(mindTreeNotesProvider);
      ref.invalidate(mindFoldersProvider);

      if (res.createdNotes.isEmpty) {
        messenger?.showSnackBar(
          SnackBar(
            content: Text(
              res.errors.isNotEmpty
                  ? 'Import failed: ${res.errors.first}'
                  : 'No readable files could be imported.',
            ),
          ),
        );
        return;
      }

      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            res.createdNotes.length == 1
                ? 'Imported "${res.firstNote!.title}" into Mind Mode'
                : 'Imported ${res.createdNotes.length} files into Mind Mode'
                    '${res.errors.isNotEmpty ? ' (${res.errors.length} failed)' : ''}',
          ),
        ),
      );

      if (openFirstWhenDone && res.firstNote != null) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => StudyCanvasScreen(initialNote: res.firstNote!),
          ),
        );
      }
    } catch (e) {
      dismissProgress();
      progressText.dispose();
      if (mounted) {
        messenger?.showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    }
  }

  Future<void> _importAnyMultipleFiles({NoteFolder? targetFolder}) async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true,
        withData: kIsWeb,
      );
      if (picked == null || picked.files.isEmpty || !mounted) return;

      final entries = picked.files
          .map(
            (f) => MindImportFileEntry(
              name: f.name,
              path: f.path,
              bytes: f.bytes,
            ),
          )
          .toList();

      await _importEntriesWithProgress(
        entries,
        targetFolder: targetFolder,
        openFirstWhenDone: entries.length == 1,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('Could not pick files: $e')),
        );
      }
    }
  }

  Future<void> _importEntireFolder({NoteFolder? parentFolder}) async {
    if (kIsWeb) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Folder import is supported on Android / Desktop.'),
        ),
      );
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    final effectiveBrightness = switch (ref.read(financeThemeModeProvider)) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final theme = _resolveTheme(effectiveBrightness);
    final c = theme.extension<FinanceColors>()!;

    try {
      final dirPath = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Select folder to import into Mind Mode',
      );
      if (dirPath == null || dirPath.isEmpty || !mounted) return;

      final progressText = ValueNotifier<String>('Scanning folder...');
      bool progressOpen = true;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dlgCtx) => Theme(
          data: theme,
          child: AlertDialog(
            backgroundColor: c.bgPrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            content: Row(
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: c.emerald,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: ValueListenableBuilder<String>(
                    valueListenable: progressText,
                    builder: (_, label, __) => Text(
                      label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ).then((_) => progressOpen = false);

      void dismissProgress() {
        if (progressOpen && mounted) {
          progressOpen = false;
          Navigator.of(context, rootNavigator: true).pop();
        }
      }

      try {
        final res = await MindFileImporter.importDirectory(
          ref,
          dirPath,
          parentFolderId:
              parentFolder?.id ?? ref.read(mindSelectedFolderIdProvider),
          onProgress: (msg) => progressText.value = msg,
        );
        dismissProgress();
        progressText.dispose();
        if (!mounted) return;

        ref.invalidate(mindNotesProvider);
        ref.invalidate(mindTreeNotesProvider);
        ref.invalidate(mindFoldersProvider);

        messenger?.showSnackBar(
          SnackBar(
            content: Text(
              'Imported ${res.createdNotes.length} file(s) & '
              '${res.createdFolders} folder(s) into Mind Mode'
              '${res.errors.isNotEmpty ? ' (${res.errors.length} errors)' : ''}',
            ),
          ),
        );
      } catch (e) {
        dismissProgress();
        progressText.dispose();
        if (mounted) {
          messenger?.showSnackBar(
            SnackBar(content: Text('Folder import failed: $e')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        messenger?.showSnackBar(
          SnackBar(content: Text('Could not open folder picker: $e')),
        );
      }
    }
  }

  Future<void> _maybeRestoreOpenNote() async {
    if (_restoredOpenNote) return;
    final snap = SessionStateStore.cached;
    final openId = snap.openNoteId;
    if (openId == null || openId.isEmpty) return;
    _restoredOpenNote = true;

    NoteItem? found;
    final notes = ref.read(mindNotesProvider).valueOrNull?.notes;
    if (notes != null) {
      for (final n in notes) {
        if (n.id == openId) {
          found = n;
          break;
        }
      }
    }

    if (found == null) {
      final ownerId = ref.read(authProvider).valueOrNull?.user?.id;
      final draft = await MindLocalCache.loadDraft(ownerId: ownerId, noteId: openId);
      if (draft != null && mounted) {
        found = NoteItem(
          id: openId,
          title: draft['title']?.toString() ?? 'Study Notebook',
          noteType: snap.openNoteType == 'checklist'
              ? NoteType.checklist
              : (snap.openNoteType == 'note' ? NoteType.note : NoteType.studyCanvas),
          canvasData: draft['canvasData'] is Map
              ? Map<String, dynamic>.from(draft['canvasData'] as Map)
              : null,
        );
      }
    }

    if (found == null || !mounted) {
      SessionStateStore.update(clearOpenNote: true);
      return;
    }

    final noteToOpen = found;
    if (noteToOpen.isStudyCanvas || snap.openNoteType == 'study_canvas') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => StudyCanvasScreen(
            initialNote: noteToOpen,
            initialPageIndex: snap.openNotePageIndex,
          ),
        ),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => KeepNoteEditorScreen(initialNote: noteToOpen),
        ),
      );
    }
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
      ref.read(mindMcqsProvider.notifier).refresh(),
    ]);
    ref.invalidate(mindTreeNotesProvider);
  }

  Future<void> _openNote(NoteItem note) async {
    final selectedIds = ref.read(mindSelectedNoteIdsProvider);
    if (selectedIds.isNotEmpty) {
      _toggleSelectNote(note.id);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    ref.read(mindActiveNoteIdProvider.notifier).state = note.id;
    ref.read(mindNotesProvider.notifier).recordNoteOpened(note);
    if (note.isStudyCanvas) {
      var resolved = note;
      if (note.canvasData?['deferred'] == true) {
        try {
          resolved = await ref.read(mindApiServiceProvider).getNote(note.id);
        } catch (_) {
          // Offline fallback: open with local MindLocalCache draft
        }
      }
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => StudyCanvasScreen(initialNote: resolved),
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
    FocusManager.instance.primaryFocus?.unfocus();
    final draft = NoteItem(
      id: '',
      folderId: ref.read(mindSelectedFolderIdProvider),
      title: '',
      noteType: checklist ? NoteType.checklist : NoteType.note,
      checklist: checklist
          ? [
              ChecklistItem(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                text: '',
              ),
            ]
          : const [],
    );
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KeepNoteEditorScreen(initialNote: draft),
      ),
    );
  }

  Future<void> _showCreateMenuSheet() async {
    final effectiveBrightness = switch (ref.read(financeThemeModeProvider)) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final theme = _resolveTheme(effectiveBrightness);
    final c = theme.extension<FinanceColors>()!;

    final choice = await showMindModalSheet<String>(
      context,
      builder: (sheetCtx) => Theme(
        data: theme,
        child: FinanceModalSheet(
          title: 'Create in Mind',
          titleLeading: Icon(LucideIcons.plusCircle, size: 18, color: c.accent),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _CreateOptionTile(
                c: c,
                icon: LucideIcons.stickyNote,
                accent: c.cyan,
                title: 'Quick Note',
                subtitle: 'Instant idea, memo, or voice note — zero friction',
                onTap: () => Navigator.of(sheetCtx).pop('note'),
              ),
              const SizedBox(height: 10),
              _CreateOptionTile(
                c: c,
                icon: LucideIcons.listChecks,
                accent: c.emerald,
                title: 'Checklist',
                subtitle: 'Google Keep-style interactive checkable list',
                onTap: () => Navigator.of(sheetCtx).pop('checklist'),
              ),
              const SizedBox(height: 10),
              _CreateOptionTile(
                c: c,
                icon: LucideIcons.penTool,
                accent: c.accent,
                title: 'Study Notebook',
                subtitle:
                    'Multi-page Saber canvas, Cornell paper, Highlighter & Shapes',
                onTap: () => Navigator.of(sheetCtx).pop('study'),
              ),
              const SizedBox(height: 10),
              _CreateOptionTile(
                c: c,
                icon: LucideIcons.fileUp,
                accent: c.rose,
                title: 'Import Files (Any Format)',
                subtitle:
                    'Select single or multiple PDFs, images, text, code, or docs',
                onTap: () => Navigator.of(sheetCtx).pop('files'),
              ),
              const SizedBox(height: 10),
              _CreateOptionTile(
                c: c,
                icon: LucideIcons.folderUp,
                accent: c.emerald,
                title: 'Import Entire Folder',
                subtitle:
                    'Import a full folder & subfolders recursively into Mind Mode',
                onTap: () => Navigator.of(sheetCtx).pop('folder'),
              ),
              const SizedBox(height: 10),
              _CreateOptionTile(
                c: c,
                icon: LucideIcons.checkCircle,
                accent: c.sky,
                title: 'MCQ Set',
                subtitle:
                    'Import JSON or add part-by-part exam MCQs in MCQ Vault',
                onTap: () => Navigator.of(sheetCtx).pop('mcq'),
              ),
              const SizedBox(height: 10),
              _CreateOptionTile(
                c: c,
                icon: LucideIcons.sparkles,
                accent: c.amber,
                title: 'Flashcard',
                subtitle: 'Create an SM-2 active recall flashcard',
                onTap: () => Navigator.of(sheetCtx).pop('flashcard'),
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || choice == null) return;
    switch (choice) {
      case 'note':
        await _createQuickNote(checklist: false);
      case 'checklist':
        await _createQuickNote(checklist: true);
      case 'study':
        await _promptNewStudyCanvas();
      case 'pdf':
      case 'files':
        await _importAnyMultipleFiles();
      case 'folder':
        await _importEntireFolder();
      case 'mcq':
        final activeFolderId = ref.read(mindSelectedFolderIdProvider);
        if (activeFolderId != null) {
          await McqVaultView.showCreateMcqSheet(
            context,
            defaultFolderId: activeFolderId,
          );
          setState(() => _folderSubTab = 'mcqs');
        } else {
          ref.read(mindActiveViewProvider.notifier).state = MindView.mcq;
        }
      case 'flashcard':
        await _promptQuickFlashcard();
    }
  }

  Future<void> _promptQuickFlashcard() async {
    final effectiveBrightness = switch (ref.read(financeThemeModeProvider)) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final theme = _resolveTheme(effectiveBrightness);
    final c = theme.extension<FinanceColors>()!;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final deckCtrl = TextEditingController(
      text: ref.read(mindSelectedSubjectProvider) ?? 'General',
    );
    final frontCtrl = TextEditingController();
    final backCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => Theme(
        data: theme,
        child: AlertDialog(
          backgroundColor: c.bgPrimary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'New Study Flashcard',
            style: FinanceTypography.display(fontSize: 16, color: c.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: deckCtrl,
                decoration: const InputDecoration(labelText: 'Deck / Subject'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: frontCtrl,
                autofocus: true,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Front (Question)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: backCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Back (Answer)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(false),
              child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dlgCtx).pop(true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );

    final deck =
        deckCtrl.text.trim().isEmpty ? 'General' : deckCtrl.text.trim();
    final front = frontCtrl.text.trim();
    final back = backCtrl.text.trim();
    deckCtrl.dispose();
    frontCtrl.dispose();
    backCtrl.dispose();

    if (ok != true || front.isEmpty || back.isEmpty || !mounted) return;
    await ref.read(mindFlashcardsProvider.notifier).createCard(
          front: front,
          back: back,
          deckName: deck,
        );
    if (!mounted) return;
    ref.read(mindSelectedFolderIdProvider.notifier).state = null;
    ref.read(mindActiveViewProvider.notifier).state = MindView.flashcards;
    messenger?.showSnackBar(
      SnackBar(content: Text('Flashcard created in "$deck"')),
    );
  }

  Future<void> _promptCustomSubjectFilter() async {
    final effectiveBrightness = switch (ref.read(financeThemeModeProvider)) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final theme = _resolveTheme(effectiveBrightness);
    final c = theme.extension<FinanceColors>()!;
    final ctrl = TextEditingController(
      text: ref.read(mindSelectedSubjectProvider) ?? '',
    );

    final subject = await showDialog<String>(
      context: context,
      builder: (dlgCtx) => Theme(
        data: theme,
        child: AlertDialog(
          backgroundColor: c.bgPrimary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Filter by Study Subject',
            style: FinanceTypography.display(fontSize: 16, color: c.textPrimary),
          ),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'e.g. Organic Chem, CSE 220...',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(),
              child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dlgCtx).pop(ctrl.text.trim()),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (!mounted || subject == null) return;
    ref.read(mindSelectedSubjectProvider.notifier).state =
        subject.isEmpty ? null : subject;
  }

  Future<void> _promptNewStudyCanvas() async {
    final effectiveBrightness = switch (ref.read(financeThemeModeProvider)) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final theme = _resolveTheme(effectiveBrightness);

    final result = await showMindModalSheet<
        ({String title, String? subject, PaperPattern pattern})>(
      context,
      builder: (_) => Theme(
        data: theme,
        child: _NewStudyNotebookSheet(
          initialSubject: ref.read(mindSelectedSubjectProvider),
        ),
      ),
    );

    if (result == null || !mounted) return;

    final rawFolderId = ref.read(mindSelectedFolderIdProvider);
    final resolvedFolderId = rawFolderId != null && rawFolderId.isNotEmpty
        ? SyncEngine.instance.resolveServerId(rawFolderId)
        : null;

    final created = await ref.read(mindNotesProvider.notifier).createNote(
          title: result.title.isEmpty ? 'Study Notebook' : result.title,
          noteType: NoteType.studyCanvas,
          folderId: resolvedFolderId,
          paperPattern: result.pattern,
          studySubject: result.subject,
          color: MindNoteColor.violet,
        );
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    ref.read(mindActiveNoteIdProvider.notifier).state = created.id;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudyCanvasScreen(initialNote: created),
      ),
    );
  }

  Future<void> _uploadPdfAndStudy({NoteFolder? targetFolder}) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final effectiveBrightness = switch (ref.read(financeThemeModeProvider)) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final theme = _resolveTheme(effectiveBrightness);
    final c = theme.extension<FinanceColors>()!;

    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        withData: true,
      );
      if (picked == null || picked.files.isEmpty || !mounted) return;
      final file = picked.files.first;
      Uint8List? pdfBytes = file.bytes;
      if (pdfBytes == null && !kIsWeb && file.path != null) {
        pdfBytes = await File(file.path!).readAsBytes();
      }
      if (pdfBytes == null || pdfBytes.isEmpty || !mounted) {
        messenger?.showSnackBar(
          const SnackBar(content: Text('Selected PDF file could not be read.')),
        );
        return;
      }
      if (pdfBytes.length > MindLocalCache.maxPdfUploadBytes) {
        messenger?.showSnackBar(
          const SnackBar(content: Text('PDF must be 20MB or smaller.')),
        );
        return;
      }

      final progressText = ValueNotifier<String>('Preparing PDF pages...');
      bool progressOpen = true;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dlgCtx) => Theme(
          data: theme,
          child: AlertDialog(
            backgroundColor: c.bgPrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            content: Row(
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: c.rose,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: ValueListenableBuilder<String>(
                    valueListenable: progressText,
                    builder: (_, label, __) => Text(
                      label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ).then((_) => progressOpen = false);

      void dismissProgress() {
        if (progressOpen && mounted) {
          progressOpen = false;
          Navigator.of(context, rootNavigator: true).pop();
        }
      }

      try {
        final rawFolderId =
            targetFolder?.id ?? ref.read(mindSelectedFolderIdProvider);
        final resolvedFolderId =
            rawFolderId != null && rawFolderId.isNotEmpty
                ? SyncEngine.instance.resolveServerId(rawFolderId)
                : null;
        final resolvedSubject =
            targetFolder?.name ?? ref.read(mindSelectedSubjectProvider);
        final ownerId = ref.read(authProvider).valueOrNull?.user?.id;

        const int maxPages = 35;
        final pages = <StudyPage>[];
        final cloudPages = <StudyPage>[];
        final queuedPageMedia = <({String imgId, String mimeType})>[];
        Uint8List? firstPageThumbBytes;
        int pageNum = 0;

        await for (final raster in Printing.raster(pdfBytes, dpi: 135)) {
          pageNum++;
          if (pageNum > maxPages) break;
          progressText.value = 'Preparing PDF page $pageNum...';
          final pngBytes = await raster.toPng();
          final compressed = await MindLocalCache.compressRasterPage(pngBytes);
          final dataUri =
              'data:${compressed.mimeType};base64,${base64Encode(compressed.bytes)}';
          final imgId = 'pdf_${pageNum}_${DateTime.now().microsecondsSinceEpoch}';

          await MindLocalCache.saveMedia(imgId, dataUri);
          queuedPageMedia.add((imgId: imgId, mimeType: compressed.mimeType));

          if (pageNum == 1) {
            firstPageThumbBytes =
                await MindLocalCache.generateThumbnail(compressed.bytes);
          }

          const double pageW = 1000.0;
          final double aspect =
              raster.width > 0 ? (raster.height / raster.width) : 1.414;
          final double pageH = (pageW * aspect).clamp(600.0, 2200.0);
          final pageId = '${DateTime.now().microsecondsSinceEpoch}_$pageNum';

          pages.add(
            StudyPage(
              id: pageId,
              width: pageW,
              height: pageH,
              paperPattern: PaperPattern.none,
              paperColorValue: 0xFFFFFFFF,
              pdfPageNumber: pageNum,
              outlineTitle: 'Page $pageNum',
              images: [
                StudyImageBox(
                  id: imgId,
                  urlOrBase64: dataUri,
                  x: 0,
                  y: 0,
                  width: pageW,
                  height: pageH,
                ),
              ],
            ),
          );

          cloudPages.add(
            StudyPage(
              id: pageId,
              width: pageW,
              height: pageH,
              paperPattern: PaperPattern.none,
              paperColorValue: 0xFFFFFFFF,
              pdfPageNumber: pageNum,
              outlineTitle: 'Page $pageNum',
              images: [
                StudyImageBox(
                  id: imgId,
                  urlOrBase64: '${MindLocalCache.localMediaPrefix}$imgId',
                  x: 0,
                  y: 0,
                  width: pageW,
                  height: pageH,
                ),
              ],
            ),
          );
        }

        if (pages.isEmpty) {
          dismissProgress();
          progressText.dispose();
          if (mounted) {
            messenger?.showSnackBar(
              const SnackBar(content: Text('No pages found in PDF.')),
            );
          }
          return;
        }

        final cleanTitle = file.name
            .replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '')
            .trim();

        String? inlineThumbDataUri;
        if (firstPageThumbBytes != null && firstPageThumbBytes.isNotEmpty) {
          if (firstPageThumbBytes.length <= 28000) {
            inlineThumbDataUri =
                'data:image/jpeg;base64,${base64Encode(firstPageThumbBytes)}';
          } else {
            final compressed =
                await MindLocalCache.generateThumbnail(firstPageThumbBytes);
            if (compressed.isNotEmpty && compressed.length <= 28000) {
              inlineThumbDataUri =
                  'data:image/jpeg;base64,${base64Encode(compressed)}';
            }
          }
        }

        final localDoc = StudyDocument(
          version: 1,
          activePageIndex: 0,
          pages: pages,
          darkPaper: false,
          sourcePdfName: file.name,
          thumbnailUrl: inlineThumbDataUri,
        );
        final cloudDoc = StudyDocument(
          version: 1,
          activePageIndex: 0,
          pages: cloudPages,
          darkPaper: false,
          sourcePdfName: file.name,
          thumbnailUrl: inlineThumbDataUri,
        );

        progressText.value = 'Saving locally...';
        final created = await ref.read(mindNotesProvider.notifier).createNote(
              title: cleanTitle.isEmpty ? 'PDF Study Notebook' : cleanTitle,
              noteType: NoteType.studyCanvas,
              folderId: resolvedFolderId,
              paperPattern: PaperPattern.none,
              studySubject: resolvedSubject,
              canvasData: cloudDoc.toJson(),
              color: MindNoteColor.rose,
            );

        if (resolvedFolderId != null) {
          ref.read(mindSelectedFolderIdProvider.notifier).state =
              resolvedFolderId;
        }

        await MindLocalCache.saveDraft(
          ownerId: ownerId,
          noteId: created.id,
          title: created.title,
          canvasData: localDoc.toJson(),
          pendingCloudSync: true,
        );

        // Save page-1 card preview thumbnail immediately & notify mounted cards
        String? thumbPath;
        if (firstPageThumbBytes != null && firstPageThumbBytes.isNotEmpty) {
          final savedThumb = await MindLocalCache.saveThumbnail(
            created.id,
            firstPageThumbBytes,
          );
          thumbPath = savedThumb?.path;
          MindThumbnailRegistry.notifyUpdated(
            noteId: created.id,
            bytes: firstPageThumbBytes,
          );
        }

        // Save raw PDF locally and queue all media for background cloud upload
        final rawPdfPath = await MindLocalCache.saveRawFile(file.name, pdfBytes);
        if (rawPdfPath != null) {
          await MindLocalCache.enqueueMediaUpload(
            PendingMediaUpload(
              id: 'pdf_${created.id}_${DateTime.now().microsecondsSinceEpoch}',
              noteId: created.id,
              ownerId: ownerId,
              folderId: resolvedFolderId,
              kind: 'pdf',
              localFilePath: rawPdfPath,
              filename: file.name,
              mimeType: 'application/pdf',
            ),
          );
        }
        if (thumbPath != null) {
          await MindLocalCache.enqueueMediaUpload(
            PendingMediaUpload(
              id: 'thumb_${created.id}_${DateTime.now().microsecondsSinceEpoch}',
              noteId: created.id,
              ownerId: ownerId,
              folderId: resolvedFolderId,
              kind: 'thumbnail',
              localFilePath: thumbPath,
              filename: '${created.id}_thumb.webp',
              mimeType: 'image/webp',
            ),
          );
        }
        for (final media in queuedPageMedia) {
          final ext = media.mimeType == 'image/webp' ? 'webp' : 'png';
          await MindLocalCache.enqueueMediaUpload(
            PendingMediaUpload(
              id: 'img_${media.imgId}',
              noteId: created.id,
              ownerId: ownerId,
              folderId: resolvedFolderId,
              kind: 'page_image',
              mediaId: media.imgId,
              filename: '${media.imgId}.$ext',
              mimeType: media.mimeType,
            ),
          );
        }

        // Kick off background sync without blocking opening the PDF
        unawaited(SyncEngine.instance.flushBatch().then((_) {
          return MindMediaSyncWorker.instance.drainQueue();
        }));

        dismissProgress();
        progressText.dispose();
        if (!mounted) return;
        FocusManager.instance.primaryFocus?.unfocus();
        ref.read(mindActiveNoteIdProvider.notifier).state = created.id;
        final openNote = created.copyWith(canvasData: localDoc.toJson());
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => StudyCanvasScreen(initialNote: openNote),
          ),
        );
      } catch (err) {
        dismissProgress();
        progressText.dispose();
        if (mounted) {
          messenger?.showSnackBar(
            SnackBar(content: Text('Could not import PDF: $err')),
          );
        }
      }
    } catch (err) {
      if (mounted) {
        messenger?.showSnackBar(
          SnackBar(content: Text('Could not pick PDF: $err')),
        );
      }
    }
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
    ref.listen<List<MindImportFileEntry>>(
      incomingSharedFilesProvider,
      (prev, next) {
        if (next.isNotEmpty && !_isHandlingIncomingFiles) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              unawaited(_consumeIncomingSharedFiles(next));
            }
          });
        }
      },
    );

    final themeMode = ref.watch(financeThemeModeProvider);
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final effectiveBrightness = switch (themeMode) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => platformBrightness,
    };
    final financeTheme = _resolveTheme(effectiveBrightness);
    final c = financeTheme.extension<FinanceColors>()!;

    final activeView = ref.watch(mindActiveViewProvider);
    final selectedFolderId = ref.watch(mindSelectedFolderIdProvider);
    final selectedSubject = ref.watch(mindSelectedSubjectProvider);
    final layoutMode = ref.watch(mindLayoutModeProvider);
    final selectedIds = ref.watch(mindSelectedNoteIdsProvider);
    final smartInvert = ref.watch(mindSmartInvertProvider);
    final notesAsync = ref.watch(mindNotesProvider);
    final folders =
        ref.watch(mindFoldersProvider).valueOrNull ?? const <NoteFolder>[];

    final bundle = notesAsync.valueOrNull;
    final notes = bundle?.notes ?? const <NoteItem>[];
    final counts = bundle?.counts ?? const MindCounts();
    final dynamicSubjects = bundle?.subjects ?? const <String>[];
    final activeFolder = _findFolder(folders, selectedFolderId);
    final isTrashView = selectedFolderId == null && activeView == MindView.trash;

    final mq = MediaQuery.of(context);
    final screenWidth = mq.size.width;
    final isWideLandscape = isTabletOrDesktop(context);
    final isFullDesktop = isWideDesktop(context);
    final desktopRailWidth = isWideLandscape ? (isFullDesktop ? 176.0 : 58.0) : 0.0;
    final sidebarWidth = (isFullDesktop && _isTabletSidebarVisible) ? 276.0 : 0.0;
    final workspaceWidth =
        math.max(320.0, screenWidth - desktopRailWidth - sidebarWidth);
    final drawerWidth = math.min(screenWidth * 0.82, 330.0);
    final bottomSafe = mq.padding.bottom;
    final viewInsetBottom = mq.viewInsets.bottom;
    const bottomNavHeight = 58.0;
    final floatingBottomOffset = bottomSafe > 0 ? bottomSafe + 4.0 : 10.0;
    final actionDockBottom = _isSearchOpen && viewInsetBottom > 0
        ? viewInsetBottom + 10.0
        : (isWideLandscape
            ? floatingBottomOffset + 6.0
            : bottomNavHeight + floatingBottomOffset + 10.0);
    final bottomClearance = isWideLandscape
        ? floatingBottomOffset + 82.0
        : bottomNavHeight + floatingBottomOffset + 78.0;

    final activeItems = notes.where((n) => !n.isTrashed && !n.isArchived).toList();
    final recentlyOpened = List<NoteItem>.from(activeItems)
      ..sort((a, b) {
        final aKey = a.lastOpenedAt ?? a.updatedAt ?? '';
        final bKey = b.lastOpenedAt ?? b.updatedAt ?? '';
        return bKey.compareTo(aKey);
      });
    final recentTop = recentlyOpened.take(6).toList();

    final mostUsed = activeItems.where((n) => n.openCount > 0).toList()
      ..sort((a, b) => b.openCount.compareTo(a.openCount));
    final mostUsedTop = mostUsed.take(6).toList();

    final allStudyAndPdfs = activeItems.where((n) => n.isStudyCanvas).toList();
    final allQuickNotesAndChecks =
        activeItems.where((n) => !n.isStudyCanvas).toList();
    final flashcardsPreview =
        ref.watch(mindFlashcardsProvider).valueOrNull ?? const <FlashcardItem>[];
    final mcqsPreview =
        ref.watch(mindMcqsProvider).valueOrNull?.mcqs ?? const <McqItem>[];

    final pinnedNotes = notes.where((n) => n.isPinned).toList();
    final otherNotes = notes.where((n) => !n.isPinned).toList();

    final bool isCustomHubView = selectedFolderId == null &&
        (activeView == MindView.flashcards ||
            activeView == MindView.mcq ||
            activeView == MindView.important);

    final Widget mainContent;
    if (selectedFolderId != null && _folderSubTab == 'mcqs') {
      mainContent = Column(
        children: [
          _buildFolderSubTabBar(c, activeFolder?.name),
          Expanded(
            child: McqVaultView(
              bottomClearance: bottomClearance,
              scopedFolderId: selectedFolderId,
              scopedFolderName: activeFolder?.name,
            ),
          ),
        ],
      );
    } else if (selectedFolderId == null && activeView == MindView.flashcards) {
      mainContent = FlashcardsView(bottomClearance: bottomClearance);
    } else if (selectedFolderId == null && activeView == MindView.mcq) {
      mainContent = McqVaultView(bottomClearance: bottomClearance);
    } else if (selectedFolderId == null && activeView == MindView.important) {
      mainContent = ImportantHubView(
        bottomClearance: bottomClearance,
        onOpenNote: _openNote,
      );
    } else {
      mainContent = RefreshIndicator(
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
            if (notes.isEmpty && selectedFolderId == null && activeView == MindView.pinned) {
              return ListView(
                primary: false,
                padding: EdgeInsets.fromLTRB(20, 36, 20, bottomClearance),
                children: [
                  FinanceGlassCard(
                    borderRadius: 22,
                    borderColor: c.emerald.withValues(alpha: 0.4),
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: c.emeraldSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(LucideIcons.pin, size: 22, color: c.emerald),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No pinned items yet',
                          style: FinanceTypography.display(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Pin your favorite study notebooks, PDFs, or quick notes for instant access here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: c.textSecondary),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () {
                            ref.read(mindActiveViewProvider.notifier).state = MindView.all;
                          },
                          icon: const Icon(LucideIcons.layers, size: 15),
                          label: const Text('Browse All Items'),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }
            if (notes.isEmpty) {
              return ListView(
                primary: false,
                padding: EdgeInsets.fromLTRB(
                  20,
                  32,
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
                              : (activeView == MindView.study &&
                                      selectedSubject != null
                                  ? 'No $selectedSubject notebooks yet'
                                  : 'Your Mind Studio is ready'),
                          style: FinanceTypography.display(
                            fontSize: 17,
                            color: c.textPrimary,
                          ),
                          textAlign: TextAlign.center,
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
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _createQuickNote(),
                                icon: const Icon(
                                  LucideIcons.stickyNote,
                                  size: 15,
                                ),
                                label: const Text('Quick Note'),
                              ),
                              FilledButton.icon(
                                onPressed: _promptNewStudyCanvas,
                                icon: const Icon(
                                  LucideIcons.penTool,
                                  size: 15,
                                ),
                                label: const Text('Study Canvas'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _uploadPdfAndStudy(),
                                icon: const Icon(
                                  LucideIcons.fileUp,
                                  size: 15,
                                ),
                                label: const Text('Upload PDF'),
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

            // Dedicated Pinned Workspace
            if (selectedFolderId == null && activeView == MindView.pinned) {
              final filteredPinned = switch (_pinnedFilter) {
                'pdf' => pinnedNotes.where((n) => n.isPdf).toList(),
                'study' => pinnedNotes.where((n) => n.isStudyCanvas && !n.isPdf).toList(),
                'notes' => pinnedNotes.where((n) => n.noteType == NoteType.note).toList(),
                'checklists' => pinnedNotes.where((n) => n.noteType == NoteType.checklist).toList(),
                _ => pinnedNotes,
              };
              return CustomScrollView(
                primary: false,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FinanceGlassCard(
                            borderRadius: 18,
                            borderColor: c.emerald.withValues(alpha: 0.42),
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: c.emeraldSoft,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: c.emerald.withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Icon(LucideIcons.pin, size: 19, color: c.emerald),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Pinned Workspace',
                                        style: FinanceTypography.display(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        'Tap pin icon on any card to unpin in 1 tap',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: c.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                ObsidianFlipCounter(
                                  value: pinnedNotes.length,
                                  label: ' pinned',
                                  color: c.emerald,
                                  style: FinanceTypography.mono(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: c.emerald,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          BoardPillTabs(
                            items: [
                              BoardPillTabItem(
                                id: 'all',
                                label: 'All',
                                badge: pinnedNotes.length,
                                activeColor: c.emerald,
                              ),
                              BoardPillTabItem(
                                id: 'pdf',
                                label: 'PDFs',
                                badge: pinnedNotes.where((n) => n.isPdf).length,
                                activeColor: c.rose,
                              ),
                              BoardPillTabItem(
                                id: 'study',
                                label: 'Study',
                                badge: pinnedNotes.where((n) => n.isStudyCanvas && !n.isPdf).length,
                                activeColor: c.accent,
                              ),
                              BoardPillTabItem(
                                id: 'notes',
                                label: 'Notes',
                                badge: pinnedNotes.where((n) => n.noteType == NoteType.note).length,
                                activeColor: c.sky,
                              ),
                              BoardPillTabItem(
                                id: 'checklists',
                                label: 'Checklists',
                                badge: pinnedNotes.where((n) => n.noteType == NoteType.checklist).length,
                                activeColor: c.emerald,
                              ),
                            ],
                            activeId: _pinnedFilter,
                            onSelected: (id) => setState(() => _pinnedFilter = id),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (filteredPinned.isNotEmpty)
                    _buildNotesSliver(
                      filteredPinned,
                      layoutMode,
                      selectedIds,
                      smartInvert,
                      workspaceWidth,
                      highlightPinned: true,
                    ),
                  SliverToBoxAdapter(child: SizedBox(height: bottomClearance)),
                ],
              );
            }

            return CustomScrollView(
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                if (selectedFolderId != null)
                  SliverToBoxAdapter(
                    child: _buildFolderSubTabBar(c, activeFolder?.name),
                  ),

                // Restructured ALL View: Recently Opened -> Most Used -> Category-Wise
                if (activeView == MindView.all && selectedFolderId == null) ...[
                  if (recentTop.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _inlineGroupLabel('RECENTLY OPENED', LucideIcons.clock, c.sky, c),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 152,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: recentTop.length,
                                separatorBuilder: (_, __) => const SizedBox(width: 10),
                                itemBuilder: (_, idx) => _buildMiniCarouselCard(
                                  recentTop[idx],
                                  c,
                                  smartInvert,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  if (mostUsedTop.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _inlineGroupLabel('MOST USED', LucideIcons.flame, c.amber, c),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 76,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: mostUsedTop.length,
                                separatorBuilder: (_, __) => const SizedBox(width: 8),
                                itemBuilder: (_, idx) {
                                  final n = mostUsedTop[idx];
                                  return TdPressable(
                                    onTap: () => _openNote(n),
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 230),
                                      child: FinanceGlassPill(
                                        borderRadius: 14,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 9,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              n.isPdf
                                                  ? LucideIcons.fileText
                                                  : (n.isStudyCanvas
                                                      ? LucideIcons.penTool
                                                      : LucideIcons.stickyNote),
                                              size: 15,
                                              color: n.isPdf ? c.rose : c.amber,
                                            ),
                                            const SizedBox(width: 8),
                                            Flexible(
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    n.title.isEmpty ? 'Untitled' : n.title,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight: FontWeight.w700,
                                                      color: c.textPrimary,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${n.openCount}× opened',
                                                    style: FinanceTypography.mono(
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.w600,
                                                      color: c.amber,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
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

                  if (allStudyAndPdfs.isNotEmpty) ...[
                    _sectionHeader('STUDY NOTEBOOKS & PDFs (${allStudyAndPdfs.length})', c),
                    _buildNotesSliver(
                      allStudyAndPdfs,
                      layoutMode,
                      selectedIds,
                      smartInvert,
                      workspaceWidth,
                    ),
                  ],

                  if (allQuickNotesAndChecks.isNotEmpty) ...[
                    _sectionHeader('NOTES & CHECKLISTS (${allQuickNotesAndChecks.length})', c),
                    _buildNotesSliver(
                      allQuickNotesAndChecks,
                      layoutMode,
                      selectedIds,
                      smartInvert,
                      workspaceWidth,
                    ),
                  ],

                  if (flashcardsPreview.isNotEmpty || mcqsPreview.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                        child: Row(
                          children: [
                            if (flashcardsPreview.isNotEmpty)
                              Expanded(
                                child: TdPressable(
                                  onTap: () => ref.read(mindActiveViewProvider.notifier).state =
                                      MindView.flashcards,
                                  child: FinanceGlassCard(
                                    borderRadius: 16,
                                    borderColor: c.sky.withValues(alpha: 0.35),
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      children: [
                                        Icon(LucideIcons.sparkles, size: 18, color: c.sky),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Flashcards',
                                                style: FinanceTypography.display(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: c.textPrimary,
                                                ),
                                              ),
                                              Text(
                                                '${flashcardsPreview.length} cards ready',
                                                style: TextStyle(fontSize: 11, color: c.textSecondary),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(LucideIcons.chevronRight, size: 15, color: c.textTertiary),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            if (flashcardsPreview.isNotEmpty && mcqsPreview.isNotEmpty)
                              const SizedBox(width: 10),
                            if (mcqsPreview.isNotEmpty)
                              Expanded(
                                child: TdPressable(
                                  onTap: () => ref.read(mindActiveViewProvider.notifier).state =
                                      MindView.mcq,
                                  child: FinanceGlassCard(
                                    borderRadius: 16,
                                    borderColor: c.indigo.withValues(alpha: 0.35),
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      children: [
                                        Icon(LucideIcons.circleCheckBig, size: 18, color: c.indigo),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'MCQ Vault',
                                                style: FinanceTypography.display(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: c.textPrimary,
                                                ),
                                              ),
                                              Text(
                                                '${mcqsPreview.length} questions',
                                                style: TextStyle(fontSize: 11, color: c.textSecondary),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(LucideIcons.chevronRight, size: 15, color: c.textTertiary),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ] else ...[
                  if (selectedFolderId != null) ...[
                    Builder(
                      builder: (_) {
                        final allFolders =
                            ref.watch(mindFoldersProvider).valueOrNull ??
                                const <NoteFolder>[];
                        final subfolders = allFolders
                            .where((f) => f.parentFolderId == selectedFolderId)
                            .toList()
                          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
                        if (subfolders.isEmpty) {
                          return const SliverToBoxAdapter(child: SizedBox.shrink());
                        }
                        return SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _inlineGroupLabel(
                                  'SUBFOLDERS (${subfolders.length})',
                                  LucideIcons.folderTree,
                                  c.accent,
                                  c,
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final sub in subfolders)
                                      TdPressable(
                                        onTap: () {
                                          ref
                                              .read(mindSelectedFolderIdProvider.notifier)
                                              .state = sub.id;
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 9,
                                          ),
                                          decoration: BoxDecoration(
                                            color: c.glassCardBg,
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(color: c.glassCardBorder),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                LucideIcons.folder,
                                                size: 16,
                                                color: c.accent,
                                              ),
                                              const SizedBox(width: 7),
                                              ConstrainedBox(
                                                constraints: const BoxConstraints(maxWidth: 160),
                                                child: Text(
                                                  sub.name,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: c.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              if (sub.noteCount > 0) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: c.accent.withValues(alpha: 0.14),
                                                    borderRadius: BorderRadius.circular(999),
                                                  ),
                                                  child: Text(
                                                    '${sub.noteCount}',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.w700,
                                                      color: c.accent,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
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
                    if (pinnedNotes.isNotEmpty || otherNotes.isNotEmpty)
                      _sectionHeader('FILES', c),
                  ],
                  if (pinnedNotes.isNotEmpty) ...[
                    _sectionHeader('PINNED', c),
                    _buildNotesSliver(
                      pinnedNotes,
                      layoutMode,
                      selectedIds,
                      smartInvert,
                      workspaceWidth,
                    ),
                    if (otherNotes.isNotEmpty) _sectionHeader('OTHERS', c),
                  ],

                  if (otherNotes.isNotEmpty)
                    _buildNotesSliver(
                      otherNotes,
                      layoutMode,
                      selectedIds,
                      smartInvert,
                      workspaceWidth,
                    ),
                ],

                SliverToBoxAdapter(
                  child: SizedBox(height: bottomClearance),
                ),
              ],
            );
          },
        ),
      );
    }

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
                    ref.read(mindSelectedNoteIdsProvider.notifier).state =
                        <String>{};
                  },
                  onClearFolder: () {
                    ref.read(mindSelectedFolderIdProvider.notifier).state = null;
                  },
                  onOpenGuide: () => showModuleTutorialSheet(
                    context,
                    ref,
                    preferredModule: TutorialModule.mind,
                  ),
                ),
              ),
              if (activeView == MindView.study && selectedFolderId == null)
                _buildStudySubjectBar(
                  c: c,
                  selectedSubject: selectedSubject,
                  dynamicSubjects: dynamicSubjects,
                ),
              Expanded(child: mainContent),
            ],
          ),
        ),

        // Multi-Select Batch Dock
        if (selectedIds.isNotEmpty && !isCustomHubView)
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
                        icon: Icon(
                          LucideIcons.rotateCcw,
                          size: 17,
                          color: c.emerald,
                        ),
                        onPressed: () => _runBatch('restore'),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Delete Forever',
                        icon: Icon(
                          LucideIcons.trash2,
                          size: 17,
                          color: c.rose,
                        ),
                        onPressed: () => _runBatch('delete'),
                      ),
                    ] else ...[
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Mark Important',
                        icon: Icon(
                          LucideIcons.star,
                          size: 17,
                          color: c.amber,
                        ),
                        onPressed: () => _runBatch('important'),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Pin',
                        icon: Icon(
                          LucideIcons.pin,
                          size: 17,
                          color: c.accent,
                        ),
                        onPressed: () => _runBatch('pin'),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Archive',
                        icon: Icon(
                          LucideIcons.archive,
                          size: 17,
                          color: c.cyan,
                        ),
                        onPressed: () => _runBatch('archive'),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Move to Trash',
                        icon: Icon(
                          LucideIcons.trash2,
                          size: 17,
                          color: c.rose,
                        ),
                        onPressed: () => _runBatch('trash'),
                      ),
                    ],
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Clear selection',
                      icon: Icon(
                        LucideIcons.x,
                        size: 16,
                        color: c.textSecondary,
                      ),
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
            showFoldersButton: !isFullDesktop,
            onToggleLayout: () {
              ref.read(mindLayoutModeProvider.notifier).state =
                  layoutMode == MindLayoutMode.grid
                      ? MindLayoutMode.list
                      : MindLayoutMode.grid;
            },
            onOpenFolders: isFullDesktop
                ? () {
                    HapticFeedback.selectionClick();
                    setState(
                      () => _isTabletSidebarVisible = !_isTabletSidebarVisible,
                    );
                  }
                : _openMenu,
            onOpenSearch: _openSearch,
            onOpenCreateMenu: _showCreateMenuSheet,
            isSearchOpen: _isSearchOpen,
            searchController: _searchCtrl,
            searchFocusNode: _searchFocusNode,
            onCloseSearch: _closeSearch,
            onSearchChanged: _onSearchChanged,
            isTrashView: isTrashView,
            hasTrashNotes: notes.isNotEmpty,
            onEmptyTrash: () =>
                ref.read(mindNotesProvider.notifier).emptyTrash(),
          ),
        ),

        // Floating Study Focus Corner Prompt when reviewing Flashcards or MCQs
        if (activeView == MindView.flashcards || activeView == MindView.mcq)
          DraggableFloatingFocusHost(
            initialRight: 14,
            initialBottom: actionDockBottom + 62,
            child: StudyFocusCornerPrompt(
              studyTitle: activeView == MindView.flashcards
                  ? 'SM-2 Flashcards Review'
                  : 'MCQ Exam Practice',
              studyKind: activeView == MindView.flashcards ? 'flashcards' : 'mcq',
            ),
          ),

        // Bottom Floating Pill Dock (phones only; tablets use DesktopSidebar)
        if (!isWideLandscape &&
            !ref.watch(mindFocusModeActiveProvider) &&
            (!_isSearchOpen || viewInsetBottom == 0))
          Positioned(
            left: 0,
            right: 0,
            bottom: floatingBottomOffset,
            child: const MindBottomNavDock(),
          ),
      ],
    );

    final swipeableCanvasBody = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (d) => _mindDragStartX = d.globalPosition.dx,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0.0;
        if (v.abs() < 340) return;
        // Left-edge swipe right opens Folders drawer when not permanently embedded
        if (!isFullDesktop && _mindDragStartX <= 36 && v > 320 && _menuCtrl.value < 0.1) {
          _openMenu();
          return;
        }
        if (!isFullDesktop && _menuCtrl.value > 0.2 && v < -320) {
          _closeMenu();
          return;
        }
        // Horizontal flick switches MindView tabs when not in a folder, search, or multi-select
        if (_isSearchOpen || selectedFolderId != null || selectedIds.isNotEmpty) {
          return;
        }
        if (v.abs() < 420) return;
        const order = MindView.values;
        final idx = order.indexOf(activeView);
        if (idx < 0) return;
        final nextIdx = v < 0
            ? (idx + 1).clamp(0, order.length - 1)
            : (idx - 1).clamp(0, order.length - 1);
        if (nextIdx != idx) {
          HapticFeedback.selectionClick();
          ref.read(mindActiveViewProvider.notifier).state = order[nextIdx];
        }
      },
      child: canvasBody,
    );

    final Widget responsiveBody = isFullDesktop
        ? Row(
            children: [
              if (_isTabletSidebarVisible)
                SizedBox(
                  width: 276,
                  child: MindFoldersDrawer(
                    onClose: null,
                    isEmbeddedSidebar: true,
                    presetSubjects: _studyPresetSubjects,
                    onCustomSubject: _promptCustomSubjectFilter,
                    onOpenNote: _openNote,
                    onUploadPdfToFolder: (f) =>
                        _importAnyMultipleFiles(targetFolder: f),
                    onAddMcqToFolder: (f) async {
                      ref.read(mindSelectedFolderIdProvider.notifier).state = f.id;
                      setState(() => _folderSubTab = 'mcqs');
                      await McqVaultView.showCreateMcqSheet(
                        context,
                        defaultFolderId: f.id,
                      );
                    },
                  ),
                ),
              Expanded(child: swipeableCanvasBody),
            ],
          )
        : AnimatedBuilder(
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
                        child: MindFoldersDrawer(
                          onClose: _closeMenu,
                          presetSubjects: _studyPresetSubjects,
                          onCustomSubject: _promptCustomSubjectFilter,
                          onOpenNote: _openNote,
                          onUploadPdfToFolder: (f) =>
                              _importAnyMultipleFiles(targetFolder: f),
                        ),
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
                                    onHorizontalDragEnd: (d) {
                                      if ((d.primaryVelocity ?? 0) < -180) {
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
            child: swipeableCanvasBody,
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
              if (!isFullDesktop && _menuCtrl.value > 0.1) {
                _closeMenu();
              } else if (_isSearchOpen) {
                _closeSearch();
              } else if (selectedIds.isNotEmpty) {
                ref.read(mindSelectedNoteIdsProvider.notifier).state = <String>{};
              } else {
                final router = GoRouter.maybeOf(context);
                if (router == null) {
                  Navigator.of(context).maybePop();
                } else if (router.canPop()) {
                  router.pop();
                } else {
                  router.go('/home');
                }
              }
            },
            child: responsiveBody,
          ),
        ),
      ),
    );
  }

  Widget _buildStudySubjectBar({
    required FinanceColors c,
    required String? selectedSubject,
    required List<String> dynamicSubjects,
  }) {
    final merged = <String>[
      ..._studyPresetSubjects,
      for (final s in dynamicSubjects)
        if (!_studyPresetSubjects.any((p) => p.toLowerCase() == s.toLowerCase()))
          s,
    ];
    if (selectedSubject != null &&
        selectedSubject.trim().isNotEmpty &&
        !merged.any((p) => p.toLowerCase() == selectedSubject.toLowerCase())) {
      merged.add(selectedSubject.trim());
    }

    final items = <BoardPillTabItem>[
      BoardPillTabItem(
        id: '__all__',
        label: 'All Subjects',
        icon: LucideIcons.layers,
        activeColor: c.accent,
      ),
      for (final s in merged)
        BoardPillTabItem(
          id: s,
          label: s,
          activeColor: c.sky,
        ),
      BoardPillTabItem(
        id: '__custom__',
        label: '+ Custom',
        activeColor: c.emerald,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
      child: BoardPillTabs(
        items: items,
        activeId: (selectedSubject == null || selectedSubject.trim().isEmpty)
            ? '__all__'
            : selectedSubject,
        onSelected: (id) {
          if (id == '__custom__') {
            _promptCustomSubjectFilter();
          } else if (id == '__all__') {
            ref.read(mindSelectedSubjectProvider.notifier).state = null;
          } else {
            ref.read(mindSelectedSubjectProvider.notifier).state = id;
          }
        },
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

  Widget _inlineGroupLabel(
    String label,
    IconData icon,
    Color color,
    FinanceColors c,
  ) {
    return Row(
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.85,
            color: c.textTertiary,
          ),
        ),
      ],
    );
  }

  Widget _buildFolderSubTabBar(FinanceColors c, String? folderName) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
      child: Row(
        children: [
          Expanded(
            child: BoardPillTabs(
              items: [
                BoardPillTabItem(
                  id: 'all',
                  label: 'Notes & PDFs',
                  icon: LucideIcons.fileText,
                  activeColor: c.accent,
                ),
                BoardPillTabItem(
                  id: 'mcqs',
                  label: 'Folder MCQs',
                  icon: LucideIcons.circleCheckBig,
                  activeColor: c.indigo,
                ),
              ],
              activeId: _folderSubTab == 'mcqs' ? 'mcqs' : 'all',
              onSelected: (id) => setState(() => _folderSubTab = id),
            ),
          ),
          const SizedBox(width: 8),
          ObsidianInteractiveButton(
            label: '+ MCQ',
            icon: LucideIcons.plus,
            accentColor: c.indigo,
            compact: true,
            onPressed: () async {
              final fid = ref.read(mindSelectedFolderIdProvider);
              await McqVaultView.showCreateMcqSheet(
                context,
                defaultFolderId: fid,
              );
              setState(() => _folderSubTab = 'mcqs');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMiniCarouselCard(
    NoteItem n,
    FinanceColors c,
    bool smartInvert,
  ) {
    return TdPressable(
      onTap: () => _openNote(n),
      child: SizedBox(
        width: 158,
        child: FinanceGlassCard(
          borderRadius: 14,
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (n.isStudyCanvas)
                StudyCanvasThumbnail(
                  document: n.parseStudyDocument(),
                  invert: smartInvert && c.isDark,
                  accentColor: c.accent,
                  height: 84,
                  noteId: n.id,
                  thumbnailUrl: n.canvasData?['thumbnailUrl']?.toString(),
                  isPdf: n.isPdf,
                  pageCount: n.pageCount,
                  title: n.title,
                )
              else
                Container(
                  height: 84,
                  width: double.infinity,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: Text(
                    n.noteType == NoteType.checklist
                        ? n.checklist.map((e) => '• ${e.text}').take(3).join('\n')
                        : (n.content.trim().isEmpty ? 'Quick note' : n.content.trim()),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5, color: c.textSecondary),
                  ),
                ),
              const SizedBox(height: 7),
              Text(
                n.title.isEmpty ? 'Untitled' : n.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                n.isPdf
                    ? 'PDF · ${n.pageCount}p'
                    : (n.isStudyCanvas
                        ? 'Canvas · ${n.pageCount}p'
                        : (n.noteType == NoteType.checklist ? 'Checklist' : 'Note')),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: c.textTertiary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wrapDismissibleNoteCard({
    required NoteItem note,
    required Widget child,
    required bool multiSelectActive,
  }) {
    if (multiSelectActive) return child;
    final c = FinanceColors.of(context);
    final isTrashed = note.isTrashed;
    return Dismissible(
      key: ValueKey('swipe_${note.id}'),
      direction: DismissDirection.horizontal,
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: c.emerald.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.emerald.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              note.isPinned ? LucideIcons.pinOff : LucideIcons.pin,
              size: 18,
              color: c.emerald,
            ),
            const SizedBox(width: 6),
            Text(
              note.isPinned ? 'Unpin' : 'Pin',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: c.emerald,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: (isTrashed ? c.emerald : c.rose).withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: (isTrashed ? c.emerald : c.rose).withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isTrashed ? 'Restore' : 'Trash',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: isTrashed ? c.emerald : c.rose,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              isTrashed ? LucideIcons.rotateCcw : LucideIcons.trash2,
              size: 18,
              color: isTrashed ? c.emerald : c.rose,
            ),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        HapticFeedback.lightImpact();
        try {
          if (direction == DismissDirection.startToEnd) {
            await ref.read(mindNotesProvider.notifier).updateNote(
                  note.id,
                  isPinned: !note.isPinned,
                );
            return false; // spring back cleanly
          }
          await ref.read(mindNotesProvider.notifier).updateNote(
                note.id,
                isTrashed: !isTrashed,
              );
          return true;
        } catch (_) {
          return false;
        }
      },
      child: child,
    );
  }

  Widget _buildNotesSliver(
    List<NoteItem> items,
    MindLayoutMode layoutMode,
    Set<String> selectedIds,
    bool smartInvert,
    double workspaceWidth, {
    bool highlightPinned = false,
  }) {
    final multiSelectActive = selectedIds.isNotEmpty;
    if (layoutMode == MindLayoutMode.list) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        sliver: SliverList.separated(
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, idx) {
            final note = items[idx];
            return _wrapDismissibleNoteCard(
              note: note,
              multiSelectActive: multiSelectActive,
              child: NoteMasonryCard(
                key: ValueKey(note.id),
                note: note,
                isSelected: selectedIds.contains(note.id),
                smartInvert: smartInvert,
                highlightPinned: highlightPinned,
                onTap: () => _openNote(note),
                onLongPress: () => _toggleSelectNote(note.id),
                onTogglePin: highlightPinned
                    ? () => ref.read(mindNotesProvider.notifier).updateNote(
                          note.id,
                          isPinned: !note.isPinned,
                        )
                    : null,
                onToggleImportant: highlightPinned
                    ? () => ref.read(mindNotesProvider.notifier).updateNote(
                          note.id,
                          isImportant: !note.isImportant,
                        )
                    : null,
              ),
            );
          },
        ),
      );
    }

    final columns =
        workspaceWidth >= 1020 ? 4 : (workspaceWidth >= 680 ? 3 : 2);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      sliver: SliverMasonryGrid.count(
        crossAxisCount: columns,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childCount: items.length,
        itemBuilder: (_, idx) {
          final note = items[idx];
          return _wrapDismissibleNoteCard(
            note: note,
            multiSelectActive: multiSelectActive,
            child: NoteMasonryCard(
              key: ValueKey(note.id),
              note: note,
              isSelected: selectedIds.contains(note.id),
              smartInvert: smartInvert,
              highlightPinned: highlightPinned,
              onTap: () => _openNote(note),
              onLongPress: () => _toggleSelectNote(note.id),
              onTogglePin: highlightPinned
                  ? () => ref.read(mindNotesProvider.notifier).updateNote(
                        note.id,
                        isPinned: !note.isPinned,
                      )
                  : null,
              onToggleImportant: highlightPinned
                  ? () => ref.read(mindNotesProvider.notifier).updateNote(
                        note.id,
                        isImportant: !note.isImportant,
                      )
                  : null,
            ),
          );
        },
      ),
    );
  }
}

class _CreateOptionTile extends StatelessWidget {
  const _CreateOptionTile({
    required this.c,
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final FinanceColors c;
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TdPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.bgSecondary,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.borderButton),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.3)),
              ),
              child: Icon(icon, size: 20, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: FinanceTypography.display(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(LucideIcons.chevronRight, size: 16, color: c.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _NewStudyNotebookSheet extends StatefulWidget {
  const _NewStudyNotebookSheet({this.initialSubject});

  final String? initialSubject;

  @override
  State<_NewStudyNotebookSheet> createState() => _NewStudyNotebookSheetState();
}

class _NewStudyNotebookSheetState extends State<_NewStudyNotebookSheet> {
  static const List<String> _presetSubjects = [
    'Mathematics',
    'Physics',
    'CS & AI',
    'Chemistry',
    'Biology',
    'Exam Prep',
    'General',
  ];

  final _titleCtrl = TextEditingController();
  final _customSubjectCtrl = TextEditingController();
  String? _selectedPreset = 'Mathematics';
  bool _useCustomSubject = false;
  PaperPattern _selectedPattern = PaperPattern.cornell;

  @override
  void initState() {
    super.initState();
    final initSub = widget.initialSubject?.trim();
    if (initSub != null && initSub.isNotEmpty) {
      if (_presetSubjects.contains(initSub)) {
        _selectedPreset = initSub;
      } else {
        _useCustomSubject = true;
        _customSubjectCtrl.text = initSub;
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _customSubjectCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FinanceModalSheet(
      title: 'New Study Notebook',
      titleLeading: Icon(LucideIcons.penTool, size: 18, color: c.accent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _titleCtrl,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Notebook title (e.g. Calculus Ch. 4)',
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'STUDY SUBJECT',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: c.textTertiary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final s in _presetSubjects)
                TdPressable(
                  onTap: () => setState(() {
                    _useCustomSubject = false;
                    _selectedPreset = _selectedPreset == s ? null : s;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: (!_useCustomSubject && _selectedPreset == s)
                          ? c.skySoft
                          : c.bgSecondary,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: (!_useCustomSubject && _selectedPreset == s)
                            ? c.cyan
                            : c.borderButton,
                      ),
                    ),
                    child: Text(
                      s,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: (!_useCustomSubject && _selectedPreset == s)
                            ? c.cyan
                            : c.textSecondary,
                      ),
                    ),
                  ),
                ),
              TdPressable(
                onTap: () => setState(() => _useCustomSubject = !_useCustomSubject),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _useCustomSubject ? c.accentSoft : c.bgSecondary,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _useCustomSubject ? c.accent : c.borderButton,
                    ),
                  ),
                  child: Text(
                    '+ Custom',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _useCustomSubject ? c.accent : c.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_useCustomSubject) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _customSubjectCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Enter custom subject (e.g. MPH 101)',
              ),
            ),
          ],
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
              final active = _selectedPattern == pattern;
              return TdPressable(
                onTap: () => setState(() => _selectedPattern = pattern),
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
              onPressed: () {
                final subject = _useCustomSubject
                    ? _customSubjectCtrl.text.trim()
                    : (_selectedPreset ?? '');
                Navigator.of(context).pop((
                  title: _titleCtrl.text.trim(),
                  subject: subject.isEmpty ? null : subject,
                  pattern: _selectedPattern,
                ));
              },
              icon: const Icon(LucideIcons.sparkles, size: 16),
              label: const Text('Open Study Canvas'),
            ),
          ),
        ],
      ),
    );
  }
}
