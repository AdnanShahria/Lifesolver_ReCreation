part of '../flashcards_view.dart';

class _DeckBrowserPane extends StatelessWidget {
  const _DeckBrowserPane({
    required this.c,
    required this.cards,
    required this.activeIndex,
    required this.onSelectIndex,
    required this.onDeleteCard,
  });

  final FinanceColors c;
  final List<FlashcardItem> cards;
  final int activeIndex;
  final ValueChanged<int> onSelectIndex;
  final ValueChanged<FlashcardItem> onDeleteCard;

  @override
  Widget build(BuildContext context) {
    return FinanceGlassCard(
      borderRadius: 20,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              children: [
                Icon(LucideIcons.list, size: 15, color: c.accent),
                const SizedBox(width: 6),
                Text(
                  'DECK CARDS (${cards.length})',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: c.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ListView.separated(
              itemCount: cards.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (_, i) {
                final card = cards[i];
                final active = i == activeIndex;
                return TdPressable(
                  onTap: () => onSelectIndex(i),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: active ? c.accentSoft : c.bgSecondary,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: active ? c.accent : c.borderButton,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: active ? c.accent : c.bgTertiary,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            '${i + 1}',
                            style: FinanceTypography.mono(
                              fontSize: 10.5,
                              color: active ? Colors.white : c.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                card.front,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Text(
                                    card.deckName,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: c.textTertiary,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: card.isDue ? c.amberSoft : c.emeraldSoft,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      card.isDue ? 'Due' : '${card.interval}d',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: card.isDue ? c.amber : c.emerald,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        TdPressable(
                          onTap: () => onDeleteCard(card),
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              LucideIcons.x,
                              size: 14,
                              color: c.textTertiary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactDeckStrip extends StatelessWidget {
  const _CompactDeckStrip({
    required this.c,
    required this.cards,
    required this.activeIndex,
    required this.onSelect,
  });

  final FinanceColors c;
  final List<FlashcardItem> cards;
  final int activeIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final card = cards[i];
          final active = i == activeIndex;
          return TdPressable(
            onTap: () => onSelect(i),
            child: Container(
              width: 165,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: active ? c.accentSoft : c.bgSecondary,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: active ? c.accent : c.borderButton,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '#${i + 1}',
                        style: FinanceTypography.mono(
                          fontSize: 10.5,
                          color: active ? c.accent : c.textTertiary,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: card.isDue ? c.amber : c.emerald,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    card.front,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EmptyDeckPreview extends StatelessWidget {
  const _EmptyDeckPreview({required this.c});

  final FinanceColors c;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 150,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.translate(
            offset: const Offset(10, 10),
            child: Transform.rotate(
              angle: 0.04,
              child: Container(
                height: 116,
                decoration: BoxDecoration(
                  color: c.bgSecondary,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.borderButton),
                ),
              ),
            ),
          ),
          Container(
            height: 118,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: c.cardSurfaceGradient,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.accent.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'FRONT -> BACK',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: c.accent,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Icon(LucideIcons.rotateCw, size: 13, color: c.textTertiary),
                  ],
                ),
                const Spacer(),
                Text(
                  'Tap -> Flip -> Rate Recall',
                  style: FinanceTypography.display(fontSize: 13.5, color: c.textPrimary),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _miniDot(c.rose, 'Again'),
                    const SizedBox(width: 6),
                    _miniDot(c.amber, 'Hard'),
                    const SizedBox(width: 6),
                    _miniDot(c.sky, 'Good'),
                    const SizedBox(width: 6),
                    _miniDot(c.emerald, 'Easy'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniDot(Color color, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

/// Dedicated Stateful glass bottom sheet for creating a flashcard with live 3D preview.
class _CreateFlashcardSheet extends ConsumerStatefulWidget {
  const _CreateFlashcardSheet({
    required this.existingDecks,
    this.initialDeck,
  });

  final List<String> existingDecks;
  final String? initialDeck;

  @override
  ConsumerState<_CreateFlashcardSheet> createState() => _CreateFlashcardSheetState();
}

class _CreateFlashcardSheetState extends ConsumerState<_CreateFlashcardSheet> {
  static const List<String> _defaultPresets = [
    'General',
    'Biology',
    'Mathematics',
    'Physics',
    'Chemistry',
    'CS & AI',
  ];

  final TextEditingController _frontCtrl = TextEditingController();
  final TextEditingController _backCtrl = TextEditingController();
  final TextEditingController _customDeckCtrl = TextEditingController();

  late String _selectedDeck;
  bool _useCustomDeck = false;
  bool _previewFlipped = false;
  bool _isSaving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _selectedDeck = (widget.initialDeck != null && widget.initialDeck!.isNotEmpty)
        ? widget.initialDeck!
        : 'General';
  }

  @override
  void dispose() {
    _frontCtrl.dispose();
    _backCtrl.dispose();
    _customDeckCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final front = _frontCtrl.text.trim();
    final back = _backCtrl.text.trim();
    final deck = _useCustomDeck
        ? (_customDeckCtrl.text.trim().isEmpty ? 'General' : _customDeckCtrl.text.trim())
        : _selectedDeck;

    if (front.isEmpty || back.isEmpty) {
      setState(() => _errorText = 'Both Front prompt and Back answer are required.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    try {
      await ref.read(mindFlashcardsProvider.notifier).createCard(
            front: front,
            back: back,
            deckName: deck,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (err) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorText = 'Could not save flashcard: $err';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final presets = <String>{
      ...widget.existingDecks,
      ..._defaultPresets,
    }.toList();

    final effectiveDeck = _useCustomDeck
        ? (_customDeckCtrl.text.trim().isEmpty ? 'Custom Deck' : _customDeckCtrl.text.trim())
        : _selectedDeck;
    final liveFront = _frontCtrl.text.trim().isEmpty
        ? 'Your question or active-recall prompt appears here...'
        : _frontCtrl.text.trim();
    final liveBack = _backCtrl.text.trim().isEmpty
        ? 'Your concise answer, mechanism, or formula appears here...'
        : _backCtrl.text.trim();

    return FinanceModalSheet(
      title: 'New Study Flashcard',
      titleLeading: Icon(LucideIcons.layers, size: 18, color: c.accent),
      footer: Row(
        children: [
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Cancel',
              isPrimary: false,
              onPressed: _isSaving ? null : () => Navigator.of(context).pop(false),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ObsidianInteractiveButton(
              label: 'Create Card',
              icon: LucideIcons.sparkles,
              isLoading: _isSaving,
              onPressed: _isSaving ? null : _submit,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('LIVE 3D CARD PREVIEW (TAP TO FLIP)'),
          Aceternity3DFlipCard(
            isFlipped: _previewFlipped,
            onFlip: () => setState(() => _previewFlipped = !_previewFlipped),
            height: 148,
            front: _previewFace(
              c: c,
              badge: effectiveDeck.toUpperCase(),
              text: liveFront,
              accent: c.accent,
              soft: c.accentSoft,
              isPlaceholder: _frontCtrl.text.trim().isEmpty,
            ),
            back: _previewFace(
              c: c,
              badge: 'ANSWER',
              text: liveBack,
              accent: c.emerald,
              soft: c.emeraldSoft,
              isPlaceholder: _backCtrl.text.trim().isEmpty,
            ),
          ),
          const SizedBox(height: 16),
          const FieldLabel('DECK / SUBJECT'),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final preset in presets)
                TdPressable(
                  onTap: () => setState(() {
                    _useCustomDeck = false;
                    _selectedDeck = preset;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: (!_useCustomDeck && _selectedDeck == preset)
                          ? c.skySoft
                          : c.bgSecondary,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: (!_useCustomDeck && _selectedDeck == preset)
                            ? c.sky
                            : c.borderButton,
                      ),
                    ),
                    child: Text(
                      preset,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: (!_useCustomDeck && _selectedDeck == preset)
                            ? c.sky
                            : c.textSecondary,
                      ),
                    ),
                  ),
                ),
              TdPressable(
                onTap: () => setState(() => _useCustomDeck = !_useCustomDeck),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: _useCustomDeck ? c.accentSoft : c.bgSecondary,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _useCustomDeck ? c.accent : c.borderButton,
                    ),
                  ),
                  child: Text(
                    '+ Custom',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _useCustomDeck ? c.accent : c.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_useCustomDeck) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _customDeckCtrl,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Custom deck name (e.g. Organic Chem)',
              ),
            ),
          ],
          const SizedBox(height: 14),
          const FieldLabel('FRONT (QUESTION / CUE)'),
          TextField(
            controller: _frontCtrl,
            autofocus: true,
            maxLines: 2,
            onChanged: (_) => setState(() {
              if (_errorText != null) _errorText = null;
            }),
            decoration: const InputDecoration(
              hintText: 'e.g. What enzyme unwinds DNA during replication?',
            ),
          ),
          const SizedBox(height: 12),
          const FieldLabel('BACK (ANSWER / FORMULA)'),
          TextField(
            controller: _backCtrl,
            maxLines: 3,
            onChanged: (_) => setState(() {
              if (_errorText != null) _errorText = null;
            }),
            decoration: const InputDecoration(
              hintText: 'e.g. DNA Helicase breaks hydrogen bonds at the replication fork.',
            ),
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 10),
            Text(
              _errorText!,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.rose),
            ),
          ],
        ],
      ),
    );
  }

  Widget _previewFace({
    required FinanceColors c,
    required String badge,
    required String text,
    required Color accent,
    required Color soft,
    required bool isPlaceholder,
  }) {
    return FinanceGlassCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      borderColor: accent.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: soft,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              badge,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: accent,
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: FinanceTypography.display(
                  fontSize: 14.5,
                  color: isPlaceholder ? c.textTertiary : c.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

