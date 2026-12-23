part of '../quick_add_task_sheet.dart';

class _ImageAttachmentDialog extends StatefulWidget {
  const _ImageAttachmentDialog({
    required this.c,
    required this.initialUrl,
    required this.initialCaption,
    required this.onUploadBytes,
    required this.onRemove,
    required this.onAttach,
  });

  final FinanceColors c;
  final String? initialUrl;
  final String? initialCaption;
  final Future<String> Function(
    Uint8List bytes,
    String filename,
    String mimeType,
  ) onUploadBytes;
  final VoidCallback onRemove;
  final void Function(String url, String? caption) onAttach;

  @override
  State<_ImageAttachmentDialog> createState() => _ImageAttachmentDialogState();
}

class _ImageAttachmentDialogState extends State<_ImageAttachmentDialog> {
  late final TextEditingController _urlController;
  late final TextEditingController _captionController;
  final ImagePicker _picker = ImagePicker();
  bool _uploading = false;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.initialUrl ?? '');
    _captionController =
        TextEditingController(text: widget.initialCaption ?? '');
  }

  @override
  void dispose() {
    _urlController.dispose();
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUpload(ImageSource source) async {
    setState(() {
      _validationError = null;
      _uploading = true;
    });

    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null) {
        if (mounted) setState(() => _uploading = false);
        return;
      }

      final bytes = await picked.readAsBytes();
      final name = picked.name.isNotEmpty ? picked.name : 'photo.jpg';
      final lower = name.toLowerCase();
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';

      final url = await widget.onUploadBytes(bytes, name, mime);
      if (!mounted) return;
      _urlController.text = url;
      setState(() => _uploading = false);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _validationError = formatPlannerErrorMessage(
          err,
          fallback: 'Could not upload image.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return AlertDialog(
      backgroundColor: c.bgPrimary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.glassCardBorder),
      ),
      title: Text(
        'Attach Image',
        style: FinanceTypography.display(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: c.textPrimary,
        ),
      ),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Gallery & Camera Upload Buttons
              Row(
                children: [
                  Expanded(
                    child: BoardButton(
                      label: _uploading ? 'Uploading...' : 'Gallery',
                      leadingIcon: LucideIcons.image,
                      variant: 'secondary',
                      height: 40,
                      onPressed: _uploading
                          ? null
                          : () => _pickAndUpload(ImageSource.gallery),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: BoardButton(
                      label: 'Camera',
                      leadingIcon: LucideIcons.camera,
                      variant: 'secondary',
                      height: 40,
                      onPressed: _uploading
                          ? null
                          : () => _pickAndUpload(ImageSource.camera),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _urlController,
                keyboardType: TextInputType.url,
                style: TextStyle(fontSize: 14, color: c.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Image URL (https://...)',
                  labelStyle: TextStyle(color: c.textSecondary),
                  errorText: _validationError,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _captionController,
                style: TextStyle(fontSize: 14, color: c.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Caption (optional)',
                  labelStyle: TextStyle(color: c.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.initialUrl != null)
          TextButton(
            onPressed: () {
              widget.onRemove();
              Navigator.of(context).pop();
            },
            child: Text(
              'Remove',
              style: TextStyle(color: c.rose),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
        ),
        FilledButton(
          onPressed: _uploading
              ? null
              : () {
                  final raw = _urlController.text.trim();
                  final uri = Uri.tryParse(raw);
                  final isValid = uri != null &&
                      (uri.scheme == 'https' || uri.scheme == 'http') &&
                      uri.host.isNotEmpty;
                  if (!isValid) {
                    setState(() {
                      _validationError =
                          'Enter a valid http:// or https:// image URL.';
                    });
                    return;
                  }
                  final caption = _captionController.text.trim();
                  widget.onAttach(
                    uri.toString(),
                    caption.isEmpty ? null : caption,
                  );
                  Navigator.of(context).pop();
                },
          style: FilledButton.styleFrom(
            backgroundColor: c.accent,
            foregroundColor: Colors.white,
          ),
          child: const Text('Attach'),
        ),
      ],
    );
  }
}

