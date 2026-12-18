import 'mind_enums.dart';

/// SM-2 Spaced Repetition Flashcard linked to Mind notes/notebooks.
class FlashcardItem {
  const FlashcardItem({
    required this.id,
    required this.front,
    required this.back,
    this.deckName = 'General',
    this.repetitions = 0,
    this.interval = 1,
    this.easeFactor = 2.5,
    required this.nextReviewDate,
    this.noteId,
    this.isDue = true,
    this.createdAt,
  });

  final String id;
  final String front;
  final String back;
  final String deckName;
  final int repetitions;
  final int interval;
  final double easeFactor;
  final String nextReviewDate;
  final String? noteId;
  final bool isDue;
  final String? createdAt;

  factory FlashcardItem.fromJson(Map<String, dynamic> json) {
    final nextReview = json['nextReviewDate']?.toString() ??
        DateTime.now().toIso8601String().substring(0, 10);
    final todayIso = DateTime.now().toIso8601String().substring(0, 10);
    return FlashcardItem(
      id: json['id']?.toString() ?? '',
      front: json['front']?.toString() ?? '',
      back: json['back']?.toString() ?? '',
      deckName: json['deckName']?.toString() ?? 'General',
      repetitions: mindParseInt(json['repetitions']),
      interval: mindParseInt(json['interval'], fallback: 1),
      easeFactor: mindParseDouble(json['easeFactor'], fallback: 2.5),
      nextReviewDate: nextReview,
      noteId: json['noteId']?.toString(),
      isDue: json.containsKey('isDue')
          ? mindParseBool(json['isDue'])
          : nextReview.substring(0, 10).compareTo(todayIso) <= 0,
      createdAt: json['createdAt']?.toString(),
    );
  }
}
