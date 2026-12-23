part of '../mcq_vault_view.dart';

class _CreateMcqSheet extends ConsumerStatefulWidget {
  const _CreateMcqSheet({
    required this.existingParts,
    this.defaultFolderId,
  });

  final List<String> existingParts;
  final String? defaultFolderId;

  @override
  ConsumerState<_CreateMcqSheet> createState() => _CreateMcqSheetState();
}

class _CreateMcqSheetState extends ConsumerState<_CreateMcqSheet> {
  final _partCtrl = TextEditingController(text: 'Part 1');
  final _subjectCtrl = TextEditingController(text: 'General');
  final _tagsCtrl = TextEditingController();
  final _questionCtrl = TextEditingController();
  final _optCtrls = List.generate(4, (_) => TextEditingController());
  final _expCtrl = TextEditingController();
  int _correctIdx = 0;
  String _difficulty = 'medium';
  bool _isImportant = false;
  String? _folderId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _folderId = widget.defaultFolderId;
    if (widget.existingParts.isNotEmpty) {
      _partCtrl.text = widget.existingParts.first;
    }
  }

  @override
  void dispose() {
    _partCtrl.dispose();
    _subjectCtrl.dispose();
    _tagsCtrl.dispose();
    _questionCtrl.dispose();
    for (final c in _optCtrls) {
      c.dispose();
    }
    _expCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final q = _questionCtrl.text.trim();
    final opts = _optCtrls.map((c) => c.text.trim()).where((s) => s.isNotEmpty).toList();
    if (q.isEmpty || opts.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a question and at least 2 options.')),
      );
      return;
    }
    final tags = _tagsCtrl.text
        .split(',')
        .map((s) => s.trim().replaceFirst(RegExp(r'^#+'), ''))
        .where((s) => s.isNotEmpty)
        .toList();

    setState(() => _saving = true);
    try {
      await ref.read(mindMcqsProvider.notifier).createMcq(
            partName: _partCtrl.text.trim().isEmpty ? 'Part 1' : _partCtrl.text.trim(),
            subject: _subjectCtrl.text.trim().isEmpty ? 'General' : _subjectCtrl.text.trim(),
            question: q,
            options: opts,
            correctIndex: _correctIdx.clamp(0, opts.length - 1),
            explanation: _expCtrl.text.trim(),
            isImportant: _isImportant,
            folderId: _folderId,
            tags: tags,
            difficulty: _difficulty,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save MCQ: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final folders = ref.watch(mindFoldersProvider).valueOrNull ?? const <NoteFolder>[];

    return FinanceModalSheet(
      title: 'Add MCQ',
      titleLeading: Icon(LucideIcons.plusCircle, size: 18, color: c.accent),
      footer: Row(
        children: [
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Cancel',
              isPrimary: false,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ObsidianInteractiveButton(
              label: _saving ? 'Saving...' : 'Save MCQ',
              icon: LucideIcons.check,
              onPressed: _saving ? () {} : _save,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Quick shortcut to bulk-import from a .json file right inside +MCQ
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: c.sky.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.sky.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.fileJson, size: 17, color: c.sky),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Have an MCQ JSON file?',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final nav = Navigator.of(context);
                    final count = await McqVaultView.showImportMcqSheet(
                      context,
                      defaultFolderId: _folderId,
                    );
                    if (count != null && count > 0 && mounted) {
                      nav.pop(true);
                    }
                  },
                  icon: Icon(LucideIcons.upload, size: 13, color: c.sky),
                  label: Text(
                    'Import JSON',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: c.sky,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _partCtrl,
                  decoration: const InputDecoration(labelText: 'Part / Set'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _subjectCtrl,
                  decoration: const InputDecoration(labelText: 'Subject'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (folders.isNotEmpty) ...[
            DropdownButtonFormField<String?>(
              value: folders.any((f) => f.id == _folderId) ? _folderId : null,
              decoration: const InputDecoration(labelText: 'Folder (optional)'),
              dropdownColor: c.bgSecondary,
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('No folder (General Vault)'),
                ),
                for (final f in folders)
                  DropdownMenuItem<String?>(
                    value: f.id,
                    child: Text(f.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _folderId = v),
            ),
            const SizedBox(height: 10),
          ],
          BoardSegmentedControl<String>(
            value: _difficulty,
            height: 36,
            items: const [
              (value: 'easy', label: 'Easy', icon: null, activeColor: null),
              (value: 'medium', label: 'Medium', icon: null, activeColor: null),
              (value: 'hard', label: 'Hard', icon: null, activeColor: null),
            ],
            onChanged: (v) => setState(() => _difficulty = v),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _tagsCtrl,
            decoration: const InputDecoration(
              labelText: 'Tags (comma-separated)',
              hintText: 'exam, chapter-1, high-yield',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _questionCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Question',
              hintText: 'Enter MCQ question...',
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < 4; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                children: [
                  Radio<int>(
                    value: i,
                    groupValue: _correctIdx,
                    activeColor: c.emerald,
                    onChanged: (v) => setState(() => _correctIdx = v ?? 0),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _optCtrls[i],
                      decoration: InputDecoration(
                        labelText: 'Option ${String.fromCharCode(65 + i)}${i < 2 ? '' : ' (optional)'}',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          TextField(
            controller: _expCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Explanation (optional)',
            ),
          ),
          const SizedBox(height: 6),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Mark as Important', style: TextStyle(fontSize: 13)),
            value: _isImportant,
            activeColor: c.amber,
            onChanged: (v) => setState(() => _isImportant = v),
          ),
        ],
      ),
    );
  }
}

