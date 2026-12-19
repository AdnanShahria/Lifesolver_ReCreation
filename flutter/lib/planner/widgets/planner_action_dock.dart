import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/utils/finance_categories.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/planner_enums.dart';

/// Secondary floating glass action dock matching `FinanceActionDock.tsx`:
/// Left circular glass sidebar trigger (Lists & Folders) + right contextual toolbar.
class PlannerActionDock extends StatelessWidget {
  final PlannerViewMode viewMode;
  final ValueChanged<PlannerViewMode> onChangeViewMode;
  final VoidCallback onOpenSidebar;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenSettings;
  final VoidCallback onAddTask;
  final bool isSearchOpen;
  final TextEditingController? searchController;
  final FocusNode? searchFocusNode;
  final VoidCallback? onCloseSearch;
  final ValueChanged<String>? onSearchChanged;
  final bool isTrashView;
  final bool hasTrashTasks;
  final VoidCallback? onEmptyTrash;
  final bool showMenuButton;

  const PlannerActionDock({
    super.key,
    required this.viewMode,
    required this.onChangeViewMode,
    required this.onOpenSidebar,
    required this.onOpenSearch,
    required this.onOpenSettings,
    required this.onAddTask,
    this.isSearchOpen = false,
    this.searchController,
    this.searchFocusNode,
    this.onCloseSearch,
    this.onSearchChanged,
    this.isTrashView = false,
    this.hasTrashTasks = false,
    this.onEmptyTrash,
    this.showMenuButton = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);

    if (isSearchOpen && searchController != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              gradient: c.pillSurfaceGradient,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: c.accent.withValues(alpha: 0.45),
              ),
              boxShadow: [
                BoxShadow(
                  color: c.isDark
                      ? Colors.black.withValues(alpha: 0.65)
                      : const Color(0x280F172A),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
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
                      hintText: 'Search tasks, #tags, notes...',
                      hintStyle:
                          TextStyle(fontSize: 13, color: c.textTertiary),
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
                if (searchController!.text.isNotEmpty)
                  TdPressable(
                    onTap: () {
                      searchController!.clear();
                      onSearchChanged?.call('');
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(
                        LucideIcons.rotateCcw,
                        size: 14,
                        color: c.textTertiary,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                TdPressable(
                  onTap: onCloseSearch,
                  child: Tooltip(
                    message: 'Close Search',
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.isDark
                            ? Colors.white.withValues(alpha: 0.10)
                            : Colors.black.withValues(alpha: 0.06),
                      ),
                      child: Icon(LucideIcons.x, size: 15, color: c.textPrimary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisAlignment: showMenuButton
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.center,
      children: [
        if (showMenuButton)
          // Left circular drawer trigger for Lists & Folders
          TdPressable(
            onTap: onOpenSidebar,
            child: Tooltip(
              message: 'Lists & Folders',
              child: ClipOval(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: c.pillSurfaceGradient,
                      border: Border.all(
                        color: c.isDark
                            ? c.glassCardBorder
                            : Colors.white.withValues(alpha: 0.78),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: c.isDark
                              ? Colors.black.withValues(alpha: 0.55)
                              : const Color(0x240F172A),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Icon(LucideIcons.menu, size: 18, color: c.textPrimary),
                  ),
                ),
              ),
            ),
          ),

        // Right contextual glass toolbar
        Flexible(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  gradient: c.pillSurfaceGradient,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: c.isDark
                        ? c.glassCardBorder
                        : Colors.white.withValues(alpha: 0.78),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: c.isDark
                          ? Colors.black.withValues(alpha: 0.55)
                          : const Color(0x240F172A),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // View Mode Segmented Pill (List / Board / Matrix)
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: c.isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ModePill(
                              icon: LucideIcons.layoutList,
                              label: 'List',
                              isSelected: viewMode == PlannerViewMode.list,
                              selectedColor: c.accent,
                              onTap: () => onChangeViewMode(PlannerViewMode.list),
                            ),
                            const SizedBox(width: 2),
                            _ModePill(
                              icon: LucideIcons.columns,
                              label: 'Board',
                              isSelected: viewMode == PlannerViewMode.kanban,
                              selectedColor: c.sky,
                              onTap: () =>
                                  onChangeViewMode(PlannerViewMode.kanban),
                            ),
                            const SizedBox(width: 2),
                            _ModePill(
                              icon: LucideIcons.layoutGrid,
                              label: 'Matrix',
                              isSelected: viewMode == PlannerViewMode.matrix,
                              selectedColor: c.emerald,
                              onTap: () =>
                                  onChangeViewMode(PlannerViewMode.matrix),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      _SecondaryCircleBtn(
                        icon: LucideIcons.search,
                        tooltip: 'Search Tasks',
                        onTap: onOpenSearch,
                      ),
                      const SizedBox(width: 4),
                      _SecondaryCircleBtn(
                        icon: LucideIcons.settings,
                        tooltip: 'Quick Add Settings',
                        onTap: onOpenSettings,
                      ),
                      const SizedBox(width: 4),
                      if (isTrashView && hasTrashTasks && onEmptyTrash != null)
                        _PrimaryCircleBtn(
                          icon: LucideIcons.trash2,
                          bgColor: c.rose,
                          fgColor: Colors.white,
                          tooltip: 'Empty Trash',
                          onTap: onEmptyTrash!,
                        )
                      else
                        _PrimaryCircleBtn(
                          icon: LucideIcons.plus,
                          bgColor: c.accent,
                          fgColor: Colors.white,
                          tooltip: 'New Task',
                          onTap: onAddTask,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SecondaryCircleBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _SecondaryCircleBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return TdPressable(
      onTap: onTap,
      child: Tooltip(
        message: tooltip,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c.isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.white.withValues(alpha: 0.65),
            border: Border.all(
              color: c.isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.08),
            ),
          ),
          child: Icon(icon, size: 15, color: c.textPrimary),
        ),
      ),
    );
  }
}

class _PrimaryCircleBtn extends StatelessWidget {
  final IconData icon;
  final Color bgColor;
  final Color fgColor;
  final String tooltip;
  final VoidCallback onTap;

  const _PrimaryCircleBtn({
    required this.icon,
    required this.bgColor,
    required this.fgColor,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TdPressable(
      onTap: onTap,
      child: Tooltip(
        message: tooltip,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: FinanceCategoryUtils.dynamicGradient(bgColor),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.22),
            ),
            boxShadow: [
              BoxShadow(
                color: bgColor.withValues(alpha: 0.32),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(icon, size: 16, color: fgColor),
        ),
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final Color selectedColor;
  final VoidCallback onTap;

  const _ModePill({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.selectedColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          gradient:
              isSelected ? FinanceCategoryUtils.dynamicGradient(selectedColor) : null,
          color: isSelected ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 12,
              color: isSelected ? Colors.white : c.textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isSelected ? Colors.white : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
