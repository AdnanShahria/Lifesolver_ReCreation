import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../_core/api_client.dart';
import '../models/flashcard.dart';
import '../models/mcq_item.dart';
import '../models/mind_enums.dart';
import '../models/note_folder.dart';
import '../models/note_item.dart';

class MindNotesBundle {
  const MindNotesBundle({
    this.notes = const [],
    this.counts = const MindCounts(),
    this.subjects = const [],
  });

  final List<NoteItem> notes;
  final MindCounts counts;
  final List<String> subjects;
}

/// API service for `/api/mind/*` endpoints.
class MindApiService {
  MindApiService({Dio? dio}) : _injectedDio = dio;

  final Dio? _injectedDio;
  Dio get _dio => _injectedDio ?? ApiClient.client;

  static Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const ApiException(
      code: 'INVALID_RESPONSE',
      message: 'Unexpected response format from server.',
    );
  }

  static final Options _directSyncOptions = Options(
    extra: const {'preferDirectSync': false},
  );

  // ── Notes & Study Notebooks ──────────────────────────────────────

  Future<MindNotesBundle> getNotes({
    MindView view = MindView.all,
    String? folderId,
    String? search,
    String? tag,
    String? studySubject,
  }) {
    final params = <String, dynamic>{
      'view': view.apiValue,
      'lite': '1',
    };
    if (folderId != null && folderId.isNotEmpty) {
      params['folderId'] = folderId;
    }
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }
    if (tag != null && tag.trim().isNotEmpty) {
      params['tag'] = tag.trim();
    }
    if (studySubject != null && studySubject.trim().isNotEmpty) {
      params['studySubject'] = studySubject.trim();
    }

    return ApiClient.request(
      () => _dio.get('/api/mind/notes', queryParameters: params),
      (data) {
        final map = _asMap(data);
        final rawList = map['notes'] as List<dynamic>? ?? const [];
        final notes = rawList
            .whereType<Map>()
            .map((m) => NoteItem.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        final counts = MindCounts.fromJson(
          map['counts'] is Map ? Map<String, dynamic>.from(map['counts'] as Map) : null,
        );
        final rawSubjects = map['subjects'] as List<dynamic>? ?? const [];
        final subjects = rawSubjects
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList();
        return MindNotesBundle(notes: notes, counts: counts, subjects: subjects);
      },
    );
  }

  Future<NoteItem> getNote(String id) {
    return ApiClient.request(
      () => _dio.get('/api/mind/notes/$id'),
      (data) {
        final map = _asMap(data);
        return NoteItem.fromJson(_asMap(map['note']));
      },
    );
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
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/mind/notes',
        options: _directSyncOptions,
        data: {
          'title': title,
          'content': content,
          'noteType': noteType.apiValue,
          'folderId': folderId,
          if (checklist != null) 'checklist': checklist.map((e) => e.toJson()).toList(),
          if (canvasData != null) 'canvasData': canvasData,
          'paperPattern': paperPattern.apiValue,
          'paperColor': paperColor,
          'studySubject': studySubject,
          if (aiSummary != null) 'aiSummary': aiSummary,
          if (markedSnippet != null) 'markedSnippet': markedSnippet,
          'tags': tags,
          'color': color.key,
          'isPinned': isPinned,
          'isImportant': isImportant,
        },
      ),
      (data) {
        final map = _asMap(data);
        return NoteItem.fromJson(_asMap(map['note']));
      },
    );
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
  }) {
    final payload = <String, dynamic>{};
    if (title != null) payload['title'] = title;
    if (content != null) payload['content'] = content;
    if (noteType != null) payload['noteType'] = noteType.apiValue;
    if (clearFolder) {
      payload['folderId'] = null;
    } else if (folderId != null) {
      payload['folderId'] = folderId;
    }
    if (checklist != null) {
      payload['checklist'] = checklist.map((e) => e.toJson()).toList();
    }
    if (canvasData != null) payload['canvasData'] = canvasData;
    if (paperPattern != null) payload['paperPattern'] = paperPattern.apiValue;
    if (paperColor != null) payload['paperColor'] = paperColor;
    if (clearSubject) {
      payload['studySubject'] = null;
    } else if (studySubject != null) {
      payload['studySubject'] = studySubject;
    }
    if (clearAiSummary) {
      payload['aiSummary'] = null;
    } else if (aiSummary != null) {
      payload['aiSummary'] = aiSummary;
    }
    if (clearMarkedSnippet) {
      payload['markedSnippet'] = null;
    } else if (markedSnippet != null) {
      payload['markedSnippet'] = markedSnippet;
    }
    if (tags != null) payload['tags'] = tags;
    if (color != null) payload['color'] = color.key;
    if (isPinned != null) payload['isPinned'] = isPinned;
    if (isFavorite != null) payload['isFavorite'] = isFavorite;
    if (isImportant != null) payload['isImportant'] = isImportant;
    if (isArchived != null) payload['isArchived'] = isArchived;
    if (isTrashed != null) payload['isTrashed'] = isTrashed;
    if (touchLastOpened) payload['touchLastOpened'] = true;

    return ApiClient.request(
      () => _dio.put(
        '/api/mind/notes/$id',
        data: payload,
        options: _directSyncOptions,
      ),
      (data) {
        final map = _asMap(data);
        return NoteItem.fromJson(_asMap(map['note']));
      },
    );
  }

  Future<NoteItem> summarizeNote(String id, {String? extraText}) {
    return ApiClient.request(
      () => _dio.post(
        '/api/mind/notes/$id/summarize',
        data: {
          if (extraText != null && extraText.trim().isNotEmpty)
            'extraText': extraText.trim(),
        },
      ),
      (data) {
        final map = _asMap(data);
        return NoteItem.fromJson(_asMap(map['note']));
      },
    );
  }

  Future<void> batchNotes({
    required List<String> noteIds,
    required String action,
    Map<String, dynamic>? data,
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/mind/notes/batch',
        options: _directSyncOptions,
        data: {
          'noteIds': noteIds,
          'action': action,
          if (data != null) 'data': data,
        },
      ),
      (_) {},
    );
  }

  Future<int> emptyTrash() {
    return ApiClient.request(
      () => _dio.post('/api/mind/notes/trash/empty', options: _directSyncOptions),
      (data) => mindParseInt(_asMap(data)['deleted']),
    );
  }

  Future<void> deleteNotePermanent(String id) {
    return ApiClient.request(
      () => _dio.delete('/api/mind/notes/$id', options: _directSyncOptions),
      (_) {},
    );
  }

  // ── Nested Folders ───────────────────────────────────────────────

  Future<List<NoteFolder>> getFolders() {
    return ApiClient.request(
      () => _dio.get('/api/mind/folders'),
      (data) {
        final map = _asMap(data);
        final list = map['folders'] as List<dynamic>? ?? const [];
        return list
            .whereType<Map>()
            .map((m) => NoteFolder.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      },
    );
  }

  Future<NoteFolder> createFolder({
    required String name,
    String? parentFolderId,
    String color = '#8b5cf6',
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/mind/folders',
        options: _directSyncOptions,
        data: {
          'name': name,
          'parentFolderId': parentFolderId,
          'color': color,
        },
      ),
      (data) => NoteFolder.fromJson(_asMap(_asMap(data)['folder'])),
    );
  }

  Future<NoteFolder> updateFolder(
    String id, {
    String? name,
    bool? isCollapsed,
    String? color,
  }) {
    return ApiClient.request(
      () => _dio.put(
        '/api/mind/folders/$id',
        options: _directSyncOptions,
        data: {
          if (name != null) 'name': name,
          if (isCollapsed != null) 'isCollapsed': isCollapsed,
          if (color != null) 'color': color,
        },
      ),
      (data) => NoteFolder.fromJson(_asMap(_asMap(data)['folder'])),
    );
  }

  Future<void> deleteFolder(String id) {
    return ApiClient.request(
      () => _dio.delete('/api/mind/folders/$id', options: _directSyncOptions),
      (_) {},
    );
  }

  // ── SM-2 Flashcards ──────────────────────────────────────────────

  Future<List<FlashcardItem>> getFlashcards({
    bool dueOnly = false,
    String? deckName,
    String? noteId,
  }) {
    return ApiClient.request(
      () => _dio.get(
        '/api/mind/flashcards',
        queryParameters: {
          if (dueOnly) 'dueOnly': '1',
          if (deckName != null) 'deckName': deckName,
          if (noteId != null) 'noteId': noteId,
        },
      ),
      (data) {
        final map = _asMap(data);
        final list = map['flashcards'] as List<dynamic>? ?? const [];
        return list
            .whereType<Map>()
            .map((m) => FlashcardItem.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      },
    );
  }

  Future<FlashcardItem> createFlashcard({
    required String front,
    required String back,
    String deckName = 'General',
    String? noteId,
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/mind/flashcards',
        options: _directSyncOptions,
        data: {
          'front': front,
          'back': back,
          'deckName': deckName,
          'noteId': noteId,
        },
      ),
      (data) => FlashcardItem.fromJson(_asMap(_asMap(data)['flashcard'])),
    );
  }

  Future<FlashcardItem> reviewFlashcard(String id, int quality) {
    return ApiClient.request(
      () => _dio.post(
        '/api/mind/flashcards/$id/review',
        data: {'quality': quality},
        options: _directSyncOptions,
      ),
      (data) => FlashcardItem.fromJson(_asMap(_asMap(data)['flashcard'])),
    );
  }

  Future<void> deleteFlashcard(String id) {
    return ApiClient.request(
      () => _dio.delete('/api/mind/flashcards/$id', options: _directSyncOptions),
      (_) {},
    );
  }

  // ── MCQ Vault ────────────────────────────────────────────────────

  Future<McqVaultBundle> getMcqs({
    String? partName,
    String? subject,
    String? folderId,
    String? tag,
    String? difficulty,
    String? division,
    bool importantOnly = false,
    String? search,
  }) {
    final params = <String, dynamic>{};
    if (partName != null && partName.trim().isNotEmpty) {
      params['partName'] = partName.trim();
    }
    if (subject != null && subject.trim().isNotEmpty) {
      params['subject'] = subject.trim();
    }
    if (folderId != null && folderId.trim().isNotEmpty) {
      params['folderId'] = folderId.trim();
    }
    if (tag != null && tag.trim().isNotEmpty) {
      params['tag'] = tag.trim();
    }
    if (difficulty != null && difficulty.trim().isNotEmpty) {
      params['difficulty'] = difficulty.trim();
    }
    if (division != null && division.trim().isNotEmpty) {
      params['division'] = division.trim();
    }
    if (importantOnly) {
      params['importantOnly'] = '1';
    }
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }

    return ApiClient.request(
      () => _dio.get('/api/mind/mcqs', queryParameters: params),
      (data) => McqVaultBundle.fromJson(_asMap(data)),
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
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/mind/mcqs',
        options: _directSyncOptions,
        data: {
          if (id != null && id.trim().isNotEmpty) 'id': id.trim(),
          'partName': partName,
          'subject': subject,
          'question': question,
          'options': options,
          'correctIndex': correctIndex,
          'explanation': explanation,
          'isImportant': isImportant,
          if (noteId != null) 'noteId': noteId,
          if (folderId != null) 'folderId': folderId,
          if (tags.isNotEmpty) 'tags': tags,
          'difficulty': difficulty,
        },
      ),
      (data) => McqItem.fromJson(_asMap(_asMap(data)['mcq'])),
    );
  }

  Future<List<McqItem>> importMcqsJson(dynamic payload) {
    return ApiClient.request(
      () => _dio.post('/api/mind/mcqs/import', data: payload),
      (data) {
        final map = _asMap(data);
        final rawList = map['mcqs'] as List<dynamic>? ?? const [];
        return rawList
            .whereType<Map>()
            .map((m) => McqItem.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      },
    );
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
    String? noteId,
    String? folderId,
    bool clearFolderId = false,
    List<String>? tags,
    String? difficulty,
  }) {
    final payload = <String, dynamic>{};
    if (partName != null) payload['partName'] = partName;
    if (subject != null) payload['subject'] = subject;
    if (question != null) payload['question'] = question;
    if (options != null) payload['options'] = options;
    if (correctIndex != null) payload['correctIndex'] = correctIndex;
    if (explanation != null) payload['explanation'] = explanation;
    if (isImportant != null) payload['isImportant'] = isImportant;
    if (noteId != null) payload['noteId'] = noteId;
    if (clearFolderId) {
      payload['folderId'] = null;
    } else if (folderId != null) {
      payload['folderId'] = folderId;
    }
    if (tags != null) payload['tags'] = tags;
    if (difficulty != null) payload['difficulty'] = difficulty;

    return ApiClient.request(
      () => _dio.put(
        '/api/mind/mcqs/$id',
        data: payload,
        options: _directSyncOptions,
      ),
      (data) => McqItem.fromJson(_asMap(_asMap(data)['mcq'])),
    );
  }

  Future<({bool isCorrect, McqItem mcq})> attemptMcq(
    String id,
    int selectedIndex,
  ) {
    return ApiClient.request(
      () => _dio.post(
        '/api/mind/mcqs/$id/attempt',
        data: {'selectedIndex': selectedIndex},
        options: _directSyncOptions,
      ),
      (data) {
        final map = _asMap(data);
        return (
          isCorrect: mindParseBool(map['isCorrect']),
          mcq: McqItem.fromJson(_asMap(map['mcq'])),
        );
      },
    );
  }

  Future<void> deleteMcq(String id) {
    return ApiClient.request(
      () => _dio.delete('/api/mind/mcqs/$id', options: _directSyncOptions),
      (_) {},
    );
  }

  // ── Image Upload (reuses R2 media route) ─────────────────────────

  Future<String> uploadImage({
    required Uint8List bytes,
    required String filename,
  }) {
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename),
    });
    return ApiClient.request(
      () => _dio.post(
        '/api/planner/media/image',
        data: formData,
        options: Options(
          sendTimeout: const Duration(seconds: 45),
          receiveTimeout: const Duration(seconds: 45),
        ),
      ),
      (data) {
        final map = _asMap(data);
        return map['url']?.toString() ?? '';
      },
    );
  }

  // ── Study File / PDF Upload (/api/mind/files/upload) ─────────────

  Future<({String id, String key, String name, String mimeType, int size, String url})>
      uploadStudyFile({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
    String? folderId,
    String? noteId,
  }) {
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        bytes,
        filename: filename,
        contentType: DioMediaType.parse(mimeType),
      ),
      if (folderId != null && folderId.trim().isNotEmpty)
        'folderId': folderId.trim(),
      if (noteId != null && noteId.trim().isNotEmpty) 'noteId': noteId.trim(),
    });
    return ApiClient.request(
      () => _dio.post(
        '/api/mind/files/upload',
        data: formData,
        options: Options(
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
        ),
      ),
      (data) {
        final map = _asMap(data);
        final file = map['file'] is Map
            ? Map<String, dynamic>.from(map['file'] as Map)
            : map;
        return (
          id: file['id']?.toString() ?? '',
          key: file['key']?.toString() ?? '',
          name: file['name']?.toString() ?? filename,
          mimeType: file['mimeType']?.toString() ?? mimeType,
          size: mindParseInt(file['size'], fallback: bytes.length),
          url: file['url']?.toString() ?? '',
        );
      },
    );
  }

  // ── Snapshot Share to Another LifeSolver Account ──────────────────

  Future<List<Map<String, dynamic>>> lookupShareUsers(String query) {
    return ApiClient.request(
      () => _dio.get(
        '/api/mind/share/lookup',
        queryParameters: {'q': query.trim()},
      ),
      (data) {
        final map = _asMap(data);
        final raw = map['users'] as List<dynamic>? ?? const [];
        return raw
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
      },
    );
  }

  Future<Map<String, dynamic>> shareNoteSnapshot({
    required String noteId,
    required String recipientUserId,
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/mind/share/note/$noteId',
        data: {'recipientUserId': recipientUserId},
      ),
      (data) => _asMap(data),
    );
  }

  Future<Map<String, dynamic>> shareFolderSnapshot({
    required String folderId,
    required String recipientUserId,
  }) {
    return ApiClient.request(
      () => _dio.post(
        '/api/mind/share/folder/$folderId',
        data: {'recipientUserId': recipientUserId},
      ),
      (data) => _asMap(data),
    );
  }
}
