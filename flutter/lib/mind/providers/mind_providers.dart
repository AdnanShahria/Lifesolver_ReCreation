import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../models/flashcard.dart';
import '../models/mcq_item.dart';
import '../models/mind_enums.dart';
import '../models/note_folder.dart';
import '../models/note_item.dart';
import '../services/mind_api_service.dart';

final mindApiServiceProvider = Provider<MindApiService>((ref) {
  return MindApiService();
});

final mindActiveViewProvider = StateProvider<MindView>((ref) => MindView.all);

final mindSelectedFolderIdProvider = StateProvider<String?>((ref) => null);

final mindSelectedSubjectProvider = StateProvider<String?>((ref) => null);

final mindLayoutModeProvider =
    StateProvider<MindLayoutMode>((ref) => MindLayoutMode.grid);

final mindSearchQueryProvider = StateProvider<String>((ref) => '');

final mindSelectedNoteIdsProvider =
    StateProvider<Set<String>>((ref) => <String>{});

/// Saber-inspired smart dark paper inversion toggle (inverts paper, ink, and images
/// cleanly in dark mode while preserving hue & saturation).
final mindSmartInvertProvider = StateProvider<bool>((ref) => true);

/// Outer workspace backdrop Dark vs Light toggle for Study Canvas
/// (independent of [mindSmartInvertProvider] Paper White vs Dark Paper).
final mindCanvasBackdropDarkProvider = StateProvider<bool>((ref) => true);

/// Whether Mind Study Canvas distraction-free Focus Mode is currently active.
/// Used by [AppShell] to hide the primary sidebar (tablet) and bottom navbar (mobile).
final mindFocusModeActiveProvider = StateProvider<bool>((ref) => false);

/// Currently active note ID highlighted in the Mind Tree File Explorer.
final mindActiveNoteIdProvider = StateProvider<String?>((ref) => null);

/// Input & palm-rejection mode for Study Canvas:
/// - [smartAuto]: detects active stylus automatically; when connected, stylus
///   writes/highlights/lassos/edits and fingers automatically scroll & pan.
///   Falls back to [universal] palm guard if no active stylus is detected yet.
/// - [stylus]: active stylus only; single-finger touch scrolls/pans safely.
/// - [universal]: passive capacitive stylus (mesh/disc tip) + heuristic palm guard
///   using contact-area/radius filtering and blooming-stroke abort.
/// - [touch]: any finger/touch draws freely.
enum StudyInputMode {
  smartAuto('Smart Auto', 'Stylus draws/edits · finger scrolls automatically'),
  stylus('Stylus Only', 'Active pen draws · finger scrolls'),
  universal('Universal Guard', 'Passive pen/disc tip · palm rejected'),
  touch('Hand Draw', 'Touch & finger draw freely');

  const StudyInputMode(this.label, this.subtitle);
  final String label;
  final String subtitle;
}

/// Active canvas input mode (defaults to [StudyInputMode.smartAuto] so active
/// styluses auto-switch writing vs hand scrolling with zero manual toggling).
final mindInputModeProvider =
    StateProvider<StudyInputMode>((ref) => StudyInputMode.smartAuto);

/// Flips true as soon as an active stylus / inverted stylus pointer is detected
/// in the current session, allowing [StudyInputMode.smartAuto] to auto-route
/// stylus -> draw/edit and finger -> scroll/pan.
final mindActiveStylusDetectedProvider = StateProvider<bool>((ref) => false);

/// Saber-inspired stylus-only / palm-rejection toggle (kept in sync for legacy callers).
final mindStylusOnlyProvider = StateProvider<bool>((ref) => true);

/// Enable pressure-sensitive / velocity-simulated tapering strokes on Study Canvas.
final mindPressureEnabledProvider = StateProvider<bool>((ref) => true);

/// Enable auto-straightening for roughly straight pen & highlighter strokes.
final mindAutoStraightenProvider = StateProvider<bool>((ref) => true);

/// Unfiltered active notes list used by the nested File Explorer tree so every
/// expanded folder shows its files regardless of the active folder/view filter.
final mindTreeNotesProvider = FutureProvider<List<NoteItem>>((ref) async {
  final userId = ref.watch(
    authProvider.select((a) => a.valueOrNull?.user?.id),
  );
  if (userId == null) return const [];
  final bundle =
      await ref.read(mindApiServiceProvider).getNotes(view: MindView.all);
  return bundle.notes;
});

