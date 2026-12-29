import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../models/flashcard.dart';
import '../models/mcq_item.dart';
import '../models/mind_enums.dart';
import '../models/note_folder.dart';
import '../models/note_item.dart';
import '../services/mind_api_service.dart';
import '../services/mind_local_cache.dart';

final mindApiServiceProvider = Provider<MindApiService>((ref) {
  return MindApiService();
});

/// Honest sync status exposed to Mind UI (never blocks or nags the user).
final mindSyncStatusProvider =
    StateProvider<MindSyncStatus>((ref) => MindSyncStatus.localOnly);

/// Count of durable local changes queued for opportunistic background sync.
final mindPendingSyncCountProvider = StateProvider<int>((ref) => 0);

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

String _vaultOwner(Ref ref) {
  final userId = ref.read(authProvider.select((a) => a.valueOrNull?.user?.id));
  return (userId != null && userId.isNotEmpty) ? userId : 'local';
}

bool _hasRemoteUser(Ref ref) {
  final userId = ref.read(authProvider.select((a) => a.valueOrNull?.user?.id));
  return userId != null && userId.isNotEmpty;
}

Future<void> _updateSyncState(Ref ref, {String? ownerId, bool offline = false}) async {
  final owner = ownerId ?? _vaultOwner(ref);
  final ops = await MindLocalCache.loadPendingSyncOps(owner);
  ref.read(mindPendingSyncCountProvider.notifier).state = ops.length;
  if (!_hasRemoteUser(ref)) {
    ref.read(mindSyncStatusProvider.notifier).state = MindSyncStatus.localOnly;
  } else if (ops.isNotEmpty) {
    ref.read(mindSyncStatusProvider.notifier).state = MindSyncStatus.pendingSync;
  } else if (offline) {
    ref.read(mindSyncStatusProvider.notifier).state = MindSyncStatus.offline;
  } else {
    ref.read(mindSyncStatusProvider.notifier).state = MindSyncStatus.synced;
  }
}

List<NoteItem> _filterNotes(
  List<NoteItem> allNotes, {
  required MindView view,
  String? folderId,
  String? search,
  String? studySubject,
}) {
  final q = (search ?? '').trim().toLowerCase();
  final subj = (studySubject ?? '').trim();
  final filtered = allNotes.where((n) {
    if (view == MindView.trash) return n.isTrashed;
    if (n.isTrashed) return false;
    if (view == MindView.archived) return n.isArchived;
    if (n.isArchived) return false;

    if (folderId != null && folderId.isNotEmpty && n.folderId != folderId) {
      return false;
    }
    if (subj.isNotEmpty && n.studySubject != subj) return false;

    if (view == MindView.notes && n.noteType == NoteType.studyCanvas) {
      return false;
    }
    if (view == MindView.study && n.noteType != NoteType.studyCanvas) {
      return false;
    }
    if (view == MindView.pinned && !n.isPinned) return false;
    if (view == MindView.important && !n.isImportant) return false;

    if (q.isNotEmpty) {
      final hay =
          '${n.title} ${n.content} ${n.studySubject ?? ''} ${n.tags.join(' ')}'
              .toLowerCase();
      if (!hay.contains(q)) return false;
    }
    return true;
  }).toList()
    ..sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return (b.updatedAt ?? '').compareTo(a.updatedAt ?? '');
    });
  return filtered;
}

MindNotesBundle _buildLocalNotesBundle(
  List<NoteItem> allNotes,
  List<McqItem> mcqs,
  List<FlashcardItem> cards, {
  required MindView view,
  String? folderId,
  String? search,
  String? studySubject,
}) {
  final active = allNotes.where((n) => !n.isTrashed && !n.isArchived).toList();
  final importantNotes = active.where((n) => n.isImportant).length;
  final importantMcqs = mcqs.where((m) => m.isImportant).length;
  final counts = MindCounts(
    all: active.length,
    notes: active.where((n) => n.noteType != NoteType.studyCanvas).length,
    study: active.where((n) => n.noteType == NoteType.studyCanvas).length,
    pinned: active.where((n) => n.isPinned).length,
    favorites: active.where((n) => n.isFavorite).length,
    important: importantNotes + importantMcqs,
    importantNotes: importantNotes,
    importantMcqs: importantMcqs,
    mcqs: mcqs.length,
    archived: allNotes.where((n) => n.isArchived && !n.isTrashed).length,
    trash: allNotes.where((n) => n.isTrashed).length,
    dueFlashcards: cards.where((c) => c.isDue).length,
  );
  final subjects = <String>{
    for (final n in allNotes)
      if (!n.isTrashed && (n.studySubject?.trim().isNotEmpty ?? false))
        n.studySubject!.trim(),
  }.toList()
    ..sort();
  return MindNotesBundle(
    notes: _filterNotes(
      allNotes,
      view: view,
      folderId: folderId,
      search: search,
      studySubject: studySubject,
    ),
    counts: counts,
    subjects: subjects,
  );
}

