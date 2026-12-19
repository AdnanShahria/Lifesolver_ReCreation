import 'mind_enums.dart';

/// Unlimited nested folder model (inspired by Saber's folder hierarchy).
class NoteFolder {
  const NoteFolder({
    required this.id,
    required this.name,
    this.parentFolderId,
    this.color = '#8b5cf6',
    this.icon = 'folder',
    this.orderIndex = 0,
    this.isCollapsed = false,
    this.noteCount = 0,
    this.mcqCount = 0,
    this.createdAt,
  });

  final String id;
  final String name;
  final String? parentFolderId;
  final String color;
  final String icon;
  final int orderIndex;
  final bool isCollapsed;
  final int noteCount;
  final int mcqCount;
  final String? createdAt;

  factory NoteFolder.fromJson(Map<String, dynamic> json) {
    return NoteFolder(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Untitled Folder',
      parentFolderId: json['parentFolderId']?.toString().trim().isNotEmpty == true
          ? json['parentFolderId'].toString()
          : null,
      color: json['color']?.toString() ?? '#8b5cf6',
      icon: json['icon']?.toString() ?? 'folder',
      orderIndex: mindParseInt(json['orderIndex']),
      isCollapsed: mindParseBool(json['isCollapsed']),
      noteCount: mindParseInt(json['noteCount']),
      mcqCount: mindParseInt(json['mcqCount']),
      createdAt: json['createdAt']?.toString(),
    );
  }

  NoteFolder copyWith({
    String? id,
    String? name,
    String? parentFolderId,
    bool clearParent = false,
    String? color,
    String? icon,
    int? orderIndex,
    bool? isCollapsed,
    int? noteCount,
    int? mcqCount,
    String? createdAt,
  }) {
    return NoteFolder(
      id: id ?? this.id,
      name: name ?? this.name,
      parentFolderId: clearParent ? null : (parentFolderId ?? this.parentFolderId),
      color: color ?? this.color,
      icon: icon ?? this.icon,
      orderIndex: orderIndex ?? this.orderIndex,
      isCollapsed: isCollapsed ?? this.isCollapsed,
      noteCount: noteCount ?? this.noteCount,
      mcqCount: mcqCount ?? this.mcqCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

/// Smart view counters returned by `/api/mind/notes`.
class MindCounts {
  const MindCounts({
    this.all = 0,
    this.notes = 0,
    this.study = 0,
    this.pinned = 0,
    this.favorites = 0,
    this.important = 0,
    this.importantNotes = 0,
    this.importantMcqs = 0,
    this.mcqs = 0,
    this.archived = 0,
    this.trash = 0,
    this.dueFlashcards = 0,
  });

  final int all;
  final int notes;
  final int study;
  final int pinned;
  final int favorites;
  final int important;
  final int importantNotes;
  final int importantMcqs;
  final int mcqs;
  final int archived;
  final int trash;
  final int dueFlashcards;

  factory MindCounts.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const MindCounts();
    return MindCounts(
      all: mindParseInt(json['all']),
      notes: mindParseInt(json['notes']),
      study: mindParseInt(json['study']),
      pinned: mindParseInt(json['pinned']),
      favorites: mindParseInt(json['favorites']),
      important: mindParseInt(json['important']),
      importantNotes: mindParseInt(json['importantNotes']),
      importantMcqs: mindParseInt(json['importantMcqs']),
      mcqs: mindParseInt(json['mcqs']),
      archived: mindParseInt(json['archived']),
      trash: mindParseInt(json['trash']),
      dueFlashcards: mindParseInt(json['dueFlashcards']),
    );
  }

  int countForView(MindView view) {
    return switch (view) {
      MindView.all => all,
      MindView.notes => notes,
      MindView.study => study,
      MindView.flashcards => dueFlashcards,
      MindView.mcq => mcqs,
      MindView.important => important,
      MindView.pinned => pinned,
      MindView.archived => archived,
      MindView.trash => trash,
    };
  }
}
