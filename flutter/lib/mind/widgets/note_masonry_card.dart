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
  });

  final NoteItem note;
  final bool isSelected;
  final bool smartInvert;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final accent = note.color.accentFor(c.isDark);
    final cardBorder = isSelected
        ? c.accent
        : (accent?.withValues(alpha: 0.35) ?? c.glassCardBorder);

    return GestureDetector(
      onLongPress: onLongPress,
      child: FinanceGlassCard(
        onTap: onTap,
        borderRadius: 16,
        borderColor: cardBorder,
        tintGradient: accent != null
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent.withValues(alpha: c.isDark ? 0.14 : 0.10),
                  accent.withValues(alpha: 0.02),
                ],
              )
            : null,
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
                if (note.isPinned)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, top: 2),
                    child: Icon(
                      LucideIcons.pin,
                      size: 13,
                      color: accent ?? c.accent,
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

            // Google Keep Checklist Preview
            if (note.noteType == NoteType.checklist &&
                note.checklist.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final item in note.checklist.take(4))
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    children: [
                      Icon(
                        item.checked
                            ? LucideIcons.checkSquare
                            : LucideIcons.square,
                        size: 13,
                        color: item.checked ? c.textTertiary : (accent ?? c.accent),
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
              if (note.checklist.length > 4)
                Text(
                  '+${note.checklist.length - 4} more items',
                  style: TextStyle(fontSize: 10.5, color: c.textTertiary),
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