final mindNotesProvider =
    AsyncNotifierProvider<MindNotesNotifier, MindNotesBundle>(
  MindNotesNotifier.new,
);

class MindNotesNotifier extends AsyncNotifier<MindNotesBundle> {
  @override
  Future<MindNotesBundle> build() {
    final userId = ref.watch(
      authProvider.select((a) => a.valueOrNull?.user?.id),
    );
    if (userId == null) {
      return Future.value(const MindNotesBundle());
    }
    final view = ref.watch(mindActiveViewProvider);
    final folderId = ref.watch(mindSelectedFolderIdProvider);
    final selectedSubject = ref.watch(mindSelectedSubjectProvider);
    final search = ref.watch(mindSearchQueryProvider);
    if (folderId == null &&
        (view == MindView.flashcards || view == MindView.mcq)) {
      return ref.read(mindApiServiceProvider).getNotes(view: MindView.all);
    }
    return ref.read(mindApiServiceProvider).getNotes(
          view: view,
          folderId: folderId,
          search: search,
          studySubject:
              (folderId == null && view == MindView.study) ? selectedSubject : null,
        );
  }

  Future<void> refresh() async {
    final api = ref.read(mindApiServiceProvider);
    final view = ref.read(mindActiveViewProvider);
    final folderId = ref.read(mindSelectedFolderIdProvider);
    final selectedSubject = ref.read(mindSelectedSubjectProvider);
    final search = ref.read(mindSearchQueryProvider);
    final keepAll =
        folderId == null && (view == MindView.flashcards || view == MindView.mcq);
    try {
      final bundle = await api.getNotes(
        view: keepAll ? MindView.all : view,
        folderId: keepAll ? null : folderId,
        search: keepAll ? null : search,
        studySubject:
            (!keepAll && folderId == null && view == MindView.study)
                ? selectedSubject
                : null,
      );
      state = AsyncValue.data(bundle);
    } catch (err, st) {
      if (!state.hasValue) {
        state = AsyncValue.error(err, st);
      }
    }
  }

  Future<NoteItem> createNote({
    String title = '',
    String content = '',
    NoteType noteType = NoteType.note,
    String? folderId,
    List<ChecklistItem>? checklist,
    Map<String, dynamic>? canvasData,
    PaperPattern paperPattern = PaperPattern.none,
    String paperColor = '#FFFFFF',
    String? studySubject,
    String? aiSummary,
    String? markedSnippet,
    List<String> tags = const [],
    MindNoteColor color = MindNoteColor.defaultColor,
    bool isPinned = false,
    bool isImportant = false,
  }) async {
    final created = await ref.read(mindApiServiceProvider).createNote(
          title: title,
          content: content,
          noteType: noteType,
          folderId: folderId ?? ref.read(mindSelectedFolderIdProvider),
          checklist: checklist,
          canvasData: canvasData,
          paperPattern: paperPattern,
          paperColor: paperColor,
          studySubject: studySubject,
          aiSummary: aiSummary,
          markedSnippet: markedSnippet,
          tags: tags,
          color: color,
          isPinned: isPinned,
          isImportant: isImportant,
        );
    await refresh();
    ref.invalidate(mindFoldersProvider);
    ref.invalidate(mindTreeNotesProvider);
    return created;
  }

