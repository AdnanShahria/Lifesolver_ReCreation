import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../_core/offline/sync_engine.dart';
import 'mind_api_service.dart';
import 'mind_local_cache.dart';

/// Background queue worker that uploads queued PDFs, compressed page images,
/// and thumbnails to R2 cloud storage via `/api/mind/files/upload` without ever
/// blocking note creation or drawing UX.
class MindMediaSyncWorker {
  MindMediaSyncWorker._();

  static final MindMediaSyncWorker instance = MindMediaSyncWorker._();

  bool _running = false;
  final MindApiService _api = MindApiService();

  bool get isRunning => _running;

  Future<void> drainQueue() async {
    if (_running || SyncEngine.instance.isOffline) return;
    _running = true;
    try {
      final items = await MindLocalCache.loadPendingMediaUploads();
      if (items.isEmpty) return;

      final remaining = <PendingMediaUpload>[];
      // Collect per-note replacements so we patch each note once per cycle
      final noteUrlPatches = <String, _NoteMediaPatch>{};
      final ownerByNote = <String, String?>{};

      for (final item in items) {
        final resolvedNoteId = SyncEngine.instance.resolveServerId(item.noteId);
        item.noteId = resolvedNoteId;

        // Wait until the note itself has synced from offline_* to a real server ID
        if (resolvedNoteId.startsWith('offline_') || resolvedNoteId.isEmpty) {
          remaining.add(item);
          continue;
        }

        if (SyncEngine.instance.isOffline) {
          remaining.add(item);
          continue;
        }

        Uint8List? bytes;
        try {
          if (item.kind == 'pdf' || item.kind == 'thumbnail') {
            final path = item.localFilePath;
            if (path != null && path.isNotEmpty) {
              final f = File(path);
              if (await f.exists()) {
                bytes = await f.readAsBytes();
              }
            }
            if (bytes == null && item.kind == 'thumbnail') {
              final thumbFile = await MindLocalCache.loadThumbnailFile(resolvedNoteId);
              if (thumbFile != null) bytes = await thumbFile.readAsBytes();
            }
          } else if (item.mediaId != null && item.mediaId!.isNotEmpty) {
            final rawUri = await MindLocalCache.loadMedia(item.mediaId!);
            if (rawUri != null && rawUri.startsWith('data:')) {
              final commaIdx = rawUri.indexOf(',');
              if (commaIdx > 5) {
                bytes = base64Decode(rawUri.substring(commaIdx + 1));
              }
            }
          }
        } catch (_) {
          bytes = null;
        }

        if (bytes == null || bytes.isEmpty) {
          // Local source missing; drop so queue never stalls
          continue;
        }

        try {
          final resolvedFolderId = item.folderId != null && item.folderId!.isNotEmpty
              ? SyncEngine.instance.resolveServerId(item.folderId!)
              : null;
          final uploaded = await _api.uploadStudyFile(
            bytes: bytes,
            filename: item.filename,
            mimeType: item.mimeType,
            folderId: (resolvedFolderId != null && resolvedFolderId.startsWith('offline_'))
                ? null
                : resolvedFolderId,
            noteId: resolvedNoteId,
          );
          if (uploaded.url.isEmpty) {
            throw StateError('Empty URL returned from upload');
          }

          ownerByNote[resolvedNoteId] = item.ownerId;
          final patch = noteUrlPatches.putIfAbsent(resolvedNoteId, _NoteMediaPatch.new);
          if (item.kind == 'pdf') {
            patch.sourcePdfUrl = uploaded.url;
          } else if (item.kind == 'thumbnail') {
            patch.thumbnailUrl = uploaded.url;
          } else if (item.mediaId != null) {
            patch.mediaUrls[item.mediaId!] = uploaded.url;
          }

          // Clean up temporary raw PDF file after confirmed R2 upload
          if (item.kind == 'pdf' && item.localFilePath != null) {
            try {
              final f = File(item.localFilePath!);
              if (await f.exists()) await f.delete();
            } catch (_) {}
          }
        } catch (err) {
          item.retries += 1;
          item.lastError = err.toString();
          if (item.retries < 6) {
            remaining.add(item);
          }
        }
      }

      await MindLocalCache.savePendingMediaUploads(remaining);

      // Apply collected URL patches into local drafts and enqueue note PUTs
      for (final entry in noteUrlPatches.entries) {
        final noteId = entry.key;
        final patch = entry.value;
        final ownerId = ownerByNote[noteId];
        await _applyNotePatch(noteId, ownerId, patch);
      }

      if (noteUrlPatches.isNotEmpty) {
        unawaited(SyncEngine.instance.flushBatch());
      }
    } finally {
      _running = false;
    }
  }

