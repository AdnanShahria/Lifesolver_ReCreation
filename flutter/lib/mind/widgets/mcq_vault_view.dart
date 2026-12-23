import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/mcq_item.dart';
import '../models/note_folder.dart';
import '../providers/mind_providers.dart';
import 'mind_ui_library.dart';
import 'multi_canvas_markers.dart';

/// Advanced Part-by-Part & Folder-linked MCQ Vault with Divisions
/// (All / Recently Revised / Most Important / Mistake Bank / Unattempted / Mastered),
/// Tag & Difficulty filters, Interactive Quiz/Drill Mode, AI Prompt Builder,
/// and JSON bulk import/export.
class McqVaultView extends ConsumerStatefulWidget {
  const McqVaultView({
    super.key,
    this.bottomClearance = 130,
    this.scopedFolderId,
    this.scopedFolderName,
  });

  final double bottomClearance;
  final String? scopedFolderId;
  final String? scopedFolderName;

  static Future<bool?> showCreateMcqSheet(
    BuildContext context, {
    List<String> existingParts = const [],
    String? defaultFolderId,
  }) {
    return FinanceModalSheet.show<bool>(
      context,
      builder: (_) => _CreateMcqSheet(
        existingParts: existingParts,
        defaultFolderId: defaultFolderId,
      ),
    );
  }

  static Future<int?> showImportMcqSheet(
    BuildContext context, {
    String? defaultFolderId,
  }) {
    return FinanceModalSheet.show<int>(
      context,
      builder: (_) => _ImportMcqJsonSheet(defaultFolderId: defaultFolderId),
    );
  }

  @override
  ConsumerState<McqVaultView> createState() => _McqVaultViewState();
}

class _McqVaultViewState extends ConsumerState<McqVaultView> {
  static const String _divAll = 'all';
  static const String _divRecent = 'recent';
  static const String _divImportant = 'important';
  static const String _divMistakes = 'mistakes';
  static const String _divUnattempted = 'unattempted';
  static const String _divMastered = 'mastered';

  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _division = _divAll;
  String? _selectedFolderFilter;
  String? _selectedTag;
  String _selectedDifficulty = 'all';
  final Map<String, int> _sessionSelections = <String, int>{};
  final Set<String> _revealedAnswers = <String>{};
  final Set<String> _collapsedParts = <String>{};

  @override
  void initState() {
    super.initState();
    _selectedFolderFilter = widget.scopedFolderId;
  }

  @override
  void didUpdateWidget(covariant McqVaultView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scopedFolderId != widget.scopedFolderId) {
      setState(() => _selectedFolderFilter = widget.scopedFolderId);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Set<String> _collectDescendants(String rootId, List<NoteFolder> folders) {
    final children = <String, List<String>>{};
    for (final f in folders) {
      final p = f.parentFolderId;
      if (p == null) continue;
      children.putIfAbsent(p, () => []).add(f.id);
    }
    final visited = <String>{};
    final queue = <String>[rootId];
    while (queue.isNotEmpty) {
      final curr = queue.removeAt(0);
      if (!visited.add(curr)) continue;
      for (final ch in children[curr] ?? const <String>[]) {
        if (!visited.contains(ch)) queue.add(ch);
      }
    }
    return visited;
  }

  Future<void> _openImportJsonSheet() async {
    final imported = await McqVaultView.showImportMcqSheet(
      context,
      defaultFolderId: _selectedFolderFilter ?? widget.scopedFolderId,
    );
    if (imported != null && imported > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported $imported MCQ(s) into vault')),
      );
    }
  }

