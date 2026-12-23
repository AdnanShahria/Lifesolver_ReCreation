part of '../quick_add_task_sheet.dart';

class _SubtasksQuickSheet extends StatefulWidget {
  const _SubtasksQuickSheet({
    required this.c,
    required this.subtasks,
    required this.onChanged,
  });

  final FinanceColors c;
  final List<String> subtasks;
  final ValueChanged<List<String>> onChanged;

  @override
  State<_SubtasksQuickSheet> createState() => _SubtasksQuickSheetState();
}

class _SubtasksQuickSheetState extends State<_SubtasksQuickSheet> {
  final _ctrl = TextEditingController();
  late final List<String> _items;

  @override
  void initState() {
    super.initState();
    _items = List<String>.from(widget.subtasks);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _add() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _items.add(text);
      _ctrl.clear();
    });
    widget.onChanged(_items);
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
              'Subtasks',
              style: FinanceTypography.display(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _add(),
                    decoration: const InputDecoration(
                      hintText: 'Add a checklist step...',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                BoardButton(
                  label: 'Add',
                  height: 44,
                  onPressed: _add,
                ),
              ],
            ),
            if (_items.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (var i = 0; i < _items.length; i++)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    LucideIcons.square,
                    size: 16,
                    color: c.textTertiary,
                  ),
                  title: Text(
                    _items[i],
                    style: TextStyle(fontSize: 14, color: c.textPrimary),
                  ),
                  trailing: IconButton(
                    icon: Icon(LucideIcons.x, size: 15, color: c.textTertiary),
                    onPressed: () {
                      setState(() => _items.removeAt(i));
                      widget.onChanged(_items);
                    },
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

