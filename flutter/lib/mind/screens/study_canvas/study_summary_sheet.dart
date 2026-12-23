part of '../study_canvas_screen.dart';

class _StudySummarySheet extends ConsumerStatefulWidget {
  const _StudySummarySheet({
    required this.noteTitle,
    required this.summaryText,
    required this.defaultDeck,
    required this.noteId,
    required this.onOpenCustomFlashcard,
  });

  final String noteTitle;
  final String summaryText;
  final String defaultDeck;
  final String noteId;
  final VoidCallback onOpenCustomFlashcard;

  @override
  ConsumerState<_StudySummarySheet> createState() => _StudySummarySheetState();
}

class _StudySummarySheetState extends ConsumerState<_StudySummarySheet> {
  final Set<int> _savedIndexes = <int>{};
  final Set<int> _savingIndexes = <int>{};

  List<String> _extractBullets(String raw) {
    final lines = raw
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final bullets = <String>[];
    for (final line in lines) {
      if (line.startsWith('•') ||
          line.startsWith('-') ||
          line.startsWith('*') ||
          RegExp(r'^\d+[\.\)]').hasMatch(line)) {
        final cleaned = line
            .replaceFirst(RegExp(r'^[•\-\*]+\s*'), '')
            .replaceFirst(RegExp(r'^\d+[\.\)]\s*'), '')
            .trim();
        if (cleaned.isNotEmpty) bullets.add(cleaned);
      }
    }
    if (bullets.isEmpty) {
      return lines.where((l) => l.length > 10).take(5).toList();
    }
    return bullets;
  }

  Future<void> _saveBulletToFlashcard(int index, String bullet) async {
    if (_savingIndexes.contains(index) || _savedIndexes.contains(index)) return;
    setState(() => _savingIndexes.add(index));
    try {
      String front;
      String back;
      final colonIdx = bullet.indexOf(':');
      if (colonIdx > 4 && colonIdx < bullet.length - 4 && colonIdx < 48) {
        front = '${widget.noteTitle} — ${bullet.substring(0, colonIdx).trim()}?';
        back = bullet.substring(colonIdx + 1).trim();
      } else {
        front = 'Key Point from ${widget.noteTitle} (#${index + 1})';
        back = bullet;
      }
      await ref.read(mindFlashcardsProvider.notifier).createCard(
            front: front,
            back: back,
            deckName: widget.defaultDeck,
            noteId: widget.noteId,
          );
      if (mounted) {
        setState(() {
          _savingIndexes.remove(index);
          _savedIndexes.add(index);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _savingIndexes.remove(index));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final bullets = _extractBullets(widget.summaryText);

    return FinanceModalSheet(
      title: 'AI Study Summary',
      titleLeading: Icon(LucideIcons.sparkles, size: 18, color: c.accent),
      footer: Row(
        children: [
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Custom Card',
              icon: LucideIcons.plus,
              isPrimary: false,
              onPressed: () {
                Navigator.of(context).pop();
                widget.onOpenCustomFlashcard();
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Done',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FinanceGlassCard(
            borderRadius: 14,
            padding: const EdgeInsets.all(13),
            borderColor: c.accent.withValues(alpha: 0.35),
            child: SelectableText(
              widget.summaryText,
              style: TextStyle(
                fontSize: 13,
                height: 1.48,
                color: c.textPrimary,
              ),
            ),
          ),
          if (bullets.isNotEmpty) ...[
            const SizedBox(height: 16),
            const FieldLabel('1-TAP SAVE BULLET TO FLASHCARD'),
            for (int i = 0; i < bullets.length; i++) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.bgSecondary,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _savedIndexes.contains(i)
                        ? c.emerald.withValues(alpha: 0.45)
                        : c.borderButton,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        bullets[i],
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.38,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ObsidianInteractiveButton(
                      label: _savedIndexes.contains(i) ? 'Saved' : 'Save Card',
                      icon: _savedIndexes.contains(i)
                          ? LucideIcons.check
                          : LucideIcons.plus,
                      accentColor:
                          _savedIndexes.contains(i) ? c.emerald : c.accent,
                      isPrimary: !_savedIndexes.contains(i),
                      compact: true,
                      isLoading: _savingIndexes.contains(i),
                      onPressed: _savedIndexes.contains(i)
                          ? null
                          : () => _saveBulletToFlashcard(i, bullets[i]),
                    ),
                  ],
                ),
              ),
              if (i < bullets.length - 1) const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }
}

