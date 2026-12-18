import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/mcq_item.dart';
import '../providers/mind_providers.dart';
import 'mind_ui_library.dart';

/// Part-by-Part MCQ Vault with JSON bulk import/export, live attempt feedback,
/// accuracy tracking, and Important Hub flagging.
class McqVaultView extends ConsumerStatefulWidget {
  const McqVaultView({super.key, this.bottomClearance = 130});

  final double bottomClearance;

  @override
  ConsumerState<McqVaultView> createState() => _McqVaultViewState();
}

class _McqVaultViewState extends ConsumerState<McqVaultView> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  final Map<String, int> _sessionSelections = <String, int>{};
  final Set<String> _revealedAnswers = <String>{};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openImportJsonSheet() async {
    final imported = await FinanceModalSheet.show<int>(
      context,
      builder: (_) => const _ImportMcqJsonSheet(),
    );
    if (imported != null && imported > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported $imported MCQ(s) into vault')),
      );
    }
  }

  Future<void> _openAddMcqSheet(List<String> existingParts) async {
    final created = await FinanceModalSheet.show<bool>(
      context,
      builder: (_) => _CreateMcqSheet(existingParts: existingParts),
    );
    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Added MCQ to vault')),
      );
    }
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
                label: 'Copy JSON Again',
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: c.emeraldSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.emerald.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.checkCircle2, size: 14, color: c.emerald),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Formatted JSON copied to your clipboard.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.emerald,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AstryxInsetSurface(
              padding: const EdgeInsets.all(12),
              borderRadius: 12,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: SingleChildScrollView(
                  child: SelectableText(
                    prettyJson,
                    style: FinanceTypography.mono(
                      fontSize: 11.5,
                      color: c.textPrimary,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _attemptOption(McqItem mcq, int selectedIndex) async {
    HapticFeedback.selectionClick();
    setState(() {
      _sessionSelections[mcq.id] = selectedIndex;
      _revealedAnswers.add(mcq.id);
    });
    await ref.read(mindMcqsProvider.notifier).attemptMcq(mcq.id, selectedIndex);
  }

  Future<void> _confirmDeleteMcq(McqItem mcq) async {
    final c = FinanceColors.of(context);
    final ok = await FinanceModalSheet.show<bool>(
      context,
      builder: (sheetCtx) => FinanceModalSheet(
        title: 'Delete MCQ',
        titleLeading: Icon(LucideIcons.trash2, size: 18, color: c.rose),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Delete this question from "${mcq.partName}"?',
              style: FinanceTypography.body(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            AstryxInsetSurface(
              padding: const EdgeInsets.all(12),
              borderRadius: 12,
              child: Text(
                mcq.question,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: c.textSecondary),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ObsidianInteractiveButton(
                    label: 'Cancel',
                    isPrimary: false,
                    onPressed: () => Navigator.of(sheetCtx).pop(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ObsidianInteractiveButton(
                    label: 'Delete',
                    icon: LucideIcons.trash2,
                    accentColor: c.rose,
                    onPressed: () => Navigator.of(sheetCtx).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await ref.read(mindMcqsProvider.notifier).deleteMcq(mcq.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final mcqsAsync = ref.watch(mindMcqsProvider);
    final selectedSubject = ref.watch(mindSelectedSubjectProvider);

    return mcqsAsync.when(
      loading: () => Center(
        child: CircularProgressIndicator(strokeWidth: 2.2, color: c.accent),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: FinanceGlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.wifiOff, size: 28, color: c.rose),
                const SizedBox(height: 10),
                Text(
                  'Could not load MCQ Vault',
                  style: FinanceTypography.display(fontSize: 15, color: c.textPrimary),
                ),
                const SizedBox(height: 6),
                Text(
                  '$err',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                ),
                const SizedBox(height: 14),
                ObsidianInteractiveButton(
                  label: 'Retry',
                  icon: LucideIcons.refreshCw,
                  compact: true,
                  onPressed: () => ref.read(mindMcqsProvider.notifier).refresh(),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (bundle) {
        final allMcqs = bundle.mcqs;
        if (allMcqs.isEmpty) {
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 20, 16, widget.bottomClearance),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: ObsidianSplitShowcaseCard(
                    eyebrow: 'MCQ VAULT · JSON & PART DRILLS',
                    title: 'Build Your Exam Question Bank',
                    subtitle:
                        'Paste structured JSON question sets or add MCQs manually. Drill part-by-part with instant feedback, explanations, accuracy stats, and 1-tap Important flagging.',
                    accentColor: c.sky,
                    preview: _McqEmptyPreview(c: c),
                    actions: [
                      ObsidianInteractiveButton(
                        label: 'Import JSON',
                        icon: LucideIcons.fileJson,
                        accentColor: c.sky,
                        onPressed: _openImportJsonSheet,
                      ),
                      ObsidianInteractiveButton(
                        label: '+ Add MCQ',
                        icon: LucideIcons.plus,
                        isPrimary: false,
                        onPressed: () => _openAddMcqSheet(const []),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        final q = _searchQuery.trim().toLowerCase();
        final filtered = allMcqs.where((m) {
          if (selectedSubject != null &&
              selectedSubject.trim().isNotEmpty &&
              m.subject.trim().toLowerCase() != selectedSubject.trim().toLowerCase()) {
            return false;
          }
          if (q.isEmpty) return true;
          return m.question.toLowerCase().contains(q) ||
              m.partName.toLowerCase().contains(q) ||
              m.subject.toLowerCase().contains(q) ||
              m.id.toLowerCase().contains(q) ||
              m.options.any((o) => o.toLowerCase().contains(q));
        }).toList();

        // Group filtered MCQs by partName preserving order
        final grouped = <String, List<McqItem>>{};
        for (final mcq in filtered) {
          final part = mcq.partName.trim().isEmpty ? 'Part 1' : mcq.partName.trim();
          grouped.putIfAbsent(part, () => <McqItem>[]).add(mcq);
        }
        final partEntries = grouped.entries.toList();

        final width = MediaQuery.sizeOf(context).width;
        final isTabletLandscape = width >= 900;

        return RefreshIndicator(
          color: c.accent,
          backgroundColor: c.bgSecondary,
          onRefresh: () => ref.read(mindMcqsProvider.notifier).refresh(),
          child: ListView(
            padding: EdgeInsets.fromLTRB(14, 8, 14, widget.bottomClearance),
            children: [
              // Stats Strip
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      c: c,
                      label: 'Total MCQs',
                      value: bundle.stats.total,
                      icon: LucideIcons.listChecks,
                      color: c.accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatTile(
                      c: c,
                      label: 'Important',
                      value: bundle.stats.important,
                      icon: LucideIcons.star,
                      color: c.amber,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatTile(
                      c: c,
                      label: 'Accuracy',
                      value: bundle.stats.accuracyPct,
                      suffix: '%',
                      icon: LucideIcons.target,
                      color: c.emerald,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Search & Action Controls
              FinanceGlassCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (v) => setState(() => _searchQuery = v),
                            decoration: InputDecoration(
                              hintText: 'Search questions, parts, subjects, or IDs...',
                              prefixIcon: Icon(LucideIcons.search, size: 16, color: c.textTertiary),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                      icon: Icon(LucideIcons.x, size: 15, color: c.textTertiary),
                                    )
                                  : null,
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ObsidianInteractiveButton(
                          label: 'Import JSON',
                          icon: LucideIcons.fileJson,
                          accentColor: c.sky,
                          compact: true,
                          onPressed: _openImportJsonSheet,
                        ),
                        ObsidianInteractiveButton(
                          label: '+ Add MCQ',
                          icon: LucideIcons.plus,
                          isPrimary: false,
                          compact: true,
                          onPressed: () => _openAddMcqSheet(bundle.parts),
                        ),
                        ObsidianInteractiveButton(
                          label: 'Export JSON',
                          icon: LucideIcons.share2,
                          isPrimary: false,
                          compact: true,
                          onPressed: () => _openExportJsonSheet(filtered.isNotEmpty ? filtered : allMcqs),
                        ),
                        if (selectedSubject != null && selectedSubject.trim().isNotEmpty)
                          TdPressable(
                            onTap: () => ref.read(mindSelectedSubjectProvider.notifier).state = null,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: c.skySoft,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: c.sky.withValues(alpha: 0.45)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Subject: $selectedSubject',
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
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              if (partEntries.isEmpty)
                FinanceGlassCard(
                  borderRadius: 16,
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(LucideIcons.searchX, size: 28, color: c.textTertiary),
                      const SizedBox(height: 8),
                      Text(
                        'No MCQs match your current filter',
                        style: FinanceTypography.display(fontSize: 15, color: c.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Clear search or subject filters to inspect all ${allMcqs.length} questions.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                      ),
                    ],
                  ),
                )
              else
                for (int partIdx = 0; partIdx < partEntries.length; partIdx++) ...[
                  _buildPartAccordion(
                    c: c,
                    partName: partEntries[partIdx].key,
                    partMcqs: partEntries[partIdx].value,
                    initiallyExpanded: partIdx == 0 || q.isNotEmpty,
                    isTabletLandscape: isTabletLandscape,
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildPartAccordion({
    required FinanceColors c,
    required String partName,
    required List<McqItem> partMcqs,
    required bool initiallyExpanded,
    required bool isTabletLandscape,
  }) {
    final importantCount = partMcqs.where((m) => m.isImportant).length;
    final totalAttempts = partMcqs.fold<int>(0, (sum, m) => sum + m.attemptsCount);
    final totalCorrect = partMcqs.fold<int>(0, (sum, m) => sum + m.correctCount);
    final accPct = totalAttempts > 0 ? ((totalCorrect / totalAttempts) * 100).round() : null;

    final cardWidgets = partMcqs.map((mcq) => _buildMcqCard(c, mcq)).toList();

    return BoardAccordion(
      key: ValueKey('part-$partName-${qKeySuffix(initiallyExpanded)}'),
      title: partName,
      subtitle: '${partMcqs.length} question${partMcqs.length == 1 ? '' : 's'}'
          '${importantCount > 0 ? ' · $importantCount important' : ''}',
      badgeText: accPct != null ? '$accPct% acc' : '${partMcqs.length} Qs',
      badgeColor: accPct != null ? (accPct >= 70 ? c.emerald : c.amber) : c.sky,
      icon: LucideIcons.folderKanban,
      initiallyExpanded: initiallyExpanded,
      child: isTabletLandscape
          ? AceternityBentoGrid(
              columns: 2,
              spacing: 12,
              children: cardWidgets,
            )
          : Column(
              children: [
                for (int i = 0; i < cardWidgets.length; i++) ...[
                  cardWidgets[i],
                  if (i < cardWidgets.length - 1) const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }

  String qKeySuffix(bool expanded) => expanded ? 'open' : 'closed';

  Widget _buildMcqCard(FinanceColors c, McqItem mcq) {
    final selectedOpt = _sessionSelections[mcq.id];
    final showAnswer = _revealedAnswers.contains(mcq.id);
    final isAnswered = selectedOpt != null;
    final isCorrectSession = isAnswered && selectedOpt == mcq.correctIndex;

    return SpotlightCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(14),
      spotlightColor: mcq.isImportant
          ? c.amber.withValues(alpha: 0.14)
          : c.sky.withValues(alpha: 0.14),
      borderColor: mcq.isImportant
          ? c.amber.withValues(alpha: 0.45)
          : c.glassCardBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top metadata row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: c.skySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  mcq.subject,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: c.sky,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              if (mcq.attemptsCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: mcq.lastResult == 'correct' ? c.emeraldSoft : c.roseSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${mcq.correctCount}/${mcq.attemptsCount}',
                    style: FinanceTypography.mono(
                      fontSize: 10,
                      color: mcq.lastResult == 'correct' ? c.emerald : c.rose,
                    ),
                  ),
                ),
              const Spacer(),
              TdPressable(
                onTap: () {
                  HapticFeedback.selectionClick();
                  ref.read(mindMcqsProvider.notifier).toggleImportant(mcq);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: mcq.isImportant ? c.amberSoft : c.bgSecondary,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: mcq.isImportant
                          ? c.amber.withValues(alpha: 0.5)
                          : c.borderButton,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.star,
                        size: 12.5,
                        color: mcq.isImportant ? c.amber : c.textTertiary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        mcq.isImportant ? 'Important' : 'Mark',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: mcq.isImportant ? c.amber : c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              TdPressable(
                onTap: () => _confirmDeleteMcq(mcq),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(LucideIcons.trash2, size: 15, color: c.textTertiary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Question text
          Text(
            mcq.question,
            style: FinanceTypography.display(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 12),

          // Options list
          for (int i = 0; i < mcq.options.length; i++) ...[
            _buildOptionRow(
              c: c,
              index: i,
              text: mcq.options[i],
              isCorrectOption: i == mcq.correctIndex,
              isSelected: selectedOpt == i,
              showFeedback: isAnswered || showAnswer,
              onTap: () => _attemptOption(mcq, i),
            ),
            if (i < mcq.options.length - 1) const SizedBox(height: 7),
          ],

          // Footer controls & explanation
          const SizedBox(height: 10),
          Row(
            children: [
              if (!isAnswered)
                TdPressable(
                  onTap: () {
                    setState(() {
                      if (showAnswer) {
                        _revealedAnswers.remove(mcq.id);
                      } else {
                        _revealedAnswers.add(mcq.id);
                      }
                    });
                  },
                  child: Text(
                    showAnswer ? 'Hide Answer' : 'Reveal Answer',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: c.accent,
                    ),
                  ),
                )
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isCorrectSession ? LucideIcons.checkCircle2 : LucideIcons.xCircle,
                      size: 13.5,
                      color: isCorrectSession ? c.emerald : c.rose,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isCorrectSession ? 'Correct!' : 'Incorrect — review below',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isCorrectSession ? c.emerald : c.rose,
                      ),
                    ),
                  ],
                ),
              const Spacer(),
              Text(
                mcq.id,
                style: FinanceTypography.mono(fontSize: 10, color: c.textTertiary),
              ),
            ],
          ),

          if ((isAnswered || showAnswer) && mcq.explanation.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.emeraldSoft.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: c.emerald.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'EXPLANATION',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                      color: c.emerald,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    mcq.explanation,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: c.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOptionRow({
    required FinanceColors c,
    required int index,
    required String text,
    required bool isCorrectOption,
    required bool isSelected,
    required bool showFeedback,
    required VoidCallback onTap,
  }) {
    final letter = String.fromCharCode(65 + (index % 26));
    Color bg = c.bgSecondary;
    Color border = c.borderButton;
    Color badgeBg = c.bgTertiary;
    Color badgeFg = c.textSecondary;
    IconData? trailingIcon;

    if (showFeedback) {
      if (isCorrectOption) {
        bg = c.emeraldSoft;
        border = c.emerald.withValues(alpha: 0.6);
        badgeBg = c.emerald;
        badgeFg = Colors.white;
        trailingIcon = LucideIcons.check;
      } else if (isSelected && !isCorrectOption) {
        bg = c.roseSoft;
        border = c.rose.withValues(alpha: 0.6);
        badgeBg = c.rose;
        badgeFg = Colors.white;
        trailingIcon = LucideIcons.x;
      }
    }

    return TdPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: border),
        ),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                letter,
                style: FinanceTypography.mono(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: badgeFg,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: (showFeedback && (isCorrectOption || isSelected))
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: c.textPrimary,
                ),
              ),
            ),
            if (trailingIcon != null) ...[
              const SizedBox(width: 6),
              Icon(
                trailingIcon,
                size: 15,
                color: isCorrectOption ? c.emerald : c.rose,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.c,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.suffix,
  });

  final FinanceColors c;
  final String label;
  final int value;
  final IconData icon;
  final Color color;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    return FinanceGlassCard(
      borderRadius: 15,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: c.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ObsidianFlipCounter(
            value: value,
            label: suffix,
            color: c.textPrimary,
            style: FinanceTypography.mono(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _McqEmptyPreview extends StatelessWidget {
  const _McqEmptyPreview({required this.c});

  final FinanceColors c;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: c.cardSurfaceGradient,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.sky.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: c.skySoft,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  'Part 1: Cell Biology',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: c.sky),
                ),
              ),
              const Spacer(),
              Icon(LucideIcons.star, size: 14, color: c.amber),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Which organelle synthesizes ATP via oxidative phosphorylation?',
            style: FinanceTypography.display(fontSize: 13, color: c.textPrimary),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: c.emeraldSoft,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: c.emerald.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Text('A.', style: FinanceTypography.mono(fontSize: 11, color: c.emerald)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Mitochondria',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textPrimary),
                  ),
                ),
                Icon(LucideIcons.check, size: 13, color: c.emerald),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ImportMcqJsonSheet extends ConsumerStatefulWidget {
  const _ImportMcqJsonSheet();

  @override
  ConsumerState<_ImportMcqJsonSheet> createState() => _ImportMcqJsonSheetState();
}

class _ImportMcqJsonSheetState extends ConsumerState<_ImportMcqJsonSheet> {
  static const String _sampleJson = '''{
  "id": "bio-cell-01",
  "partName": "Part 1: Cell Biology",
  "subject": "Biology",
  "question": "Which organelle synthesizes most cellular ATP via oxidative phosphorylation?",
  "options": [
    "Mitochondria",
    "Golgi Apparatus",
    "Lysosome",
    "Smooth Endoplasmic Reticulum"
  ],
  "correctIndex": 0,
  "explanation": "The inner mitochondrial membrane houses the electron transport chain and ATP synthase.",
  "isImportant": true
}''';

  final TextEditingController _jsonCtrl = TextEditingController();
  dynamic _parsedPayload;
  int _previewCount = 0;
  int _partCount = 0;
  String? _parseError;
  bool _isImporting = false;

  @override
  void dispose() {
    _jsonCtrl.dispose();
    super.dispose();
  }

  void _parseInput(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _parsedPayload = null;
        _previewCount = 0;
        _partCount = 0;
        _parseError = null;
      });
      return;
    }

    try {
      final decoded = jsonDecode(trimmed);
      final List<dynamic> items;
      String fallbackPart = 'Part 1';
      if (decoded is List) {
        items = decoded;
      } else if (decoded is Map) {
        final m = Map<String, dynamic>.from(decoded);
        fallbackPart = (m['partName'] ?? m['part'] ?? 'Part 1').toString().trim();
        if (fallbackPart.isEmpty) fallbackPart = 'Part 1';
        if (m['mcqs'] is List) {
          items = m['mcqs'] as List;
        } else if (m['items'] is List) {
          items = m['items'] as List;
        } else if (m['questions'] is List) {
          items = m['questions'] as List;
        } else if (m['question'] != null || m['q'] != null || m['prompt'] != null) {
          items = [m];
        } else {
          items = const [];
        }
      } else {
        items = const [];
      }

      int valid = 0;
      final parts = <String>{};
      for (final e in items) {
        if (e is! Map) continue;
        final q = (e['question'] ?? e['q'] ?? e['prompt'] ?? '').toString().trim();
        final opts = e['options'] ?? e['choices'];
        if (q.isNotEmpty && opts is List && opts.length >= 2) {
          valid++;
          final p = (e['partName'] ?? e['part'] ?? e['partId'] ?? fallbackPart)
              .toString()
              .trim();
          parts.add(p.isEmpty ? 'Part 1' : p);
        }
      }

      if (valid == 0) {
        setState(() {
          _parsedPayload = null;
          _previewCount = 0;
          _partCount = 0;
          _parseError = 'No valid MCQs found (each needs question and >= 2 options).';
        });
        return;
      }

      setState(() {
        _parsedPayload = decoded;
        _previewCount = valid;
        _partCount = parts.length;
        _parseError = null;
      });
    } catch (e) {
      setState(() {
        _parsedPayload = null;
        _previewCount = 0;
        _partCount = 0;
        _parseError = 'Invalid JSON syntax';
      });
    }
  }

  Future<void> _importNow() async {
    if (_parsedPayload == null || _previewCount == 0) return;
    setState(() => _isImporting = true);
    try {
      await ref.read(mindMcqsProvider.notifier).importMcqsJson(_parsedPayload);
      if (mounted) Navigator.of(context).pop(_previewCount);
    } catch (err) {
      if (mounted) {
        setState(() {
          _isImporting = false;
          _parseError = 'Import failed: $err';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FinanceModalSheet(
      title: 'Import MCQs from JSON',
      titleLeading: Icon(LucideIcons.fileJson, size: 18, color: c.sky),
      footer: Row(
        children: [
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Cancel',
              isPrimary: false,
              onPressed: _isImporting ? null : () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ObsidianInteractiveButton(
              label: _previewCount > 0 ? 'Import $_previewCount MCQ(s)' : 'Import MCQs',
              icon: LucideIcons.download,
              accentColor: c.sky,
              isLoading: _isImporting,
              onPressed: (_parsedPayload != null && _previewCount > 0 && !_isImporting)
                  ? _importNow
                  : null,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: FieldLabel('PASTE JSON OBJECT, ARRAY, OR PART BUNDLE'),
              ),
              ObsidianInteractiveButton(
                label: 'Load Sample JSON',
                icon: LucideIcons.sparkles,
                isPrimary: false,
                compact: true,
                onPressed: () {
                  _jsonCtrl.text = _sampleJson;
                  _parseInput(_sampleJson);
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _jsonCtrl,
            onChanged: _parseInput,
            maxLines: 9,
            minLines: 6,
            style: FinanceTypography.mono(fontSize: 12, color: c.textPrimary, height: 1.4),
            decoration: const InputDecoration(
              hintText: '[{ "partName": "Part 1", "question": "...", "options": [...], "correctIndex": 0 }]',
            ),
          ),
          const SizedBox(height: 12),
          if (_previewCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: c.emeraldSoft,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: c.emerald.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.checkCircle2, size: 15, color: c.emerald),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Parsed $_previewCount valid MCQ(s) across $_partCount part(s).',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: c.emerald,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (_parseError != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: c.roseSoft,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: c.rose.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.alertCircle, size: 15, color: c.rose),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _parseError!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.rose,
                      ),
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

class _CreateMcqSheet extends ConsumerStatefulWidget {
  const _CreateMcqSheet({required this.existingParts});

  final List<String> existingParts;

  @override
  ConsumerState<_CreateMcqSheet> createState() => _CreateMcqSheetState();
}

class _CreateMcqSheetState extends ConsumerState<_CreateMcqSheet> {
  final TextEditingController _partCtrl = TextEditingController(text: 'Part 1');
  final TextEditingController _subjectCtrl = TextEditingController(text: 'General');
  final TextEditingController _questionCtrl = TextEditingController();
  final TextEditingController _explanationCtrl = TextEditingController();
  final List<TextEditingController> _optionCtrls = List.generate(
    4,
    (_) => TextEditingController(),
  );

  int _correctIndex = 0;
  bool _isImportant = false;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.existingParts.isNotEmpty) {
      _partCtrl.text = widget.existingParts.first;
    }
  }

  @override
  void dispose() {
    _partCtrl.dispose();
    _subjectCtrl.dispose();
    _questionCtrl.dispose();
    _explanationCtrl.dispose();
    for (final ctrl in _optionCtrls) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final question = _questionCtrl.text.trim();
    final options = _optionCtrls.map((c) => c.text.trim()).where((t) => t.isNotEmpty).toList();
    if (question.isEmpty || options.length < 2) {
      setState(() => _error = 'Enter a question and at least 2 answer options.');
      return;
    }

    final safeCorrect = _correctIndex.clamp(0, options.length - 1);
    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await ref.read(mindMcqsProvider.notifier).createMcq(
            partName: _partCtrl.text.trim().isEmpty ? 'Part 1' : _partCtrl.text.trim(),
            subject: _subjectCtrl.text.trim().isEmpty ? 'General' : _subjectCtrl.text.trim(),
            question: question,
            options: options,
            correctIndex: safeCorrect,
            explanation: _explanationCtrl.text.trim(),
            isImportant: _isImportant,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (err) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = 'Failed to create MCQ: $err';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FinanceModalSheet(
      title: 'Add Custom MCQ',
      titleLeading: Icon(LucideIcons.listChecks, size: 18, color: c.accent),
      footer: Row(
        children: [
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Cancel',
              isPrimary: false,
              onPressed: _isSaving ? null : () => Navigator.of(context).pop(false),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ObsidianInteractiveButton(
              label: 'Save MCQ',
              icon: LucideIcons.check,
              isLoading: _isSaving,
              onPressed: _isSaving ? null : _submit,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.existingParts.isNotEmpty) ...[
            const FieldLabel('EXISTING PARTS'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: widget.existingParts.map((p) {
                final active = _partCtrl.text.trim() == p;
                return TdPressable(
                  onTap: () => setState(() => _partCtrl.text = p),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: active ? c.skySoft : c.bgSecondary,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: active ? c.sky : c.borderButton),
                    ),
                    child: Text(
                      p,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: active ? c.sky : c.textSecondary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('PART NAME'),
                    TextField(
                      controller: _partCtrl,
                      decoration: const InputDecoration(hintText: 'Part 1'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('SUBJECT'),
                    TextField(
                      controller: _subjectCtrl,
                      decoration: const InputDecoration(hintText: 'Biology'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const FieldLabel('QUESTION'),
          TextField(
            controller: _questionCtrl,
            autofocus: true,
            maxLines: 3,
            minLines: 2,
            decoration: const InputDecoration(hintText: 'Enter the exam question...'),
          ),
          const SizedBox(height: 12),
          const FieldLabel('OPTIONS (TAP LETTER TO MARK CORRECT)'),
          for (int i = 0; i < _optionCtrls.length; i++) ...[
            Row(
              children: [
                TdPressable(
                  onTap: () => setState(() => _correctIndex = i),
                  child: Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _correctIndex == i ? c.emerald : c.bgSecondary,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _correctIndex == i ? c.emerald : c.borderButton,
                      ),
                    ),
                    child: Text(
                      String.fromCharCode(65 + i),
                      style: FinanceTypography.mono(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _correctIndex == i ? Colors.white : c.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _optionCtrls[i],
                    decoration: InputDecoration(
                      hintText: 'Option ${String.fromCharCode(65 + i)}${i >= 2 ? ' (optional)' : ''}',
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            if (i < _optionCtrls.length - 1) const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
          const FieldLabel('EXPLANATION (OPTIONAL)'),
          TextField(
            controller: _explanationCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'Why is the correct option right?',
            ),
          ),
          const SizedBox(height: 12),
          BenchoLiquidToggle(
            value: _isImportant,
            onChanged: (v) => setState(() => _isImportant = v),
            label: 'Flag to Important Hub',
            icon: LucideIcons.star,
            activeColor: c.amber,
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.rose),
            ),
          ],
        ],
      ),
    );
  }
}
