import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/flashcard.dart';
import '../providers/mind_providers.dart';
import 'mind_ui_library.dart';

part 'flashcards/flashcard_subwidgets.dart';

/// Interactive SM-2 Spaced Repetition Flashcards study deck inside Mind.
class FlashcardsView extends ConsumerStatefulWidget {
  const FlashcardsView({super.key, this.bottomClearance = 130});

  final double bottomClearance;

  @override
  ConsumerState<FlashcardsView> createState() => _FlashcardsViewState();
}

class _FlashcardsViewState extends ConsumerState<FlashcardsView> {
  static const String _allDecksId = '__all__';

  String _selectedDeck = _allDecksId;
  bool _dueFirst = true;
  bool _showBack = false;
  int _activeIndex = 0;

  void _toggleFlip() {
    HapticFeedback.selectionClick();
    setState(() => _showBack = !_showBack);
  }

  void _nextCard(int listLength) {
    if (listLength <= 1) return;
    HapticFeedback.selectionClick();
    setState(() {
      _activeIndex = (_activeIndex + 1) % listLength;
      _showBack = false;
    });
  }

  void _prevCard(int listLength) {
    if (listLength <= 1) return;
    HapticFeedback.selectionClick();
    setState(() {
      _activeIndex = (_activeIndex - 1 + listLength) % listLength;
      _showBack = false;
    });
  }

  Future<void> _openCreateCardSheet(List<String> existingDecks) async {
    final created = await FinanceModalSheet.show<bool>(
      context,
      builder: (_) => _CreateFlashcardSheet(
        existingDecks: existingDecks,
        initialDeck: _selectedDeck == _allDecksId ? null : _selectedDeck,
      ),
    );
    if (created == true && mounted) {
      setState(() => _showBack = false);
    }
  }

  Future<void> _gradeCard(FlashcardItem card, int quality) async {
    HapticFeedback.selectionClick();
    setState(() => _showBack = false);
    await ref.read(mindFlashcardsProvider.notifier).reviewCard(card.id, quality);
  }