List<T> _mergeKeepingLocal<T>(
  List<T> remote,
  List<T> local,
  String Function(T) getId,
  Set<String> pendingIds,
) {
  final seen = <String>{};
  final merged = <T>[];
  for (final item in local) {
    final id = getId(item);
    if (MindLocalCache.isLocalOnlyId(id) || pendingIds.contains(id)) {
      merged.add(item);
      seen.add(id);
    }
  }
  for (final item in remote) {
    final id = getId(item);
    if (seen.add(id)) {
      merged.add(item);
    }
  }
  return merged;
}

/// Opportunistically replays queued local-first ops when a backend is connected.
Future<void> flushMindSyncQueue(Ref ref) async {
  if (!_hasRemoteUser(ref)) {
    await _updateSyncState(ref);
    return;
  }
  final owner = _vaultOwner(ref);
  final api = ref.read(mindApiServiceProvider);
  final queue = await MindLocalCache.loadPendingSyncOps(owner);
  if (queue.isEmpty) {
    await _updateSyncState(ref, ownerId: owner);
    return;
  }

  final remaining = <PendingSyncOp>[];
  for (int i = 0; i < queue.length; i++) {
    final op = queue[i];
    final p = op.payload ?? const <String, dynamic>{};
    try {
      if (op.entity == 'note') {
        if (op.action == 'create') {
          final created = await api.createNote(
            title: p['title']?.toString() ?? '',
            content: p['content']?.toString() ?? '',
            noteType: NoteType.fromApi(p['noteType']),
            folderId: p['folderId']?.toString(),
            paperPattern: PaperPattern.fromApi(p['paperPattern']),
            paperColor: p['paperColor']?.toString() ?? '#FFFFFF',
            studySubject: p['studySubject']?.toString(),
            isPinned: mindParseBool(p['isPinned']),
            isImportant: mindParseBool(p['isImportant']),
          );
          if (op.targetId != null) {
            await MindLocalCache.remapNoteId(op.targetId!, created.id);
            final all = await MindLocalCache.loadVaultNotes(owner);
            await MindLocalCache.saveVaultNotes(
              owner,
              all.map((n) => n.id == op.targetId ? created : n).toList(),
            );
            for (int j = i + 1; j < queue.length; j++) {
              if (queue[j].entity == 'note' && queue[j].targetId == op.targetId) {
                queue[j].targetId = created.id;
              }
            }
          }
        } else if (op.action == 'update' &&
            op.targetId != null &&
            !MindLocalCache.isLocalOnlyId(op.targetId)) {
          await api.updateNote(
            op.targetId!,
            title: p['title'] as String?,
            content: p['content'] as String?,
            folderId: p['folderId'] as String?,
            paperColor: p['paperColor'] as String?,
            studySubject: p['studySubject'] as String?,
            isPinned: p['isPinned'] as bool?,
            isFavorite: p['isFavorite'] as bool?,
            isImportant: p['isImportant'] as bool?,
            isArchived: p['isArchived'] as bool?,
            isTrashed: p['isTrashed'] as bool?,
          );
        } else if (op.action == 'delete' &&
            op.targetId != null &&
            !MindLocalCache.isLocalOnlyId(op.targetId)) {
          await api.deleteNotePermanent(op.targetId!);
        } else if (op.action == 'emptyTrash') {
          await api.emptyTrash();
        }
      } else if (op.entity == 'folder') {
        if (op.action == 'create') {
          await api.createFolder(
            name: p['name']?.toString() ?? 'Folder',
            parentFolderId: p['parentFolderId']?.toString(),
            color: p['color']?.toString() ?? '#8b5cf6',
          );
        } else if (op.action == 'update' &&
            op.targetId != null &&
            !MindLocalCache.isLocalOnlyId(op.targetId)) {
          await api.updateFolder(
            op.targetId!,
            name: p['name'] as String?,
            isCollapsed: p['isCollapsed'] as bool?,
            color: p['color'] as String?,
          );
        } else if (op.action == 'delete' &&
            op.targetId != null &&
            !MindLocalCache.isLocalOnlyId(op.targetId)) {
          await api.deleteFolder(op.targetId!);
        }
      } else if (op.entity == 'flashcard') {
        if (op.action == 'create') {
          await api.createFlashcard(
            front: p['front']?.toString() ?? '',
            back: p['back']?.toString() ?? '',
            deckName: p['deckName']?.toString() ?? 'General',
            noteId: p['noteId']?.toString(),
          );
        } else if (op.action == 'review' &&
            op.targetId != null &&
            !MindLocalCache.isLocalOnlyId(op.targetId)) {
          await api.reviewFlashcard(op.targetId!, mindParseInt(p['quality'], fallback: 3));
        } else if (op.action == 'delete' &&
            op.targetId != null &&
            !MindLocalCache.isLocalOnlyId(op.targetId)) {
          await api.deleteFlashcard(op.targetId!);
        }
      } else if (op.entity == 'mcq') {
        if (op.action == 'create') {
          await api.createMcq(
            partName: p['partName']?.toString() ?? 'Part 1',
            subject: p['subject']?.toString() ?? 'General',
            question: p['question']?.toString() ?? '',
            options: (p['options'] as List? ?? const [])
                .map((e) => e.toString())
                .toList(),
            correctIndex: mindParseInt(p['correctIndex']),
            explanation: p['explanation']?.toString() ?? '',
            isImportant: mindParseBool(p['isImportant']),
          );
        } else if (op.action == 'delete' &&
            op.targetId != null &&
            !MindLocalCache.isLocalOnlyId(op.targetId)) {
          await api.deleteMcq(op.targetId!);
        }
      }
    } catch (err) {
      op.retries += 1;
      op.lastError = err.toString();
      remaining.add(op);
    }
  }

  await MindLocalCache.savePendingSyncOps(owner, remaining);
  await _updateSyncState(ref, ownerId: owner, offline: remaining.isNotEmpty);
}

