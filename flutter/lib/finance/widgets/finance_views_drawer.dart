import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import 'finance_top_nav.dart';
import 'finance_ui_primitives.dart';

/// Slide-over drawer matching Web `FinanceSidebar.tsx` on mobile (`<1024px`),
/// plus mobile Light/Dark theme & currency preference controls matching Web Settings/Sidebar.
class FinanceViewsDrawer extends ConsumerWidget {
  final FinanceTab activeTab;
  final ValueChanged<FinanceTab> onSelectTab;
  final int overdueBillsCount;
  final int activeLoansCount;
  final VoidCallback? onClose;
  final bool isDocked;

  const FinanceViewsDrawer({
    super.key,
    required this.activeTab,
    required this.onSelectTab,
    this.overdueBillsCount = 0,
    this.activeLoansCount = 0,
    this.onClose,
    this.isDocked = false,
  });

  static Future<void> show(
    BuildContext context, {
    required FinanceTab activeTab,
    required ValueChanged<FinanceTab> onSelectTab,
    int overdueBillsCount = 0,
    int activeLoansCount = 0,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Finance Views',
      barrierColor: Colors.black.withValues(alpha: 0.42),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, anim, _) => Theme(
        data: Theme.of(context),
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: (MediaQuery.sizeOf(ctx).width * 0.84).clamp(240.0, 320.0),
            height: double.infinity,
            child: Material(
              color: Colors.transparent,
              child: FinanceViewsDrawer(
                activeTab: activeTab,
                onSelectTab: (tab) {
                  Navigator.of(ctx).pop();
                  onSelectTab(tab);
                },
                overdueBillsCount: overdueBillsCount,
                activeLoansCount: activeLoansCount,
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (ctx, anim, _, child) {
        final offset = Tween<Offset>(
          begin: const Offset(-1, 0),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: anim, curve: const Cubic(0.16, 1, 0.3, 1)));
        return SlideTransition(position: offset, child: child);
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final themeMode = ref.watch(financeThemeModeProvider);
    final currency = ref.watch(financeCurrencyProvider);
    final isDark = themeMode == ThemeMode.dark;

    return Container(
      decoration: BoxDecoration(
        color: c.bgPrimary,
        border: Border(right: BorderSide(color: c.separator)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'FINANCE VIEWS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                        color: c.textTertiary,
                      ),
                    ),
                  ),
                  if (!isDocked)
                    IconButton(
                      onPressed: onClose ?? () => Navigator.of(context).pop(),
                      icon: Icon(LucideIcons.x, size: 18, color: c.textSecondary),
                    ),
                ],
              ),
            ),
            Divider(height: 1, color: c.separator),

            // 9 Finance Views
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(10),
                children: [
                  ...FinanceTabMeta.all.map((meta) {
                    final isActive = meta.tab == activeTab;
                    int? badge;
                    if (meta.tab == FinanceTab.bills && overdueBillsCount > 0) {
                      badge = overdueBillsCount;
                    } else if (meta.tab == FinanceTab.loans && activeLoansCount > 0) {
                      badge = activeLoansCount;
                    }

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: TdPressable(
                        onTap: () {
                          onSelectTab(meta.tab);
                          onClose?.call();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          decoration: BoxDecoration(
                            color: isActive ? c.bgSecondary : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isActive ? c.borderButton : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                meta.icon,
                                size: 16,
                                color: isActive
                                    ? (c.isDark ? meta.darkAccent : meta.lightAccent)
                                    : c.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  meta.label,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                                    color: isActive ? c.textPrimary : c.textSecondary,
                                  ),
                                ),
                              ),
                              if (badge != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: meta.tab == FinanceTab.bills
                                        ? c.roseSoft
                                        : c.bgPrimary,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: c.separator),
                                  ),
                                  child: Text(
                                    '$badge',
                                    style: FinanceTypography.mono(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: meta.tab == FinanceTab.bills
                                          ? c.rose
                                          : c.textSecondary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),

                  const SizedBox(height: 12),
                  Divider(height: 1, color: c.separator),
                  const SizedBox(height: 12),

                  // Theme Switcher (phone drawer only; tablet uses DesktopSidebar) & Currency
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!isDocked) ...[
                          Text(
                            'APPEARANCE',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.8,
                              color: c.textTertiary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          BoardSegmentedControl<ThemeMode>(
                            value: themeMode,
                            items: const [
                              (
                                value: ThemeMode.light,
                                label: 'Light',
                                icon: LucideIcons.sun,
                                activeColor: null,
                              ),
                              (
                                value: ThemeMode.dark,
                                label: 'Dark',
                                icon: LucideIcons.moon,
                                activeColor: null,
                              ),
                            ],
                            onChanged: (m) => ref.read(financeThemeModeProvider.notifier).setMode(m),
                          ),
                          const SizedBox(height: 14),
                        ],
                        Text(
                          'CURRENCY',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.8,
                            color: c.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: FinanceCurrencyNotifier.validCurrencies.map((code) {
                            final selected = currency == code;
                            return GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                ref.read(financeCurrencyProvider.notifier).setCurrency(code);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: selected ? c.accent : c.bgSecondary,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: selected ? c.accent : c.borderButton,
                                  ),
                                ),
                                child: Text(
                                  '${financeCurrencySymbol(code)} $code',
                                  style: FinanceTypography.mono(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: selected ? Colors.white : c.textSecondary,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Back to Home Hub footer (phone drawer only; tablet uses DesktopSidebar)
            if (!isDocked) ...[
              Divider(height: 1, color: c.separator),
              Padding(
                padding: const EdgeInsets.all(12),
                child: TdPressable(
                  onTap: () {
                    if (onClose != null) {
                      onClose!();
                      context.go('/home');
                    } else {
                      Navigator.of(context).pop();
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/home');
                      }
                    }
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: c.bgSecondary,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.borderButton),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isDark ? LucideIcons.layoutGrid : LucideIcons.arrowLeft,
                          size: 15,
                          color: c.textPrimary,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Back to LifeSolver Hub',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
