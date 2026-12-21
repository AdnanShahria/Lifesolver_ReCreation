import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/note_folder.dart';
import '../models/note_item.dart';

/// Native Android share helper for files and folders in Mind Explorer hierarchy.
/// Uses the existing `app.lifesolver/intents` MethodChannel + FileProvider.
class MindShareService {
  MindShareService._();

  static const MethodChannel _channel = MethodChannel('app.lifesolver/intents');

  static String _safeFilename(String raw, String ext) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final base = cleaned.isEmpty ? 'lifesolver_export' : cleaned;
    return base.endsWith('.$ext') ? base : '$base.$ext';
  }

  /// Extracts a local file path embedded via `[local_file:...]` if present.
  static String? _extractLocalFilePath(NoteItem note) {
    final match = RegExp(r'\[local_file:(.+?)\]').firstMatch(note.content);
    return match?.group(1)?.trim();
  }

  /// Shares a single Mind note/file via Android's native Share sheet.
  /// If an underlying raw file exists locally, shares the actual file;
  /// otherwise shares a formatted text/markdown representation.
  static Future<bool> shareNote(NoteItem note) async {
    if (kIsWeb) return false;
    try {
      final rawPath = _extractLocalFilePath(note);
      if (rawPath != null && rawPath.isNotEmpty) {
        final f = File(rawPath);
        if (await f.exists()) {
          final ok = await _channel.invokeMethod<bool>('shareFile', {
            'filePath': f.path,
            'mimeType': '*/*',
            'title': note.title.isEmpty ? 'Share File' : note.title,
          });
          return ok == true;
        }
      }

      // Build clean readable share text
      final buf = StringBuffer();
      buf.writeln('# ${note.title.isEmpty ? "Untitled Note" : note.title}');
      if (note.studySubject != null && note.studySubject!.trim().isNotEmpty) {
        buf.writeln('Subject: ${note.studySubject}');
      }
      if (note.isStudyCanvas) {
        buf.writeln('Pages: ${note.pageCount}');
      }
      buf.writeln();
      if (note.content.trim().isNotEmpty) {
        buf.writeln(note.content.trim());
      } else if (note.checklist.isNotEmpty) {
        for (final item in note.checklist) {
          buf.writeln('${item.checked ? "[x]" : "[ ]"} ${item.text}');
        }
      }
      if (note.aiSummary != null && note.aiSummary!.trim().isNotEmpty) {
        buf.writeln();
        buf.writeln('## Summary');
        buf.writeln(note.aiSummary!.trim());
      }

      final ok = await _channel.invokeMethod<bool>('shareText', {
        'subject': note.title.isEmpty ? 'LifeSolver Note' : note.title,
        'text': buf.toString().trim(),
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  /// Recursively exports a folder (with its subfolders & notes) as a structured
  /// Markdown/text bundle file and opens Android's native Share sheet.
  static Future<bool> shareFolder({
    required NoteFolder folder,
    required List<NoteFolder> allFolders,
    required List<NoteItem> allNotes,
  }) async {
    if (kIsWeb) return false;
    try {
      final childrenByParent = <String?, List<NoteFolder>>{};
      for (final f in allFolders) {
        childrenByParent.putIfAbsent(f.parentFolderId, () => []).add(f);
      }
      final notesByFolder = <String, List<NoteItem>>{};
      for (final n in allNotes) {
        if (n.isTrashed) continue;
        final fid = n.folderId;
        if (fid != null && fid.isNotEmpty) {
          notesByFolder.putIfAbsent(fid, () => []).add(n);
        }
      }

      final buf = StringBuffer();
      int totalNotes = 0;

      void writeFolder(NoteFolder cur, int depth) {
        final heading = '#' * (depth.clamp(1, 6));
        buf.writeln('$heading Folder: ${cur.name}');
        buf.writeln();
        final directNotes = notesByFolder[cur.id] ?? const <NoteItem>[];
        for (final n in directNotes) {
          totalNotes++;
          final title = n.title.trim().isEmpty ? 'Untitled' : n.title.trim();
          buf.writeln('- **$title**${n.isStudyCanvas ? " (${n.pageCount}p canvas)" : ""}');
          if (n.content.trim().isNotEmpty) {
            final clean = n.content.replaceAll(RegExp(r'\[local_file:.+?\]'), '').trim();
            if (clean.isNotEmpty) {
              buf.writeln('  > ${clean.replaceAll('\n', '\n  > ')}');
            }
          }
          if (n.checklist.isNotEmpty) {
            for (final c in n.checklist) {
              buf.writeln('  - [${c.checked ? "x" : " "}] ${c.text}');
            }
          }
        }
        if (directNotes.isNotEmpty) buf.writeln();
        for (final sub in childrenByParent[cur.id] ?? const <NoteFolder>[]) {
          writeFolder(sub, depth + 1);
        }
      }

      writeFolder(folder, 1);
      if (totalNotes == 0) {
        buf.writeln('_(Empty folder — no notes yet)_');
      }

      final cacheDir = await getTemporaryDirectory();
      final exportDir = Directory('${cacheDir.path}/shared_exports');
      if (!await exportDir.exists()) {
        await exportDir.create(recursive: true);
      }
      final file = File(
        '${exportDir.path}/${_safeFilename(folder.name, 'md')}',
      );
      await file.writeAsString(buf.toString(), encoding: utf8);

      final ok = await _channel.invokeMethod<bool>('shareFile', {
        'filePath': file.path,
        'mimeType': 'text/markdown',
        'title': 'Share Folder: ${folder.name}',
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }
}
