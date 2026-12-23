part of '../study_canvas_screen.dart';

class _MarkImportantSheet extends ConsumerStatefulWidget {
  const _MarkImportantSheet({
    required this.note,
    required this.pageTextCandidates,
  });

  final NoteItem note;
  final List<String> pageTextCandidates;

  @override
  ConsumerState<_MarkImportantSheet> createState() => _MarkImportantSheetState();
}

class _MarkImportantSheetState extends ConsumerState<_MarkImportantSheet> {
  late final TextEditingController _snippetCtrl;
  late bool _isImportant;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _isImportant = widget.note.isImportant;
    _snippetCtrl = TextEditingController(text: widget.note.markedSnippet ?? '');
  }

  @override
  void dispose() {
    _snippetCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final snippet = _snippetCtrl.text.trim();
      final updated = await ref.read(mindNotesProvider.notifier).updateNote(
            widget.note.id,
            isImportant: _isImportant,
            markedSnippet: snippet,
          );
      if (mounted) Navigator.of(context).pop(updated);
    } catch (_) {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FinanceModalSheet(
      title: 'Mark Important & Pin Cue',
      titleLeading: Icon(LucideIcons.star, size: 18, color: c.amber),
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
              label: 'Save to Important Hub',
              icon: LucideIcons.bookmarkCheck,
              accentColor: c.amber,
              isLoading: _isSaving,
              onPressed: _isSaving ? null : _save,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BenchoLiquidToggle(
            value: _isImportant,
            onChanged: (v) => setState(() => _isImportant = v),
            label: 'Mark Notebook as Important',
            icon: LucideIcons.star,
            activeColor: c.amber,
          ),
          const SizedBox(height: 14),
          const FieldLabel('MARKED SNIPPET / EXAM CUE'),
          TextField(
            controller: _snippetCtrl,
            maxLines: 4,
            minLines: 2,
            onChanged: (val) {
              if (val.trim().isNotEmpty && !_isImportant) {
                setState(() => _isImportant = true);
              }
            },
            decoration: const InputDecoration(
              hintText:
                  'Highlight a theorem, key insight, or exam warning to pin in Important Hub...',
            ),
          ),
          if (widget.pageTextCandidates.isNotEmpty) ...[
            const SizedBox(height: 12),
            const FieldLabel('TAP A TEXT BLOCK TO USE AS SNIPPET'),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: widget.pageTextCandidates.take(6).map((txt) {
                return TdPressable(
                  onTap: () {
                    setState(() {
                      _snippetCtrl.text = txt;
                      _isImportant = true;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: c.amberSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.amber.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      txt.length > 48 ? '${txt.substring(0, 48)}...' : txt,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

