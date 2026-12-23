part of '../mind_folders_drawer.dart';

class _TreeFileRow extends StatelessWidget {
  const _TreeFileRow({
    required this.note,
    required this.isActive,
    required this.c,
    required this.isDark,
    required this.onTap,
    this.onShare,
  });

  final NoteItem note;
  final bool isActive;
  final FinanceColors c;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final isPdf = _isPdfNote(note);
    final isStudy = note.isStudyCanvas;
    final isChecklist = note.noteType == NoteType.checklist;

    final IconData icon;
    final Color iconColor;
    if (isPdf) {
      icon = LucideIcons.fileText;
      iconColor = const Color(0xFFF43F5E);
    } else if (isStudy) {
      icon = LucideIcons.penTool;
      iconColor = const Color(0xFFA78BFA);
    } else if (isChecklist) {
      icon = LucideIcons.checkSquare;
      iconColor = const Color(0xFF34D399);
    } else {
      icon = LucideIcons.file;
      iconColor = const Color(0xFF38BDF8);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: TdPressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
          decoration: BoxDecoration(
            color: isActive ? _kExplorerActiveBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: _kExplorerActiveBlue.withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: isActive ? Colors.white : iconColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  note.title.trim().isEmpty ? 'Untitled' : note.title.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    color: isActive
                        ? Colors.white
                        : (isDark ? const Color(0xFFE2E8F0) : c.textPrimary),
                  ),
                ),
              ),
              if (isPdf)
                Container(
                  margin: const EdgeInsets.only(left: 5),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5.5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? Colors.white.withValues(alpha: 0.22)
                        : const Color(0xFFF43F5E).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: isActive
                          ? Colors.white.withValues(alpha: 0.4)
                          : const Color(0xFFF43F5E).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    'PDF',
                    style: FinanceTypography.mono(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: isActive
                          ? Colors.white
                          : const Color(0xFFFDA4AF),
                    ),
                  ),
                ),
              if (onShare != null)
                Tooltip(
                  message: 'Share file',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onShare,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6, right: 2, top: 2, bottom: 2),
                      child: Icon(
                        LucideIcons.share2,
                        size: 13.5,
                        color: isActive
                            ? Colors.white.withValues(alpha: 0.9)
                            : (isDark
                                ? const Color(0xFF94A3B8)
                                : c.textTertiary),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