  Future<void> _openAddMcqSheet(List<String> existingParts) async {
    final created = await McqVaultView.showCreateMcqSheet(
      context,
      existingParts: existingParts,
      defaultFolderId: _selectedFolderFilter ?? widget.scopedFolderId,
    );
    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Added MCQ to vault')),
      );
    }
  }

  Future<void> _openAiPromptBuilder() async {
    final c = FinanceColors.of(context);
    final topicCtrl = TextEditingController(
      text: widget.scopedFolderName ?? 'General',
    );
    final countCtrl = TextEditingController(text: '10');
    String diff = 'medium';

    await FinanceModalSheet.show<void>(
      context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final topic = topicCtrl.text.trim().isEmpty ? 'Topic' : topicCtrl.text.trim();
          final count = int.tryParse(countCtrl.text.trim()) ?? 10;
          final prompt = '''Generate $count high-yield $diff-difficulty multiple-choice questions (MCQs) on "$topic".
Return ONLY a valid JSON object matching this exact schema (no markdown commentary):
{
  "partName": "Part 1",
  "subject": "$topic",
  "difficulty": "$diff",
  "tags": ["${topic.toLowerCase().replaceAll(' ', '-')}"],
  "mcqs": [
    {
      "question": "Clear question text?",
      "options": ["Option A", "Option B", "Option C", "Option D"],
      "correctIndex": 0,
      "explanation": "Concise explanation of why Option A is correct.",
      "isImportant": false
    }
  ]
}''';
          return FinanceModalSheet(
            title: 'AI MCQ Prompt Builder',
            titleLeading: Icon(LucideIcons.sparkles, size: 18, color: c.indigo),
            footer: Row(
              children: [
                Expanded(
                  child: ObsidianInteractiveButton(
                    label: 'Copy Prompt',
                    icon: LucideIcons.copy,
                    accentColor: c.indigo,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: prompt));
                      if (sheetCtx.mounted) {
                        ScaffoldMessenger.of(sheetCtx).showSnackBar(
                          const SnackBar(
                            content: Text('AI prompt copied! Paste into ChatGPT/Gemini, then Import JSON.'),
                          ),
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                ObsidianInteractiveButton(
                  label: 'Close',
                  isPrimary: false,
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: topicCtrl,
                  onChanged: (_) => setSheetState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Topic / Chapter',
                    hintText: 'e.g. Gross Anatomy, Microeconomics...',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: countCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setSheetState(() {}),
                        decoration: const InputDecoration(labelText: 'Questions'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: BoardSegmentedControl<String>(
                        value: diff,
                        height: 36,
                        items: const [
                          (value: 'easy', label: 'Easy', icon: null, activeColor: null),
                          (value: 'medium', label: 'Medium', icon: null, activeColor: null),
                          (value: 'hard', label: 'Hard', icon: null, activeColor: null),
                        ],
                        onChanged: (v) => setSheetState(() => diff = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: SelectableText(
                    prompt,
                    style: FinanceTypography.mono(
                      fontSize: 10.5,
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    topicCtrl.dispose();
    countCtrl.dispose();
  }

  Future<void> _openQuizMode(List<McqItem> questions) async {
    if (questions.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _McqQuizModal(questions: questions),
    );
  }

  Future<void> _openExportJsonSheet(List<McqItem> mcqs) async {
    final prettyJson = const JsonEncoder.withIndent('  ')
        .convert(mcqs.map((m) => m.toJson()).toList());
    await Clipboard.setData(ClipboardData(text: prettyJson));
    if (!mounted) return;
    final c = FinanceColors.of(context);
    await FinanceModalSheet.show<void>(
      context,
      builder: (sheetCtx) => FinanceModalSheet(
        title: 'Exported MCQs JSON (${mcqs.length})',
        titleLeading: Icon(LucideIcons.fileJson, size: 18, color: c.emerald),
        footer: Row(
          children: [
            Expanded(
              child: ObsidianInteractiveButton(
                label: 'Copy Again',
                icon: LucideIcons.copy,
                isPrimary: false,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: prettyJson));
                  if (sheetCtx.mounted) {
                    ScaffoldMessenger.of(sheetCtx).showSnackBar(
                      const SnackBar(content: Text('Copied JSON to clipboard')),
                    );
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ObsidianInteractiveButton(
                label: 'Done',
                onPressed: () => Navigator.of(sheetCtx).pop(),
              ),
            ),
          ],
        ),
        child: Container(
          constraints: const BoxConstraints(maxHeight: 280),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: c.bgSecondary,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.borderButton),
          ),
          child: SingleChildScrollView(
            child: SelectableText(
              prettyJson,
              style: FinanceTypography.mono(fontSize: 10.5, color: c.textSecondary),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _attempt(McqItem mcq, int selectedIndex) async {
    HapticFeedback.selectionClick();
    setState(() {
      _sessionSelections[mcq.id] = selectedIndex;
      _revealedAnswers.add(mcq.id);
    });
    try {
      await ref.read(mindMcqsProvider.notifier).attemptMcq(mcq.id, selectedIndex);
    } catch (_) {}
  }

  Color _diffColor(FinanceColors c, String diff) {
    return switch (diff) {
      'easy' => c.emerald,
      'hard' => c.rose,
      _ => c.amber,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final mcqAsync = ref.watch(mindMcqsProvider);
    final folders = ref.watch(mindFoldersProvider).valueOrNull ?? const <NoteFolder>[];
    final folderNameById = {for (final f in folders) f.id: f.name};

    if (mcqAsync.isLoading && !mcqAsync.hasValue) {
      return Center(
        child: CircularProgressIndicator(strokeWidth: 2.2, color: c.accent),
      );
    }

    final bundle = mcqAsync.valueOrNull ?? const McqVaultBundle();
    final allMcqs = bundle.mcqs;
    final activeFolderFilter = widget.scopedFolderId ?? _selectedFolderFilter;
    final allowedFolderIds = activeFolderFilter != null
        ? _collectDescendants(activeFolderFilter, folders)
        : null;

    // Base folder-scoped pool
    final folderScoped = allowedFolderIds == null
        ? allMcqs
        : allMcqs.where((m) => m.folderId != null && allowedFolderIds.contains(m.folderId)).toList();

    final countImportant = folderScoped.where((m) => m.isImportant).length;
    final countMistakes = folderScoped.where((m) => m.isMistake).length;
    final countRecent = folderScoped.where((m) => m.lastReviewedAt != null).length;
    final countUnattempted = folderScoped.where((m) => m.attemptsCount == 0).length;
    final countMastered = folderScoped.where((m) => m.isMastered).length;
    final totalAttempts = folderScoped.fold<int>(0, (s, m) => s + m.attemptsCount);
    final totalCorrect = folderScoped.fold<int>(0, (s, m) => s + m.correctCount);
    final accuracyPct = totalAttempts > 0 ? ((totalCorrect / totalAttempts) * 100).round() : 0;

    // Unique tags from folderScoped
    final tagSet = <String>{
      for (final m in folderScoped)
        for (final t in m.tags) t,
    };
    final tags = tagSet.toList()..sort();

    // Filter by division + tag + difficulty + search
    var filtered = folderScoped.toList();
    switch (_division) {
      case _divImportant:
        filtered = filtered.where((m) => m.isImportant).toList();
        break;
      case _divMistakes:
        filtered = filtered.where((m) => m.isMistake).toList();
        break;
      case _divRecent:
        filtered = filtered.where((m) => m.lastReviewedAt != null).toList()
          ..sort((a, b) => (b.lastReviewedAt ?? '').compareTo(a.lastReviewedAt ?? ''));
        break;
      case _divUnattempted:
        filtered = filtered.where((m) => m.attemptsCount == 0).toList();
        break;
      case _divMastered:
        filtered = filtered.where((m) => m.isMastered).toList();
        break;
      default:
        break;
    }
    if (_selectedTag != null) {
      filtered = filtered
          .where((m) => m.tags.any((t) => t.toLowerCase() == _selectedTag!.toLowerCase()))
          .toList();
    }
    if (_selectedDifficulty != 'all') {
      filtered = filtered.where((m) => m.difficulty == _selectedDifficulty).toList();
    }
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      filtered = filtered
          .where(
            (m) =>
                m.question.toLowerCase().includesOrFalse(q) ||
                m.partName.toLowerCase().contains(q) ||
                m.subject.toLowerCase().contains(q) ||
                m.tags.any((t) => t.toLowerCase().contains(q)) ||
                m.options.any((o) => o.toLowerCase().contains(q)),
          )
          .toList();
    }

    // Group by partName (unless Recently Revised which preserves recency order)
    final grouped = <String, List<McqItem>>{};
    if (_division == _divRecent) {
      if (filtered.isNotEmpty) grouped['Recently Revised'] = filtered;
    } else {
      for (final m in filtered) {
        grouped.putIfAbsent(m.partName, () => []).add(m);
      }
    }

    final divisionTabs = <BoardPillTabItem>[
      BoardPillTabItem(
        id: _divAll,
        label: 'All',
        icon: LucideIcons.layers,
        badge: folderScoped.length,
        activeColor: c.indigo,
      ),
      BoardPillTabItem(
        id: _divRecent,
        label: 'Recently Revised',
        icon: LucideIcons.history,
        badge: countRecent,
        activeColor: c.sky,
      ),
      BoardPillTabItem(
        id: _divImportant,
        label: 'Most Important',
        icon: LucideIcons.star,
        badge: countImportant,
        activeColor: c.amber,
      ),
      BoardPillTabItem(
        id: _divMistakes,
        label: 'Mistake Bank',
        icon: LucideIcons.alertTriangle,
        badge: countMistakes,
        activeColor: c.rose,
      ),
      BoardPillTabItem(
        id: _divUnattempted,
        label: 'Unattempted',
        icon: LucideIcons.circleHelp,
        badge: countUnattempted,
        activeColor: c.textSecondary,
      ),
      BoardPillTabItem(
        id: _divMastered,
        label: 'Mastered',
        icon: LucideIcons.trophy,
        badge: countMastered,
        activeColor: c.emerald,
      ),
    ];

    return RefreshIndicator(
      color: c.accent,
      backgroundColor: c.bgSecondary,
      onRefresh: () => ref.read(mindMcqsProvider.notifier).refresh(),
      child: ListView(
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(14, 8, 14, widget.bottomClearance),
        children: [
          // ── Header + Live Stats + Actions ──
          FinanceGlassCard(
            borderRadius: 18,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: c.indigo.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: c.indigo.withValues(alpha: 0.35)),
                      ),
                      child: Icon(LucideIcons.circleCheckBig, size: 18, color: c.indigo),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.scopedFolderName != null
                                ? '${widget.scopedFolderName} · MCQs'
                                : 'MCQ Vault',
                            style: FinanceTypography.display(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                          Text(
                            '${folderScoped.length} questions · $accuracyPct% accuracy · $countMistakes mistakes',
                            style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (filtered.isNotEmpty)
                      ObsidianInteractiveButton(
                        label: 'Start Quiz',
                        icon: LucideIcons.play,
                        accentColor: c.emerald,
                        compact: true,
                        onPressed: () => _openQuizMode(filtered),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    ObsidianInteractiveButton(
                      label: 'Add MCQ',
                      icon: LucideIcons.plus,
                      accentColor: c.accent,
                      compact: true,
                      onPressed: () => _openAddMcqSheet(bundle.parts),
                    ),
                    ObsidianInteractiveButton(
                      label: 'Import JSON',
                      icon: LucideIcons.upload,
                      accentColor: c.sky,
                      isPrimary: false,
                      compact: true,
                      onPressed: _openImportJsonSheet,
                    ),
                    ObsidianInteractiveButton(
                      label: 'AI Prompt',
                      icon: LucideIcons.sparkles,
                      accentColor: c.indigo,
                      isPrimary: false,
                      compact: true,
                      onPressed: _openAiPromptBuilder,
                    ),
                    if (filtered.isNotEmpty)
                      ObsidianInteractiveButton(
                        label: 'Export',
                        icon: LucideIcons.download,
                        accentColor: c.emerald,
                        isPrimary: false,
                        compact: true,
                        onPressed: () => _openExportJsonSheet(filtered),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // ── Division Tabs ──
          BoardPillTabs(
            items: divisionTabs,
            activeId: _division,
            onSelected: (id) => setState(() => _division = id),
          ),
          const SizedBox(height: 10),

          // ── Search + Folder + Difficulty Filter Bar ──
          FinanceGlassCard(
            borderRadius: 14,
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: c.bgPrimary,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.borderButton),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.search, size: 14, color: c.textTertiary),
                            const SizedBox(width: 7),
                            Expanded(
                              child: TextField(
                                controller: _searchCtrl,
                                onChanged: (v) => setState(() => _searchQuery = v),
                                style: TextStyle(fontSize: 12.5, color: c.textPrimary),
                                decoration: InputDecoration(
                                  hintText: 'Search questions, tags, subjects...',
                                  hintStyle: TextStyle(
                                    fontSize: 12,
                                    color: c.textTertiary,
                                  ),
                                  isDense: true,
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                            if (_searchQuery.isNotEmpty)
                              GestureDetector(
                                onTap: () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                                child: Icon(LucideIcons.x, size: 13, color: c.textTertiary),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.scopedFolderId == null && folders.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: c.bgPrimary,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.borderButton),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String?>(
                              value: _selectedFolderFilter,
                              isExpanded: true,
                              dropdownColor: c.bgSecondary,
                              style: TextStyle(fontSize: 12, color: c.textPrimary),
                              hint: Text(
                                'All folders',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: c.textSecondary),
                              ),
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('All folders'),
                                ),
                                for (final f in folders)
                                  DropdownMenuItem<String?>(
                                    value: f.id,
                                    child: Text(f.name, overflow: TextOverflow.ellipsis),
                                  ),
                              ],
                              onChanged: (v) => setState(() => _selectedFolderFilter = v),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final diff in ['all', 'easy', 'medium', 'hard'])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedDifficulty = diff),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _selectedDifficulty == diff
                                    ? (diff == 'all'
                                        ? c.accentSoft
                                        : _diffColor(c, diff).withValues(alpha: 0.16))
                                    : c.bgPrimary,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: _selectedDifficulty == diff
                                      ? (diff == 'all' ? c.accent : _diffColor(c, diff))
                                      : c.borderButton,
                                ),
                              ),
                              child: Text(
                                diff == 'all'
                                    ? 'All levels'
                                    : diff[0].toUpperCase() + diff.substring(1),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _selectedDifficulty == diff
                                      ? (diff == 'all' ? c.accent : _diffColor(c, diff))
                                      : c.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (tags.isNotEmpty) ...[
                        Container(
                          width: 1,
                          height: 18,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          color: c.separator,
                        ),
                        for (final t in tags)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: GestureDetector(
                              onTap: () => setState(
                                () => _selectedTag = _selectedTag == t ? null : t,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _selectedTag == t ? c.skySoft : c.bgPrimary,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: _selectedTag == t ? c.sky : c.borderButton,
                                  ),
                                ),
                                child: Text(
                                  '#$t',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: _selectedTag == t ? c.sky : c.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ── Empty State ──
          if (filtered.isEmpty)
            FinanceGlassCard(
              borderRadius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
              child: Column(
                children: [
                  Icon(LucideIcons.circleCheckBig, size: 30, color: c.indigo),
                  const SizedBox(height: 10),
                  Text(
                    folderScoped.isEmpty
                        ? 'No MCQs here yet'
                        : 'No MCQs match your filters',
                    style: FinanceTypography.display(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    folderScoped.isEmpty
                        ? 'Add questions manually, paste JSON, or generate a prompt with AI Prompt Builder.'
                        : 'Switch division tabs or clear search/tag filters.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                  ),
                ],
              ),
            )
          else
            for (final entry in grouped.entries) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FinanceGlassCard(
                  borderRadius: 16,
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InkWell(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(16),
                        ),
                        onTap: () {
                          setState(() {
                            if (_collapsedParts.contains(entry.key)) {
                              _collapsedParts.remove(entry.key);
                            } else {
                              _collapsedParts.add(entry.key);
                            }
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              Icon(LucideIcons.folderKanban, size: 15, color: c.indigo),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  entry.key,
                                  style: FinanceTypography.display(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: c.bgSecondary,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${entry.value.length}',
                                  style: FinanceTypography.mono(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                _collapsedParts.contains(entry.key)
                                    ? LucideIcons.chevronRight
                                    : LucideIcons.chevronDown,
                                size: 16,
                                color: c.textTertiary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!_collapsedParts.contains(entry.key)) ...[
                        Divider(height: 1, color: c.separator),
                        for (final mcq in entry.value)
                          _buildMcqCard(c, mcq, folderNameById[mcq.folderId]),
                      ],
                    ],
                  ),
                ),
              ),
            ],
        ],
      ),
    );
  }

  Widget _buildMcqCard(FinanceColors c, McqItem mcq, String? folderName) {
    final revealed = _revealedAnswers.contains(mcq.id);
    final selectedIdx = _sessionSelections[mcq.id];
    final safeCorrect = mcq.options.isEmpty
        ? -1
        : mcq.correctIndex.clamp(0, mcq.options.length - 1);
    final dColor = _diffColor(c, mcq.difficulty);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.separator.withValues(alpha: 0.6))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  children: [
                    _miniChip(mcq.subject, c.sky, c.skySoft),
                    _miniChip(
                      mcq.difficulty[0].toUpperCase() + mcq.difficulty.substring(1),
                      dColor,
                      dColor.withValues(alpha: 0.14),
                    ),
                    if (folderName != null && folderName.isNotEmpty)
                      _miniChip(folderName, c.indigo, c.indigo.withValues(alpha: 0.12)),
                    for (final tag in mcq.tags.take(3))
                      _miniChip('#$tag', c.textSecondary, c.bgSecondary),
                  ],
                ),
              ),
              IconButton(
                tooltip: mcq.isImportant ? 'Remove important' : 'Mark important',
                visualDensity: VisualDensity.compact,
                onPressed: () =>
                    ref.read(mindMcqsProvider.notifier).toggleImportant(mcq),
                icon: Icon(
                  LucideIcons.star,
                  size: 15,
                  color: mcq.isImportant ? c.amber : c.textTertiary,
                ),
              ),
              IconButton(
                tooltip: 'Delete MCQ',
                visualDensity: VisualDensity.compact,
                onPressed: () =>
                    ref.read(mindMcqsProvider.notifier).deleteMcq(mcq.id),
                icon: Icon(LucideIcons.trash2, size: 14, color: c.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            mcq.question,
            style: FinanceTypography.display(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < mcq.options.length; i++)
            Builder(
              builder: (_) {
                final isCorrect = i == safeCorrect;
                final isPicked = selectedIdx == i;
                Color bg = c.bgPrimary;
                Color border = c.borderButton;
                Color fg = c.textPrimary;
                if (revealed) {
                  if (isCorrect) {
                    bg = c.emeraldSoft;
                    border = c.emerald.withValues(alpha: 0.55);
                    fg = c.emerald;
                  } else if (isPicked) {
                    bg = c.roseSoft;
                    border = c.rose.withValues(alpha: 0.55);
                    fg = c.rose;
                  }
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: GestureDetector(
                    onTap: () => _attempt(mcq, i),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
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
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              mcq.options[i],
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: (revealed && isCorrect)
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: fg,
                              ),
                            ),
                          ),
                          if (revealed && isCorrect)
                            Icon(LucideIcons.checkCircle2, size: 14, color: c.emerald),
                          if (revealed && isPicked && !isCorrect)
                            Icon(LucideIcons.xCircle, size: 14, color: c.rose),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          if (revealed && mcq.explanation.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.emeraldSoft.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.emerald.withValues(alpha: 0.3)),
              ),
              child: Text(
                mcq.explanation.trim(),
                style: TextStyle(fontSize: 12, height: 1.35, color: c.textPrimary),
              ),
            ),
          ],
          const SizedBox(height: 6),
          MultiCanvasMarkersBar(
            scopeKey: 'mcq_${mcq.id}',
            label: 'Marks',
            dark: c.isDark,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              GestureDetector(
                onTap: () {
                  setState(() {
                    if (revealed) {
                      _revealedAnswers.remove(mcq.id);
                      _sessionSelections.remove(mcq.id);
                    } else {
                      _revealedAnswers.add(mcq.id);
                    }
                  });
                },
                child: Text(
                  revealed ? 'Hide answer' : 'Reveal answer',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: c.accent,
                  ),
                ),
              ),
              const Spacer(),
              if (mcq.attemptsCount > 0)
                Text(
                  '${mcq.correctCount}/${mcq.attemptsCount} correct',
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

  Widget _miniChip(String text, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

extension _StringSearchExt on String {
  bool includesOrFalse(String needle) => contains(needle);
}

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

class _McqQuizModal extends ConsumerStatefulWidget {
  const _McqQuizModal({required this.questions});

  final List<McqItem> questions;

  @override
  ConsumerState<_McqQuizModal> createState() => _McqQuizModalState();
}

class _McqQuizModalState extends ConsumerState<_McqQuizModal> {
  int _idx = 0;
  int _correct = 0;
  int? _picked;
  bool _finished = false;

  Future<void> _pick(int optionIdx) async {
    if (_picked != null) return;
    final q = widget.questions[_idx];
    final isRight = optionIdx == q.correctIndex;
    setState(() {
      _picked = optionIdx;
      if (isRight) _correct++;
    });
    try {
      await ref.read(mindMcqsProvider.notifier).attemptMcq(q.id, optionIdx);
    } catch (_) {}
  }

  void _next() {
    if (_idx + 1 >= widget.questions.length) {
      setState(() => _finished = true);
    } else {
      setState(() {
        _idx++;
        _picked = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final total = widget.questions.length;

    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.bgPrimary,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.borderButton),
      ),
      child: _finished
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.trophy, size: 40, color: c.amber),
                const SizedBox(height: 10),
                Text(
                  'Quiz Complete!',
                  style: FinanceTypography.display(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$_correct / $total correct (${((_correct / total) * 100).round()}%)',
                  style: FinanceTypography.mono(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.emerald,
                  ),
                ),
                const SizedBox(height: 18),
                ObsidianInteractiveButton(
                  label: 'Done',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            )
          : Builder(
              builder: (_) {
                final q = widget.questions[_idx];
                final safeCorrect = q.options.isEmpty
                    ? -1
                    : q.correctIndex.clamp(0, q.options.length - 1);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Question ${_idx + 1} / $total',
                          style: FinanceTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.accent,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(LucideIcons.x, size: 18, color: c.textSecondary),
                        ),
                      ],
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (_idx + 1) / total,
                        minHeight: 5,
                        backgroundColor: c.bgTertiary,
                        valueColor: AlwaysStoppedAnimation<Color>(c.accent),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      q.question,
                      style: FinanceTypography.display(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (var i = 0; i < q.options.length; i++)
                      Builder(
                        builder: (_) {
                          final revealed = _picked != null;
                          final isRight = i == safeCorrect;
                          final isPicked = i == _picked;
                          Color bg = c.bgSecondary;
                          Color border = c.borderButton;
                          Color fg = c.textPrimary;
                          if (revealed) {
                            if (isRight) {
                              bg = c.emeraldSoft;
                              border = c.emerald;
                              fg = c.emerald;
                            } else if (isPicked) {
                              bg = c.roseSoft;
                              border = c.rose;
                              fg = c.rose;
                            }
                          }
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: TdPressable(
                              onTap: () => _pick(i),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: bg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: border),
                                ),
                                child: Text(
                                  '${String.fromCharCode(65 + i)}. ${q.options[i]}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: fg,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    if (_picked != null && q.explanation.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: c.emeraldSoft.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          q.explanation.trim(),
                          style: TextStyle(fontSize: 12.5, color: c.textPrimary),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    ObsidianInteractiveButton(
                      label: _idx + 1 >= total ? 'Finish Quiz' : 'Next Question',
                      icon: LucideIcons.arrowRight,
                      onPressed: _picked == null ? () {} : _next,
                    ),
                  ],
                );
              },
            ),
    );
  }
}
