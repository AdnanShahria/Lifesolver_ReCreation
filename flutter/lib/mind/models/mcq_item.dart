import 'dart:convert';

import 'mind_enums.dart';

/// Aggregated stats for the Mind MCQ Vault.
class McqStats {
  const McqStats({
    this.total = 0,
    this.important = 0,
    this.accuracyPct = 0,
  });

  final int total;
  final int important;
  final int accuracyPct;

  factory McqStats.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const McqStats();
    return McqStats(
      total: mindParseInt(json['total']),
      important: mindParseInt(json['important']),
      accuracyPct: mindParseInt(json['accuracyPct']),
    );
  }

  Map<String, dynamic> toJson() => {
        'total': total,
        'important': important,
        'accuracyPct': accuracyPct,
      };
}

/// Complete MCQ vault payload returned by `GET /api/mind/mcqs`.
class McqVaultBundle {
  const McqVaultBundle({
    this.mcqs = const [],
    this.parts = const [],
    this.stats = const McqStats(),
  });

  final List<McqItem> mcqs;
  final List<String> parts;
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
    final stats = McqStats.fromJson(
      json['stats'] is Map
          ? Map<String, dynamic>.from(json['stats'] as Map)
          : null,
    );
    return McqVaultBundle(mcqs: mcqs, parts: parts, stats: stats);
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
  final String? createdAt;
  final String? updatedAt;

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
    final safeIdx = options.isEmpty
        ? 0
        : rawIdx.clamp(0, options.length - 1);

    final rawLast = json['lastResult']?.toString().trim();
    final rawNoteId = json['noteId']?.toString().trim();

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
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
