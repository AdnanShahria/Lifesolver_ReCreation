import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/mind_enums.dart';

/// Secondary floating glass action dock matching `PlannerActionDock` & `FinanceActionDock`:
/// Left circular folder drawer button + right contextual toolbar (Grid/List, Search, Quick Note, Checklist, Study Canvas).
class MindActionDock extends StatelessWidget {
  const MindActionDock({
    super.key,
    required this.layoutMode,
    required this.onToggleLayout,
    required this.onOpenFolders,
    required this.onOpenSearch,
    required this.onNewQuickNote,
    required this.onNewChecklist,
    required this.onNewStudyCanvas,
    this.isSearchOpen = false,
    this.searchController,
    this.searchFocusNode,
    this.onCloseSearch,
    this.onSearchChanged,
    this.isTrashView = false,
    this.hasTrashNotes = false,
    this.onEmptyTrash,
  });

  final MindLayoutMode layoutMode;
  final VoidCallback onToggleLayout;
  final VoidCallback onOpenFolders;
  final VoidCallback onOpenSearch;
  final VoidCallback onNewQuickNote;
  final VoidCallback onNewChecklist;
  final VoidCallback onNewStudyCanvas;
  final bool isSearchOpen;
  final TextEditingController? searchController;
  final FocusNode? searchFocusNode;
  final VoidCallback? onCloseSearch;
  final ValueChanged<String>? onSearchChanged;
  final bool isTrashView;
  final bool hasTrashNotes;
  final VoidCallback? onEmptyTrash;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);

    if (isSearchOpen && searchController != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                gradient: c.pillSurfaceGradient,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: c.accent.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.search, size: 17, color: c.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: searchController,
                      focusNode: searchFocusNode,
                      onChanged: onSearchChanged,
                      style: TextStyle(fontSize: 13.5, color: c.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'Search notes, subjects, #tags...',
                        hintStyle: TextStyle(fontSize: 13, color: c.textTertiary),
                        isDense: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  ),
                  TdPressable(
                    onTap: onCloseSearch,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.bgSecondary,
                      ),
                      child: Icon(LucideIcons.x, size: 15, color: c.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TdPressable(
            onTap: onOpenFolders,
            child: Tooltip(
              message: 'Study Folders',
              child: ClipOval(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: c.pillSurfaceGradient,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.glassCardBorder),
                    ),
                    child: Icon(
                      LucideIcons.folderTree,
                      size: 18,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  gradient: c.pillSurfaceGradient,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: c.glassCardBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isTrashView && hasTrashNotes && onEmptyTrash != null) ...[
                      TdPressable(
                        onTap: onEmptyTrash,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: c.roseSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Empty Trash',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: c.rose,
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      _actionIcon(
                        c: c,
                        icon: layoutMode == MindLayoutMode.grid
                            ? LucideIcons.layoutList
                            : LucideIcons.layoutGrid,
                        tooltip: layoutMode == MindLayoutMode.grid
                            ? 'List View'
                            : 'Masonry Grid',
                        onTap: onToggleLayout,
                      ),
                      _actionIcon(
                        c: c,
                        icon: LucideIcons.search,
                        tooltip: 'Search Notes',
                        onTap: onOpenSearch,
                      ),
                      _actionIcon(
                        c: c,
                        icon: LucideIcons.listChecks,
                        tooltip: 'New Checklist',
                        onTap: onNewChecklist,
                      ),
                      _actionIcon(
                        c: c,
                        icon: LucideIcons.stickyNote,
                        tooltip: 'Quick Note',
                        onTap: onNewQuickNote,
                      ),
                      const SizedBox(width: 4),
                      TdPressable(
                        onTap: () {
                          HapticFeedback.mediumImpact();
                          onNewStudyCanvas();
                        },
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [c.accent, c.indigo],
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.penTool, size: 14, color: Colors.white),
                              SizedBox(width: 5),
                              Text(
                                'Study',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionIcon({
    required FinanceColors c,
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return TdPressable(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Tooltip(
        message: tooltip,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
          child: Icon(icon, size: 17, color: c.textPrimary),
        ),
      ),
    );
  }
}