  Future<void> _applyNotePatch(
    String noteId,
    String? ownerId,
    _NoteMediaPatch patch,
  ) async {
    try {
      final draft = await MindLocalCache.loadDraft(ownerId: ownerId, noteId: noteId);
      if (draft == null || draft['canvasData'] is! Map) return;
      final canvas = Map<String, dynamic>.from(draft['canvasData'] as Map);

      if (patch.sourcePdfUrl != null && patch.sourcePdfUrl!.isNotEmpty) {
        canvas['sourcePdfUrl'] = patch.sourcePdfUrl;
      }
      if (patch.thumbnailUrl != null && patch.thumbnailUrl!.isNotEmpty) {
        canvas['thumbnailUrl'] = patch.thumbnailUrl;
      }

      if (patch.mediaUrls.isNotEmpty && canvas['pages'] is List) {
        final nextPages = <Map<String, dynamic>>[];
        for (final rawPage in canvas['pages'] as List) {
          if (rawPage is! Map) continue;
          final page = Map<String, dynamic>.from(rawPage);
          if (page['images'] is List) {
            final nextImages = <Map<String, dynamic>>[];
            for (final rawImg in page['images'] as List) {
              if (rawImg is! Map) continue;
              final img = Map<String, dynamic>.from(rawImg);
              final id = img['id']?.toString() ?? '';
              final remoteUrl = patch.mediaUrls[id];
              if (remoteUrl != null && remoteUrl.isNotEmpty) {
                img['src'] = remoteUrl;
                img['dataUrl'] = remoteUrl;
              }
              nextImages.add(img);
            }
            page['images'] = nextImages;
          }
          nextPages.add(page);
        }
        canvas['pages'] = nextPages;
      }

      final title = draft['title']?.toString() ?? 'Study Notebook';
      await MindLocalCache.saveDraft(
        ownerId: ownerId,
        noteId: noteId,
        title: title,
        canvasData: canvas,
        pendingCloudSync: true,
      );

      // Build cloud-safe payload (replace any still-inline data: URIs with local:// references)
      final cloudCanvas = _replaceInlineWithLocalRefs(canvas);
      await SyncEngine.instance.enqueueMutation(
        method: 'PUT',
        path: '/api/mind/notes/$noteId',
        body: {'canvasData': cloudCanvas},
      );
    } catch (_) {}
  }

  Map<String, dynamic> _replaceInlineWithLocalRefs(Map<String, dynamic> canvas) {
    final cloned = Map<String, dynamic>.from(canvas);
    final rawPages = canvas['pages'];
    if (rawPages is! List) return cloned;
    final nextPages = <Map<String, dynamic>>[];
    for (final rawPage in rawPages) {
      if (rawPage is! Map) continue;
      final page = Map<String, dynamic>.from(rawPage);
      if (page['images'] is List) {
        final nextImages = <Map<String, dynamic>>[];
        for (final rawImg in page['images'] as List) {
          if (rawImg is! Map) continue;
          final img = Map<String, dynamic>.from(rawImg);
          final id = img['id']?.toString() ?? '';
          final src = img['src']?.toString() ?? img['dataUrl']?.toString() ?? '';
          if (src.startsWith('data:') && id.isNotEmpty) {
            final ref = '${MindLocalCache.localMediaPrefix}$id';
            img['src'] = ref;
            img['dataUrl'] = ref;
          }
          nextImages.add(img);
        }
        page['images'] = nextImages;
      }
      nextPages.add(page);
    }
    cloned['pages'] = nextPages;
    return cloned;
  }
}

class _NoteMediaPatch {
  String? sourcePdfUrl;
  String? thumbnailUrl;
  final Map<String, String> mediaUrls = {};
}
