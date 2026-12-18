import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/mind_enums.dart';
import '../models/note_folder.dart';
import '../models/note_item.dart';
import '../providers/mind_providers.dart';
import 'study_canvas_screen.dart';

/// Google Keep-inspired Quick Note & Checklist Editor styled in LifeSolver's
/// Finance Design System, with voice dictation, image upload, tags, color
/// accents, SM-2 flashcard creation, and one-tap upgrade to Saber Study Canvas.
class KeepNoteEditorScreen extends ConsumerStatefulWidget {
  const KeepNoteEditorScreen({super.key, required this.initialNote});

  final NoteItem initialNote;

  @override
  ConsumerState<KeepNoteEditorScreen> createState() =>
      _KeepNoteEditorScreenState();
}

class _KeepNoteEditorScreenState extends ConsumerState<KeepNoteEditorScreen> {
  static final _imageMdRegex = RegExp(r'!\[([^\]]*)\]\(([^)]+)\)');

  late NoteItem _note;
  late TextEditingController _titleCtrl;
  late TextEditingController _contentCtrl;
  late TextEditingController _subjectCtrl;
  final TextEditingController _newCheckItemCtrl = TextEditingController();
  final TextEditingController _newTagCtrl = TextEditingController();

  final SpeechToText _speech = SpeechToText();
  final ImagePicker _imagePicker = ImagePicker();

  late List<ChecklistItem> _checklist;
  late List<String> _tags;
  late NoteType _noteType;
  late MindNoteColor _color;
  late bool _isPinned;
  late bool _isFavorite;
  late bool _isArchived;
  String? _folderId;

  bool _isListeningVoice = false;
  bool _isUploadingImage = false;
  bool _isSaving = false;
  bool _isDirty = false;
  Timer? _autoSaveTimer;
  String _voicePrefix = '';

  @override
  void initState() {
    super.initState();
    _note = widget.initialNote;
    _titleCtrl = TextEditingController(text: _note.title)
      ..addListener(_markDirty);
    _contentCtrl = TextEditingController(text: _note.content)
      ..addListener(_markDirty);
    _subjectCtrl = TextEditingController(text: _note.studySubject ?? '')
      ..addListener(_markDirty);
    _checklist = List.of(_note.checklist);
    _tags = List.of(_note.tags);
    _noteType = _note.noteType;
    _color = _note.color;
    _isPinned = _note.isPinned;
    _isFavorite = _note.isFavorite;
    _isArchived = _note.isArchived;
    _folderId = _note.folderId;
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _speech.stop();
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _subjectCtrl.dispose();
    _newCheckItemCtrl.dispose();
    _newTagCtrl.dispose();
    super.dispose();
  }

