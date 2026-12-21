import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../_core/offline/sync_engine.dart';
import '../../auth/providers/auth_provider.dart';
import '../canvas/study_canvas_thumbnail.dart';
import '../models/mind_enums.dart';
import '../models/note_folder.dart';
import '../models/note_item.dart';
import '../models/study_canvas_models.dart';
import '../providers/mind_providers.dart';
import 'mind_local_cache.dart';

/// Descriptor for a file being imported (from picker, folder scan, or Android intent).
class MindImportFileEntry {
  const MindImportFileEntry({
    required this.name,
    this.path,
    this.bytes,
    this.mimeType,
  });

  final String name;
  final String? path;
  final Uint8List? bytes;
  final String? mimeType;

  String get extension {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot >= name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  String get titleWithoutExtension {
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    return base.trim().isEmpty ? name : base.trim();
  }
}

/// Summary returned after importing one or more files/folders into Mind Mode.
class MindImportResult {
  const MindImportResult({
    this.createdNotes = const [],
    this.createdFolders = 0,
    this.skippedFiles = 0,
    this.errors = const [],
  });

  final List<NoteItem> createdNotes;
  final int createdFolders;
  final int skippedFiles;
  final List<String> errors;

  NoteItem? get firstNote => createdNotes.isNotEmpty ? createdNotes.first : null;
}

/// Universal importer for Mind Mode / Study Mode supporting:
/// - PDF documents (rasterized onto multi-page Study Canvas)
/// - Images (placed onto Study Canvas with annotation support)
/// - Text / Markdown / Code / Data files (editable + Study Canvas text box)
/// - Any other file format (stored locally & embedded as a study attachment card)
class MindFileImporter {
  MindFileImporter._();

  static const Set<String> _imageExts = {
    'png',
    'jpg',
    'jpeg',
    'webp',
    'gif',
    'bmp',
    'heic',
    'heif',
  };

  static const Set<String> _textExts = {
    'txt',
    'md',
    'markdown',
    'csv',
    'tsv',
    'json',
    'xml',
    'html',
    'htm',
    'log',
    'ini',
    'cfg',
    'conf',
    'yaml',
    'yml',
    'toml',
    'sql',
    'dart',
    'py',
    'js',
    'jsx',
    'ts',
    'tsx',
    'java',
    'kt',
    'kts',
    'c',
    'cpp',
    'h',
    'hpp',
    'cs',
    'go',
    'rs',
    'rb',
    'php',
    'swift',
    'sh',
    'bash',
    'ps1',
    'css',
    'scss',
    'tex',
    'rtf',
    'svg',
  };

  static bool isPdf(MindImportFileEntry entry) {
    return entry.extension == 'pdf' ||
        (entry.mimeType?.toLowerCase().contains('pdf') ?? false);
  }

  static bool isImage(MindImportFileEntry entry) {
    return _imageExts.contains(entry.extension) ||
        (entry.mimeType?.toLowerCase().startsWith('image/') ?? false);
  }

  static bool isText(MindImportFileEntry entry) {
    return _textExts.contains(entry.extension) ||
        (entry.mimeType?.toLowerCase().startsWith('text/') ?? false);
  }

