import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../canvas/study_canvas_thumbnail.dart';
import '../models/mind_enums.dart';
import '../models/note_item.dart';

/// Unified Note Card for both Google Keep-style Notes/Checklists and
/// Saber-style live Study Canvas thumbnails.
class NoteMasonryCard extends StatelessWidget {
  const NoteMasonryCard({
    super.key,
    required this.note,
    required this.isSelected,
    required this.smartInvert,
    required this.onTap,
    required this.onLongPress,
    this.onTogglePin,
    this.onToggleImportant,
    this.highlightPinned = false,
  });

  final NoteItem note;
  final bool isSelected;
  final bool smartInvert;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onTogglePin;
  final VoidCallback? onToggleImportant;
  final bool highlightPinned;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final accent = note.color.accentFor(c.isDark);
    final isChecklist = note.noteType == NoteType.checklist;
    final checklistAccent = accent ?? c.emerald;
    final isPdf = note.isPdf;

    final cardBorder = isSelected
        ? c.accent
        : highlightPinned
            ? c.emerald.withValues(alpha: c.isDark ? 0.55 : 0.45)
            : isChecklist
                ? checklistAccent.withValues(alpha: c.isDark ? 0.36 : 0.28)
                : (accent?.withValues(alpha: 0.35) ?? c.glassCardBorder);

    final Gradient? cardTint = isChecklist
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: c.isDark
                ? [
                    checklistAccent.withValues(alpha: 0.16),
                    const Color(0xFF0F172A).withValues(alpha: 0.45),
                    checklistAccent.withValues(alpha: 0.05),
                  ]
                : [
                    checklistAccent.withValues(alpha: 0.10),
                    Colors.white.withValues(alpha: 0.85),
                    checklistAccent.withValues(alpha: 0.03),
                  ],
          )
        : (accent != null
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent.withValues(alpha: c.isDark ? 0.14 : 0.10),
                  accent.withValues(alpha: 0.02),
                ],
              )
            : null);

    final totalChecks = note.checklist.length;
    final doneChecks = note.checklist.where((e) => e.checked).length;
    final checkProgress =
        totalChecks > 0 ? (doneChecks / totalChecks).clamp(0.0, 1.0) : 0.0;

    return GestureDetector(
      onLongPress: onLongPress,
      child: FinanceGlassCard(
        onTap: onTap,
        borderRadius: 16,
        borderColor: cardBorder,
        tintGradient: cardTint,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Live Study Canvas Thumbnail (Saber signature!)
            if (note.isStudyCanvas) ...[
              Stack(
                children: [
                  StudyCanvasThumbnail(
                    document: note.parseStudyDocument(),
                    invert: smartInvert && c.isDark,
                    accentColor: accent ?? c.accent,
                    height: 132,
                    noteId: note.id,
                    thumbnailUrl: note.canvasData?['thumbnailUrl']?.toString(),
                    isPdf: isPdf,
                    pageCount: note.pageCount,
                    title: note.title,
                  ),
                  if (isPdf)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE11D48).withValues(alpha: 0.90),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.fileText,
                              size: 9.5,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              'PDF',
                              style: FinanceTypography.mono(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            LucideIcons.penTool,
                            size: 10,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${note.pageCount}p',
                            style: FinanceTypography.mono(
                              fontSize: 10,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],

            // Header Row: Title + Pin/Favorite
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    note.title.isEmpty ? 'Untitled' : note.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: FinanceTypography.display(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                if (onToggleImportant != null)
                  GestureDetector(
                    onTap: onToggleImportant,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4, top: 2),
                      child: Icon(
                        LucideIcons.star,
                        size: 14.5,
                        color: note.isImportant ? c.amber : c.textTertiary,
                      ),
                    ),
                  )
                else if (note.isImportant)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, top: 2),
                    child: Icon(
                      LucideIcons.star,
                      size: 13,
                      color: c.amber,
                    ),
                  ),
                if (onTogglePin != null)
                  GestureDetector(
                    onTap: onTogglePin,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      margin: const EdgeInsets.only(left: 5),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: note.isPinned
                            ? c.emerald.withValues(alpha: 0.16)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Icon(
                        note.isPinned ? LucideIcons.pinOff : LucideIcons.pin,
                        size: 13.5,
                        color: note.isPinned ? c.emerald : c.textTertiary,
                      ),
                    ),
                  )
                else if (note.isPinned)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, top: 2),
                    child: Icon(
                      LucideIcons.pin,
                      size: 13,
                      color: highlightPinned ? c.emerald : (accent ?? c.accent),
                    ),
                  ),
              ],
            ),

            // Subject Badge
            if (note.studySubject != null && note.studySubject!.isNotEmpty) ...[
              const SizedBox(height: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: (accent ?? c.accent).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  note.studySubject!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: accent ?? c.accent,
                  ),
                ),
              ),
            ],

            // Upgraded Checklist Preview with mini progress bar & rounded checkboxes
            if (isChecklist && note.checklist.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: checklistAccent.withValues(
                        alpha: c.isDark ? 0.18 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: checklistAccent.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      '$doneChecks/$totalChecks',
                      style: FinanceTypography.mono(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: checklistAccent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        height: 4.5,
                        color: c.isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : c.bgTertiary,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: checkProgress,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [checklistAccent, c.cyan],
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final item in note.checklist.take(4))
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    children: [
                      Container(
                        width: 15,
                        height: 15,
                        decoration: BoxDecoration(
                          color: item.checked
                              ? checklistAccent
                              : (c.isDark
                                  ? Colors.white.withValues(alpha: 0.04)
                                  : Colors.white),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: item.checked
                                ? checklistAccent
                                : c.textTertiary.withValues(alpha: 0.65),
                            width: 1.3,
                          ),
                        ),
                        child: item.checked
                            ? const Icon(
                                LucideIcons.check,
                                size: 10,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          item.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: item.checked
                                ? FontWeight.w400
                                : FontWeight.w500,
                            decoration: item.checked
                                ? TextDecoration.lineThrough
                                : null,
                            decorationColor: c.textTertiary,
                            color: item.checked
                                ? c.textTertiary
                                : c.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (note.checklist.length > 4)
                Text(
                  '+${note.checklist.length - 4} more items',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: c.textTertiary,
                  ),
                ),
            ] else if (note.content.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                note.content
                    .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]+\)'), '[Image]')
                    .trim(),
                maxLines: note.isStudyCanvas ? 2 : 5,
                overflow: TextOverflow.ellipsis,
                style: FinanceTypography.body(
                  fontSize: 12.5,
                  color: c.textSecondary,
                  height: 1.4,
                ),
              ),
            ],

            // Marked Snippet Highlight (if present)
            if (note.markedSnippet != null &&
                note.markedSnippet!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: c.amberSoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border(
                    left: BorderSide(color: c.amber, width: 2.5),
                  ),
                ),
                child: Text(
                  note.markedSnippet!.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: c.textPrimary,
                  ),
                ),
              ),
            ],

            // AI Summary Pill (if present)
            if (note.aiSummary != null &&
                note.aiSummary!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: c.accent.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.sparkles, size: 11, color: c.accent),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        note.aiSummary!.trim().replaceAll('\n', ' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: c.accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Tags row
            if (note.tags.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: note.tags.take(3).map((tag) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.bgSecondary.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: c.separator),
                    ),
                    child: Text(
                      '#$tag',
                      style: TextStyle(fontSize: 10, color: c.textTertiary),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
