import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import 'finance_ui_primitives.dart';

/// Exact port of Web `FinanceActionDock.tsx`:
/// Left circular glass menu trigger + right contextual frosted glass pill toolbar.
class FinanceActionDock extends StatelessWidget {
  final FinanceTab activeTab;
  final int ledgerSubMode; // 0 = regular, 1 = capital
  final ValueChanged<int> onChangeLedgerSubMode;
  final bool ledgerFilterActive;
  final VoidCallback onOpenMobileSidebar;
  final VoidCallback onOpenSearch;
  final VoidCallback onAddTransaction;
  final VoidCallback onAddWallet;
  final VoidCallback onOpenLedgerFilters;
  final VoidCallback onOpenBudgetSettings;
  final VoidCallback onAddBudget;
  final VoidCallback onAddSavingsPot;
  final VoidCallback onAddBill;
  final VoidCallback onAddLoan;
  final VoidCallback onAddCategory;
  final bool isSearchOpen;
  final TextEditingController? searchController;
  final FocusNode? searchFocusNode;
  final VoidCallback? onCloseSearch;
  final ValueChanged<String>? onSearchChanged;
  final bool showMenuButton;

  const FinanceActionDock({
    super.key,
    required this.activeTab,
    required this.ledgerSubMode,
    required this.onChangeLedgerSubMode,
    required this.ledgerFilterActive,
    required this.onOpenMobileSidebar,
    required this.onOpenSearch,
    required this.onAddTransaction,
    required this.onAddWallet,
    required this.onOpenLedgerFilters,
    required this.onOpenBudgetSettings,
    required this.onAddBudget,
    required this.onAddSavingsPot,
    required this.onAddBill,
    required this.onAddLoan,
    required this.onAddCategory,
    this.isSearchOpen = false,
    this.searchController,
    this.searchFocusNode,
    this.onCloseSearch,
    this.onSearchChanged,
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
                      hintText: 'Search Finance, Food, bKash...',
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
                if (searchController!.text.isNotEmpty)
                  TdPressable(
                    onTap: () {
                      searchController!.clear();
                      onSearchChanged?.call('');
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(LucideIcons.rotateCcw, size: 14, color: c.textTertiary),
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
          // Left circular drawer trigger (`size-10 rounded-full`)
          TdPressable(
            onTap: onOpenMobileSidebar,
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

        // Right contextual glass toolbar with animated tab switch
        Flexible(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 140),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, anim) {
              return FadeTransition(
                opacity: anim,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.96, end: 1.0).animate(anim),
                  child: child,
                ),
              );
            },
            child: ClipRRect(
              key: ValueKey('${activeTab.name}_$ledgerSubMode'),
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
                      children: _buildActions(context, c),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildActions(BuildContext context, FinanceColors c) {
    final searchBtn = _SecondaryCircleBtn(
      icon: LucideIcons.search,
      tooltip: 'Search Finance',
      onTap: onOpenSearch,
    );

    switch (activeTab) {
      case FinanceTab.overview:
        return [
          searchBtn,
          const SizedBox(width: 4),
          _PrimaryCircleBtn(
            bgColor: const Color(0xFF06B6D4),
            fgColor: const Color(0xFF09090B),
            tooltip: 'Add Transaction',
            onTap: onAddTransaction,
          ),
        ];

      case FinanceTab.ledger:
        return [
          // Regular / Capital segmented pill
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
                _SubModePill(
                  label: 'Regular',
                  isSelected: ledgerSubMode == 0,
                  selectedColor: const Color(0xFF059669),
                  onTap: () => onChangeLedgerSubMode(0),
                ),
                const SizedBox(width: 2),
                _SubModePill(
                  label: 'Capital',
                  isSelected: ledgerSubMode == 1,
                  selectedColor: const Color(0xFF4F46E5),
                  onTap: () => onChangeLedgerSubMode(1),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          searchBtn,
          const SizedBox(width: 4),
          Stack(
            clipBehavior: Clip.none,
            children: [
              _SecondaryCircleBtn(
                icon: LucideIcons.slidersHorizontal,
                tooltip: 'Filter Transactions',
                onTap: onOpenLedgerFilters,
              ),
              if (ledgerFilterActive)
                Positioned(
                  top: 3,
                  right: 3,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: c.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 4),
          _PrimaryCircleBtn(
            bgColor: const Color(0xFF059669),
            fgColor: Colors.white,
            tooltip: ledgerSubMode == 1 ? 'Add Capital Entry' : 'Add Transaction',
            onTap: onAddTransaction,
          ),
        ];

      case FinanceTab.wallets:
        return [
          searchBtn,
          const SizedBox(width: 4),
          _PrimaryCircleBtn(
            bgColor: const Color(0xFF2563EB),
            fgColor: Colors.white,
            tooltip: 'New Wallet',
            onTap: onAddWallet,
          ),
        ];

      case FinanceTab.budgets:
        return [
          searchBtn,
          const SizedBox(width: 4),
          _SecondaryCircleBtn(
            icon: LucideIcons.settings,
            tooltip: 'Budget Settings',
            onTap: onOpenBudgetSettings,
          ),
          const SizedBox(width: 4),
          _PrimaryCircleBtn(
            bgColor: const Color(0xFFF59E0B),
            fgColor: const Color(0xFF09090B),
            tooltip: 'New Budget',
            onTap: onAddBudget,
          ),
        ];

      case FinanceTab.savings:
        return [
          searchBtn,
          const SizedBox(width: 4),
          _PrimaryCircleBtn(
            bgColor: const Color(0xFF0D9488),
            fgColor: Colors.white,
            tooltip: 'New Savings Pot',
            onTap: onAddSavingsPot,
          ),
        ];

      case FinanceTab.bills:
        return [
          searchBtn,
          const SizedBox(width: 4),
          _PrimaryCircleBtn(
            bgColor: const Color(0xFFE11D48),
            fgColor: Colors.white,
            tooltip: 'Add Bill / Deal',
            onTap: onAddBill,
          ),
        ];

      case FinanceTab.loans:
        return [
          searchBtn,
          const SizedBox(width: 4),
          _PrimaryCircleBtn(
            bgColor: const Color(0xFF4F46E5),
            fgColor: Colors.white,
            tooltip: 'Record Loan / Debt',
            onTap: onAddLoan,
          ),
        ];

      case FinanceTab.categories:
        return [
          searchBtn,
          const SizedBox(width: 4),
          _PrimaryCircleBtn(
            bgColor: const Color(0xFFC026D3),
            fgColor: Colors.white,
            tooltip: 'Create Category',
            onTap: onAddCategory,
          ),
        ];

      case FinanceTab.analytics:
        return [searchBtn];
    }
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
  final Color bgColor;
  final Color fgColor;
  final String tooltip;
  final VoidCallback onTap;

  const _PrimaryCircleBtn({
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
          child: Icon(LucideIcons.plus, size: 16, color: fgColor),
        ),
      ),
    );
  }
}

class _SubModePill extends StatelessWidget {
  final String label;
  final bool isSelected;
  final Color selectedColor;
  final VoidCallback onTap;

  const _SubModePill({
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
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          gradient: isSelected ? FinanceCategoryUtils.dynamicGradient(selectedColor) : null,
          color: isSelected ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : c.textSecondary,
          ),
        ),
      ),
    );
  }
}
