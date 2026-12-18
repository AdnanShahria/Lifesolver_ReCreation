import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/flashcard.dart';
import '../providers/mind_providers.dart';

/// Interactive SM-2 Spaced Repetition Flashcards study deck inside Mind.
class FlashcardsView extends ConsumerStatefulWidget {
  const FlashcardsView({super.key, this.bottomClearance = 130});

  final double bottomClearance;

  @override
  ConsumerState<FlashcardsView> createState() => _FlashcardsViewState();
}

class _FlashcardsViewState extends ConsumerState<FlashcardsView> {
  bool _showBack = false;
  int _activeIndex = 0;

  Future<void> _promptNewCard() async {
    final c = FinanceColors.of(context);
    final deckCtrl = TextEditingController(text: 'General');
    final frontCtrl = TextEditingController();
    final backCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: c.bgPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'New Study Flashcard',
          style: FinanceTypography.display(fontSize: 16, color: c.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: deckCtrl,
              decoration: const InputDecoration(labelText: 'Deck / Subject'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: frontCtrl,
              autofocus: true,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Front (Question)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: backCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Back (Answer)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    final deck = deckCtrl.text.trim().isEmpty ? 'General' : deckCtrl.text.trim();
    final front = frontCtrl.text.trim();
    final back = backCtrl.text.trim();
    deckCtrl.dispose();
    frontCtrl.dispose();
    backCtrl.dispose();

    if (ok != true || front.isEmpty || back.isEmpty) return;
    await ref.read(mindFlashcardsProvider.notifier).createCard(
          front: front,
          back: back,
          deckName: deck,
        );
  }

  Future<void> _gradeCard(FlashcardItem card, int quality) async {
    HapticFeedback.selectionClick();
    setState(() => _showBack = false);
    await ref.read(mindFlashcardsProvider.notifier).reviewCard(card.id, quality);
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final cardsAsync = ref.watch(mindFlashcardsProvider);

    return cardsAsync.when(
      loading: () => Center(
        child: CircularProgressIndicator(strokeWidth: 2.2, color: c.accent),
      ),
      error: (err, _) => Center(
        child: Text(
          'Could not load flashcards: $err',
          style: TextStyle(color: c.textSecondary),
        ),
      ),
      data: (cards) {
        final dueCards = cards.where((card) => card.isDue).toList();
        final activeList = dueCards.isNotEmpty ? dueCards : cards;

        if (activeList.isEmpty) {
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 28, 16, widget.bottomClearance),
            children: [
              FinanceGlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(LucideIcons.sparkles, size: 24, color: c.accent),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Active Recall Flashcards (SM-2)',
                      style: FinanceTypography.display(
                        fontSize: 17,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Turn key concepts from your notes and study canvases into spaced-repetition cards.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: c.textSecondary),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _promptNewCard,
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: const Text('Create First Flashcard'),
                    ),
                  ],
                ),
              ),
            ],
          );
        }

        final idx = _activeIndex.clamp(0, activeList.length - 1);
        final current = activeList[idx];

        return ListView(
          padding: EdgeInsets.fromLTRB(14, 8, 14, widget.bottomClearance),
          children: [
            Row(
              children: [
                FinanceGlassPill(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  child: Text(
                    dueCards.isNotEmpty
                        ? '${dueCards.length} due today'
                        : 'All caught up · ${cards.length} total',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: dueCards.isNotEmpty ? c.amber : c.emerald,
                    ),
                  ),
                ),
                const Spacer(),
                TdPressable(
                  onTap: _promptNewCard,
                  child: FinanceGlassPill(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.plus, size: 14, color: c.accent),
                        const SizedBox(width: 5),
                        Text(
                          'New Card',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Flip Card
            GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _showBack = !_showBack);
              },
              child: TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                tween: Tween<double>(end: _showBack ? 1.0 : 0.0),
                builder: (_, val, __) {
                  final angle = val * math.pi;
                  final isBackVisible = val >= 0.5;
                  return Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.001)
                      ..rotateY(angle),
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.rotationY(isBackVisible ? math.pi : 0),
                      child: FinanceGlassCard(
                        borderRadius: 22,
                        padding: const EdgeInsets.all(22),
                        borderColor: isBackVisible
                            ? c.emerald.withValues(alpha: 0.4)
                            : c.accent.withValues(alpha: 0.35),
                        child: SizedBox(
                          height: 220,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isBackVisible
                                          ? c.emeraldSoft
                                          : c.accentSoft,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      isBackVisible
                                          ? 'ANSWER'
                                          : current.deckName.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.7,
                                        color: isBackVisible
                                            ? c.emerald
                                            : c.accent,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${idx + 1}/${activeList.length}',
                                    style: FinanceTypography.mono(
                                      fontSize: 11,
                                      color: c.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Center(
                                child: Text(
                                  isBackVisible ? current.back : current.front,
                                  textAlign: TextAlign.center,
                                  style: FinanceTypography.display(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Center(
                                child: Text(
                                  isBackVisible
                                      ? 'Rate recall below'
                                      : 'Tap card to reveal answer',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: c.textTertiary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 14),
            if (_showBack)
              Row(
                children: [
                  _gradeBtn(c, 'Again', c.rose, () => _gradeCard(current, 1)),
                  const SizedBox(width: 8),
                  _gradeBtn(c, 'Hard', c.amber, () => _gradeCard(current, 3)),
                  const SizedBox(width: 8),
                  _gradeBtn(c, 'Good', c.cyan, () => _gradeCard(current, 4)),
                  const SizedBox(width: 8),
                  _gradeBtn(c, 'Easy', c.emerald, () => _gradeCard(current, 5)),
                ],
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _activeIndex = (idx + 1) % activeList.length;
                        _showBack = false;
                      });
                    },
                    icon: const Icon(LucideIcons.skipForward, size: 15),
                    label: const Text('Next Card'),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _gradeBtn(
    FinanceColors c,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: TdPressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}