  Future<NoteItem> updateNote(
    String id, {
    String? title,
    String? content,
    NoteType? noteType,
    String? folderId,
    bool clearFolder = false,
    List<ChecklistItem>? checklist,
    Map<String, dynamic>? canvasData,
    PaperPattern? paperPattern,
    String? paperColor,
    String? studySubject,
    bool clearSubject = false,
    String? aiSummary,
    bool clearAiSummary = false,
    String? markedSnippet,
    bool clearMarkedSnippet = false,
    List<String>? tags,
    MindNoteColor? color,
    bool? isPinned,
    bool? isFavorite,
    bool? isImportant,
    bool? isArchived,
    bool? isTrashed,
    bool touchLastOpened = false,
    bool refreshList = true,
  }) async {
    final updated = await ref.read(mindApiServiceProvider).updateNote(
          id,
          title: title,
          content: content,
          noteType: noteType,
          folderId: folderId,
          clearFolder: clearFolder,
          checklist: checklist,
          canvasData: canvasData,
          paperPattern: paperPattern,
          paperColor: paperColor,
          studySubject: studySubject,
          clearSubject: clearSubject,
          aiSummary: aiSummary,
          clearAiSummary: clearAiSummary,
          markedSnippet: markedSnippet,
          clearMarkedSnippet: clearMarkedSnippet,
          tags: tags,
          color: color,
          isPinned: isPinned,
          isFavorite: isFavorite,
          isImportant: isImportant,
          isArchived: isArchived,
          isTrashed: isTrashed,
          touchLastOpened: touchLastOpened,
        );

    final current = state.valueOrNull;
    if (current != null) {
      final replaced = current.notes
          .map((n) => n.id == updated.id ? updated : n)
          .toList();
      state = AsyncValue.data(
        MindNotesBundle(
          notes: replaced,
          counts: current.counts,
          subjects: current.subjects,
        ),
      );
    }
    if (refreshList) {
      await refresh();
      ref.invalidate(mindFoldersProvider);
      ref.invalidate(mindTreeNotesProvider);
    }
    return updated;
  }

  /// Optimistically tracks a note open (bumps `openCount` + `lastOpenedAt`)
  /// and notifies the backend with `touchLastOpened: true`.
  void recordNoteOpened(NoteItem note) {
    final nowIso = DateTime.now().toIso8601String();
    final bumped = note.copyWith(
      openCount: note.openCount + 1,
      lastOpenedAt: nowIso,
    );
    final current = state.valueOrNull;
    if (current != null) {
      final replaced = current.notes
          .map((n) => n.id == note.id ? bumped : n)
          .toList();
      state = AsyncValue.data(
        MindNotesBundle(
          notes: replaced,
          counts: current.counts,
          subjects: current.subjects,
        ),
      );
    }
    updateNote(note.id, touchLastOpened: true, refreshList: false)
        .catchError((_) => bumped);
  }

  Future<NoteItem> summarizeNote(String id, {String? extraText}) async {
    final updated = await ref
        .read(mindApiServiceProvider)
        .summarizeNote(id, extraText: extraText);
    final current = state.valueOrNull;
    if (current != null) {
      final replaced = current.notes
          .map((n) => n.id == updated.id ? updated : n)
          .toList();
      state = AsyncValue.data(
        MindNotesBundle(
          notes: replaced,
          counts: current.counts,
          subjects: current.subjects,
        ),
      );
    }
    return updated;
  }

  Future<void> batchNotes({
    required List<String> noteIds,
    required String action,
    Map<String, dynamic>? data,
  }) async {
    await ref.read(mindApiServiceProvider).batchNotes(
          noteIds: noteIds,
          action: action,
          data: data,
        );
    await refresh();
    ref.invalidate(mindFoldersProvider);
    ref.invalidate(mindTreeNotesProvider);
  }

  Future<int> emptyTrash() async {
    final deleted = await ref.read(mindApiServiceProvider).emptyTrash();
    await refresh();
    ref.invalidate(mindTreeNotesProvider);
    return deleted;
  }

  Future<void> deletePermanent(String id) async {
    await ref.read(mindApiServiceProvider).deleteNotePermanent(id);
    await refresh();
    ref.invalidate(mindTreeNotesProvider);
  }
}

final mindFoldersProvider =
    AsyncNotifierProvider<MindFoldersNotifier, List<NoteFolder>>(
  MindFoldersNotifier.new,
);

class MindFoldersNotifier extends AsyncNotifier<List<NoteFolder>> {
  @override
  Future<List<NoteFolder>> build() {
    final userId = ref.watch(
      authProvider.select((a) => a.valueOrNull?.user?.id),
    );
    if (userId == null) return Future.value(const []);
    return ref.read(mindApiServiceProvider).getFolders();
  }

  Future<void> refresh() async {
    try {
      final folders = await ref.read(mindApiServiceProvider).getFolders();
      state = AsyncValue.data(folders);
    } catch (err, st) {
      if (!state.hasValue) state = AsyncValue.error(err, st);
    }
  }

  Future<NoteFolder> createFolder({
    required String name,
    String? parentFolderId,
    String color = '#8b5cf6',
  }) async {
    final created = await ref.read(mindApiServiceProvider).createFolder(
          name: name,
          parentFolderId: parentFolderId,
          color: color,
        );
    await refresh();
    return created;
  }

