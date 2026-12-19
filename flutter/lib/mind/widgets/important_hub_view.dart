import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../canvas/study_canvas_thumbnail.dart';
import '../models/mcq_item.dart';
import '../models/mind_enums.dart';
import '../models/note_item.dart';
import '../providers/mind_providers.dart';
import '../screens/keep_note_editor_screen.dart';
import '../screens/study_canvas_screen.dart';
import 'mind_ui_library.dart';

/// Unified Important Hub aggregating important notes, marked Study Canvas cues
/// & AI summaries, important checklists, and flagged MCQs.
class ImportantHubView extends ConsumerStatefulWidget {
  const ImportantHubView({
    super.key,
    this.bottomClearance = 130,
    this.onOpenNote,
  });

  final double bottomClearance;
  final ValueChanged<NoteItem>? onOpenNote;

  @override
  ConsumerState<ImportantHubView> createState() => _ImportantHubViewState();
}

class _ImportantHubViewState extends ConsumerState<ImportantHubView> {
  static const String _catAll = 'all';
  static const String _catNotes = 'notes';
  static const String _catStudy = 'study';
  static const String _catChecklists = 'checklists';
  static const String _catMcqs = 'mcqs';

  String _activeCategory = _catAll;
  String? _openingNoteId;
  final Set<String> _revealedMcqIds = <String>{};
  final Map<String, int> _selectedMcqOption = <String, int>{};

