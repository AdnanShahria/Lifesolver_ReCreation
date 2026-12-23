part of '../study_canvas_screen.dart';

class _TextBoxEditResult {
  const _TextBoxEditResult({
    this.text = '',
    this.isBold = false,
    this.fontSize = 16,
    this.x = 60,
    this.y = 60,
    this.deleted = false,
  });

  final String text;
  final bool isBold;
  final double fontSize;
  final double x;
  final double y;
  final bool deleted;
}

class _TextBoxEditorSheet extends StatefulWidget {
  const _TextBoxEditorSheet({
    this.existing,
    this.initialX = 60,
    this.initialY = 60,
    this.pageWidth = 1000,
    this.pageHeight = 1414,
  });

  final StudyTextBox? existing;
  final double initialX;
  final double initialY;
  final double pageWidth;
  final double pageHeight;

  @override
  State<_TextBoxEditorSheet> createState() => _TextBoxEditorSheetState();
}

class _TextBoxEditorSheetState extends State<_TextBoxEditorSheet> {
  late final TextEditingController _ctrl;
  late bool _isBold;
  late double _fontSize;
  late double _posX;
  late double _posY;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.existing?.text ?? '');
    _isBold = widget.existing?.isBold ?? false;
    _fontSize = widget.existing?.fontSize ?? 16;
    _posX = (widget.existing?.x ?? widget.initialX).clamp(0.0, widget.pageWidth - 80);
    _posY = (widget.existing?.y ?? widget.initialY).clamp(0.0, widget.pageHeight - 40);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FinanceModalSheet(
      title: widget.existing == null ? 'Add Study Text Block' : 'Edit Text Block',
      titleLeading: Icon(LucideIcons.type, size: 18, color: c.accent),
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
                const _TextBoxEditResult(deleted: true),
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
              label: 'Save Block',
              icon: LucideIcons.check,
              onPressed: () => Navigator.of(context).pop(
                _TextBoxEditResult(
                  text: _ctrl.text.trim(),
                  isBold: _isBold,
                  fontSize: _fontSize,
                  x: _posX,
                  y: _posY,
                ),
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('THEOREM, DEFINITION, OR FORMULA'),
          TextField(
            controller: _ctrl,
            autofocus: true,
            maxLines: 5,
            minLines: 2,
            decoration: const InputDecoration(
              hintText: 'Write theorem, definition, or formula note...',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              BenchoLiquidToggle(
                value: _isBold,
                onChanged: (v) => setState(() => _isBold = v),
                label: 'Bold',
                icon: LucideIcons.bold,
                activeColor: c.accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Size ${_fontSize.round()}pt',
                      style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                    ),
                    Slider(
                      value: _fontSize,
                      min: 12,
                      max: 28,
                      divisions: 8,
                      activeColor: c.accent,
                      onChanged: (v) => setState(() => _fontSize = v),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // X/Y Axis Position Ratio Controls + live mini preview
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.bgSecondary,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.borderButton),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 62,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: c.accent.withValues(alpha: 0.5)),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        left: ((_posX / widget.pageWidth) * 34).clamp(0.0, 32.0),
                        top: ((_posY / widget.pageHeight) * 52).clamp(0.0, 50.0),
                        child: Container(
                          width: 10,
                          height: 6,
                          decoration: BoxDecoration(
                            color: c.accent,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'X Axis: ${((_posX / widget.pageWidth) * 100).round()}% · Y Axis: ${((_posY / widget.pageHeight) * 100).round()}%',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.accent),
                      ),
                      Slider(
                        value: _posX,
                        min: 0,
                        max: math.max(10.0, widget.pageWidth - 80),
                        activeColor: c.accent,
                        onChanged: (v) => setState(() => _posX = v),
                      ),
                      Slider(
                        value: _posY,
                        min: 0,
                        max: math.max(10.0, widget.pageHeight - 40),
                        activeColor: c.cyan,
                        onChanged: (v) => setState(() => _posY = v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

