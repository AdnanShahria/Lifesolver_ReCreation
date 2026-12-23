part of '../study_canvas_screen.dart';

class _CommentPinEditResult {
  const _CommentPinEditResult({
    this.text = '',
    this.colorValue = 0xFFF59E0B,
    this.resolved = false,
    this.deleted = false,
  });

  final String text;
  final int colorValue;
  final bool resolved;
  final bool deleted;
}

class _CommentPinEditorSheet extends StatefulWidget {
  const _CommentPinEditorSheet({this.existing});

  final StudyCommentPin? existing;

  @override
  State<_CommentPinEditorSheet> createState() => _CommentPinEditorSheetState();
}

class _CommentPinEditorSheetState extends State<_CommentPinEditorSheet> {
  late final TextEditingController _ctrl;
  late int _colorValue;
  late bool _resolved;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.existing?.text ?? '');
    _colorValue = widget.existing?.colorValue ?? _kCommentPinColors.first.toARGB32();
    _resolved = widget.existing?.resolved ?? false;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final pinColor = Color(_colorValue);

    return FinanceModalSheet(
      title: widget.existing == null ? 'Drop Study Comment Pin' : 'Study Comment Pin',
      titleLeading: Icon(
        LucideIcons.messageSquare,
        size: 18,
        color: _resolved ? c.emerald : pinColor,
      ),
      footer: Row(
        children: [
          if (widget.existing != null) ...[
            ObsidianInteractiveButton(
              label: 'Delete',
              icon: LucideIcons.trash2,
              accentColor: c.rose,
              isPrimary: false,
              compact: true,
              onPressed: () => Navigator.of(context).pop(
                const _CommentPinEditResult(deleted: true),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Cancel',
              isPrimary: false,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ObsidianInteractiveButton(
              label: widget.existing == null ? 'Pin Comment' : 'Save Pin',
              icon: LucideIcons.check,
              accentColor: _resolved ? c.emerald : pinColor,
              onPressed: () => Navigator.of(context).pop(
                _CommentPinEditResult(
                  text: _ctrl.text.trim(),
                  colorValue: _colorValue,
                  resolved: _resolved,
                ),
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('ANNOTATION / DOUBT / MARGIN NOTE'),
          TextField(
            controller: _ctrl,
            autofocus: true,
            maxLines: 4,
            minLines: 2,
            decoration: const InputDecoration(
              hintText: 'E.g. Re-check step 3 proof before exam, or ask professor...',
            ),
          ),
          const SizedBox(height: 14),
          const FieldLabel('PIN GLOW COLOR'),
          Row(
            children: _kCommentPinColors.map((clr) {
              final val = clr.toARGB32();
              final selected = _colorValue == val;
              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: TdPressable(
                  onTap: () => setState(() => _colorValue = val),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: clr,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? Colors.white : Colors.transparent,
                        width: 2.5,
                      ),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: clr.withValues(alpha: 0.5),
                                blurRadius: 10,
                              ),
                            ]
                          : null,
                    ),
                    child: selected
                        ? const Icon(LucideIcons.check, size: 14, color: Colors.white)
                        : null,
                  ),
                ),
              );
            }).toList(),
          ),
          if (widget.existing != null) ...[
            const SizedBox(height: 14),
            BenchoLiquidToggle(
              value: _resolved,
              onChanged: (v) => setState(() => _resolved = v),
              label: 'Mark Comment as Resolved',
              icon: LucideIcons.checkCircle,
              activeColor: c.emerald,
            ),
          ],
        ],
      ),
    );
  }
}

