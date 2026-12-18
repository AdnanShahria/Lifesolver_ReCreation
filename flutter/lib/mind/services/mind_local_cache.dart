import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';

/// Persistent device-first cache & lossless-clarity image compressor for Mind Study Studio.
/// Survives app backgrounding, restarts, and user logouts; isolates drafts per user ID.
class MindLocalCache {
  MindLocalCache._();

  static const String localMediaPrefix = 'local://';
  static const int cloudCanvasMaxBytes = 900000;
  static const int maxPdfUploadBytes = 20 * 1024 * 1024;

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
      await file.writeAsString(payload, flush: true);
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
      await file.writeAsString(dataUri, flush: true);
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

  /// Compresses rasterized PNG page bytes to crisp WebP (quality 90 -> 78) on
  /// Android/iOS while preserving text sharpness, with PNG fallback elsewhere.
  static Future<({Uint8List bytes, String mimeType})> compressRasterPage(
    Uint8List pngBytes, {
    int quality = 90,
    int maxBytes = 380000,
  }) async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) {
      return (bytes: pngBytes, mimeType: 'image/png');
    }
    try {
      Uint8List best = await FlutterImageCompress.compressWithList(
        pngBytes,
        quality: quality,
        format: CompressFormat.webp,
      );
      if (best.length > maxBytes) {
        for (final q in const [86, 82, 78]) {
          if (q >= quality) continue;
          final next = await FlutterImageCompress.compressWithList(
            pngBytes,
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