/// Unfiltered active notes list used by the nested File Explorer tree so every
/// expanded folder shows its files regardless of the active folder/view filter.
final mindTreeNotesProvider = FutureProvider<List<NoteItem>>((ref) async {
  ref.watch(authProvider.select((a) => a.valueOrNull?.user?.id));
  final owner = _vaultOwner(ref);
  final localNotes = await MindLocalCache.loadVaultNotes(owner);
  if (!_hasRemoteUser(ref)) {
    return _filterNotes(localNotes, view: MindView.all);
  }
  try {
    final bundle =
        await ref.read(mindApiServiceProvider).getNotes(view: MindView.all);
    final ops = await MindLocalCache.loadPendingSyncOps(owner);
    final pendingIds = {
      for (final op in ops)
        if (op.entity == 'note' && op.targetId != null) op.targetId!,
    };
    final merged =
        _mergeKeepingLocal<NoteItem>(bundle.notes, localNotes, (n) => n.id, pendingIds);
    await MindLocalCache.saveVaultNotes(owner, merged);
    await _updateSyncState(ref, ownerId: owner);
    return _filterNotes(merged, view: MindView.all);
  } catch (_) {
    await _updateSyncState(ref, ownerId: owner, offline: true);
    return _filterNotes(localNotes, view: MindView.all);
  }
});

final mindNotesProvider =
    AsyncNotifierProvider<MindNotesNotifier, MindNotesBundle>(
  MindNotesNotifier.new,
);

class MindNotesNotifier extends AsyncNotifier<MindNotesBundle> {
  @override
  Future<MindNotesBundle> build() async {
    ref.watch(authProvider.select((a) => a.valueOrNull?.user?.id));
    final view = ref.watch(mindActiveViewProvider);
    final folderId = ref.watch(mindSelectedFolderIdProvider);
    final selectedSubject = ref.watch(mindSelectedSubjectProvider);
    final search = ref.watch(mindSearchQueryProvider);
    final keepAll =
        folderId == null && (view == MindView.flashcards || view == MindView.mcq);
    final effView = keepAll ? MindView.all : view;
    final effFolder = keepAll ? null : folderId;
    final effSearch = keepAll ? null : search;
    final effSubject =
        (!keepAll && folderId == null && view == MindView.study)
            ? selectedSubject
            : null;

    final owner = _vaultOwner(ref);
    final localNotes = await MindLocalCache.loadVaultNotes(owner);
    final localMcqs = await MindLocalCache.loadVaultMcqs(owner);
    final localCards = await MindLocalCache.loadVaultFlashcards(owner);
    final localBundle = _buildLocalNotesBundle(
      localNotes,
      localMcqs,
      localCards,
      view: effView,
      folderId: effFolder,
      search: effSearch,
      studySubject: effSubject,
    );

    if (!_hasRemoteUser(ref)) {
      await _updateSyncState(ref, ownerId: owner);
      return localBundle;
    }

    try {
      final bundle = await ref.read(mindApiServiceProvider).getNotes(
            view: effView,
            folderId: effFolder,
            search: effSearch,
            studySubject: effSubject,
          );
      final ops = await MindLocalCache.loadPendingSyncOps(owner);
      final pendingIds = {
        for (final op in ops)
          if (op.entity == 'note' && op.targetId != null) op.targetId!,
      };
      if (effView == MindView.all &&
          effFolder == null &&
          (effSearch == null || effSearch.trim().isEmpty) &&
          effSubject == null) {
        final mergedAll =
            _mergeKeepingLocal<NoteItem>(bundle.notes, localNotes, (n) => n.id, pendingIds);
        await MindLocalCache.saveVaultNotes(owner, mergedAll);
        await _updateSyncState(ref, ownerId: owner);
        return MindNotesBundle(
          notes: mergedAll,
          counts: bundle.counts,
          subjects: bundle.subjects,
        );
      }
      final mergedView = _mergeKeepingLocal<NoteItem>(
        bundle.notes,
        localBundle.notes,
        (n) => n.id,
        pendingIds,
      );
      await _updateSyncState(ref, ownerId: owner);
      return MindNotesBundle(
        notes: mergedView,
        counts: bundle.counts,
        subjects: bundle.subjects,
      );
    } catch (_) {
      await _updateSyncState(ref, ownerId: owner, offline: true);
      return localBundle;
    }
  }

