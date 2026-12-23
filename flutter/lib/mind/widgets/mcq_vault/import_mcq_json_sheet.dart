part of '../mcq_vault_view.dart';

class _ImportMcqJsonSheet extends ConsumerStatefulWidget {
  const _ImportMcqJsonSheet({this.defaultFolderId});

  final String? defaultFolderId;

  @override
  ConsumerState<_ImportMcqJsonSheet> createState() => _ImportMcqJsonSheetState();
}

class _ImportMcqJsonSheetState extends ConsumerState<_ImportMcqJsonSheet> {
  final _jsonCtrl = TextEditingController();
  String? _folderId;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _folderId = widget.defaultFolderId;
  }

  @override
  void dispose() {
    _jsonCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickJsonFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json', 'txt'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      String content = '';
      if (file.bytes != null) {
        content = utf8.decode(file.bytes!, allowMalformed: true);
      } else if (file.path != null) {
        content = await File(file.path!).readAsString();
      }
      if (content.trim().isNotEmpty && mounted) {
        setState(() => _jsonCtrl.text = content.trim());
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not read JSON file: $e')),
        );
      }
    }
  }

  Future<void> _import() async {
    final raw = _jsonCtrl.text.trim();
    if (raw.isEmpty) return;
    setState(() => _importing = true);
    try {
      dynamic decoded = jsonDecode(raw);
      if (decoded is List) {
        decoded = <String, dynamic>{
          if (_folderId != null) 'folderId': _folderId,
          'mcqs': decoded,
        };
      } else if (decoded is Map && _folderId != null && decoded['folderId'] == null) {
        decoded = <String, dynamic>{
          ...Map<String, dynamic>.from(decoded),
          'folderId': _folderId,
        };
      }
      final imported = await ref.read(mindMcqsProvider.notifier).importMcqsJson(decoded);
      if (mounted) Navigator.of(context).pop(imported.length);
    } catch (e) {
      if (mounted) {
        setState(() => _importing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid JSON or import failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final folders = ref.watch(mindFoldersProvider).valueOrNull ?? const <NoteFolder>[];

    return FinanceModalSheet(
      title: 'Import MCQs JSON',
      titleLeading: Icon(LucideIcons.fileJson, size: 18, color: c.sky),
      footer: Row(
        children: [
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Cancel',
              isPrimary: false,
              onPressed: () => Navigator.of(context).pop(0),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ObsidianInteractiveButton(
              label: _importing ? 'Importing...' : 'Import',
              icon: LucideIcons.upload,
              onPressed: _importing ? () {} : _import,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: _importing ? null : _pickJsonFile,
            icon: Icon(LucideIcons.folderOpen, size: 16, color: c.sky),
            label: Text(
              'Pick .json File from Device',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: c.sky,
              ),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 11),
              side: BorderSide(color: c.sky.withValues(alpha: 0.45)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (folders.isNotEmpty) ...[
            DropdownButtonFormField<String?>(
              value: folders.any((f) => f.id == _folderId) ? _folderId : null,
              decoration: const InputDecoration(labelText: 'Attach to Folder (optional)'),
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
          TextField(
            controller: _jsonCtrl,
            maxLines: 9,
            style: FinanceTypography.mono(fontSize: 11.5, color: c.textPrimary),
            decoration: const InputDecoration(
              labelText: 'Paste MCQ JSON',
              hintText: '{"partName":"Part 1","mcqs":[{"question":"...","options":["A","B"],"correctIndex":0}]}',
            ),
          ),
        ],
      ),
    );
  }
}

