import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';

import '../models/flashcard.dart';
import '../models/mcq_item.dart';
import '../models/note_folder.dart';
import '../models/note_item.dart';

/// Honest local-first sync state surfaced to UI without blocking the user.
enum MindSyncStatus {
  synced,
  pendingSync,
  offline,
  localOnly,
}

/// Durable pending mutation entry queued when the remote backend is unreachable,
/// offline, or returns an error.
class PendingSyncOp {
  PendingSyncOp({
    required this.id,
    required this.entity,
    required this.action,
    this.targetId,
    this.payload,
    required this.createdAtMs,
    this.retries = 0,
    this.lastError,
  });

  final String id;
  /// 'note' | 'folder' | 'flashcard' | 'mcq'
  final String entity;
  /// 'create' | 'update' | 'delete' | 'batch' | 'emptyTrash' | 'review' | 'attempt'
  final String action;
  String? targetId;
  final Map<String, dynamic>? payload;
  final int createdAtMs;
  int retries;
  String? lastError;

  Map<String, dynamic> toJson() => {
        'id': id,
        'entity': entity,
        'action': action,
        if (targetId != null) 'targetId': targetId,
        if (payload != null) 'payload': payload,
        'createdAtMs': createdAtMs,
        'retries': retries,
        if (lastError != null) 'lastError': lastError,
      };

  factory PendingSyncOp.fromJson(Map<String, dynamic> json) {
    return PendingSyncOp(
      id: json['id']?.toString() ?? '',
      entity: json['entity']?.toString() ?? 'note',
      action: json['action']?.toString() ?? 'update',
      targetId: json['targetId']?.toString(),
      payload: json['payload'] is Map
          ? Map<String, dynamic>.from(json['payload'] as Map)
          : null,
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
      retries: (json['retries'] as num?)?.toInt() ?? 0,
      lastError: json['lastError']?.toString(),
    );
  }
}

/// Persistent background upload entry for PDFs, rasterized pages, and thumbnails.
class PendingMediaUpload {
  PendingMediaUpload({
    required this.id,
    required this.noteId,
    this.ownerId,
    this.folderId,
    required this.kind,
    this.mediaId,
    this.localFilePath,
    required this.filename,
    required this.mimeType,
    this.retries = 0,
    this.lastError,
  });

  final String id;
  String noteId;
  final String? ownerId;
  final String? folderId;
  /// 'pdf' | 'page_image' | 'thumbnail'
  final String kind;
  final String? mediaId;
  final String? localFilePath;
  final String filename;
  final String mimeType;
  int retries;
  String? lastError;

  Map<String, dynamic> toJson() => {
        'id': id,
        'noteId': noteId,
        if (ownerId != null) 'ownerId': ownerId,
        if (folderId != null) 'folderId': folderId,
        'kind': kind,
        if (mediaId != null) 'mediaId': mediaId,
        if (localFilePath != null) 'localFilePath': localFilePath,
        'filename': filename,
        'mimeType': mimeType,
        'retries': retries,
        if (lastError != null) 'lastError': lastError,
      };

  factory PendingMediaUpload.fromJson(Map<String, dynamic> json) {
    return PendingMediaUpload(
      id: json['id']?.toString() ?? '',
      noteId: json['noteId']?.toString() ?? '',
      ownerId: json['ownerId']?.toString(),
      folderId: json['folderId']?.toString(),
      kind: json['kind']?.toString() ?? 'page_image',
      mediaId: json['mediaId']?.toString(),
      localFilePath: json['localFilePath']?.toString(),
      filename: json['filename']?.toString() ?? 'upload.webp',
      mimeType: json['mimeType']?.toString() ?? 'image/webp',
      retries: (json['retries'] as num?)?.toInt() ?? 0,
      lastError: json['lastError']?.toString(),
    );
  }
}

/// Persistent device-first cache & lossless-clarity image compressor for Mind Study Studio.
/// Survives app backgrounding, restarts, and user logouts; isolates drafts per user ID.
class MindLocalCache {
  MindLocalCache._();

  static const String localMediaPrefix = 'local://';
  static const String localIdPrefix = 'local_';
  static const int cloudCanvasMaxBytes = 900000;
  static const int maxPdfUploadBytes = 20 * 1024 * 1024;

  static bool isLocalOnlyId(String? id) =>
      id != null && id.startsWith(localIdPrefix);