  Future<void> refresh() async {
    final owner = _vaultOwner(ref);
    final view = ref.read(mindActiveViewProvider);
    final folderId = ref.read(mindSelectedFolderIdProvider);
    final selectedSubject = ref.read(mindSelectedSubjectProvider);
    final search = ref.read(mindSearchQueryProvider);
    final keepAll =
        folderId == null && (view == MindView.flashcards || view == MindView.mcq);
    final effView = keepAll ? MindView.all : view;
    final effFolder = keepAll ? null : folderId;
    final effSearch = keepAll ? null : search;
    final effSubject =
        (!keepAll && folderId == null && view == MindView.study)
            ? selectedSubject
            : null;

    final localNotes = await MindLocalCache.loadVaultNotes(owner);
    final localMcqs = await MindLocalCache.loadVaultMcqs(owner);
    final localCards = await MindLocalCache.loadVaultFlashcards(owner);
    final localBundle = _buildLocalNotesBundle(
      localNotes,
      localMcqs,
      localCards,
      view: effView,
      folderId: effFolder,
      search: effSearch,
      studySubject: effSubject,
    );

    if (!_hasRemoteUser(ref)) {
      state = AsyncValue.data(localBundle);
      await _updateSyncState(ref, ownerId: owner);
      return;
    }

    try {
      final bundle = await ref.read(mindApiServiceProvider).getNotes(
            view: effView,
            folderId: effFolder,
            search: effSearch,
            studySubject: effSubject,
          );
      final ops = await MindLocalCache.loadPendingSyncOps(owner);
      final pendingIds = {
        for (final op in ops)
          if (op.entity == 'note' && op.targetId != null) op.targetId!,
      };
      final merged = _mergeKeepingLocal<NoteItem>(
        bundle.notes,
        localBundle.notes,
        (n) => n.id,
        pendingIds,
      );
      if (effView == MindView.all &&
          effFolder == null &&
          (effSearch == null || effSearch.trim().isEmpty) &&
          effSubject == null) {
        await MindLocalCache.saveVaultNotes(owner, merged);
      }
      state = AsyncValue.data(
        MindNotesBundle(
          notes: merged,
          counts: bundle.counts,
          subjects: bundle.subjects,
        ),
      );
      await _updateSyncState(ref, ownerId: owner);
    } catch (_) {
      state = AsyncValue.data(localBundle);
      await _updateSyncState(ref, ownerId: owner, offline: true);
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
    final owner = _vaultOwner(ref);
    final effectiveFolderId = folderId ?? ref.read(mindSelectedFolderIdProvider);
    final nowIso = DateTime.now().toIso8601String();
    final localNote = NoteItem(
      id: MindLocalCache.generateLocalId('note'),
      folderId: effectiveFolderId,
      title: title,
      content: content,
      noteType: noteType,
      checklist: checklist ?? const [],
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
      createdAt: nowIso,
      updatedAt: nowIso,
    );

    // Hard local storage FIRST
    await MindLocalCache.upsertVaultNote(owner, localNote);

    NoteItem result = localNote;
    if (_hasRemoteUser(ref)) {
      try {
        final created = await ref.read(mindApiServiceProvider).createNote(
              title: title,
              content: content,
              noteType: noteType,
              folderId: effectiveFolderId,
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
        await MindLocalCache.remapNoteId(localNote.id, created.id);
        await MindLocalCache.deleteVaultNote(owner, localNote.id);
        await MindLocalCache.upsertVaultNote(owner, created);
        result = created;
        await _updateSyncState(ref, ownerId: owner);
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'note',
          action: 'create',
          targetId: localNote.id,
          payload: MindLocalCache.noteToJson(localNote),
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    } else {
      await MindLocalCache.enqueueSyncOp(
        owner,
        entity: 'note',
        action: 'create',
        targetId: localNote.id,
        payload: MindLocalCache.noteToJson(localNote),
      );
      await _updateSyncState(ref, ownerId: owner);
    }

    await refresh();
    ref.invalidate(mindFoldersProvider);
    ref.invalidate(mindTreeNotesProvider);
    return result;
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
    final owner = _vaultOwner(ref);
    final allLocal = await MindLocalCache.loadVaultNotes(owner);
    final idx = allLocal.indexWhere((n) => n.id == id);
    final nowIso = DateTime.now().toIso8601String();
    final existing = idx >= 0
        ? allLocal[idx]
        : NoteItem(id: id, title: title ?? '', createdAt: nowIso);
    final localUpdated = existing.copyWith(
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
      openCount: touchLastOpened ? existing.openCount + 1 : existing.openCount,
      lastOpenedAt: touchLastOpened ? nowIso : existing.lastOpenedAt,
      updatedAt: nowIso,
    );

    // Hard local storage FIRST — never revert on remote failure
    await MindLocalCache.upsertVaultNote(owner, localUpdated);

    NoteItem result = localUpdated;
    if (_hasRemoteUser(ref) && !MindLocalCache.isLocalOnlyId(id)) {
      try {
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
        await MindLocalCache.upsertVaultNote(owner, updated);
        result = updated;
        await _updateSyncState(ref, ownerId: owner);
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'note',
          action: 'update',
          targetId: id,
          payload: {
            if (title != null) 'title': title,
            if (content != null) 'content': content,
            if (folderId != null) 'folderId': folderId,
            if (paperColor != null) 'paperColor': paperColor,
            if (studySubject != null) 'studySubject': studySubject,
            if (isPinned != null) 'isPinned': isPinned,
            if (isFavorite != null) 'isFavorite': isFavorite,
            if (isImportant != null) 'isImportant': isImportant,
            if (isArchived != null) 'isArchived': isArchived,
            if (isTrashed != null) 'isTrashed': isTrashed,
          },
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    } else if (!MindLocalCache.isLocalOnlyId(id)) {
      await MindLocalCache.enqueueSyncOp(
        owner,
        entity: 'note',
        action: 'update',
        targetId: id,
        payload: MindLocalCache.noteToJson(localUpdated),
      );
      await _updateSyncState(ref, ownerId: owner);
    }

    final current = state.valueOrNull;
    if (current != null) {
      final replaced =
          current.notes.map((n) => n.id == result.id ? result : n).toList();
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
    return result;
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
      final replaced =
          current.notes.map((n) => n.id == note.id ? bumped : n).toList();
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
    await MindLocalCache.upsertVaultNote(_vaultOwner(ref), updated);
    final current = state.valueOrNull;
    if (current != null) {
      final replaced =
          current.notes.map((n) => n.id == updated.id ? updated : n).toList();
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
    final owner = _vaultOwner(ref);
    final idSet = noteIds.toSet();
    final current = await MindLocalCache.loadVaultNotes(owner);
    final nowIso = DateTime.now().toIso8601String();
    final next = <NoteItem>[];
    for (final n in current) {
      if (!idSet.contains(n.id)) {
        next.add(n);
        continue;
      }
      if (action == 'delete') continue;
      next.add(switch (action) {
        'pin' => n.copyWith(isPinned: true, updatedAt: nowIso),
        'unpin' => n.copyWith(isPinned: false, updatedAt: nowIso),
        'important' => n.copyWith(isImportant: true, updatedAt: nowIso),
        'unimportant' => n.copyWith(isImportant: false, updatedAt: nowIso),
        'archive' => n.copyWith(isArchived: true, updatedAt: nowIso),
        'unarchive' => n.copyWith(isArchived: false, updatedAt: nowIso),
        'trash' => n.copyWith(isTrashed: true, updatedAt: nowIso),
        'restore' => n.copyWith(isTrashed: false, updatedAt: nowIso),
        _ => n.copyWith(updatedAt: nowIso),
      });
    }
    await MindLocalCache.saveVaultNotes(owner, next);

    if (_hasRemoteUser(ref)) {
      try {
        await ref.read(mindApiServiceProvider).batchNotes(
              noteIds: noteIds,
              action: action,
              data: data,
            );
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'note',
          action: 'batch',
          payload: {'noteIds': noteIds, 'action': action, if (data != null) 'data': data},
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    }
    await refresh();
    ref.invalidate(mindFoldersProvider);
    ref.invalidate(mindTreeNotesProvider);
  }

  Future<int> emptyTrash() async {
    final owner = _vaultOwner(ref);
    final current = await MindLocalCache.loadVaultNotes(owner);
    final deletedCount = current.where((n) => n.isTrashed).length;
    await MindLocalCache.saveVaultNotes(
      owner,
      current.where((n) => !n.isTrashed).toList(),
    );

    if (_hasRemoteUser(ref)) {
      try {
        final deleted = await ref.read(mindApiServiceProvider).emptyTrash();
        await refresh();
        ref.invalidate(mindTreeNotesProvider);
        return deleted;
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'note',
          action: 'emptyTrash',
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    }
    await refresh();
    ref.invalidate(mindTreeNotesProvider);
    return deletedCount;
  }

  Future<void> deletePermanent(String id) async {
    final owner = _vaultOwner(ref);
    await MindLocalCache.deleteVaultNote(owner, id);
    if (_hasRemoteUser(ref) && !MindLocalCache.isLocalOnlyId(id)) {
      try {
        await ref.read(mindApiServiceProvider).deleteNotePermanent(id);
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'note',
          action: 'delete',
          targetId: id,
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    }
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
  Future<List<NoteFolder>> build() async {
    ref.watch(authProvider.select((a) => a.valueOrNull?.user?.id));
    final owner = _vaultOwner(ref);
    final local = await MindLocalCache.loadVaultFolders(owner);
    if (!_hasRemoteUser(ref)) return local;
    try {
      final remote = await ref.read(mindApiServiceProvider).getFolders();
      final ops = await MindLocalCache.loadPendingSyncOps(owner);
      final pendingIds = {
        for (final op in ops)
          if (op.entity == 'folder' && op.targetId != null) op.targetId!,
      };
      final merged =
          _mergeKeepingLocal<NoteFolder>(remote, local, (f) => f.id, pendingIds);
      await MindLocalCache.saveVaultFolders(owner, merged);
      return merged;
    } catch (_) {
      return local;
    }
  }

  Future<void> refresh() async {
    final owner = _vaultOwner(ref);
    final local = await MindLocalCache.loadVaultFolders(owner);
    if (!_hasRemoteUser(ref)) {
      state = AsyncValue.data(local);
      return;
    }
    try {
      final remote = await ref.read(mindApiServiceProvider).getFolders();
      final ops = await MindLocalCache.loadPendingSyncOps(owner);
      final pendingIds = {
        for (final op in ops)
          if (op.entity == 'folder' && op.targetId != null) op.targetId!,
      };
      final merged =
          _mergeKeepingLocal<NoteFolder>(remote, local, (f) => f.id, pendingIds);
      await MindLocalCache.saveVaultFolders(owner, merged);
      state = AsyncValue.data(merged);
    } catch (_) {
      state = AsyncValue.data(local);
    }
  }

  Future<NoteFolder> createFolder({
    required String name,
    String? parentFolderId,
    String color = '#8b5cf6',
  }) async {
    final owner = _vaultOwner(ref);
    final localFolder = NoteFolder(
      id: MindLocalCache.generateLocalId('folder'),
      name: name,
      parentFolderId: parentFolderId,
      color: color,
      createdAt: DateTime.now().toIso8601String(),
    );
    final cur = await MindLocalCache.loadVaultFolders(owner);
    await MindLocalCache.saveVaultFolders(owner, [...cur, localFolder]);

    NoteFolder result = localFolder;
    if (_hasRemoteUser(ref)) {
      try {
        final created = await ref.read(mindApiServiceProvider).createFolder(
              name: name,
              parentFolderId: parentFolderId,
              color: color,
            );
        final all = await MindLocalCache.loadVaultFolders(owner);
        await MindLocalCache.saveVaultFolders(
          owner,
          all.map((f) => f.id == localFolder.id ? created : f).toList(),
        );
        result = created;
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'folder',
          action: 'create',
          targetId: localFolder.id,
          payload: MindLocalCache.folderToJson(localFolder),
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    }
    await refresh();
    return result;
  }

  Future<void> toggleCollapse(NoteFolder folder) async {
    final owner = _vaultOwner(ref);
    final toggled = folder.copyWith(isCollapsed: !folder.isCollapsed);
    final cur = await MindLocalCache.loadVaultFolders(owner);
    await MindLocalCache.saveVaultFolders(
      owner,
      cur.map((f) => f.id == folder.id ? toggled : f).toList(),
    );
    final stateList = state.valueOrNull;
    if (stateList != null) {
      state = AsyncValue.data(
        stateList.map((f) => f.id == folder.id ? toggled : f).toList(),
      );
    }

    if (_hasRemoteUser(ref) && !MindLocalCache.isLocalOnlyId(folder.id)) {
      try {
        await ref.read(mindApiServiceProvider).updateFolder(
              folder.id,
              isCollapsed: toggled.isCollapsed,
            );
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'folder',
          action: 'update',
          targetId: folder.id,
          payload: {'isCollapsed': toggled.isCollapsed},
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    }
  }

  Future<void> deleteFolder(String id) async {
    final owner = _vaultOwner(ref);
    final cur = await MindLocalCache.loadVaultFolders(owner);
    await MindLocalCache.saveVaultFolders(
      owner,
      cur.where((f) => f.id != id).toList(),
    );
    if (_hasRemoteUser(ref) && !MindLocalCache.isLocalOnlyId(id)) {
      try {
        await ref.read(mindApiServiceProvider).deleteFolder(id);
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'folder',
          action: 'delete',
          targetId: id,
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    }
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
  Future<List<FlashcardItem>> build() async {
    ref.watch(authProvider.select((a) => a.valueOrNull?.user?.id));
    final owner = _vaultOwner(ref);
    final local = await MindLocalCache.loadVaultFlashcards(owner);
    if (!_hasRemoteUser(ref)) return local;
    try {
      final remote = await ref.read(mindApiServiceProvider).getFlashcards();
      final ops = await MindLocalCache.loadPendingSyncOps(owner);
      final pendingIds = {
        for (final op in ops)
          if (op.entity == 'flashcard' && op.targetId != null) op.targetId!,
      };
      final merged = _mergeKeepingLocal<FlashcardItem>(
        remote,
        local,
        (c) => c.id,
        pendingIds,
      );
      await MindLocalCache.saveVaultFlashcards(owner, merged);
      return merged;
    } catch (_) {
      return local;
    }
  }

  Future<void> refresh() async {
    final owner = _vaultOwner(ref);
    final local = await MindLocalCache.loadVaultFlashcards(owner);
    if (!_hasRemoteUser(ref)) {
      state = AsyncValue.data(local);
      return;
    }
    try {
      final remote = await ref.read(mindApiServiceProvider).getFlashcards();
      await MindLocalCache.saveVaultFlashcards(owner, remote);
      state = AsyncValue.data(remote);
    } catch (_) {
      state = AsyncValue.data(local);
    }
  }

  Future<FlashcardItem> createCard({
    required String front,
    required String back,
    String deckName = 'General',
    String? noteId,
  }) async {
    final owner = _vaultOwner(ref);
    final localCard = FlashcardItem(
      id: MindLocalCache.generateLocalId('card'),
      front: front,
      back: back,
      deckName: deckName,
      noteId: noteId,
      nextReviewDate: DateTime.now().toIso8601String().substring(0, 10),
      createdAt: DateTime.now().toIso8601String(),
    );
    final cur = await MindLocalCache.loadVaultFlashcards(owner);
    await MindLocalCache.saveVaultFlashcards(owner, [localCard, ...cur]);

    FlashcardItem result = localCard;
    if (_hasRemoteUser(ref)) {
      try {
        final created = await ref.read(mindApiServiceProvider).createFlashcard(
              front: front,
              back: back,
              deckName: deckName,
              noteId: noteId,
            );
        final all = await MindLocalCache.loadVaultFlashcards(owner);
        await MindLocalCache.saveVaultFlashcards(
          owner,
          all.map((c) => c.id == localCard.id ? created : c).toList(),
        );
        result = created;
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'flashcard',
          action: 'create',
          targetId: localCard.id,
          payload: MindLocalCache.flashcardToJson(localCard),
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    }
    await refresh();
    ref.read(mindNotesProvider.notifier).refresh();
    return result;
  }

  Future<void> reviewCard(String id, int quality) async {
    final owner = _vaultOwner(ref);
    final cur = await MindLocalCache.loadVaultFlashcards(owner);
    final updatedLocal = cur.map((c) {
      if (c.id != id) return c;
      final nextDays =
          quality < 3 ? 1 : (c.interval * c.easeFactor).round().clamp(1, 3650);
      final nextDate = DateTime.now()
          .add(Duration(days: nextDays))
          .toIso8601String()
          .substring(0, 10);
      return FlashcardItem(
        id: c.id,
        front: c.front,
        back: c.back,
        deckName: c.deckName,
        repetitions: quality < 3 ? 0 : c.repetitions + 1,
        interval: nextDays,
        easeFactor: c.easeFactor,
        nextReviewDate: nextDate,
        noteId: c.noteId,
        isDue: quality < 3,
        createdAt: c.createdAt,
      );
    }).toList();
    await MindLocalCache.saveVaultFlashcards(owner, updatedLocal);
    state = AsyncValue.data(updatedLocal);

    if (_hasRemoteUser(ref) && !MindLocalCache.isLocalOnlyId(id)) {
      try {
        final updated =
            await ref.read(mindApiServiceProvider).reviewFlashcard(id, quality);
        final next = updatedLocal.map((c) => c.id == id ? updated : c).toList();
        await MindLocalCache.saveVaultFlashcards(owner, next);
        state = AsyncValue.data(next);
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'flashcard',
          action: 'review',
          targetId: id,
          payload: {'quality': quality},
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    }
    ref.read(mindNotesProvider.notifier).refresh();
  }

  Future<void> deleteCard(String id) async {
    final owner = _vaultOwner(ref);
    final cur = await MindLocalCache.loadVaultFlashcards(owner);
    final next = cur.where((c) => c.id != id).toList();
    await MindLocalCache.saveVaultFlashcards(owner, next);
    state = AsyncValue.data(next);
    if (_hasRemoteUser(ref) && !MindLocalCache.isLocalOnlyId(id)) {
      try {
        await ref.read(mindApiServiceProvider).deleteFlashcard(id);
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'flashcard',
          action: 'delete',
          targetId: id,
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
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
  Future<McqVaultBundle> build() async {
    ref.watch(authProvider.select((a) => a.valueOrNull?.user?.id));
    final owner = _vaultOwner(ref);
    final local = await MindLocalCache.loadVaultMcqs(owner);
    if (!_hasRemoteUser(ref)) return _recomputeBundle(local);
    try {
      final bundle = await ref.read(mindApiServiceProvider).getMcqs();
      final ops = await MindLocalCache.loadPendingSyncOps(owner);
      final pendingIds = {
        for (final op in ops)
          if (op.entity == 'mcq' && op.targetId != null) op.targetId!,
      };
      final merged =
          _mergeKeepingLocal<McqItem>(bundle.mcqs, local, (m) => m.id, pendingIds);
      await MindLocalCache.saveVaultMcqs(owner, merged);
      return _recomputeBundle(merged);
    } catch (_) {
      return _recomputeBundle(local);
    }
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
    final owner = _vaultOwner(ref);
    final local = await MindLocalCache.loadVaultMcqs(owner);
    if (!_hasRemoteUser(ref)) {
      state = AsyncValue.data(_recomputeBundle(local));
      return;
    }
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
      if (partName == null &&
          subject == null &&
          folderId == null &&
          tag == null &&
          difficulty == null &&
          division == null &&
          !importantOnly &&
          (search == null || search.trim().isEmpty)) {
        await MindLocalCache.saveVaultMcqs(owner, bundle.mcqs);
      }
      state = AsyncValue.data(bundle);
    } catch (_) {
      state = AsyncValue.data(_recomputeBundle(local));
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
    final owner = _vaultOwner(ref);
    final localMcq = McqItem(
      id: (id != null && id.trim().isNotEmpty)
          ? id.trim()
          : MindLocalCache.generateLocalId('mcq'),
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
      createdAt: DateTime.now().toIso8601String(),
      updatedAt: DateTime.now().toIso8601String(),
    );
    final cur = await MindLocalCache.loadVaultMcqs(owner);
    await MindLocalCache.saveVaultMcqs(owner, [localMcq, ...cur]);

    McqItem result = localMcq;
    if (_hasRemoteUser(ref)) {
      try {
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
        final all = await MindLocalCache.loadVaultMcqs(owner);
        await MindLocalCache.saveVaultMcqs(
          owner,
          all.map((m) => m.id == localMcq.id ? created : m).toList(),
        );
        result = created;
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'mcq',
          action: 'create',
          targetId: localMcq.id,
          payload: localMcq.toJson(),
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    }
    await refresh();
    ref.invalidate(mindFoldersProvider);
    ref.read(mindNotesProvider.notifier).refresh();
    return result;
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
    final owner = _vaultOwner(ref);
    final cur = await MindLocalCache.loadVaultMcqs(owner);
    final existingIdx = cur.indexWhere((m) => m.id == id);
    final localUpdated = (existingIdx >= 0
            ? cur[existingIdx]
            : McqItem(id: id, question: question ?? ''))
        .copyWith(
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
      updatedAt: DateTime.now().toIso8601String(),
    );
    final nextLocal = existingIdx >= 0
        ? [for (int i = 0; i < cur.length; i++) i == existingIdx ? localUpdated : cur[i]]
        : [localUpdated, ...cur];
    await MindLocalCache.saveVaultMcqs(owner, nextLocal);
    state = AsyncValue.data(_recomputeBundle(nextLocal));

    McqItem result = localUpdated;
    if (_hasRemoteUser(ref) && !MindLocalCache.isLocalOnlyId(id)) {
      try {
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
        result = updated;
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'mcq',
          action: 'update',
          targetId: id,
          payload: localUpdated.toJson(),
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    }
    ref.invalidate(mindFoldersProvider);
    return result;
  }

  Future<McqItem> toggleImportant(McqItem item) async {
    return updateMcq(item.id, isImportant: !item.isImportant);
  }

  Future<({bool isCorrect, McqItem mcq})> attemptMcq(
    String id,
    int selectedIndex,
  ) async {
    final owner = _vaultOwner(ref);
    final cur = await MindLocalCache.loadVaultMcqs(owner);
    final existingIdx = cur.indexWhere((m) => m.id == id);
    final existing =
        existingIdx >= 0 ? cur[existingIdx] : McqItem(id: id, question: '');
    final isCorrect = existing.correctIndex == selectedIndex;
    final localUpdated = existing.copyWith(
      attemptsCount: existing.attemptsCount + 1,
      correctCount: existing.correctCount + (isCorrect ? 1 : 0),
      lastResult: isCorrect ? 'correct' : 'wrong',
      lastReviewedAt: DateTime.now().toIso8601String(),
      updatedAt: DateTime.now().toIso8601String(),
    );
    final nextLocal = existingIdx >= 0
        ? [for (int i = 0; i < cur.length; i++) i == existingIdx ? localUpdated : cur[i]]
        : [localUpdated, ...cur];
    await MindLocalCache.saveVaultMcqs(owner, nextLocal);
    state = AsyncValue.data(_recomputeBundle(nextLocal));

    if (_hasRemoteUser(ref) && !MindLocalCache.isLocalOnlyId(id)) {
      try {
        final res =
            await ref.read(mindApiServiceProvider).attemptMcq(id, selectedIndex);
        return res;
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'mcq',
          action: 'attempt',
          targetId: id,
          payload: {'selectedIndex': selectedIndex},
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    }
    return (isCorrect: isCorrect, mcq: localUpdated);
  }

  Future<void> deleteMcq(String id) async {
    final owner = _vaultOwner(ref);
    final cur = await MindLocalCache.loadVaultMcqs(owner);
    final next = cur.where((m) => m.id != id).toList();
    await MindLocalCache.saveVaultMcqs(owner, next);
    state = AsyncValue.data(_recomputeBundle(next));
    if (_hasRemoteUser(ref) && !MindLocalCache.isLocalOnlyId(id)) {
      try {
        await ref.read(mindApiServiceProvider).deleteMcq(id);
      } catch (_) {
        await MindLocalCache.enqueueSyncOp(
          owner,
          entity: 'mcq',
          action: 'delete',
          targetId: id,
        );
        await _updateSyncState(ref, ownerId: owner, offline: true);
      }
    }
    ref.read(mindNotesProvider.notifier).refresh();
  }
}