  Future<void> toggleCollapse(NoteFolder folder) async {
    final updated = await ref.read(mindApiServiceProvider).updateFolder(
          folder.id,
          isCollapsed: !folder.isCollapsed,
        );
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncValue.data(
        current
            .map((f) => f.id == updated.id
                ? f.copyWith(isCollapsed: updated.isCollapsed)
                : f)
            .toList(),
      );
    }
  }

  Future<void> deleteFolder(String id) async {
    await ref.read(mindApiServiceProvider).deleteFolder(id);
    if (ref.read(mindSelectedFolderIdProvider) == id) {
      ref.read(mindSelectedFolderIdProvider.notifier).state = null;
    }
    await refresh();
    ref.invalidate(mindNotesProvider);
    ref.invalidate(mindTreeNotesProvider);
  }
}

final mindFlashcardsProvider =
    AsyncNotifierProvider<MindFlashcardsNotifier, List<FlashcardItem>>(
  MindFlashcardsNotifier.new,
);

class MindFlashcardsNotifier extends AsyncNotifier<List<FlashcardItem>> {
  @override
  Future<List<FlashcardItem>> build() {
    final userId = ref.watch(
      authProvider.select((a) => a.valueOrNull?.user?.id),
    );
    if (userId == null) return Future.value(const []);
    return ref.read(mindApiServiceProvider).getFlashcards();
  }

  Future<void> refresh() async {
    try {
      final cards = await ref.read(mindApiServiceProvider).getFlashcards();
      state = AsyncValue.data(cards);
    } catch (err, st) {
      if (!state.hasValue) state = AsyncValue.error(err, st);
    }
  }

  Future<FlashcardItem> createCard({
    required String front,
    required String back,
    String deckName = 'General',
    String? noteId,
  }) async {
    final card = await ref.read(mindApiServiceProvider).createFlashcard(
          front: front,
          back: back,
          deckName: deckName,
          noteId: noteId,
        );
    await refresh();
    ref.read(mindNotesProvider.notifier).refresh();
    return card;
  }

  Future<void> reviewCard(String id, int quality) async {
    final updated =
        await ref.read(mindApiServiceProvider).reviewFlashcard(id, quality);
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncValue.data(
        current.map((c) => c.id == updated.id ? updated : c).toList(),
      );
    }
    ref.read(mindNotesProvider.notifier).refresh();
  }

  Future<void> deleteCard(String id) async {
    await ref.read(mindApiServiceProvider).deleteFlashcard(id);
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncValue.data(current.where((c) => c.id != id).toList());
    }
    ref.read(mindNotesProvider.notifier).refresh();
  }
}

final mindMcqsProvider =
    AsyncNotifierProvider<MindMcqsNotifier, McqVaultBundle>(
  MindMcqsNotifier.new,
);

class MindMcqsNotifier extends AsyncNotifier<McqVaultBundle> {
  @override
  Future<McqVaultBundle> build() {
    final userId = ref.watch(
      authProvider.select((a) => a.valueOrNull?.user?.id),
    );
    if (userId == null) return Future.value(const McqVaultBundle());
    return ref.read(mindApiServiceProvider).getMcqs();
  }

  Future<void> refresh({
    String? partName,
    String? subject,
    String? folderId,
    String? tag,
    String? difficulty,
    String? division,
    bool importantOnly = false,
    String? search,
  }) async {
    try {
      final bundle = await ref.read(mindApiServiceProvider).getMcqs(
            partName: partName,
            subject: subject,
            folderId: folderId,
            tag: tag,
            difficulty: difficulty,
            division: division,
            importantOnly: importantOnly,
            search: search,
          );
      state = AsyncValue.data(bundle);
    } catch (err, st) {
      if (!state.hasValue) state = AsyncValue.error(err, st);
    }
  }