  Future<void> _openNote(NoteItem note) async {
    if (_openingNoteId != null) return;
    HapticFeedback.selectionClick();
    if (widget.onOpenNote != null) {
      setState(() => _openingNoteId = note.id);
      try {
        widget.onOpenNote!(note);
      } finally {
        if (mounted) {
          Future.delayed(const Duration(milliseconds: 280), () {
            if (mounted && _openingNoteId == note.id) {
              setState(() => _openingNoteId = null);
            }
          });
        }
      }
      return;
    }

    NoteItem resolved = note;
    if (note.isStudyCanvas && note.canvasData?['deferred'] == true) {
      setState(() => _openingNoteId = note.id);
      try {
        resolved = await ref.read(mindApiServiceProvider).getNote(note.id);
      } catch (_) {
        resolved = note;
      } finally {
        if (mounted) setState(() => _openingNoteId = null);
      }
    }
    if (!mounted) return;
    ref.read(mindNotesProvider.notifier).recordNoteOpened(resolved);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => resolved.isStudyCanvas
            ? StudyCanvasScreen(initialNote: resolved)
            : KeepNoteEditorScreen(initialNote: resolved),
      ),
    );
  }

  Future<void> _unflagNote(NoteItem note) async {
    HapticFeedback.selectionClick();
    await ref.read(mindNotesProvider.notifier).updateNote(
          note.id,
          isImportant: false,
        );
  }

  Future<void> _unflagMcq(McqItem mcq) async {
    HapticFeedback.selectionClick();
    await ref.read(mindMcqsProvider.notifier).toggleImportant(mcq);
  }

  Future<void> _attemptMcqOption(McqItem mcq, int idx) async {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedMcqOption[mcq.id] = idx;
      _revealedMcqIds.add(mcq.id);
    });
    try {
      await ref.read(mindMcqsProvider.notifier).attemptMcq(mcq.id, idx);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final notesAsync = ref.watch(mindNotesProvider);
    final mcqsAsync = ref.watch(mindMcqsProvider);
    final selectedSubject = ref.watch(mindSelectedSubjectProvider);
    final smartInvert = ref.watch(mindSmartInvertProvider);

    final isLoading = notesAsync.isLoading && !notesAsync.hasValue;
    if (isLoading) {
      return Center(
        child: CircularProgressIndicator(strokeWidth: 2.2, color: c.accent),
      );
    }

    final allNotes = notesAsync.valueOrNull?.notes ?? const <NoteItem>[];
    final allMcqs = mcqsAsync.valueOrNull?.mcqs ?? const <McqItem>[];

    bool matchesSubject(String? subject) {
      if (selectedSubject == null || selectedSubject.trim().isEmpty) return true;
      return (subject ?? '').trim().toLowerCase() ==
          selectedSubject.trim().toLowerCase();
    }

    final activeNotes =
        allNotes.where((n) => !n.isTrashed && !n.isArchived).toList();

    final importantNotes = activeNotes
        .where(
          (n) =>
              n.noteType == NoteType.note &&
              n.isImportant &&
              matchesSubject(n.studySubject),
        )
        .toList();

    final studyMarks = activeNotes
        .where(
          (n) =>
              n.noteType == NoteType.studyCanvas &&
              (n.isImportant ||
                  (n.markedSnippet?.trim().isNotEmpty ?? false) ||
                  (n.aiSummary?.trim().isNotEmpty ?? false)) &&
              matchesSubject(n.studySubject),
        )
        .toList();

    final importantChecklists = activeNotes
        .where(
          (n) =>
              n.noteType == NoteType.checklist &&
              n.isImportant &&
              matchesSubject(n.studySubject),
        )
        .toList();

    final flaggedMcqs = allMcqs
        .where((m) => m.isImportant && matchesSubject(m.subject))
        .toList();

    final totalCount = importantNotes.length +
        studyMarks.length +
        importantChecklists.length +
        flaggedMcqs.length;

    final tabs = <BoardPillTabItem>[
      BoardPillTabItem(
        id: _catAll,
        label: 'All',
        icon: LucideIcons.sparkles,
        badge: totalCount,
        activeColor: c.amber,
      ),
      BoardPillTabItem(
        id: _catNotes,
        label: 'Notes',
        icon: LucideIcons.stickyNote,
        badge: importantNotes.length,
        activeColor: c.sky,
      ),
      BoardPillTabItem(
        id: _catStudy,
        label: 'Study Marks',
        icon: LucideIcons.penTool,
        badge: studyMarks.length,
        activeColor: c.accent,
      ),
      BoardPillTabItem(
        id: _catChecklists,
        label: 'Checklists',
        icon: LucideIcons.listChecks,
        badge: importantChecklists.length,
        activeColor: c.emerald,
      ),
      BoardPillTabItem(
        id: _catMcqs,
        label: 'MCQs',
        icon: LucideIcons.circleCheckBig,
        badge: flaggedMcqs.length,
        activeColor: c.amber,
      ),
    ];

    final tiles = <Widget>[
      if (_activeCategory == _catAll || _activeCategory == _catStudy)
        for (final note in studyMarks)
          _buildStudyMarkTile(c, note, smartInvert),
      if (_activeCategory == _catAll || _activeCategory == _catNotes)
        for (final note in importantNotes) _buildNoteTile(c, note),
      if (_activeCategory == _catAll || _activeCategory == _catChecklists)
        for (final note in importantChecklists) _buildChecklistTile(c, note),
      if (_activeCategory == _catAll || _activeCategory == _catMcqs)
        for (final mcq in flaggedMcqs) _buildMcqTile(c, mcq),
    ];

    return RefreshIndicator(
      color: c.accent,
      backgroundColor: c.bgSecondary,
      onRefresh: () async {
        await Future.wait([
          ref.read(mindNotesProvider.notifier).refresh(),
          ref.read(mindMcqsProvider.notifier).refresh(),
        ]);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final columns = w >= 840 ? 3 : (w >= 520 ? 2 : 1);

          return ListView(
            primary: false,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(14, 8, 14, widget.bottomClearance),
            children: [
              // Header banner + counters
              FinanceGlassCard(
                borderRadius: 18,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: c.amberSoft,
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: c.amber.withValues(alpha: 0.4)),
                      ),
                      child: Icon(
                        LucideIcons.bookmarkCheck,
                        size: 19,
                        color: c.amber,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Important Study Hub',
                            style: FinanceTypography.display(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                          Text(
                            'High-yield snippets, AI summaries, checklists & flagged MCQs',
                            style: TextStyle(
                              fontSize: 12,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ObsidianFlipCounter(
                      value: totalCount,
                      label: ' important',
                      color: c.amber,
                      style: FinanceTypography.mono(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: c.amber,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              if (selectedSubject != null &&
                  selectedSubject.trim().isNotEmpty) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: TdPressable(
                    onTap: () => ref
                        .read(mindSelectedSubjectProvider.notifier)
                        .state = null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.skySoft,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: c.sky.withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Subject filter: $selectedSubject',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: c.sky,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Icon(LucideIcons.x, size: 12, color: c.sky),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              BoardPillTabs(
                items: tabs,
                activeId: _activeCategory,
                onSelected: (id) => setState(() => _activeCategory = id),
              ),
              const SizedBox(height: 14),

              if (tiles.isEmpty)
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 740),
                    child: ObsidianSplitShowcaseCard(
                      eyebrow: 'HIGH-YIELD REVISION HUB',
                      title: totalCount == 0
                          ? 'Nothing Flagged as Important Yet'
                          : 'No Items in This Category',
                      subtitle: totalCount == 0
                          ? 'Mark important notes, save highlighted snippets or AI summaries from Study Canvas, or star tricky MCQs to gather them in one rapid-review grid.'
                          : 'Switch category tabs above or clear subject filters to review your other starred study material.',
                      accentColor: c.amber,
                      preview: _EmptyHubPreview(c: c),
                      actions: [
                        if (totalCount > 0)
                          ObsidianInteractiveButton(
                            label: 'Show All ($totalCount)',
                            icon: LucideIcons.layers,
                            accentColor: c.amber,
                            onPressed: () =>
                                setState(() => _activeCategory = _catAll),
                          ),
                      ],
                    ),
                  ),
                )
              else
                AceternityBentoGrid(
                  columns: columns,
                  spacing: 12,
                  children: tiles,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildNoteTile(FinanceColors c, NoteItem note) {
    final opening = _openingNoteId == note.id;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openNote(note),
      child: SpotlightCard(
        borderRadius: 18,
        padding: const EdgeInsets.all(14),
        spotlightColor: c.sky.withValues(alpha: 0.14),
        borderColor: c.sky.withValues(alpha: 0.35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tileHeader(
              c: c,
              badge: 'NOTE',
              badgeColor: c.sky,
              badgeSoft: c.skySoft,
              subject: note.studySubject,
              onUnflag: () => _unflagNote(note),
            ),
            const SizedBox(height: 10),
            Text(
              note.title.isEmpty ? 'Untitled Note' : note.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: FinanceTypography.display(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
            if (note.markedSnippet != null &&
                note.markedSnippet!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              _snippetBox(
                c,
                'MARKED SNIPPET',
                note.markedSnippet!.trim(),
                c.amber,
                c.amberSoft,
              ),
            ],
            if (note.aiSummary != null &&
                note.aiSummary!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              _snippetBox(
                c,
                'AI SUMMARY',
                note.aiSummary!.trim(),
                c.accent,
                c.accentSoft,
              ),
            ] else if (note.content.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                note.content.trim(),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: c.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 12),
            ObsidianInteractiveButton(
              label: opening ? 'Opening...' : 'Open Editor',
              icon: LucideIcons.arrowUpRight,
              accentColor: c.sky,
              isPrimary: false,
              compact: true,
              onPressed: () => _openNote(note),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudyMarkTile(
    FinanceColors c,
    NoteItem note,
    bool smartInvert,
  ) {
    final opening = _openingNoteId == note.id;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openNote(note),
      child: SpotlightCard(
        borderRadius: 18,
        padding: const EdgeInsets.all(14),
        spotlightColor: c.accent.withValues(alpha: 0.16),
        borderColor: c.accent.withValues(alpha: 0.38),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _tileHeader(
                  c: c,
                  badge: note.isPdf
                      ? 'PDF · ${note.pageCount}P'
                      : 'STUDY · ${note.pageCount}P',
                  badgeColor: note.isPdf ? c.rose : c.accent,
                  badgeSoft: note.isPdf ? c.roseSoft : c.accentSoft,
                  subject: note.studySubject,
                  onUnflag: note.isImportant ? () => _unflagNote(note) : null,
                ),
                const SizedBox(height: 10),
                StudyCanvasThumbnail(
                  document: note.parseStudyDocument(),
                  invert: smartInvert && c.isDark,
                  accentColor: c.accent,
                  height: 108,
                  noteId: note.id,
                  thumbnailUrl: note.canvasData?['thumbnailUrl']?.toString(),
                  isPdf: note.isPdf,
                  pageCount: note.pageCount,
                  title: note.title,
                ),
                const SizedBox(height: 10),
                Text(
                  note.title.isEmpty ? 'Untitled Study Notebook' : note.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FinanceTypography.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
                if (note.markedSnippet != null &&
                    note.markedSnippet!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _snippetBox(
                    c,
                    'MARKED CUE',
                    note.markedSnippet!.trim(),
                    c.amber,
                    c.amberSoft,
                  ),
                ],
                if (note.aiSummary != null &&
                    note.aiSummary!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _snippetBox(
                    c,
                    'AI STUDY SUMMARY',
                    note.aiSummary!.trim(),
                    c.accent,
                    c.accentSoft,
                  ),
                ],
                const SizedBox(height: 12),
                ObsidianInteractiveButton(
                  label: opening ? 'Loading...' : 'Open Study Canvas',
                  icon: LucideIcons.penTool,
                  accentColor: c.accent,
                  compact: true,
                  onPressed: () => _openNote(note),
                ),
              ],
            ),
            if (opening)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildChecklistTile(FinanceColors c, NoteItem note) {
    final total = note.checklist.length;
    final done = note.checklist.where((i) => i.checked).length;
    final progress = total == 0 ? 0.0 : done / total;
    final opening = _openingNoteId == note.id;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openNote(note),
      child: SpotlightCard(
        borderRadius: 18,
        padding: const EdgeInsets.all(14),
        spotlightColor: c.emerald.withValues(alpha: 0.14),
        borderColor: c.emerald.withValues(alpha: 0.35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tileHeader(
              c: c,
              badge: 'CHECKLIST',
              badgeColor: c.emerald,
              badgeSoft: c.emeraldSoft,
              subject: note.studySubject,
              onUnflag: () => _unflagNote(note),
            ),
            const SizedBox(height: 10),
            Text(
              note.title.isEmpty ? 'Study Checklist' : note.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: FinanceTypography.display(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            BoardMasteryMeter(
              label: 'Completion',
              progress: progress,
              trailingText: '$done/$total done',
              color: c.emerald,
            ),
            if (note.checklist.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final item in note.checklist.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(
                        item.checked
                            ? LucideIcons.checkSquare
                            : LucideIcons.square,
                        size: 13,
                        color: item.checked ? c.emerald : c.textTertiary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            decoration: item.checked
                                ? TextDecoration.lineThrough
                                : null,
                            color: item.checked
                                ? c.textTertiary
                                : c.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 10),
            ObsidianInteractiveButton(
              label: opening ? 'Opening...' : 'Open Checklist',
              icon: LucideIcons.listChecks,
              accentColor: c.emerald,
              isPrimary: false,
              compact: true,
              onPressed: () => _openNote(note),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMcqTile(FinanceColors c, McqItem mcq) {
    final revealed = _revealedMcqIds.contains(mcq.id);
    final selectedIdx = _selectedMcqOption[mcq.id];
    final safeIdx = mcq.options.isEmpty
        ? -1
        : mcq.correctIndex.clamp(0, mcq.options.length - 1);

    return SpotlightCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      spotlightColor: c.amber.withValues(alpha: 0.16),
      borderColor: c.amber.withValues(alpha: 0.42),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _tileHeader(
            c: c,
            badge: mcq.partName.toUpperCase(),
            badgeColor: c.amber,
            badgeSoft: c.amberSoft,
            subject: mcq.subject,
            onUnflag: () => _unflagMcq(mcq),
          ),
          const SizedBox(height: 10),
          Text(
            mcq.question,
            style: FinanceTypography.display(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          // Interactive A/B/C/D options
          for (var i = 0; i < mcq.options.length; i++)
            Builder(
              builder: (_) {
                final isCorrectOpt = i == safeIdx;
                final isSelected = selectedIdx == i;
                Color bg = c.bgSecondary.withValues(alpha: 0.65);
                Color border = c.borderButton;
                Color fg = c.textPrimary;
                if (revealed) {
                  if (isCorrectOpt) {
                    bg = c.emeraldSoft;
                    border = c.emerald.withValues(alpha: 0.55);
                    fg = c.emerald;
                  } else if (isSelected) {
                    bg = c.roseSoft;
                    border = c.rose.withValues(alpha: 0.55);
                    fg = c.rose;
                  }
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: GestureDetector(
                    onTap: () => _attemptMcqOption(mcq, i),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7.5,
                      ),
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          Text(
                            '${String.fromCharCode(65 + i)}.',
                            style: FinanceTypography.mono(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: fg,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              mcq.options[i],
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: (revealed && isCorrectOpt)
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: fg,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          if (revealed && mcq.explanation.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            _snippetBox(
              c,
              'EXPLANATION',
              mcq.explanation.trim(),
              c.emerald,
              c.emeraldSoft,
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              ObsidianInteractiveButton(
                label: revealed ? 'Hide Answer' : 'Reveal Answer',
                icon: revealed ? LucideIcons.eyeOff : LucideIcons.eye,
                accentColor: c.amber,
                isPrimary: !revealed,
                compact: true,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    if (revealed) {
                      _revealedMcqIds.remove(mcq.id);
                      _selectedMcqOption.remove(mcq.id);
                    } else {
                      _revealedMcqIds.add(mcq.id);
                    }
                  });
                },
              ),
              const Spacer(),
              if (mcq.attemptsCount > 0)
                Text(
                  '${mcq.correctCount}/${mcq.attemptsCount} hits',
                  style: FinanceTypography.mono(
                    fontSize: 10.5,
                    color: c.textTertiary,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tileHeader({
    required FinanceColors c,
    required String badge,
    required Color badgeColor,
    required Color badgeSoft,
    required String? subject,
    required VoidCallback? onUnflag,
  }) {
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: badgeColor,
                  ),
                ),
              ),
              if (subject != null && subject.trim().isNotEmpty) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    subject.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: c.textTertiary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (onUnflag != null) ...[
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onUnflag,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: c.borderButton),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.starOff, size: 11.5, color: c.amber),
                  const SizedBox(width: 3),
                  Text(
                    'Unflag',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _snippetBox(
    FinanceColors c,
    String label,
    String text,
    Color accent,
    Color soft,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: soft.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: accent,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            text,
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHubPreview extends StatelessWidget {
  const _EmptyHubPreview({required this.c});

  final FinanceColors c;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: c.cardSurfaceGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.amber.withValues(alpha: 0.38)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _chip('Notes', c.sky, c.skySoft),
              const SizedBox(width: 6),
              _chip('Study Marks', c.accent, c.accentSoft),
              const SizedBox(width: 6),
              _chip('MCQs', c.amber, c.amberSoft),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Your Starred Exam Material',
            style: FinanceTypography.display(fontSize: 13.5, color: c.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            'Pinned cues, AI summaries & high-yield questions collect here automatically.',
            style: TextStyle(fontSize: 11.5, color: c.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