  static String generateLocalId([String prefix = 'item']) {
    final ts = DateTime.now().microsecondsSinceEpoch;
    return '$localIdPrefix${prefix}_$ts';
  }

  /// Atomic durable write: writes to a temporary sibling file with `flush: true`
  /// then renames into place so crashes/kills never corrupt JSON vault files.
  static Future<void> _writeStringAtomic(File target, String content) async {
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsString(content, flush: true);
    try {
      await tmp.rename(target.path);
    } catch (_) {
      // Fallback on platforms where rename over existing fails
      await target.writeAsString(content, flush: true);
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
    }
  }

  static Future<Directory?> _vaultDir(String? ownerId) async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final safeOwner =
          _sanitizeKey(ownerId?.isNotEmpty == true ? ownerId! : 'local');
      final dir = Directory('${docs.path}/study_vault/vault/$safeOwner');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  static Future<File?> _vaultFile(String? ownerId, String name) async {
    final dir = await _vaultDir(ownerId);
    if (dir == null) return null;
    return File('${dir.path}/$name');
  }

  // ── Model Serializers (avoids editing immutable model files) ─────

  static Map<String, dynamic> noteToJson(NoteItem n) => {
        'id': n.id,
        'folderId': n.folderId,
        'title': n.title,
        'content': n.content,
        'noteType': n.noteType.apiValue,
        'checklist': n.checklist.map((e) => e.toJson()).toList(),
        if (n.canvasData != null) 'canvasData': n.canvasData,
        'paperPattern': n.paperPattern.apiValue,
        'paperColor': n.paperColor,
        'studySubject': n.studySubject,
        'aiSummary': n.aiSummary,
        'markedSnippet': n.markedSnippet,
        'tags': n.tags,
        'isPinned': n.isPinned,
        'isFavorite': n.isFavorite,
        'isImportant': n.isImportant,
        'color': n.color.key,
        'isArchived': n.isArchived,
        'isTrashed': n.isTrashed,
        'openCount': n.openCount,
        'lastOpenedAt': n.lastOpenedAt,
        'updatedAt': n.updatedAt,
        'createdAt': n.createdAt,
      };

  static Map<String, dynamic> folderToJson(NoteFolder f) => {
        'id': f.id,
        'name': f.name,
        'parentFolderId': f.parentFolderId,
        'color': f.color,
        'icon': f.icon,
        'orderIndex': f.orderIndex,
        'isCollapsed': f.isCollapsed,
        'noteCount': f.noteCount,
        'mcqCount': f.mcqCount,
        'createdAt': f.createdAt,
      };

  static Map<String, dynamic> flashcardToJson(FlashcardItem c) => {
        'id': c.id,
        'front': c.front,
        'back': c.back,
        'deckName': c.deckName,
        'repetitions': c.repetitions,
        'interval': c.interval,
        'easeFactor': c.easeFactor,
        'nextReviewDate': c.nextReviewDate,
        'noteId': c.noteId,
        'isDue': c.isDue,
        'createdAt': c.createdAt,
      };

  // ── Durable Local Vault CRUD ─────────────────────────────────────