  Future<void> _confirmDeleteCard(FlashcardItem card) async {
    final c = FinanceColors.of(context);
    final confirmed = await FinanceModalSheet.show<bool>(
      context,
      builder: (sheetCtx) => FinanceModalSheet(
        title: 'Delete Flashcard',
        titleLeading: Icon(LucideIcons.trash2, size: 18, color: c.rose),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Remove this card from "${card.deckName}"?',
              style: FinanceTypography.body(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            AstryxInsetSurface(
              padding: const EdgeInsets.all(12),
              borderRadius: 12,
              child: Text(
                card.front,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: c.textSecondary),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ObsidianInteractiveButton(
                    label: 'Cancel',
                    isPrimary: false,
                    onPressed: () => Navigator.of(sheetCtx).pop(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ObsidianInteractiveButton(
                    label: 'Delete Card',
                    icon: LucideIcons.trash2,
                    accentColor: c.rose,
                    onPressed: () => Navigator.of(sheetCtx).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(mindFlashcardsProvider.notifier).deleteCard(card.id);
    if (mounted) {
      setState(() => _showBack = false);
    }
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
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: FinanceGlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.wifiOff, size: 28, color: c.rose),
                const SizedBox(height: 10),
                Text(
                  'Could not load flashcards',
                  style: FinanceTypography.display(fontSize: 15, color: c.textPrimary),
                ),
                const SizedBox(height: 6),
                Text(
                  '$err',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                ),
                const SizedBox(height: 14),
                ObsidianInteractiveButton(
                  label: 'Retry',
                  icon: LucideIcons.refreshCw,
                  compact: true,
                  onPressed: () => ref.read(mindFlashcardsProvider.notifier).refresh(),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (cards) {
        if (cards.isEmpty) {
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 20, 16, widget.bottomClearance),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ObsidianSplitShowcaseCard(
                    eyebrow: 'SM-2 ACTIVE RECALL',
                    title: 'Build Your Active-Recall Deck',
                    subtitle:
                        'Turn your own notes, formulas, and study canvas bullets into spaced-repetition flashcards. Only your personal cards appear here — no starter clutter.',
                    accentColor: c.accent,
                    preview: _EmptyDeckPreview(c: c),
                    actions: [
                      ObsidianInteractiveButton(
                        label: 'Create First Card',
                        icon: LucideIcons.plus,
                        onPressed: () => _openCreateCardSheet(const []),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        final deckCounts = <String, int>{};
        for (final card in cards) {
          final deck = card.deckName.trim().isEmpty ? 'General' : card.deckName.trim();
          deckCounts[deck] = (deckCounts[deck] ?? 0) + 1;
        }
        final userDecks = deckCounts.keys.toList()..sort();
        final activeDeck = (_selectedDeck == _allDecksId || deckCounts.containsKey(_selectedDeck))
            ? _selectedDeck
            : _allDecksId;

        final deckCards = activeDeck == _allDecksId
            ? cards
            : cards.where((card) {
                final d = card.deckName.trim().isEmpty ? 'General' : card.deckName.trim();
                return d == activeDeck;
              }).toList();

        final dueCards = deckCards.where((card) => card.isDue).toList();
        final masteredCount = deckCards.length - dueCards.length;
        final activeList = (_dueFirst && dueCards.isNotEmpty) ? dueCards : deckCards;
        final idx = _activeIndex.clamp(0, activeList.length - 1);
        final current = activeList[idx];
        final masteryProgress = deckCards.isEmpty ? 0.0 : masteredCount / deckCards.length;

        final width = MediaQuery.sizeOf(context).width;
        final isTabletLandscape = width >= 900;
        final isTabletPortrait = width >= 600 && width < 900;

        final deckTabs = <BoardPillTabItem>[
          BoardPillTabItem(
            id: _allDecksId,
            label: 'All Decks',
            icon: LucideIcons.layers,
            badge: cards.length,
            activeColor: c.accent,
          ),
          for (final deck in userDecks)
            BoardPillTabItem(
              id: deck,
              label: deck,
              badge: deckCounts[deck],
              activeColor: c.sky,
            ),
        ];

        final stageHeight = isTabletLandscape ? 290.0 : (isTabletPortrait ? 270.0 : 245.0);

        final headerControls = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                FinanceGlassPill(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        dueCards.isNotEmpty ? LucideIcons.flame : LucideIcons.checkCircle2,
                        size: 13,
                        color: dueCards.isNotEmpty ? c.amber : c.emerald,
                      ),
                      const SizedBox(width: 6),
                      ObsidianFlipCounter(
                        value: dueCards.isNotEmpty ? dueCards.length : deckCards.length,
                        label: dueCards.isNotEmpty ? ' due' : ' mastered',
                        color: dueCards.isNotEmpty ? c.amber : c.emerald,
                        style: FinanceTypography.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: dueCards.isNotEmpty ? c.amber : c.emerald,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (dueCards.isNotEmpty && dueCards.length < deckCards.length)
                  TdPressable(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _dueFirst = !_dueFirst;
                        _activeIndex = 0;
                        _showBack = false;
                      });
                    },
                    child: FinanceGlassPill(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      borderColor: _dueFirst ? c.amber.withValues(alpha: 0.45) : c.glassCardBorder,
                      child: Text(
                        _dueFirst ? 'Due Only' : 'All (${deckCards.length})',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _dueFirst ? c.amber : c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                ObsidianInteractiveButton(
                  label: 'New Card',
                  icon: LucideIcons.plus,
                  compact: true,
                  onPressed: () => _openCreateCardSheet(userDecks),
                ),
              ],
            ),
            const SizedBox(height: 12),
            BoardPillTabs(
              items: deckTabs,
              activeId: activeDeck,
              onSelected: (id) {
                setState(() {
                  _selectedDeck = id;
                  _activeIndex = 0;
                  _showBack = false;
                });
              },
            ),
            const SizedBox(height: 12),
            BoardMasteryMeter(
              label: activeDeck == _allDecksId ? 'Overall Deck Mastery' : '$activeDeck Mastery',
              progress: masteryProgress,
              trailingText: '$masteredCount/${deckCards.length} mastered · ${dueCards.length} due',
              color: dueCards.isEmpty ? c.emerald : c.accent,
            ),
          ],
        );

        final reviewStage = _buildReviewStage(
          c: c,
          activeList: activeList,
          idx: idx,
          current: current,
          stageHeight: stageHeight,
        );

        if (isTabletLandscape) {
          return Padding(
            padding: EdgeInsets.fromLTRB(18, 8, 18, widget.bottomClearance),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                headerControls,
                const SizedBox(height: 16),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 320,
                        child: _DeckBrowserPane(
                          c: c,
                          cards: activeList,
                          activeIndex: idx,
                          onSelectIndex: (i) {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _activeIndex = i;
                              _showBack = false;
                            });
                          },
                          onDeleteCard: _confirmDeleteCard,
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: SingleChildScrollView(
                          child: reviewStage,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return ListView(
          padding: EdgeInsets.fromLTRB(14, 8, 14, widget.bottomClearance),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isTabletPortrait ? 660 : double.infinity),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    headerControls,
                    const SizedBox(height: 16),
                    reviewStage,
                    if (activeList.length > 1) ...[
                      const SizedBox(height: 18),
                      _CompactDeckStrip(
                        c: c,
                        cards: activeList,
                        activeIndex: idx,
                        onSelect: (i) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _activeIndex = i;
                            _showBack = false;
                          });
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildReviewStage({
    required FinanceColors c,
    required List<FlashcardItem> activeList,
    required int idx,
    required FlashcardItem current,
    required double stageHeight,
  }) {
    final stackCount = math.min(3, activeList.length);
    final stackWidgets = <Widget>[];
    for (int offset = 0; offset < stackCount; offset++) {
      final item = activeList[(idx + offset) % activeList.length];
      final itemIdx = (idx + offset) % activeList.length;
      if (offset == 0) {
        stackWidgets.add(
          Aceternity3DFlipCard(
            key: ValueKey('flip-${item.id}'),
            isFlipped: _showBack,
            onFlip: _toggleFlip,
            height: stageHeight,
            front: _buildCardFace(
              c: c,
              card: item,
              isBack: false,
              indexLabel: '${itemIdx + 1}/${activeList.length}',
              onDelete: () => _confirmDeleteCard(item),
            ),
            back: _buildCardFace(
              c: c,
              card: item,
              isBack: true,
              indexLabel: '${itemIdx + 1}/${activeList.length}',
              onDelete: () => _confirmDeleteCard(item),
            ),
          ),
        );
      } else {
        stackWidgets.add(
          FinanceGlassCard(
            key: ValueKey('stack-${item.id}'),
            borderRadius: 22,
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              height: stageHeight,
              child: Center(
                child: Text(
                  item.front,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: FinanceTypography.display(
                    fontSize: 16,
                    color: c.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AceternityCardStack(
          cards: stackWidgets,
          onSwipeNext: () => _nextCard(activeList.length),
          onSwipePrev: () => _prevCard(activeList.length),
        ),
        const SizedBox(height: 16),
        if (_showBack) ...[
          Text(
            'RATE RECALL (SM-2)',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
              color: c.textTertiary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _gradeBtn(c, 'Again', '1m', c.rose, () => _gradeCard(current, 1)),
              const SizedBox(width: 8),
              _gradeBtn(c, 'Hard', '12h', c.amber, () => _gradeCard(current, 3)),
              const SizedBox(width: 8),
              _gradeBtn(c, 'Good', '${math.max(1, current.interval)}d', c.sky, () => _gradeCard(current, 4)),
              const SizedBox(width: 8),
              _gradeBtn(c, 'Easy', '${math.max(4, current.interval * 2)}d', c.emerald, () => _gradeCard(current, 5)),
            ],
          ),
        ] else ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ObsidianInteractiveButton(
                label: 'Prev',
                icon: LucideIcons.chevronLeft,
                isPrimary: false,
                compact: true,
                onPressed: activeList.length > 1 ? () => _prevCard(activeList.length) : null,
              ),
              const SizedBox(width: 10),
              ObsidianInteractiveButton(
                label: 'Flip to Answer',
                icon: LucideIcons.rotateCw,
                onPressed: _toggleFlip,
              ),
              const SizedBox(width: 10),
              ObsidianInteractiveButton(
                label: 'Next',
                icon: LucideIcons.chevronRight,
                isPrimary: false,
                compact: true,
                onPressed: activeList.length > 1 ? () => _nextCard(activeList.length) : null,
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildCardFace({
    required FinanceColors c,
    required FlashcardItem card,
    required bool isBack,
    required String indexLabel,
    required VoidCallback onDelete,
  }) {
    final badgeColor = isBack ? c.emerald : c.accent;
    final badgeSoft = isBack ? c.emeraldSoft : c.accentSoft;

    return FinanceGlassCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(20),
      borderColor: badgeColor.withValues(alpha: 0.4),
      tintGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          badgeColor.withValues(alpha: c.isDark ? 0.11 : 0.08),
          Colors.transparent,
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeSoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  isBack ? 'ANSWER' : card.deckName.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: badgeColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (card.isDue)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: c.amberSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'DUE',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: c.amber,
                    ),
                  ),
                ),
              const Spacer(),
              Text(
                indexLabel,
                style: FinanceTypography.mono(fontSize: 11, color: c.textTertiary),
              ),
              const SizedBox(width: 6),
              TdPressable(
                onTap: onDelete,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(LucideIcons.trash2, size: 15, color: c.textTertiary),
                ),
              ),
            ],
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Text(
                  isBack ? card.back : card.front,
                  textAlign: TextAlign.center,
                  style: FinanceTypography.display(
                    fontSize: isBack ? 17 : 18.5,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                LucideIcons.rotateCw,
                size: 12,
                color: c.textTertiary,
              ),
              const SizedBox(width: 5),
              Text(
                isBack ? 'Tap to see question or rate below' : 'Tap card to reveal answer · Swipe to browse',
                style: TextStyle(fontSize: 11.5, color: c.textTertiary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _gradeBtn(
    FinanceColors c,
    String label,
    String hint,
    Color color,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: TdPressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.42)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                hint,
                style: FinanceTypography.mono(
                  fontSize: 10,
                  color: color.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