  static Future<Uint8List?> _readBytes(MindImportFileEntry entry) async {
    if (entry.bytes != null && entry.bytes!.isNotEmpty) return entry.bytes;
    if (!kIsWeb && entry.path != null && entry.path!.isNotEmpty) {
      final f = File(entry.path!);
      if (await f.exists()) {
        return f.readAsBytes();
      }
    }
    return null;
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  static String _mimeForExt(String ext, String? fallback) {
    if (fallback != null && fallback.isNotEmpty && fallback != '*/*') {
      return fallback;
    }
    switch (ext) {
      case 'pdf':
        return 'application/pdf';
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'txt':
      case 'md':
      case 'log':
        return 'text/plain';
      case 'json':
        return 'application/json';
      case 'csv':
        return 'text/csv';
      case 'html':
      case 'htm':
        return 'text/html';
      default:
        return 'application/octet-stream';
    }
  }

  /// Imports a single file of ANY format into Mind Mode.
  static Future<NoteItem?> importSingleFile(
    WidgetRef ref,
    MindImportFileEntry entry, {
    String? folderId,
    String? subject,
    ValueChanged<String>? onProgress,
    int maxPdfPages = 35,
  }) async {
    final ownerId = ref.read(authProvider).valueOrNull?.user?.id;
    final resolvedFolderId = folderId != null && folderId.isNotEmpty
        ? SyncEngine.instance.resolveServerId(folderId)
        : null;
    final resolvedSubject = subject ?? ref.read(mindSelectedSubjectProvider);

    final bytes = await _readBytes(entry);
    if (bytes == null || bytes.isEmpty) {
      return null;
    }

    if (isPdf(entry)) {
      return _importPdf(
        ref,
        entry: entry,
        bytes: bytes,
        ownerId: ownerId,
        resolvedFolderId: resolvedFolderId,
        resolvedSubject: resolvedSubject,
        onProgress: onProgress,
        maxPdfPages: maxPdfPages,
      );
    }

    if (isImage(entry)) {
      return _importImage(
        ref,
        entry: entry,
        bytes: bytes,
        ownerId: ownerId,
        resolvedFolderId: resolvedFolderId,
        resolvedSubject: resolvedSubject,
        onProgress: onProgress,
      );
    }

    if (isText(entry)) {
      return _importText(
        ref,
        entry: entry,
        bytes: bytes,
        ownerId: ownerId,
        resolvedFolderId: resolvedFolderId,
        resolvedSubject: resolvedSubject,
        onProgress: onProgress,
      );
    }

    return _importGenericAttachment(
      ref,
      entry: entry,
      bytes: bytes,
      ownerId: ownerId,
      resolvedFolderId: resolvedFolderId,
      resolvedSubject: resolvedSubject,
      onProgress: onProgress,
    );
  }

  /// Imports multiple files of any format into Mind Mode.
  static Future<MindImportResult> importMultipleFiles(
    WidgetRef ref,
    List<MindImportFileEntry> entries, {
    NoteFolder? targetFolder,
    ValueChanged<String>? onProgress,
  }) async {
    final created = <NoteItem>[];
    final errors = <String>[];
    int skipped = 0;

    final folderId = targetFolder?.id ?? ref.read(mindSelectedFolderIdProvider);
    final subject = targetFolder?.name ?? ref.read(mindSelectedSubjectProvider);

    for (int i = 0; i < entries.length; i++) {
      final entry = entries[i];
      onProgress?.call('Importing ${i + 1}/${entries.length}: ${entry.name}...');
      try {
        final note = await importSingleFile(
          ref,
          entry,
          folderId: folderId,
          subject: subject,
          onProgress: onProgress,
        );
        if (note != null) {
          created.add(note);
        } else {
          skipped++;
        }
      } catch (e) {
        errors.add('${entry.name}: $e');
      }
    }

    return MindImportResult(
      createdNotes: created,
      skippedFiles: skipped,
      errors: errors,
    );
  }

  /// Recursively imports an entire directory (creating matching Mind folders
  /// and subfolders) and all files inside it.
  static Future<MindImportResult> importDirectory(
    WidgetRef ref,
    String directoryPath, {
    String? parentFolderId,
    ValueChanged<String>? onProgress,
  }) async {
    final rootDir = Directory(directoryPath);
    if (!await rootDir.exists()) {
      return const MindImportResult(errors: ['Selected folder does not exist.']);
    }

    final createdNotes = <NoteItem>[];
    final errors = <String>[];
    int createdFolders = 0;
    int skipped = 0;

    Future<void> walkDir(Directory dir, String? currentParentId) async {
      final dirName = dir.uri.pathSegments
          .where((s) => s.isNotEmpty)
          .lastOrNull ??
          'Imported Folder';

      onProgress?.call('Creating folder "$dirName"...');
      NoteFolder? folder;
      try {
        folder = await ref.read(mindFoldersProvider.notifier).createFolder(
              name: dirName,
              parentFolderId: currentParentId,
            );
        createdFolders++;
      } catch (e) {
        errors.add('Folder $dirName: $e');
      }

      final targetFolderId = folder?.id ?? currentParentId;
      List<FileSystemEntity> entities;
      try {
        entities = dir.listSync(followLinks: false);
      } catch (e) {
        errors.add('Read $dirName: $e');
        return;
      }

      entities.sort((a, b) => a.path.compareTo(b.path));

      for (final entity in entities) {
        final name = entity.uri.pathSegments
            .where((s) => s.isNotEmpty)
            .lastOrNull ??
            '';
        if (name.startsWith('.')) continue; // skip hidden dotfiles

        if (entity is Directory) {
          await walkDir(entity, targetFolderId);
        } else if (entity is File) {
          onProgress?.call('Importing $name...');
          try {
            final note = await importSingleFile(
              ref,
              MindImportFileEntry(name: name, path: entity.path),
              folderId: targetFolderId,
              subject: dirName,
              onProgress: onProgress,
            );
            if (note != null) {
              createdNotes.add(note);
            } else {
              skipped++;
            }
          } catch (e) {
            errors.add('$name: $e');
          }
        }
      }
    }

    await walkDir(rootDir, parentFolderId);

    return MindImportResult(
      createdNotes: createdNotes,
      createdFolders: createdFolders,
      skippedFiles: skipped,
      errors: errors,
    );
  }

  static Future<NoteItem?> _importPdf(
    WidgetRef ref, {
    required MindImportFileEntry entry,
    required Uint8List bytes,
    required String? ownerId,
    required String? resolvedFolderId,
    required String? resolvedSubject,
    ValueChanged<String>? onProgress,
    required int maxPdfPages,
  }) async {
    final pages = <StudyPage>[];
    final cloudPages = <StudyPage>[];
    Uint8List? firstPageThumbBytes;
    int pageNum = 0;

    await for (final raster in Printing.raster(bytes, dpi: 135)) {
      pageNum++;
      if (pageNum > maxPdfPages) break;
      onProgress?.call('Rendering ${entry.name} · page $pageNum...');
      final pngBytes = await raster.toPng();
      final compressed = await MindLocalCache.compressRasterPage(pngBytes);
      final dataUri =
          'data:${compressed.mimeType};base64,${base64Encode(compressed.bytes)}';
      final imgId = 'pdf_${pageNum}_${DateTime.now().microsecondsSinceEpoch}';

      await MindLocalCache.saveMedia(imgId, dataUri);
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

    if (pages.isEmpty) return null;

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
      sourcePdfName: entry.name,
      thumbnailUrl: inlineThumbDataUri,
    );
    final cloudDoc = StudyDocument(
      version: 1,
      activePageIndex: 0,
      pages: cloudPages,
      darkPaper: false,
      sourcePdfName: entry.name,
      thumbnailUrl: inlineThumbDataUri,
    );

    final created = await ref.read(mindNotesProvider.notifier).createNote(
          title: entry.titleWithoutExtension,
          noteType: NoteType.studyCanvas,
          folderId: resolvedFolderId,
          paperPattern: PaperPattern.none,
          studySubject: resolvedSubject,
          canvasData: cloudDoc.toJson(),
          color: MindNoteColor.rose,
        );

    await MindLocalCache.saveDraft(
      ownerId: ownerId,
      noteId: created.id,
      title: created.title,
      canvasData: localDoc.toJson(),
      pendingCloudSync: true,
    );

    if (firstPageThumbBytes != null && firstPageThumbBytes.isNotEmpty) {
      await MindLocalCache.saveThumbnail(created.id, firstPageThumbBytes);
      MindThumbnailRegistry.notifyUpdated(
        noteId: created.id,
        bytes: firstPageThumbBytes,
      );
    }

    final rawPdfPath = await MindLocalCache.saveRawFile(entry.name, bytes);
    if (rawPdfPath != null) {
      await MindLocalCache.enqueueMediaUpload(
        PendingMediaUpload(
          id: 'pdf_${created.id}_${DateTime.now().microsecondsSinceEpoch}',
          noteId: created.id,
          ownerId: ownerId,
          folderId: resolvedFolderId,
          kind: 'pdf',
          localFilePath: rawPdfPath,
          filename: entry.name,
          mimeType: 'application/pdf',
        ),
      );
    }

    return created;
  }

  static Future<NoteItem> _importImage(
    WidgetRef ref, {
    required MindImportFileEntry entry,
    required Uint8List bytes,
    required String? ownerId,
    required String? resolvedFolderId,
    required String? resolvedSubject,
    ValueChanged<String>? onProgress,
  }) async {
    onProgress?.call('Importing image ${entry.name}...');
    final compressed = await MindLocalCache.compressRasterPage(bytes);
    final dataUri =
        'data:${compressed.mimeType};base64,${base64Encode(compressed.bytes)}';
    final imgId = 'img_${DateTime.now().microsecondsSinceEpoch}';
    await MindLocalCache.saveMedia(imgId, dataUri);
    final thumbBytes = await MindLocalCache.generateThumbnail(compressed.bytes);

    String? inlineThumbDataUri;
    if (thumbBytes.isNotEmpty && thumbBytes.length <= 28000) {
      inlineThumbDataUri = 'data:image/jpeg;base64,${base64Encode(thumbBytes)}';
    }

    const double pageW = 1000.0;
    const double pageH = 1200.0;
    final pageId = 'img_page_${DateTime.now().microsecondsSinceEpoch}';

    final localDoc = StudyDocument(
      version: 1,
      activePageIndex: 0,
      pages: [
        StudyPage(
          id: pageId,
          width: pageW,
          height: pageH,
          paperPattern: PaperPattern.none,
          paperColorValue: 0xFFFFFFFF,
          outlineTitle: entry.name,
          images: [
            StudyImageBox(
              id: imgId,
              urlOrBase64: dataUri,
              x: 20,
              y: 20,
              width: pageW - 40,
              height: pageH - 40,
            ),
          ],
        ),
      ],
      darkPaper: false,
      sourcePdfName: entry.name,
      thumbnailUrl: inlineThumbDataUri,
    );

    final cloudDoc = StudyDocument(
      version: 1,
      activePageIndex: 0,
      pages: [
        StudyPage(
          id: pageId,
          width: pageW,
          height: pageH,
          paperPattern: PaperPattern.none,
          paperColorValue: 0xFFFFFFFF,
          outlineTitle: entry.name,
          images: [
            StudyImageBox(
              id: imgId,
              urlOrBase64: '${MindLocalCache.localMediaPrefix}$imgId',
              x: 20,
              y: 20,
              width: pageW - 40,
              height: pageH - 40,
            ),
          ],
        ),
      ],
      darkPaper: false,
      sourcePdfName: entry.name,
      thumbnailUrl: inlineThumbDataUri,
    );

    final created = await ref.read(mindNotesProvider.notifier).createNote(
          title: entry.titleWithoutExtension,
          noteType: NoteType.studyCanvas,
          folderId: resolvedFolderId,
          paperPattern: PaperPattern.none,
          studySubject: resolvedSubject,
          canvasData: cloudDoc.toJson(),
          tags: [entry.extension.isEmpty ? 'image' : entry.extension, 'imported'],
          color: MindNoteColor.cyan,
        );

    await MindLocalCache.saveDraft(
      ownerId: ownerId,
      noteId: created.id,
      title: created.title,
      canvasData: localDoc.toJson(),
      pendingCloudSync: true,
    );

    if (thumbBytes.isNotEmpty) {
      await MindLocalCache.saveThumbnail(created.id, thumbBytes);
      MindThumbnailRegistry.notifyUpdated(noteId: created.id, bytes: thumbBytes);
    }

    return created;
  }

  static Future<NoteItem> _importText(
    WidgetRef ref, {
    required MindImportFileEntry entry,
    required Uint8List bytes,
    required String? ownerId,
    required String? resolvedFolderId,
    required String? resolvedSubject,
    ValueChanged<String>? onProgress,
  }) async {
    onProgress?.call('Reading text file ${entry.name}...');
    String decoded;
    try {
      decoded = utf8.decode(bytes);
    } catch (_) {
      decoded = latin1.decode(bytes);
    }
    const maxChars = 120000;
    final trimmed = decoded.length > maxChars
        ? '${decoded.substring(0, maxChars)}\n\n… (truncated preview)'
        : decoded;

    final rawPath = await MindLocalCache.saveRawFile(entry.name, bytes);
    final ext = entry.extension.isEmpty ? 'txt' : entry.extension;

    // Place text onto a lined Study Canvas page so user can read AND annotate,
    // while also saving full text in `content`.
    final pageId = 'txt_page_${DateTime.now().microsecondsSinceEpoch}';
    final snippet =
        trimmed.length > 6000 ? '${trimmed.substring(0, 6000)}\n…' : trimmed;
    final doc = StudyDocument(
      version: 1,
      activePageIndex: 0,
      pages: [
        StudyPage(
          id: pageId,
          width: 1000,
          height: 1414,
          paperPattern: PaperPattern.lined,
          paperColorValue: 0xFFFFFFFF,
          outlineTitle: entry.name,
          textBoxes: [
            StudyTextBox(
              id: 'tb_${DateTime.now().microsecondsSinceEpoch}',
              text: snippet,
              x: 48,
              y: 48,
              width: 904,
              fontSize: 18,
            ),
          ],
        ),
      ],
      darkPaper: false,
      sourcePdfName: entry.name,
    );

    final created = await ref.read(mindNotesProvider.notifier).createNote(
          title: entry.titleWithoutExtension,
          content: rawPath != null
              ? '$trimmed\n\n[local_file:$rawPath]'
              : trimmed,
          noteType: NoteType.studyCanvas,
          folderId: resolvedFolderId,
          paperPattern: PaperPattern.lined,
          studySubject: resolvedSubject,
          canvasData: doc.toJson(),
          tags: [ext, 'imported'],
          color: MindNoteColor.emerald,
        );

    await MindLocalCache.saveDraft(
      ownerId: ownerId,
      noteId: created.id,
      title: created.title,
      canvasData: doc.toJson(),
      pendingCloudSync: true,
    );

    return created;
  }

  static Future<NoteItem> _importGenericAttachment(
    WidgetRef ref, {
    required MindImportFileEntry entry,
    required Uint8List bytes,
    required String? ownerId,
    required String? resolvedFolderId,
    required String? resolvedSubject,
    ValueChanged<String>? onProgress,
  }) async {
    onProgress?.call('Saving ${entry.name}...');
    final rawPath = await MindLocalCache.saveRawFile(entry.name, bytes);
    final ext = entry.extension.isEmpty ? 'file' : entry.extension;
    final mime = _mimeForExt(ext, entry.mimeType);
    final sizeLabel = _formatBytes(bytes.length);

    final summaryText = [
      'Imported File: ${entry.name}',
      'Format: ${ext.toUpperCase()} ($mime)',
      'Size: $sizeLabel',
      if (rawPath != null) 'Saved locally: $rawPath',
      '',
      'Use this Study Canvas page to take notes, highlight key takeaways, '
          'draw diagrams, and attach comments while studying this file.',
    ].join('\n');

    final pageId = 'att_page_${DateTime.now().microsecondsSinceEpoch}';
    final doc = StudyDocument(
      version: 1,
      activePageIndex: 0,
      pages: [
        StudyPage(
          id: pageId,
          width: 1000,
          height: 1414,
          paperPattern: PaperPattern.grid,
          paperColorValue: 0xFFFFFFFF,
          outlineTitle: entry.name,
          textBoxes: [
            StudyTextBox(
              id: 'tb_${DateTime.now().microsecondsSinceEpoch}',
              text: summaryText,
              x: 56,
              y: 56,
              width: 888,
              fontSize: 20,
            ),
          ],
        ),
      ],
      darkPaper: false,
      sourcePdfName: entry.name,
    );

    final created = await ref.read(mindNotesProvider.notifier).createNote(
          title: entry.titleWithoutExtension,
          content: summaryText,
          noteType: NoteType.studyCanvas,
          folderId: resolvedFolderId,
          paperPattern: PaperPattern.grid,
          studySubject: resolvedSubject,
          canvasData: doc.toJson(),
          tags: [ext, 'imported', 'file'],
          color: MindNoteColor.amber,
        );

    await MindLocalCache.saveDraft(
      ownerId: ownerId,
      noteId: created.id,
      title: created.title,
      canvasData: doc.toJson(),
      pendingCloudSync: true,
    );

    return created;
  }
}
