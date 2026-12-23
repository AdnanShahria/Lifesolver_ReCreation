import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_top_nav.dart';
import '../models/mind_enums.dart';
import '../models/note_folder.dart';

class _MindViewMeta {
  const _MindViewMeta({
    required this.view,
    required this.label,
    required this.icon,
    required this.lightAccent,
    required this.darkAccent,
    required this.lightBg,
    required this.darkBg,
  });

  final MindView view;
  final String label;
  final IconData icon;
  final Color lightAccent;
  final Color darkAccent;
  final Color lightBg;
  final Color darkBg;

  static const List<_MindViewMeta> all = [
    _MindViewMeta(
      view: MindView.all,
      label: 'All',
      icon: LucideIcons.layers,
      lightAccent: Color(0xFF6D28D9),
      darkAccent: Color(0xFFC4B5FD),
      lightBg: Color(0x248B5CF6),
      darkBg: Color(0x2EA78BFA),
    ),
    _MindViewMeta(
      view: MindView.notes,
      label: 'Notes',
      icon: LucideIcons.stickyNote,
      lightAccent: Color(0xFF0369A1),
      darkAccent: Color(0xFF7DD3FC),
      lightBg: Color(0x240EA5E9),
      darkBg: Color(0x2E38BDF8),
    ),
    _MindViewMeta(
      view: MindView.study,
      label: 'Study',
      icon: LucideIcons.penTool,
      lightAccent: Color(0xFF4F46E5),
      darkAccent: Color(0xFFA5B4FC),
      lightBg: Color(0x246366F1),
      darkBg: Color(0x2E818CF8),
    ),
    _MindViewMeta(
      view: MindView.flashcards,
      label: 'Cards',
      icon: LucideIcons.sparkles,
      lightAccent: Color(0xFFB45309),
      darkAccent: Color(0xFFFCD34D),
      lightBg: Color(0x24F59E0B),
      darkBg: Color(0x2EFBBF24),
    ),
    _MindViewMeta(
      view: MindView.mcq,
      label: 'MCQ',
      icon: LucideIcons.checkCircle,
      lightAccent: Color(0xFF0891B2),
      darkAccent: Color(0xFF22D3EE),
      lightBg: Color(0x2406B6D4),
      darkBg: Color(0x2E22D3EE),
    ),
    _MindViewMeta(
      view: MindView.important,
      label: 'Important',
      icon: LucideIcons.star,
      lightAccent: Color(0xFFD97706),
      darkAccent: Color(0xFFFBBF24),
      lightBg: Color(0x24F59E0B),
      darkBg: Color(0x2EFBBF24),
    ),
    _MindViewMeta(
      view: MindView.pinned,
      label: 'Pinned',
      icon: LucideIcons.pin,
      lightAccent: Color(0xFF047857),
      darkAccent: Color(0xFF6EE7B7),
      lightBg: Color(0x2410B981),
      darkBg: Color(0x2E34D399),
    ),
    _MindViewMeta(
      view: MindView.archived,
      label: 'Archive',
      icon: LucideIcons.archive,
      lightAccent: Color(0xFF0F766E),
      darkAccent: Color(0xFF5EEAD4),
      lightBg: Color(0x2414B8A6),
      darkBg: Color(0x2E2DD4BF),
    ),
    _MindViewMeta(
      view: MindView.trash,
      label: 'Trash',
      icon: LucideIcons.trash2,
      lightAccent: Color(0xFFBE123C),
      darkAccent: Color(0xFFFDA4AF),
      lightBg: Color(0x24F43F5E),
      darkBg: Color(0x2EFB7185),
    ),
  ];
}

/// Sticky frosted glass capsule top navigation rail matching `PlannerTopNav`.
class MindTopNav extends StatelessWidget {
  const MindTopNav({
    super.key,
    required this.activeView,
    required this.selectedFolderId,
    this.selectedFolderName,
    required this.counts,
    required this.onSelectView,
    required this.onClearFolder,
    this.onOpenGuide,
  });

  final MindView activeView;
  final String? selectedFolderId;
  final String? selectedFolderName;
  final MindCounts counts;
  final ValueChanged<MindView> onSelectView;
  final VoidCallback onClearFolder;
  final VoidCallback? onOpenGuide;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          decoration: BoxDecoration(
            gradient: c.pillSurfaceGradient,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: c.glassCardBorder),
            boxShadow: [
              BoxShadow(
                color: c.isDark
                    ? Colors.black.withValues(alpha: 0.45)
                    : const Color(0x140F172A),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: selectedFolderId != null
              ? Row(
                  children: [
                    const SizedBox(width: 6),
                    Icon(LucideIcons.folderOpen, size: 15, color: c.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        selectedFolderName ?? 'Study Folder',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FinanceTypography.display(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: onClearFolder,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: c.borderButton),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(LucideIcons.x, size: 12, color: c.textSecondary),
                            const SizedBox(width: 4),
                            Text(
                              'All Notes',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (onOpenGuide != null) ...[
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: onOpenGuide,
                        child: Tooltip(
                          message: 'Guide',
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: c.bgSecondary,
                              shape: BoxShape.circle,
                              border: Border.all(color: c.borderButton),
                            ),
                            child: Icon(
                              LucideIcons.circleHelp,
                              size: 14,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _MindViewMeta.all.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 4),
                  itemBuilder: (_, idx) {
                    final meta = _MindViewMeta.all[idx];
                    final isActive = meta.view == activeView;
                    final accent = c.isDark ? meta.darkAccent : meta.lightAccent;
                    final bg = c.isDark ? meta.darkBg : meta.lightBg;
                    final count = counts.countForView(meta.view);

                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onSelectView(meta.view);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        decoration: BoxDecoration(
                          color: isActive ? bg : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isActive
                                ? accent.withValues(alpha: 0.35)
                                : Colors.transparent,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedFinanceTabIcon(
                              icon: meta.icon,
                              size: 14,
                              color: isActive ? accent : c.textSecondary,
                              isActive: isActive,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              meta.label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight:
                                    isActive ? FontWeight.w700 : FontWeight.w500,
                                color: isActive ? accent : c.textSecondary,
                              ),
                            ),
                            if (count > 0) ...[
                              const SizedBox(width: 5),
                              Text(
                                '$count',
                                style: FinanceTypography.mono(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isActive ? accent : c.textTertiary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                      ),
                    ),
                    if (onOpenGuide != null) ...[
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: onOpenGuide,
                        child: Tooltip(
                          message: 'Guide',
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: c.bgSecondary,
                              shape: BoxShape.circle,
                              border: Border.all(color: c.borderButton),
                            ),
                            child: Icon(
                              LucideIcons.circleHelp,
                              size: 14,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
