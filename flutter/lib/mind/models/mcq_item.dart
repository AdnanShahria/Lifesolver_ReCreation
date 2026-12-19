import 'dart:convert';

import 'mind_enums.dart';

/// Aggregated stats for the Mind MCQ Vault.
class McqStats {
  const McqStats({
    this.total = 0,
    this.important = 0,
    this.mistakes = 0,
    this.reviewed = 0,
    this.unattempted = 0,
    this.mastered = 0,
    this.accuracyPct = 0,
  });

  final int total;
  final int important;
  final int mistakes;
  final int reviewed;
  final int unattempted;
  final int mastered;
  final int accuracyPct;

  factory McqStats.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const McqStats();
    return McqStats(
      total: mindParseInt(json['total']),
      important: mindParseInt(json['important']),
      mistakes: mindParseInt(json['mistakes']),
      reviewed: mindParseInt(json['reviewed']),
      unattempted: mindParseInt(json['unattempted']),
      mastered: mindParseInt(json['mastered']),
      accuracyPct: mindParseInt(json['accuracyPct']),
    );
  }

  Map<String, dynamic> toJson() => {
        'total': total,
        'important': important,
        'mistakes': mistakes,
        'reviewed': reviewed,
        'unattempted': unattempted,
        'mastered': mastered,
        'accuracyPct': accuracyPct,
      };
}

/// Complete MCQ vault payload returned by `GET /api/mind/mcqs`.
class McqVaultBundle {
  const McqVaultBundle({
    this.mcqs = const [],
    this.parts = const [],
    this.tags = const [],
    this.stats = const McqStats(),
  });

  final List<McqItem> mcqs;
  final List<String> parts;
  final List<String> tags;
  final McqStats stats;

  factory McqVaultBundle.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const McqVaultBundle();
    final rawMcqs = json['mcqs'] as List<dynamic>? ?? const [];
    final mcqs = rawMcqs
        .whereType<Map>()
        .map((m) => McqItem.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    final rawParts = json['parts'] as List<dynamic>? ?? const [];
    final parts = rawParts
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final rawTags = json['tags'] as List<dynamic>? ?? const [];
    final tags = rawTags
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final stats = McqStats.fromJson(
      json['stats'] is Map
          ? Map<String, dynamic>.from(json['stats'] as Map)
          : null,
    );
    return McqVaultBundle(mcqs: mcqs, parts: parts, tags: tags, stats: stats);
  }
}

/// Multiple-Choice Question model stored in `/api/mind/mcqs`.
class McqItem {
  const McqItem({
    required this.id,
    this.partName = 'Part 1',
    this.subject = 'General',
    required this.question,
    this.options = const [],
    this.correctIndex = 0,
    this.explanation = '',
    this.isImportant = false,
    this.attemptsCount = 0,
    this.correctCount = 0,
    this.lastResult,
    this.noteId,
    this.folderId,
    this.tags = const [],
    this.difficulty = 'medium',
    this.lastReviewedAt,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String partName;
  final String subject;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final bool isImportant;
  final int attemptsCount;
  final int correctCount;
  final String? lastResult;
  final String? noteId;
  final String? folderId;
  final List<String> tags;
  final String difficulty; // 'easy' | 'medium' | 'hard'
  final String? lastReviewedAt;
  final String? createdAt;
  final String? updatedAt;

  bool get isMistake => lastResult == 'wrong' || attemptsCount > correctCount;
  bool get isMastered => attemptsCount > 0 && lastResult == 'correct';

  static List<String> _parseStringList(dynamic raw) {
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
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

  static List<String> _parseOptions(dynamic raw) {
    if (raw is List) {
      return raw.map((e) => e.toString()).toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
    }
    return const [];
  }

  factory McqItem.fromJson(Map<String, dynamic> json) {
    final options = _parseOptions(json['options'] ?? json['optionsJson']);
    final rawIdx = mindParseInt(json['correctIndex']);
    final safeIdx = options.isEmpty ? 0 : rawIdx.clamp(0, options.length - 1);

    final rawLast = json['lastResult']?.toString().trim();
    final rawNoteId = json['noteId']?.toString().trim();
    final rawFolderId = json['folderId']?.toString().trim();
    final rawDiff = (json['difficulty']?.toString().trim().toLowerCase() ?? 'medium');
    final difficulty =
        (rawDiff == 'easy' || rawDiff == 'hard' || rawDiff == 'medium')
            ? rawDiff
            : 'medium';
    final rawReviewed = json['lastReviewedAt']?.toString().trim();

    return McqItem(
      id: json['id']?.toString() ?? '',
      partName: json['partName']?.toString().trim().isNotEmpty == true
          ? json['partName'].toString().trim()
          : 'Part 1',
      subject: json['subject']?.toString().trim().isNotEmpty == true
          ? json['subject'].toString().trim()
          : 'General',
      question: json['question']?.toString() ?? '',
      options: options,
      correctIndex: safeIdx,
      explanation: json['explanation']?.toString() ?? '',
      isImportant: mindParseBool(json['isImportant']),
      attemptsCount: mindParseInt(json['attemptsCount']),
      correctCount: mindParseInt(json['correctCount']),
      lastResult: rawLast != null && rawLast.isNotEmpty ? rawLast : null,
      noteId: rawNoteId != null && rawNoteId.isNotEmpty ? rawNoteId : null,
      folderId: rawFolderId != null && rawFolderId.isNotEmpty ? rawFolderId : null,
      tags: _parseStringList(json['tags']),
      difficulty: difficulty,
      lastReviewedAt:
          rawReviewed != null && rawReviewed.isNotEmpty ? rawReviewed : null,
      createdAt: json['createdAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'partName': partName,
        'subject': subject,
        'question': question,
        'options': options,
        'correctIndex': correctIndex,
        'explanation': explanation,
        'isImportant': isImportant,
        'attemptsCount': attemptsCount,
        'correctCount': correctCount,
        'lastResult': lastResult,
        'noteId': noteId,
        'folderId': folderId,
        'tags': tags,
        'difficulty': difficulty,
        'lastReviewedAt': lastReviewedAt,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  McqItem copyWith({
    String? id,
    String? partName,
    String? subject,
    String? question,
    List<String>? options,
    int? correctIndex,
    String? explanation,
    bool? isImportant,
    int? attemptsCount,
    int? correctCount,
    String? lastResult,
    bool clearLastResult = false,
    String? noteId,
    bool clearNoteId = false,
    String? folderId,
    bool clearFolderId = false,
    List<String>? tags,
    String? difficulty,
    String? lastReviewedAt,
    bool clearLastReviewedAt = false,
    String? createdAt,
    String? updatedAt,
  }) {
    return McqItem(
      id: id ?? this.id,
      partName: partName ?? this.partName,
      subject: subject ?? this.subject,
      question: question ?? this.question,
      options: options ?? this.options,
      correctIndex: correctIndex ?? this.correctIndex,
      explanation: explanation ?? this.explanation,
      isImportant: isImportant ?? this.isImportant,
      attemptsCount: attemptsCount ?? this.attemptsCount,
      correctCount: correctCount ?? this.correctCount,
      lastResult: clearLastResult ? null : (lastResult ?? this.lastResult),
      noteId: clearNoteId ? null : (noteId ?? this.noteId),
      folderId: clearFolderId ? null : (folderId ?? this.folderId),
      tags: tags ?? this.tags,
      difficulty: difficulty ?? this.difficulty,
      lastReviewedAt:
          clearLastReviewedAt ? null : (lastReviewedAt ?? this.lastReviewedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
