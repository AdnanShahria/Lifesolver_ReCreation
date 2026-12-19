import 'dart:convert';

import 'mind_enums.dart';
import 'study_canvas_models.dart';

/// Google Keep-style checklist item.
class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.text,
    this.checked = false,
  });

  final String id;
  final String text;
  final bool checked;

  factory ChecklistItem.fromJson(Map<String, dynamic> json) {
    return ChecklistItem(
      id: json['id']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      checked: mindParseBool(json['checked']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'checked': checked,
      };

  ChecklistItem copyWith({String? id, String? text, bool? checked}) {
    return ChecklistItem(
      id: id ?? this.id,
      text: text ?? this.text,
      checked: checked ?? this.checked,
    );
  }
}

/// Unified Note / Study Notebook model supporting both Google Keep quick notes
/// and Saber-grade multi-page Study Canvas notebooks.
class NoteItem {
  const NoteItem({
    required this.id,
    this.folderId,
    required this.title,
    this.content = '',
    this.noteType = NoteType.note,
    this.checklist = const [],
    this.canvasData,
    this.paperPattern = PaperPattern.none,
    this.paperColor = '#FFFFFF',
    this.studySubject,
    this.aiSummary,
    this.markedSnippet,
    this.tags = const [],
    this.isPinned = false,
    this.isFavorite = false,
    this.isImportant = false,
    this.color = MindNoteColor.defaultColor,
    this.isArchived = false,
    this.isTrashed = false,
    this.openCount = 0,
    this.lastOpenedAt,
    this.updatedAt,
    this.createdAt,
  });

  final String id;
  final String? folderId;
  final String title;
  final String content;
  final NoteType noteType;
  final List<ChecklistItem> checklist;
  final Map<String, dynamic>? canvasData;
  final PaperPattern paperPattern;
  final String paperColor;
  final String? studySubject;
  final String? aiSummary;
  final String? markedSnippet;
  final List<String> tags;
  final bool isPinned;
  final bool isFavorite;
  final bool isImportant;
  final MindNoteColor color;
  final bool isArchived;
  final bool isTrashed;
  final int openCount;
  final String? lastOpenedAt;
  final String? updatedAt;
  final String? createdAt;

  bool get isStudyCanvas => noteType == NoteType.studyCanvas;

  bool get isPdf =>
      canvasData?['hasPdf'] == true ||
      (canvasData?['sourcePdfUrl']?.toString().trim().isNotEmpty ?? false) ||
      (canvasData?['sourcePdfName']?.toString().trim().isNotEmpty ?? false) ||
      (canvasData?['sourcePdfPageCount'] is num &&
          (canvasData?['sourcePdfPageCount'] as num) > 0);

  StudyDocument parseStudyDocument() {
    return StudyDocument.fromDynamic(
      canvasData,
      fallbackPattern: (isPdf || paperPattern == PaperPattern.none)
          ? PaperPattern.none
          : paperPattern,
    );
  }

  int get pageCount {
    final explicit = canvasData?['pageCount'];
    if (explicit is num && explicit > 0) return explicit.toInt();
    final pages = canvasData?['pages'];
    if (pages is List && pages.isNotEmpty) return pages.length;
    return 1;
  }

  static List<String> _parseTags(dynamic raw) {
    if (raw == null) return const [];
    if (raw is List) {
      return raw.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .toList();
        }
      } catch (_) {}
      return raw
          .split(',')
          .map((e) => e.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return const [];
  }

  factory NoteItem.fromJson(Map<String, dynamic> json) {
    final rawChecklist = json['checklist'] ?? json['checklistJson'];
    List<ChecklistItem> checklist = const [];
    if (rawChecklist is List) {
      checklist = rawChecklist
          .whereType<Map>()
          .map((m) => ChecklistItem.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } else if (rawChecklist is String && rawChecklist.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawChecklist);
        if (decoded is List) {
          checklist = decoded
              .whereType<Map>()
              .map((m) => ChecklistItem.fromJson(Map<String, dynamic>.from(m)))
              .toList();
        }
      } catch (_) {}
    }

    final rawCanvas = json['canvasData'] ?? json['canvasJson'];
    Map<String, dynamic>? canvasMap;
    if (rawCanvas is Map) {
      canvasMap = Map<String, dynamic>.from(rawCanvas);
    } else if (rawCanvas is String && rawCanvas.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCanvas);
        if (decoded is Map) {
          canvasMap = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }

    return NoteItem(
      id: json['id']?.toString() ?? '',
      folderId: json['folderId']?.toString().trim().isNotEmpty == true
          ? json['folderId'].toString()
          : null,
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      noteType: NoteType.fromApi(json['noteType']),
      checklist: checklist,
      canvasData: canvasMap,
      paperPattern: PaperPattern.fromApi(json['paperPattern']),
      paperColor: json['paperColor']?.toString() ?? '#FFFFFF',
      studySubject: json['studySubject']?.toString().trim().isNotEmpty == true
          ? json['studySubject'].toString()
          : null,
      aiSummary: json['aiSummary']?.toString().trim().isNotEmpty == true
          ? json['aiSummary'].toString()
          : null,
      markedSnippet: json['markedSnippet']?.toString().trim().isNotEmpty == true
          ? json['markedSnippet'].toString()
          : null,
      tags: _parseTags(json['tags']),
      isPinned: mindParseBool(json['isPinned']),
      isFavorite: mindParseBool(json['isFavorite']),
      isImportant: mindParseBool(json['isImportant']),
      color: MindNoteColor.fromKey(json['color']),
      isArchived: mindParseBool(json['isArchived']),
      isTrashed: mindParseBool(json['isTrashed']),
      openCount: mindParseInt(json['openCount']),
      lastOpenedAt: json['lastOpenedAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
      createdAt: json['createdAt']?.toString(),
    );
  }

  NoteItem copyWith({
    String? id,
    String? folderId,
    bool clearFolder = false,
    String? title,
    String? content,
    NoteType? noteType,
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
    bool? isPinned,
    bool? isFavorite,
    bool? isImportant,
    MindNoteColor? color,
    bool? isArchived,
    bool? isTrashed,
    int? openCount,
    String? lastOpenedAt,
    String? updatedAt,
    String? createdAt,
  }) {
    return NoteItem(
      id: id ?? this.id,
      folderId: clearFolder ? null : (folderId ?? this.folderId),
      title: title ?? this.title,
      content: content ?? this.content,
      noteType: noteType ?? this.noteType,
      checklist: checklist ?? this.checklist,
      canvasData: canvasData ?? this.canvasData,
      paperPattern: paperPattern ?? this.paperPattern,
      paperColor: paperColor ?? this.paperColor,
      studySubject: clearSubject ? null : (studySubject ?? this.studySubject),
      aiSummary: clearAiSummary ? null : (aiSummary ?? this.aiSummary),
      markedSnippet: clearMarkedSnippet ? null : (markedSnippet ?? this.markedSnippet),
      tags: tags ?? this.tags,
      isPinned: isPinned ?? this.isPinned,
      isFavorite: isFavorite ?? this.isFavorite,
      isImportant: isImportant ?? this.isImportant,
      color: color ?? this.color,
      isArchived: isArchived ?? this.isArchived,
      isTrashed: isTrashed ?? this.isTrashed,
      openCount: openCount ?? this.openCount,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
