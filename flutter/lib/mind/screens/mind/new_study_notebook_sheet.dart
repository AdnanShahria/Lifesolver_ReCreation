part of '../mind_screen.dart';

class _CreateOptionTile extends StatelessWidget {
  const _CreateOptionTile({
    required this.c,
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final FinanceColors c;
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TdPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.bgSecondary,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.borderButton),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.3)),
              ),
              child: Icon(icon, size: 20, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: FinanceTypography.display(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(LucideIcons.chevronRight, size: 16, color: c.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _NewStudyNotebookSheet extends StatefulWidget {
  const _NewStudyNotebookSheet({this.initialSubject});

  final String? initialSubject;

  @override
  State<_NewStudyNotebookSheet> createState() => _NewStudyNotebookSheetState();
}

class _NewStudyNotebookSheetState extends State<_NewStudyNotebookSheet> {
  static const List<String> _presetSubjects = [
    'Mathematics',
    'Physics',
    'CS & AI',
    'Chemistry',
    'Biology',
    'Exam Prep',
    'General',
  ];

  final _titleCtrl = TextEditingController();
  final _customSubjectCtrl = TextEditingController();
  String? _selectedPreset = 'Mathematics';
  bool _useCustomSubject = false;
  PaperPattern _selectedPattern = PaperPattern.cornell;

  @override
  void initState() {
    super.initState();
    final initSub = widget.initialSubject?.trim();
    if (initSub != null && initSub.isNotEmpty) {
      if (_presetSubjects.contains(initSub)) {
        _selectedPreset = initSub;
      } else {
        _useCustomSubject = true;
        _customSubjectCtrl.text = initSub;
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _customSubjectCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FinanceModalSheet(
      title: 'New Study Notebook',
      titleLeading: Icon(LucideIcons.penTool, size: 18, color: c.accent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _titleCtrl,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Notebook title (e.g. Calculus Ch. 4)',
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'STUDY SUBJECT',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: c.textTertiary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final s in _presetSubjects)
                TdPressable(
                  onTap: () => setState(() {
                    _useCustomSubject = false;
                    _selectedPreset = _selectedPreset == s ? null : s;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: (!_useCustomSubject && _selectedPreset == s)
                          ? c.skySoft
                          : c.bgSecondary,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: (!_useCustomSubject && _selectedPreset == s)
                            ? c.cyan
                            : c.borderButton,
                      ),
                    ),
                    child: Text(
                      s,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: (!_useCustomSubject && _selectedPreset == s)
                            ? c.cyan
                            : c.textSecondary,
                      ),
                    ),
                  ),
                ),
              TdPressable(
                onTap: () => setState(() => _useCustomSubject = !_useCustomSubject),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _useCustomSubject ? c.accentSoft : c.bgSecondary,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _useCustomSubject ? c.accent : c.borderButton,
                    ),
                  ),
                  child: Text(
                    '+ Custom',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _useCustomSubject ? c.accent : c.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_useCustomSubject) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _customSubjectCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Enter custom subject (e.g. MPH 101)',
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            'PAPER TEMPLATE',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: c.textTertiary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: PaperPattern.values.map((pattern) {
              final active = _selectedPattern == pattern;
              return TdPressable(
                onTap: () => setState(() => _selectedPattern = pattern),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: active ? c.accentSoft : c.bgSecondary,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: active ? c.accent : c.borderButton,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        pattern.icon,
                        size: 13,
                        color: active ? c.accent : c.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        pattern.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: active ? c.accent : c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                final subject = _useCustomSubject
                    ? _customSubjectCtrl.text.trim()
                    : (_selectedPreset ?? '');
                Navigator.of(context).pop((
                  title: _titleCtrl.text.trim(),
                  subject: subject.isEmpty ? null : subject,
                  pattern: _selectedPattern,
                ));
              },
              icon: const Icon(LucideIcons.sparkles, size: 16),
              label: const Text('Open Study Canvas'),
            ),
          ),
        ],
      ),
    );
  }
}

