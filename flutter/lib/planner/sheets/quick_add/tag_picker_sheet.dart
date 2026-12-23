part of '../quick_add_task_sheet.dart';

class _TagPickerSheet extends StatefulWidget {
  const _TagPickerSheet({
    required this.c,
    required this.initialKnownTags,
    required this.selectedTags,
    required this.onToggleTag,
  });

  final FinanceColors c;
  final List<String> initialKnownTags;
  final List<String> selectedTags;
  final void Function(String tag, bool selected) onToggleTag;

  @override
  State<_TagPickerSheet> createState() => _TagPickerSheetState();
}

class _TagPickerSheetState extends State<_TagPickerSheet> {
  final TextEditingController _controller = TextEditingController();
  late final List<String> _knownTags;
  late final Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _knownTags = List<String>.from(widget.initialKnownTags);
    _selected = Set<String>.from(widget.selectedTags);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _addTag(String raw) {
    final normalized = raw.trim().replaceFirst('#', '');
    if (normalized.isEmpty) return;
    setState(() {
      if (_selected.add(normalized)) {
        widget.onToggleTag(normalized, true);
      }
      if (!_knownTags.contains(normalized)) {
        _knownTags.add(normalized);
        _knownTags.sort();
      }
      _controller.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Tags',
              style: FinanceTypography.display(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: _addTag,
                    style: TextStyle(fontSize: 15, color: c.textPrimary),
                    decoration: const InputDecoration(
                      hintText: 'Add tag (e.g. deep-work)',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                BoardButton(
                  label: 'Add',
                  height: 44,
                  onPressed: () => _addTag(_controller.text),
                ),
              ],
            ),
            if (_knownTags.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _knownTags.map((tag) {
                  final active = _selected.contains(tag);
                  return FilterChip(
                    selected: active,
                    label: Text('#$tag'),
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active ? Colors.white : c.textPrimary,
                    ),
                    selectedColor: c.accent,
                    backgroundColor: c.bgTertiary,
                    side: BorderSide(
                      color: active ? c.accent : c.separator,
                    ),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selected.add(tag);
                        } else {
                          _selected.remove(tag);
                        }
                      });
                      widget.onToggleTag(tag, selected);
                    },
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