  McqVaultBundle _recomputeBundle(List<McqItem> mcqs) {
    final parts = <String>{
      for (final m in mcqs)
        if (m.partName.trim().isNotEmpty) m.partName.trim(),
    }.toList();
    final tags = <String>{
      for (final m in mcqs)
        for (final t in m.tags)
          if (t.trim().isNotEmpty) t.trim(),
    }.toList()
      ..sort();
    final totalAttempts = mcqs.fold<int>(0, (s, m) => s + m.attemptsCount);
    final totalCorrect = mcqs.fold<int>(0, (s, m) => s + m.correctCount);
    final accuracyPct = totalAttempts > 0
        ? ((totalCorrect / totalAttempts) * 100).round()
        : 0;
    return McqVaultBundle(
      mcqs: mcqs,
      parts: parts,
      tags: tags,
      stats: McqStats(
        total: mcqs.length,
        important: mcqs.where((m) => m.isImportant).length,
        mistakes: mcqs.where((m) => m.isMistake).length,
        reviewed: mcqs.where((m) => m.lastReviewedAt != null).length,
        unattempted: mcqs.where((m) => m.attemptsCount == 0).length,
        mastered: mcqs.where((m) => m.isMastered).length,
        accuracyPct: accuracyPct,
      ),
    );
  }

  Future<McqItem> createMcq({
    String? id,
    String partName = 'Part 1',
    String subject = 'General',
    required String question,
    required List<String> options,
    int correctIndex = 0,
    String explanation = '',
    bool isImportant = false,
    String? noteId,
    String? folderId,
    List<String> tags = const [],
    String difficulty = 'medium',
  }) async {
    final created = await ref.read(mindApiServiceProvider).createMcq(
          id: id,
          partName: partName,
          subject: subject,
          question: question,
          options: options,
          correctIndex: correctIndex,
          explanation: explanation,
          isImportant: isImportant,
          noteId: noteId,
          folderId: folderId,
          tags: tags,
          difficulty: difficulty,
        );
    await refresh();
    ref.invalidate(mindFoldersProvider);
    ref.read(mindNotesProvider.notifier).refresh();
    return created;
  }

  Future<List<McqItem>> importMcqsJson(dynamic rawPayload) async {
    final dynamic payload = rawPayload is String
        ? jsonDecode(rawPayload)
        : rawPayload;
    final imported =
        await ref.read(mindApiServiceProvider).importMcqsJson(payload);
    await refresh();
    ref.invalidate(mindFoldersProvider);
    ref.read(mindNotesProvider.notifier).refresh();
    return imported;
  }

  Future<McqItem> updateMcq(
    String id, {
    String? partName,
    String? subject,
    String? question,
    List<String>? options,
    int? correctIndex,
    String? explanation,
    bool? isImportant,
    String? folderId,
    bool clearFolderId = false,
    List<String>? tags,
    String? difficulty,
  }) async {
    final updated = await ref.read(mindApiServiceProvider).updateMcq(
          id,
          partName: partName,
          subject: subject,
          question: question,
          options: options,
          correctIndex: correctIndex,
          explanation: explanation,
          isImportant: isImportant,
          folderId: folderId,
          clearFolderId: clearFolderId,
          tags: tags,
          difficulty: difficulty,
        );
    final current = state.valueOrNull;
    if (current != null) {
      final list = current.mcqs
          .map((m) => m.id == updated.id ? updated : m)
          .toList();
      state = AsyncValue.data(_recomputeBundle(list));
    }
    ref.invalidate(mindFoldersProvider);
    return updated;
  }

  Future<McqItem> toggleImportant(McqItem item) async {
    final updated = await ref
        .read(mindApiServiceProvider)
        .updateMcq(item.id, isImportant: !item.isImportant);
    final current = state.valueOrNull;
    if (current != null) {
      final list = current.mcqs
          .map((m) => m.id == updated.id ? updated : m)
          .toList();
      state = AsyncValue.data(_recomputeBundle(list));
    }
    ref.read(mindNotesProvider.notifier).refresh();
    return updated;
  }

  Future<({bool isCorrect, McqItem mcq})> attemptMcq(
    String id,
    int selectedIndex,
  ) async {
    final res =
        await ref.read(mindApiServiceProvider).attemptMcq(id, selectedIndex);
    final current = state.valueOrNull;
    if (current != null) {
      final list = current.mcqs
          .map((m) => m.id == res.mcq.id ? res.mcq : m)
          .toList();
      state = AsyncValue.data(_recomputeBundle(list));
    }
    return res;
  }

  Future<void> deleteMcq(String id) async {
    await ref.read(mindApiServiceProvider).deleteMcq(id);
    final current = state.valueOrNull;
    if (current != null) {
      final list = current.mcqs.where((m) => m.id != id).toList();
      state = AsyncValue.data(_recomputeBundle(list));
    }
    ref.read(mindNotesProvider.notifier).refresh();
  }
}
