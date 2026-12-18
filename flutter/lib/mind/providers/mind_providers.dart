import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../models/flashcard.dart';
import '../models/mind_enums.dart';
import '../models/note_folder.dart';
import '../models/note_item.dart';
import '../services/mind_api_service.dart';

final mindApiServiceProvider = Provider<MindApiService>((ref) {
  return MindApiService();
});

final mindActiveViewProvider = StateProvider<MindView>((ref) => MindView.all);

final mindSelectedFolderIdProvider = StateProvider<String?>((ref) => null);

final mindLayoutModeProvider =
    StateProvider<MindLayoutMode>((ref) => MindLayoutMode.grid);

final mindSearchQueryProvider = StateProvider<String>((ref) => '');

final mindSelectedNoteIdsProvider =
    StateProvider<Set<String>>((ref) => <String>{});

/// Saber-inspired smart dark paper inversion toggle (inverts paper, ink, and images
/// cleanly in dark mode while preserving hue & saturation).
final mindSmartInvertProvider = StateProvider<bool>((ref) => true);

/// Saber-inspired stylus-only / palm-rejection toggle (when true, single-finger
/// touch pans/scrolls while stylus draws; when false, finger can draw too).
final mindStylusOnlyProvider = StateProvider<bool>((ref) => false);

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
    final search = ref.watch(mindSearchQueryProvider);
    if (view == MindView.flashcards) {
      return ref.read(mindApiServiceProvider).getNotes(view: MindView.all);
    }
    return ref.read(mindApiServiceProvider).getNotes(
          view: view,
          folderId: folderId,
          search: search,
        );
  }

  Future<void> refresh() async {
    final api = ref.read(mindApiServiceProvider);
    final view = ref.read(mindActiveViewProvider);
    final folderId = ref.read(mindSelectedFolderIdProvider);
    final search = ref.read(mindSearchQueryProvider);
    try {
      final bundle = await api.getNotes(
        view: view == MindView.flashcards ? MindView.all : view,
        folderId: folderId,
        search: search,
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
    List<String> tags = const [],
    MindNoteColor color = MindNoteColor.defaultColor,
    bool isPinned = false,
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
          tags: tags,
          color: color,
          isPinned: isPinned,
        );
    await refresh();
    ref.invalidate(mindFoldersProvider);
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
    List<String>? tags,
    MindNoteColor? color,
    bool? isPinned,
    bool? isFavorite,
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
          tags: tags,
          color: color,
          isPinned: isPinned,
          isFavorite: isFavorite,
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
        MindNotesBundle(notes: replaced, counts: current.counts),
      );
    }
    if (refreshList) {
      await refresh();
      ref.invalidate(mindFoldersProvider);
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
  }

  Future<int> emptyTrash() async {
    final deleted = await ref.read(mindApiServiceProvider).emptyTrash();
    await refresh();
    return deleted;
  }

  Future<void> deletePermanent(String id) async {
    await ref.read(mindApiServiceProvider).deleteNotePermanent(id);
    await refresh();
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