  void _markDirty() {
    _isDirty = true;
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) _save(silent: true);
    });
  }

  Future<void> _save({bool silent = false}) async {
    if (_isSaving) return;
    _autoSaveTimer?.cancel();
    setState(() => _isSaving = true);
    try {
      final updated = await ref.read(mindNotesProvider.notifier).updateNote(
            _note.id,
            title: _titleCtrl.text.trim().isEmpty
                ? 'Untitled Note'
                : _titleCtrl.text.trim(),
            content: _contentCtrl.text,
            noteType: _noteType,
            folderId: _folderId,
            clearFolder: _folderId == null,
            checklist: _checklist,
            studySubject: _subjectCtrl.text.trim(),
            tags: _tags,
            color: _color,
            isPinned: _isPinned,
            isFavorite: _isFavorite,
            isArchived: _isArchived,
            refreshList: !silent,
          );
      _note = updated;
      _isDirty = false;
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _toggleVoice() async {
    if (_isListeningVoice) {
      await _speech.stop();
      if (mounted) setState(() => _isListeningVoice = false);
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListeningVoice = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListeningVoice = false);
        },
      );
      if (!ok || !mounted) return;
      _voicePrefix = _contentCtrl.text.trim();
      setState(() => _isListeningVoice = true);
      await _speech.listen(
        listenOptions: SpeechListenOptions(listenMode: ListenMode.dictation),
        onResult: (res) {
          if (!mounted) return;
          final words = res.recognizedWords.trim();
          if (words.isEmpty) return;
          _contentCtrl.text =
              _voicePrefix.isEmpty ? words : '$_voicePrefix\n$words';
          if (res.finalResult) {
            setState(() => _isListeningVoice = false);
          }
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListeningVoice = false);
    }
  }

  Future<void> _attachImage() async {
    if (_isUploadingImage) return;
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 84,
        maxWidth: 1400,
      );
      if (picked == null || !mounted) return;
      setState(() => _isUploadingImage = true);
      final bytes = await picked.readAsBytes();
      String url;
      try {
        url = await ref.read(mindApiServiceProvider).uploadImage(
              bytes: bytes,
              filename: picked.name.isNotEmpty ? picked.name : 'note_image.jpg',
            );
      } catch (_) {
        url = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      }
      if (!mounted) return;
      final cur = _contentCtrl.text.trim();
      _contentCtrl.text = cur.isEmpty ? '![image]($url)' : '$cur\n![image]($url)';
      setState(() => _isUploadingImage = false);
      _markDirty();
    } catch (_) {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  void _addChecklistItem() {
    final text = _newCheckItemCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _noteType = NoteType.checklist;
      _checklist.add(
        ChecklistItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          text: text,
        ),
      );
      _newCheckItemCtrl.clear();
    });
    _markDirty();
  }

  void _addTag() {
    final raw = _newTagCtrl.text.trim().replaceFirst('#', '');
    if (raw.isEmpty || _tags.contains(raw)) {
      _newTagCtrl.clear();
      return;
    }
    setState(() {
      _tags.add(raw);
      _newTagCtrl.clear();
    });
    _markDirty();
  }

  Future<void> _createFlashcardFromNote() async {
    final c = FinanceColors.of(context);
    final frontCtrl = TextEditingController(text: _titleCtrl.text.trim());
    final backCtrl = TextEditingController(text: _contentCtrl.text.trim());
    final deckCtrl = TextEditingController(
      text: _subjectCtrl.text.trim().isNotEmpty
          ? _subjectCtrl.text.trim()
          : 'General',
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: c.bgPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Create SM-2 Flashcard',
          style: FinanceTypography.display(fontSize: 16, color: c.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: deckCtrl,
              decoration: const InputDecoration(labelText: 'Deck'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: frontCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Question / Front'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: backCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Answer / Back'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: const Text('Save Card'),
          ),
        ],
      ),
    );

    final front = frontCtrl.text.trim();
    final back = backCtrl.text.trim();
    final deck = deckCtrl.text.trim().isEmpty ? 'General' : deckCtrl.text.trim();
    frontCtrl.dispose();
    backCtrl.dispose();
    deckCtrl.dispose();

    if (ok != true || front.isEmpty || back.isEmpty) return;

    await ref.read(mindFlashcardsProvider.notifier).createCard(
          front: front,
          back: back,
          deckName: deck,
          noteId: _note.id,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Flashcard saved to "$deck"')),
    );
  }

  Future<void> _openInStudyCanvas() async {
    await _save(silent: true);
    if (!mounted) return;
    final upgraded = await ref.read(mindNotesProvider.notifier).updateNote(
          _note.id,
          noteType: NoteType.studyCanvas,
          paperPattern: _note.paperPattern == PaperPattern.none
              ? PaperPattern.cornell
              : _note.paperPattern,
        );
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => StudyCanvasScreen(initialNote: upgraded),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(financeThemeModeProvider);
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final effectiveBrightness = switch (themeMode) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => platformBrightness,
    };
    final financeTheme = FinanceTheme.build(effectiveBrightness);
    final c = financeTheme.extension<FinanceColors>()!;
    final folders = ref.watch(mindFoldersProvider).valueOrNull ?? const <NoteFolder>[];

    final accent = _color.accentFor(c.isDark) ?? c.accent;
    final imageUrls = _imageMdRegex
        .allMatches(_contentCtrl.text)
        .map((m) => (m.group(2) ?? '').trim())
        .where((u) => u.isNotEmpty)
        .toList();

    return Theme(
      data: financeTheme,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          if (_isDirty) await _save();
          if (context.mounted) Navigator.of(context).pop(_note);
        },
        child: Scaffold(
          backgroundColor: c.canvasBg,
          body: SafeArea(
            child: Column(
              children: [
                // ── Top Bar ──────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                  child: FinanceGlassPill(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(LucideIcons.arrowLeft, size: 18, color: c.textPrimary),
                          onPressed: () async {
                            if (_isDirty) await _save();
                            if (context.mounted) Navigator.of(context).pop(_note);
                          },
                        ),
                        const Spacer(),
                        if (_isSaving)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Text(
                              'Saving...',
                              style: TextStyle(fontSize: 11, color: c.cyan),
                            ),
                          ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: _isPinned ? 'Unpin' : 'Pin note',
                          icon: Icon(
                            LucideIcons.pin,
                            size: 17,
                            color: _isPinned ? accent : c.textSecondary,
                          ),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            setState(() => _isPinned = !_isPinned);
                            _markDirty();
                          },
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: _isFavorite ? 'Remove favorite' : 'Favorite',
                          icon: Icon(
                            LucideIcons.star,
                            size: 17,
                            color: _isFavorite ? c.amber : c.textSecondary,
                          ),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            setState(() => _isFavorite = !_isFavorite);
                            _markDirty();
                          },
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: _isArchived ? 'Unarchive' : 'Archive',
                          icon: Icon(
                            LucideIcons.archive,
                            size: 17,
                            color: _isArchived ? c.cyan : c.textSecondary,
                          ),
                          onPressed: () {
                            setState(() => _isArchived = !_isArchived);
                            _markDirty();
                          },
                        ),
                        TdPressable(
                          onTap: _openInStudyCanvas,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: c.accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(LucideIcons.penTool, size: 13, color: c.accent),
                                const SizedBox(width: 5),
                                Text(
                                  'Study Canvas',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Editor Body ──────────────────────────────────────
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Subject & Folder Row
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _subjectCtrl,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: accent,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Subject / Course (optional)',
                                  isDense: true,
                                  filled: true,
                                  fillColor: c.bgSecondary,
                                  prefixIcon: Icon(
                                    LucideIcons.bookOpen,
                                    size: 14,
                                    color: accent,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: c.borderButton),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            DropdownButtonHideUnderline(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: c.bgSecondary,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: c.borderButton),
                                ),
                                child: DropdownButton<String?>(
                                  value: folders.any((f) => f.id == _folderId)
                                      ? _folderId
                                      : null,
                                  hint: Text(
                                    'Folder',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.textTertiary,
                                    ),
                                  ),
                                  dropdownColor: c.bgPrimary,
                                  items: [
                                    DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text(
                                        'No folder',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: c.textSecondary,
                                        ),
                                      ),
                                    ),
                                    for (final f in folders)
                                      DropdownMenuItem<String?>(
                                        value: f.id,
                                        child: Text(
                                          f.name,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: c.textPrimary,
                                          ),
                                        ),
                                      ),
                                  ],
                                  onChanged: (val) {
                                    setState(() => _folderId = val);
                                    _markDirty();
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Title
                        TextField(
                          controller: _titleCtrl,
                          textCapitalization: TextCapitalization.sentences,
                          style: FinanceTypography.display(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Title',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                            hintStyle: TextStyle(color: c.textTertiary),
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Inline images preview if markdown images exist
                        if (imageUrls.isNotEmpty) ...[
                          SizedBox(
                            height: 130,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: imageUrls.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 8),
                              itemBuilder: (_, i) {
                                final src = imageUrls[i];
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: src.startsWith('data:image/')
                                      ? Image.memory(
                                          base64Decode(
                                            src.substring(src.indexOf('base64,') + 7),
                                          ),
                                          height: 130,
                                          fit: BoxFit.cover,
                                        )
                                      : Image.network(
                                          src,
                                          height: 130,
                                          fit: BoxFit.cover,
                                        ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Checklist items (Google Keep style)
                        if (_noteType == NoteType.checklist ||
                            _checklist.isNotEmpty) ...[
                          FinanceGlassCard(
                            borderRadius: 16,
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                for (int i = 0; i < _checklist.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Row(
                                      children: [
                                        Checkbox(
                                          value: _checklist[i].checked,
                                          activeColor: accent,
                                          onChanged: (v) {
                                            setState(() {
                                              _checklist[i] = _checklist[i]
                                                  .copyWith(checked: v ?? false);
                                            });
                                            _markDirty();
                                          },
                                        ),
                                        Expanded(
                                          child: Text(
                                            _checklist[i].text,
                                            style: TextStyle(
                                              fontSize: 14,
                                              decoration: _checklist[i].checked
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              color: _checklist[i].checked
                                                  ? c.textTertiary
                                                  : c.textPrimary,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          icon: Icon(
                                            LucideIcons.x,
                                            size: 14,
                                            color: c.textTertiary,
                                          ),
                                          onPressed: () {
                                            setState(() => _checklist.removeAt(i));
                                            _markDirty();
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                Row(
                                  children: [
                                    Icon(
                                      LucideIcons.plus,
                                      size: 16,
                                      color: accent,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextField(
                                        controller: _newCheckItemCtrl,
                                        onSubmitted: (_) => _addChecklistItem(),
                                        decoration: const InputDecoration(
                                          hintText: 'Add list item...',
                                          filled: false,
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _addChecklistItem,
                                      child: const Text('Add'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Note Content
                        TextField(
                          controller: _contentCtrl,
                          maxLines: null,
                          minLines: 8,
                          keyboardType: TextInputType.multiline,
                          style: FinanceTypography.body(
                            fontSize: 15,
                            color: c.textPrimary,
                            height: 1.55,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Write notes, formulas, or ideas...',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                            hintStyle: TextStyle(color: c.textTertiary),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Tags
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (final tag in _tags)
                              Chip(
                                label: Text('#$tag', style: const TextStyle(fontSize: 12)),
                                onDeleted: () {
                                  setState(() => _tags.remove(tag));
                                  _markDirty();
                                },
                              ),
                            SizedBox(
                              width: 120,
                              child: TextField(
                                controller: _newTagCtrl,
                                onSubmitted: (_) => _addTag(),
                                style: const TextStyle(fontSize: 12),
                                decoration: const InputDecoration(
                                  hintText: '+ #tag',
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Bottom Keep Action Toolbar ───────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                  child: FinanceGlassPill(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Checklist mode',
                            icon: Icon(
                              LucideIcons.listChecks,
                              size: 18,
                              color: _noteType == NoteType.checklist
                                  ? accent
                                  : c.textSecondary,
                            ),
                            onPressed: () {
                              setState(() {
                                _noteType = _noteType == NoteType.checklist
                                    ? NoteType.note
                                    : NoteType.checklist;
                              });
                              _markDirty();
                            },
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Voice dictation',
                            icon: Icon(
                              _isListeningVoice
                                  ? LucideIcons.micOff
                                  : LucideIcons.mic,
                              size: 18,
                              color:
                                  _isListeningVoice ? c.rose : c.textSecondary,
                            ),
                            onPressed: _toggleVoice,
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Attach image',
                            icon: Icon(
                              LucideIcons.image,
                              size: 18,
                              color: c.textSecondary,
                            ),
                            onPressed: _attachImage,
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Make Flashcard',
                            icon: Icon(
                              LucideIcons.sparkles,
                              size: 18,
                              color: c.amber,
                            ),
                            onPressed: _createFlashcardFromNote,
                          ),
                          const SizedBox(width: 6),
                          Container(width: 1, height: 20, color: c.separator),
                          const SizedBox(width: 8),
                          for (final nc in MindNoteColor.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: GestureDetector(
                                onTap: () {
                                  setState(() => _color = nc);
                                  _markDirty();
                                },
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: nc.accentFor(c.isDark) ?? c.bgTertiary,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: _color == nc
                                          ? c.textPrimary
                                          : c.borderButton,
                                      width: _color == nc ? 2 : 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
