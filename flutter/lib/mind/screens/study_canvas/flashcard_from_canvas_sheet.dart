part of '../study_canvas_screen.dart';

class _CreateFlashcardFromCanvasSheet extends ConsumerStatefulWidget {
  const _CreateFlashcardFromCanvasSheet({
    required this.initialDeck,
    required this.noteId,
  });

  final String initialDeck;
  final String noteId;

  @override
  ConsumerState<_CreateFlashcardFromCanvasSheet> createState() =>
      _CreateFlashcardFromCanvasSheetState();
}

class _CreateFlashcardFromCanvasSheetState
    extends ConsumerState<_CreateFlashcardFromCanvasSheet> {
  late final TextEditingController _deckCtrl;
  final TextEditingController _frontCtrl = TextEditingController();
  final TextEditingController _backCtrl = TextEditingController();
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _deckCtrl = TextEditingController(text: widget.initialDeck);
  }

  @override
  void dispose() {
    _deckCtrl.dispose();
    _frontCtrl.dispose();
    _backCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final front = _frontCtrl.text.trim();
    final back = _backCtrl.text.trim();
    final deck = _deckCtrl.text.trim().isEmpty ? 'General' : _deckCtrl.text.trim();
    if (front.isEmpty || back.isEmpty) {
      setState(() => _error = 'Enter both Question/Cue and Answer/Formula.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await ref.read(mindFlashcardsProvider.notifier).createCard(
            front: front,
            back: back,
            deckName: deck,
            noteId: widget.noteId,
          );
      if (mounted) Navigator.of(context).pop(deck);
    } catch (err) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = 'Failed to create flashcard: $err';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FinanceModalSheet(
      title: 'Create Active Recall Card',
      titleLeading: Icon(LucideIcons.layers, size: 18, color: c.accent),
      footer: Row(
        children: [
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Cancel',
              isPrimary: false,
              onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ObsidianInteractiveButton(
              label: 'Add Card',
              icon: LucideIcons.plus,
              isLoading: _isSaving,
              onPressed: _isSaving ? null : _submit,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('DECK / SUBJECT'),
          TextField(
            controller: _deckCtrl,
            decoration: const InputDecoration(hintText: 'General'),
          ),
          const SizedBox(height: 12),
          const FieldLabel('QUESTION / CUE'),
          TextField(
            controller: _frontCtrl,
            autofocus: true,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'What key formula or concept are you testing?',
            ),
          ),
          const SizedBox(height: 12),
          const FieldLabel('ANSWER / FORMULA'),
          TextField(
            controller: _backCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Concise answer or mechanism...',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.rose),
            ),
          ],
        ],
      ),
    );
  }
}