  static Future<List<NoteItem>> loadVaultNotes(String? ownerId) async {
    try {
      final file = await _vaultFile(ownerId, 'notes.json');
      if (file == null || !await file.exists()) return [];
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) => NoteItem.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveVaultNotes(
    String? ownerId,
    List<NoteItem> notes,
  ) async {
    try {
      final file = await _vaultFile(ownerId, 'notes.json');
      if (file == null) return;
      await _writeStringAtomic(
        file,
        jsonEncode(notes.map(noteToJson).toList()),
      );
    } catch (_) {}
  }

  static Future<void> upsertVaultNote(String? ownerId, NoteItem note) async {
    final current = await loadVaultNotes(ownerId);
    final idx = current.indexWhere((n) => n.id == note.id);
    if (idx >= 0) {
      current[idx] = note;
    } else {
      current.insert(0, note);
    }
    await saveVaultNotes(ownerId, current);
  }

  static Future<void> deleteVaultNote(String? ownerId, String id) async {
    final current = await loadVaultNotes(ownerId);
    current.removeWhere((n) => n.id == id);
    await saveVaultNotes(ownerId, current);
  }

  static Future<List<NoteFolder>> loadVaultFolders(String? ownerId) async {
    try {
      final file = await _vaultFile(ownerId, 'folders.json');
      if (file == null || !await file.exists()) return [];
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) => NoteFolder.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveVaultFolders(
    String? ownerId,
    List<NoteFolder> folders,
  ) async {
    try {
      final file = await _vaultFile(ownerId, 'folders.json');
      if (file == null) return;
      await _writeStringAtomic(
        file,
        jsonEncode(folders.map(folderToJson).toList()),
      );
    } catch (_) {}
  }

  static Future<List<FlashcardItem>> loadVaultFlashcards(
    String? ownerId,
  ) async {
    try {
      final file = await _vaultFile(ownerId, 'flashcards.json');
      if (file == null || !await file.exists()) return [];
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) => FlashcardItem.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveVaultFlashcards(
    String? ownerId,
    List<FlashcardItem> cards,
  ) async {
    try {
      final file = await _vaultFile(ownerId, 'flashcards.json');
      if (file == null) return;
      await _writeStringAtomic(
        file,
        jsonEncode(cards.map(flashcardToJson).toList()),
      );
    } catch (_) {}
  }

  static Future<List<McqItem>> loadVaultMcqs(String? ownerId) async {
    try {
      final file = await _vaultFile(ownerId, 'mcqs.json');
      if (file == null || !await file.exists()) return [];
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) => McqItem.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveVaultMcqs(
    String? ownerId,
    List<McqItem> mcqs,
  ) async {
    try {
      final file = await _vaultFile(ownerId, 'mcqs.json');
      if (file == null) return;
      await _writeStringAtomic(
        file,
        jsonEncode(mcqs.map((m) => m.toJson()).toList()),
      );
    } catch (_) {}
  }

  static Future<List<PendingSyncOp>> loadPendingSyncOps(String? ownerId) async {
    try {
      final file = await _vaultFile(ownerId, 'sync_queue.json');
      if (file == null || !await file.exists()) return [];
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) => PendingSyncOp.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> savePendingSyncOps(
    String? ownerId,
    List<PendingSyncOp> ops,
  ) async {
    try {
      final file = await _vaultFile(ownerId, 'sync_queue.json');
      if (file == null) return;
      await _writeStringAtomic(
        file,
        jsonEncode(ops.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  static Future<void> enqueueSyncOp(
    String? ownerId, {
    required String entity,
    required String action,
    String? targetId,
    Map<String, dynamic>? payload,
  }) async {
    final ops = await loadPendingSyncOps(ownerId);
    // Coalesce consecutive updates to the same entity/id
    if (action == 'update' && targetId != null && payload != null) {
      final idx = ops.indexWhere(
        (e) =>
            e.entity == entity &&
            e.action == 'update' &&
            e.targetId == targetId,
      );
      if (idx >= 0) {
        final merged = <String, dynamic>{
          ...?ops[idx].payload,
          ...payload,
        };
        ops[idx] = PendingSyncOp(
          id: ops[idx].id,
          entity: entity,
          action: action,
          targetId: targetId,
          payload: merged,
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
          retries: ops[idx].retries,
        );
        await savePendingSyncOps(ownerId, ops);
        return;
      }
    }
    ops.add(
      PendingSyncOp(
        id: generateLocalId('op'),
        entity: entity,
        action: action,
        targetId: targetId,
        payload: payload,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    await savePendingSyncOps(ownerId, ops);
  }

  /// Export the complete local vault as a portable JSON backup string.
  static Future<String> exportVaultBackupJson(String? ownerId) async {
    final notes = await loadVaultNotes(ownerId);
    final folders = await loadVaultFolders(ownerId);
    final flashcards = await loadVaultFlashcards(ownerId);
    final mcqs = await loadVaultMcqs(ownerId);
    final pendingOps = await loadPendingSyncOps(ownerId);
    return jsonEncode({
      'schemaVersion': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'ownerId': ownerId?.isNotEmpty == true ? ownerId : 'local',
      'notes': notes.map(noteToJson).toList(),
      'folders': folders.map(folderToJson).toList(),
      'flashcards': flashcards.map(flashcardToJson).toList(),
      'mcqs': mcqs.map((m) => m.toJson()).toList(),
      'pendingSyncOps': pendingOps.map((e) => e.toJson()).toList(),
    });
  }

  /// Import/merge a portable JSON backup into the durable local vault.
  static Future<({int notes, int folders, int flashcards, int mcqs})>
      importVaultBackupJson(String? ownerId, String jsonString) async {
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map) {
      throw const FormatException('Invalid backup JSON');
    }
    final rawNotes = decoded['notes'] as List? ?? const [];
    final rawFolders = decoded['folders'] as List? ?? const [];
    final rawCards = decoded['flashcards'] as List? ?? const [];
    final rawMcqs = decoded['mcqs'] as List? ?? const [];

    final curNotes = {
      for (final n in await loadVaultNotes(ownerId)) n.id: n,
    };
    for (final m in rawNotes.whereType<Map>()) {
      final item = NoteItem.fromJson(Map<String, dynamic>.from(m));
      if (item.id.isNotEmpty) curNotes[item.id] = item;
    }
    await saveVaultNotes(ownerId, curNotes.values.toList());

    final curFolders = {
      for (final f in await loadVaultFolders(ownerId)) f.id: f,
    };
    for (final m in rawFolders.whereType<Map>()) {
      final item = NoteFolder.fromJson(Map<String, dynamic>.from(m));
      if (item.id.isNotEmpty) curFolders[item.id] = item;
    }
    await saveVaultFolders(ownerId, curFolders.values.toList());

    final curCards = {
      for (final c in await loadVaultFlashcards(ownerId)) c.id: c,
    };
    for (final m in rawCards.whereType<Map>()) {
      final item = FlashcardItem.fromJson(Map<String, dynamic>.from(m));
      if (item.id.isNotEmpty) curCards[item.id] = item;
    }
    await saveVaultFlashcards(ownerId, curCards.values.toList());

    final curMcqs = {
      for (final q in await loadVaultMcqs(ownerId)) q.id: q,
    };
    for (final m in rawMcqs.whereType<Map>()) {
      final item = McqItem.fromJson(Map<String, dynamic>.from(m));
      if (item.id.isNotEmpty) curMcqs[item.id] = item;
    }
    await saveVaultMcqs(ownerId, curMcqs.values.toList());

    return (
      notes: rawNotes.length,
      folders: rawFolders.length,
      flashcards: rawCards.length,
      mcqs: rawMcqs.length,
    );
  }

  static String _sanitizeKey(String raw) =>
      raw.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');

  static Future<Directory?> _draftsDir() async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/study_vault/drafts');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  static Future<Directory?> _mediaDir() async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/study_vault/media');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  static Future<Directory?> _thumbnailsDir() async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/study_vault/thumbnails');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  static Future<Directory?> _rawFilesDir() async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/study_vault/raw');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
  }

  static Future<File?> _pendingMediaFile() async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/study_vault');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return File('${dir.path}/pending_media.json');
    } catch (_) {
      return null;
    }
  }

  static Future<File?> saveThumbnail(String noteId, Uint8List bytes) async {
    try {
      final dir = await _thumbnailsDir();
      if (dir == null) return null;
      final file = File('${dir.path}/${_sanitizeKey(noteId)}.webp');
      await file.writeAsBytes(bytes, flush: true);
      return file;
    } catch (_) {
      return null;
    }
  }

  static Future<File?> loadThumbnailFile(String noteId) async {
    if (noteId.trim().isEmpty) return null;
    try {
      final dir = await _thumbnailsDir();
      if (dir == null) return null;
      final file = File('${dir.path}/${_sanitizeKey(noteId)}.webp');
      if (await file.exists()) return file;
    } catch (_) {}
    return null;
  }

  static Future<String?> saveRawFile(String filename, Uint8List bytes) async {
    try {
      final dir = await _rawFilesDir();
      if (dir == null) return null;
      final file = File('${dir.path}/${DateTime.now().microsecondsSinceEpoch}_${_sanitizeKey(filename)}');
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  static Future<List<PendingMediaUpload>> loadPendingMediaUploads() async {
    try {
      final file = await _pendingMediaFile();
      if (file == null || !await file.exists()) return [];
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => PendingMediaUpload.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> savePendingMediaUploads(List<PendingMediaUpload> items) async {
    try {
      final file = await _pendingMediaFile();
      if (file == null) return;
      await _writeStringAtomic(
        file,
        jsonEncode(items.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  static Future<void> enqueueMediaUpload(PendingMediaUpload item) async {
    final items = await loadPendingMediaUploads();
    items.removeWhere((e) =>
        e.noteId == item.noteId &&
        e.kind == item.kind &&
        e.mediaId != null &&
        e.mediaId == item.mediaId);
    items.add(item);
    await savePendingMediaUploads(items);
  }

  static Future<void> remapNoteId(String oldNoteId, String newNoteId) async {
    if (oldNoteId == newNoteId || oldNoteId.isEmpty || newNoteId.isEmpty) return;
    try {
      // Remap thumbnail file
      final oldThumb = await loadThumbnailFile(oldNoteId);
      if (oldThumb != null) {
        final dir = await _thumbnailsDir();
        if (dir != null) {
          final target = File('${dir.path}/${_sanitizeKey(newNoteId)}.webp');
          if (!await target.exists()) {
            await oldThumb.copy(target.path);
          }
        }
      }
      // Remap draft files
      final drafts = await _draftsDir();
      if (drafts != null && await drafts.exists()) {
        final suffix = '__${_sanitizeKey(oldNoteId)}.json';
        await for (final entity in drafts.list()) {
          if (entity is File && entity.path.endsWith(suffix)) {
            final newPath = entity.path.replaceRange(
              entity.path.length - suffix.length,
              entity.path.length,
              '__${_sanitizeKey(newNoteId)}.json',
            );
            final target = File(newPath);
            if (!await target.exists()) {
              await entity.copy(newPath);
            }
          }
        }
      }
      // Remap pending media queue entries
      final items = await loadPendingMediaUploads();
      var changed = false;
      for (final item in items) {
        if (item.noteId == oldNoteId) {
          item.noteId = newNoteId;
          changed = true;
        }
      }
      if (changed) await savePendingMediaUploads(items);
    } catch (_) {}
  }

  static Future<void> saveDraft({
    String? ownerId,
    required String noteId,
    required String title,
    required Map<String, dynamic> canvasData,
    required bool pendingCloudSync,
  }) async {
    try {
      final dir = await _draftsDir();
      if (dir == null) return;
      final safeOwner = _sanitizeKey(ownerId?.isNotEmpty == true ? ownerId! : 'guest');
      final safeNote = _sanitizeKey(noteId);
      final file = File('${dir.path}/${safeOwner}__$safeNote.json');
      final payload = jsonEncode(<String, dynamic>{
        'noteId': noteId,
        'title': title,
        'canvasData': canvasData,
        'savedAtMs': DateTime.now().millisecondsSinceEpoch,
        'pendingCloudSync': pendingCloudSync,
      });
      await _writeStringAtomic(file, payload);
    } catch (_) {
      // Never crash the study canvas on disk error
    }
  }

  static Future<Map<String, dynamic>?> loadDraft({
    String? ownerId,
    required String noteId,
  }) async {
    try {
      final dir = await _draftsDir();
      if (dir == null) return null;
      final safeOwner = _sanitizeKey(ownerId?.isNotEmpty == true ? ownerId! : 'guest');
      final safeNote = _sanitizeKey(noteId);
      final file = File('${dir.path}/${safeOwner}__$safeNote.json');
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveMedia(String mediaId, String dataUri) async {
    try {
      final dir = await _mediaDir();
      if (dir == null) return;
      final file = File('${dir.path}/${_sanitizeKey(mediaId)}.dat');
      await _writeStringAtomic(file, dataUri);
    } catch (_) {}
  }

  static Future<String?> loadMedia(String mediaId) async {
    try {
      final dir = await _mediaDir();
      if (dir == null) return null;
      final file = File('${dir.path}/${_sanitizeKey(mediaId)}.dat');
      if (!await file.exists()) return null;
      return await file.readAsString();
    } catch (_) {
      return null;
    }
  }

  static ({Uint8List bytes, String mimeType, String ext})? _decodeDataUri(
    String dataUri,
  ) {
    if (!dataUri.startsWith('data:')) return null;
    final commaIdx = dataUri.indexOf(',');
    if (commaIdx <= 5) return null;
    final header = dataUri.substring(5, commaIdx);
    if (!header.contains('base64')) return null;
    final mimePart = header.split(';').first.trim().toLowerCase();
    final mimeType = mimePart.isEmpty ? 'image/png' : mimePart;
    final ext = switch (mimeType) {
      'image/webp' => 'webp',
      'image/jpeg' || 'image/jpg' => 'jpg',
      'image/gif' => 'gif',
      _ => 'png',
    };
    try {
      final bytes = base64Decode(dataUri.substring(commaIdx + 1));
      if (bytes.isEmpty) return null;
      return (bytes: bytes, mimeType: mimeType, ext: ext);
    } catch (_) {
      return null;
    }
  }

  /// Keeps Cloudflare D1 payloads safely under row size limits by uploading inline
  /// base64 images to R2 cloud storage when available and caching locally (`local://<id>`).
  static Future<
      ({
        Map<String, dynamic> payload,
        bool slimmed,
        Map<String, String> uploadedUrls,
      })> dehydrateCanvasForCloud(
    Map<String, dynamic> canvasData, {
    int maxBytes = cloudCanvasMaxBytes,
    bool alwaysUploadInlineMedia = false,
    Future<String?> Function(Uint8List bytes, String filename, String mimeType)?
        uploadMedia,
  }) async {
    try {
      final encodedLen = utf8.encode(jsonEncode(canvasData)).length;
      if (encodedLen <= maxBytes &&
          (!alwaysUploadInlineMedia || uploadMedia == null)) {
        return (
          payload: canvasData,
          slimmed: false,
          uploadedUrls: const <String, String>{},
        );
      }

      final cloned = Map<String, dynamic>.from(canvasData);
      final rawPages = canvasData['pages'];
      if (rawPages is! List) {
        return (
          payload: canvasData,
          slimmed: false,
          uploadedUrls: const <String, String>{},
        );
      }

      bool didSlim = false;
      final uploadedUrls = <String, String>{};
      final nextPages = <Map<String, dynamic>>[];
      final pendingUploads = <({
        Map<String, dynamic> imgMap,
        String field,
        String imgId,
        String dataUri,
      })>[];

      for (final rawPage in rawPages) {
        if (rawPage is! Map) continue;
        final pageMap = Map<String, dynamic>.from(rawPage);
        final rawImages = pageMap['images'];
        if (rawImages is List && rawImages.isNotEmpty) {
          final nextImages = <Map<String, dynamic>>[];
          for (final rawImg in rawImages) {
            if (rawImg is! Map) continue;
            final imgMap = Map<String, dynamic>.from(rawImg);
            final imgId = (imgMap['id']?.toString().isNotEmpty == true)
                ? imgMap['id'].toString()
                : DateTime.now().microsecondsSinceEpoch.toString();

            final srcVal = imgMap['src']?.toString();
            final dataUrlVal = imgMap['dataUrl']?.toString();
            if (srcVal != null && srcVal.startsWith('data:')) {
              await saveMedia(imgId, srcVal);
              pendingUploads.add((
                imgMap: imgMap,
                field: 'src',
                imgId: imgId,
                dataUri: srcVal,
              ));
            } else if (dataUrlVal != null && dataUrlVal.startsWith('data:')) {
              await saveMedia(imgId, dataUrlVal);
              pendingUploads.add((
                imgMap: imgMap,
                field: 'dataUrl',
                imgId: imgId,
                dataUri: dataUrlVal,
              ));
            }
            nextImages.add(imgMap);
          }
          pageMap['images'] = nextImages;
        }
        nextPages.add(pageMap);
      }

      // Upload inline media in bounded batches of 3, falling back to local:// if offline
      const batchSize = 3;
      for (int i = 0; i < pendingUploads.length; i += batchSize) {
        final slice = pendingUploads.sublist(
          i,
          (i + batchSize).clamp(0, pendingUploads.length),
        );
        await Future.wait(
          slice.map((item) async {
            String? remoteUrl;
            if (uploadMedia != null) {
              final decoded = _decodeDataUri(item.dataUri);
              if (decoded != null) {
                try {
                  final candidate = await uploadMedia(
                    decoded.bytes,
                    '${_sanitizeKey(item.imgId)}.${decoded.ext}',
                    decoded.mimeType,
                  );
                  if (candidate != null &&
                      (candidate.startsWith('https://') ||
                          candidate.startsWith('http://') ||
                          candidate.startsWith('/cdn/'))) {
                    remoteUrl = candidate;
                  }
                } catch (_) {
                  remoteUrl = null;
                }
              }
            }
            if (remoteUrl != null) {
              item.imgMap[item.field] = remoteUrl;
              uploadedUrls[item.imgId] = remoteUrl;
              didSlim = true;
            } else if (encodedLen > maxBytes) {
              item.imgMap[item.field] = '$localMediaPrefix${item.imgId}';
              didSlim = true;
            }
          }),
        );
      }

      cloned['pages'] = nextPages;
      return (payload: cloned, slimmed: didSlim, uploadedUrls: uploadedUrls);
    } catch (_) {
      return (
        payload: canvasData,
        slimmed: false,
        uploadedUrls: const <String, String>{},
      );
    }
  }

  static Future<Map<String, dynamic>> hydrateCanvas(
    Map<String, dynamic> canvasData,
  ) async {
    try {
      final rawPages = canvasData['pages'];
      if (rawPages is! List) return canvasData;

      final cloned = Map<String, dynamic>.from(canvasData);
      final nextPages = <Map<String, dynamic>>[];

      for (final rawPage in rawPages) {
        if (rawPage is! Map) continue;
        final pageMap = Map<String, dynamic>.from(rawPage);
        final rawImages = pageMap['images'];
        if (rawImages is List && rawImages.isNotEmpty) {
          final nextImages = <Map<String, dynamic>>[];
          for (final rawImg in rawImages) {
            if (rawImg is! Map) continue;
            final imgMap = Map<String, dynamic>.from(rawImg);
            final srcVal = imgMap['src']?.toString();
            final dataUrlVal = imgMap['dataUrl']?.toString();

            if (srcVal != null && srcVal.startsWith(localMediaPrefix)) {
              final resolved =
                  await loadMedia(srcVal.substring(localMediaPrefix.length));
              if (resolved != null && resolved.isNotEmpty) {
                imgMap['src'] = resolved;
              }
            } else if (dataUrlVal != null &&
                dataUrlVal.startsWith(localMediaPrefix)) {
              final resolved = await loadMedia(
                  dataUrlVal.substring(localMediaPrefix.length));
              if (resolved != null && resolved.isNotEmpty) {
                imgMap['dataUrl'] = resolved;
              }
            }
            nextImages.add(imgMap);
          }
          pageMap['images'] = nextImages;
        }
        nextPages.add(pageMap);
      }

      cloned['pages'] = nextPages;
      return cloned;
    } catch (_) {
      return canvasData;
    }
  }

  /// Generates a compact WebP card thumbnail (max width 420px, quality 72, <= ~40KB).
  static Future<Uint8List> generateThumbnail(Uint8List imageBytes) async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) {
      return imageBytes;
    }
    try {
      final compressed = await FlutterImageCompress.compressWithList(
        imageBytes,
        minWidth: 420,
        minHeight: 420,
        quality: 72,
        format: CompressFormat.webp,
      );
      if (compressed.isNotEmpty) return compressed;
    } catch (_) {}
    return imageBytes;
  }

  /// Compresses rasterized PNG/image page bytes to crisp WebP (max 1600px, quality 84 -> 70)
  /// on Android/iOS while preserving text sharpness, with PNG fallback elsewhere.
  static Future<({Uint8List bytes, String mimeType})> compressRasterPage(
    Uint8List pngBytes, {
    int maxDimension = 1600,
    int quality = 84,
    int maxBytes = 280000,
  }) async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) {
      return (bytes: pngBytes, mimeType: 'image/png');
    }
    try {
      Uint8List best = await FlutterImageCompress.compressWithList(
        pngBytes,
        minWidth: maxDimension,
        minHeight: maxDimension,
        quality: quality,
        format: CompressFormat.webp,
      );
      if (best.length > maxBytes) {
        for (final q in const [80, 75, 70]) {
          if (q >= quality) continue;
          final next = await FlutterImageCompress.compressWithList(
            pngBytes,
            minWidth: maxDimension,
            minHeight: maxDimension,
            quality: q,
            format: CompressFormat.webp,
          );
          if (next.isNotEmpty) {
            best = next;
          }
          if (best.length <= maxBytes) break;
        }
      }
      if (best.isNotEmpty && best.length < pngBytes.length) {
        return (bytes: best, mimeType: 'image/webp');
      }
    } catch (_) {
      // Fallback safely to PNG if platform compressor is unavailable
    }
    return (bytes: pngBytes, mimeType: 'image/png');
  }
}
