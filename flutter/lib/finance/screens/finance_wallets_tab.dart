import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';
import '../sheets/manage_account_sheet.dart';
import '../sheets/transfer_funds_sheet.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_custom_meta.dart';
import '../widgets/finance_responsive_grid.dart';
import '../widgets/finance_ui_primitives.dart';

/// 1-to-1 port of Web `WalletsPanel.tsx` for mobile Finance, with compact expandable rows.
class FinanceWalletsTab extends ConsumerStatefulWidget {
  final VoidCallback? onAddWallet;
  final void Function(FinancialAccount account, {String section})? onEditWallet;
  final ValueChanged<FinancialAccount?>? onTransfer;

  const FinanceWalletsTab({
    super.key,
    this.onAddWallet,
    this.onEditWallet,
    this.onTransfer,
  });

  @override
  ConsumerState<FinanceWalletsTab> createState() => _FinanceWalletsTabState();
}

class _FinanceWalletsTabState extends ConsumerState<FinanceWalletsTab> {
  final Set<String> _expandedWalletIds = {};

  void _toggleWallet(String id) {
    setState(() {
      if (_expandedWalletIds.contains(id)) {
        _expandedWalletIds.remove(id);
      } else {
        _expandedWalletIds.add(id);
      }
    });
  }

  Uint8List? _decodeDataUrl(String? dataUrl) {
    if (dataUrl == null || dataUrl.isEmpty) return null;
    try {
      final idx = dataUrl.indexOf(',');
      final b64 = idx != -1 ? dataUrl.substring(idx + 1) : dataUrl;
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final currency = ref.watch(financeCurrencyProvider);
    ref.watch(financeMetaVersionProvider);
    final accountsAsync = ref.watch(accountsProvider);
    final accounts = accountsAsync.valueOrNull ?? const <FinancialAccount>[];
    final isLoading = accountsAsync.isLoading && accounts.isEmpty;

    final activeWallets = accounts.where((a) => a.isActive).toList();
    final creditCards = activeWallets.where((a) => a.isCreditCard).toList();
    final totalCreditLimit = creditCards.fold<double>(
      0.0,
      (sum, card) => sum + (card.creditLimit ?? 0.0),
    );

    void triggerAdd() {
      if (widget.onAddWallet != null) {
        widget.onAddWallet!();
      } else {
        ManageAccountSheet.show(context);
      }
    }

    void triggerEdit(FinancialAccount acc, {String section = 'details'}) {
      if (widget.onEditWallet != null) {
        widget.onEditWallet!(acc, section: section);
      } else {
        ManageAccountSheet.show(
          context,
          accountToEdit: acc,
          initialSection: section,
        );
      }
    }

    void triggerTransfer(FinancialAccount acc) {
      if (widget.onTransfer != null) {
        widget.onTransfer!(acc);
      } else {
        TransferFundsSheet.show(context, sourceAccount: acc);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── 3-Col Wallets | Credit Cards | Credit Limit SpotlightCard ──
        SpotlightCard(
          spotlightColor: c.sky.withValues(alpha: 0.14),
          borderRadius: 24,
          tintGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              c.sky.withValues(alpha: 0.04),
              Colors.transparent,
              c.indigo.withValues(alpha: 0.04),
            ],
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                _WalletSummaryCell(
                  icon: LucideIcons.wallet,
                  iconColor: c.sky,
                  label: 'Wallets',
                  value: '${activeWallets.length}',
                ),
                VerticalDivider(width: 1, color: c.separator),
                _WalletSummaryCell(
                  icon: LucideIcons.creditCard,
                  iconColor: c.indigo,
                  label: 'Credit Cards',
                  value: '${creditCards.length}',
                ),
                VerticalDivider(width: 1, color: c.separator),
                _WalletSummaryCell(
                  icon: LucideIcons.palette,
                  iconColor: c.fuchsia,
                  label: 'Credit Limit',
                  value: formatFinanceCurrency(totalCreditLimit, currency),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        if (isLoading)
          FinanceGlassCard(
            borderRadius: 24,
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                'Loading wallets...',
                style: FinanceTypography.body(fontSize: 13, color: c.textSecondary),
              ),
            ),
          )
        else if (activeWallets.isEmpty)
          FinanceGlassCard(
            borderRadius: 24,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
            child: Column(
              children: [
                Icon(LucideIcons.creditCard, size: 28, color: c.textTertiary),
                const SizedBox(height: 10),
                Text(
                  'No wallets yet',
                  style: FinanceTypography.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Add a credit card, bank account, cash wallet, or mobile wallet.',
                  textAlign: TextAlign.center,
                  style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                ),
                const SizedBox(height: 14),
                BoardButton(
                  label: 'Add Wallet',
                  height: 38,
                  leadingIcon: LucideIcons.plus,
                  onPressed: triggerAdd,
                ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final isMultiCol = constraints.maxWidth >= 500;
              final walletCards = List.generate(activeWallets.length, (idx) {
                final acc = activeWallets[idx];
                final isExpanded = isMultiCol || _expandedWalletIds.contains(acc.id);
                final meta = FinanceCustomMetaStore.getAccountVisualMeta(acc.id);
                final cardImgBytes = _decodeDataUrl(meta.customCardImageDataUrl);
                final iconImgBytes = _decodeDataUrl(meta.customIconDataUrl);
                final double creditLimit = acc.creditLimit ?? 0.0;
                final double creditUsed = acc.creditUsed;
                final int utilization = creditLimit > 0
                    ? ((creditUsed / creditLimit) * 100).round().clamp(0, 100)
                    : 0;

                final inner = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!isMultiCol)
                    // ── Compact Wallet Row with Down Chevron (∨) ──
                    TdPressable(
                      onTap: () => _toggleWallet(acc.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                gradient: cardImgBytes == null ? acc.cardGradient : null,
                                color: cardImgBytes != null ? c.bgTertiary : null,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.16),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: iconImgBytes != null
                                  ? Image.memory(iconImgBytes, fit: BoxFit.cover)
                                  : Icon(acc.iconData, size: 17, color: Colors.white),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    acc.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: FinanceTypography.display(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    acc.typeLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: c.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              formatFinanceCurrency(acc.currentBalance, acc.currency),
                              style: FinanceTypography.mono(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: acc.currentBalance < 0 ? c.rose : c.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            AnimatedRotation(
                              turns: isExpanded ? 0.5 : 0.0,
                              duration: const Duration(milliseconds: 220),
                              curve: const Cubic(0.16, 1, 0.3, 1),
                              child: Icon(
                                LucideIcons.chevronDown,
                                size: 17,
                                color: c.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ── Expanded Full-Color Visual Wallet Card ──
                    TdSectionCollapse(
                      expanded: isExpanded,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ── .hisab-card visual wallet card ──
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                gradient: cardImgBytes == null ? acc.cardGradient : null,
                                image: cardImgBytes != null
                                    ? DecorationImage(
                                        image: MemoryImage(cardImgBytes),
                                        fit: BoxFit.cover,
                                      )
                                    : null,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.20),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.16),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  gradient: cardImgBytes != null
                                      ? LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            const Color(0xFF0A0C14)
                                                .withValues(alpha: 0.58),
                                            const Color(0xFF0A0C14)
                                                .withValues(alpha: 0.38),
                                          ],
                                        )
                                      : null,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 36,
                                                height: 36,
                                                decoration: BoxDecoration(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.20),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: Colors.white
                                                        .withValues(alpha: 0.25),
                                                  ),
                                                ),
                                                clipBehavior: Clip.antiAlias,
                                                child: iconImgBytes != null
                                                    ? Image.memory(
                                                        iconImgBytes,
                                                        fit: BoxFit.cover,
                                                      )
                                                    : Icon(
                                                        acc.iconData,
                                                        size: 16,
                                                        color: Colors.white,
                                                      ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      acc.name,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: FinanceTypography.display(
                                                        fontSize: 14,
                                                        fontWeight: FontWeight.w700,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 1),
                                                    Text(
                                                      '${acc.typeLabel} · ${acc.currency}',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        color: Colors.white
                                                            .withValues(alpha: 0.80),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            _CardCircleButton(
                                              icon: LucideIcons.palette,
                                              tooltip: 'Customize card design',
                                              onTap: () =>
                                                  triggerEdit(acc, section: 'style'),
                                            ),
                                            const SizedBox(width: 6),
                                            _CardCircleButton(
                                              icon: LucideIcons.pencil,
                                              tooltip: 'Edit ${acc.name}',
                                              onTap: () =>
                                                  triggerEdit(acc, section: 'details'),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 20),
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            formatFinanceCurrency(
                                              acc.currentBalance,
                                              acc.currency,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: FinanceTypography.mono(
                                              fontSize: 20,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        if (creditLimit > 0) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  Colors.white.withValues(alpha: 0.20),
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              'Limit ${formatFinanceCurrency(creditLimit, acc.currency)}',
                                              style: FinanceTypography.mono(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            if (creditLimit > 0) ...[
                              const SizedBox(height: 12),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Credit utilization',
                                          style: FinanceTypography.mono(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            color: c.textSecondary,
                                          ),
                                        ),
                                        Text(
                                          '$utilization%',
                                          style: FinanceTypography.mono(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: c.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: Container(
                                        height: 6,
                                        width: double.infinity,
                                        color: c.bgTertiary,
                                        child: FractionallySizedBox(
                                          alignment: Alignment.centerLeft,
                                          widthFactor:
                                              (utilization / 100.0).clamp(0.0, 1.0),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: c.indigo,
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            const SizedBox(height: 12),
                            // ── Transfer / Edit / Delete Footer ──
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    _FooterActionPill(
                                      icon: LucideIcons.arrowRightLeft,
                                      label: 'Transfer',
                                      onTap: () => triggerTransfer(acc),
                                    ),
                                    const SizedBox(width: 8),
                                    _FooterActionPill(
                                      icon: LucideIcons.pencil,
                                      label: 'Edit',
                                      onTap: () =>
                                          triggerEdit(acc, section: 'details'),
                                    ),
                                  ],
                                ),
                                TdPressable(
                                  onTap: () => _confirmDelete(context, ref, acc),
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Center(
                                      child: Icon(
                                        LucideIcons.trash2,
                                        size: 15,
                                        color: c.textTertiary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    if (!isMultiCol && idx < activeWallets.length - 1)
                      Padding(
                        padding: const EdgeInsets.only(left: 64, right: 14),
                        child: Divider(
                          height: 1,
                          thickness: 0.8,
                          color: c.separator,
                        ),
                      ),
                  ],
                );

                if (isMultiCol) {
                  return FinanceGlassCard(
                    borderRadius: 20,
                    padding: const EdgeInsets.only(top: 12),
                    child: inner,
                  );
                }
                return inner;
              });

              if (isMultiCol) {
                return FinanceResponsiveGrid(
                  spacing: 12,
                  children: walletCards,
                );
              }
              return FinanceGlassCard(
                borderRadius: 20,
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: walletCards,
                ),
              );
            },
          ),
      ],
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    FinancialAccount acc,
  ) async {
    final c = FinanceColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.bgFull,
        title: Text(
          'Delete Wallet',
          style: FinanceTypography.display(fontSize: 17, color: c.textPrimary),
        ),
        content: Text(
          'Delete wallet "${acc.name}"? Existing ledger transactions remain intact.',
          style: FinanceTypography.body(fontSize: 14, color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Delete',
              style: TextStyle(color: c.rose, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await ref.read(accountsProvider.notifier).deleteAccount(acc.id);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete wallet: $e')),
          );
        }
      }
    }
  }
}

class _WalletSummaryCell extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _WalletSummaryCell({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 12, color: iconColor),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FinanceTypography.body(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            FlipCounter(
              value: value,
              style: FinanceTypography.mono(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardCircleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _CardCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: TdPressable(
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Icon(icon, size: 14, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _FooterActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _FooterActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return TdPressable(
      onTap: onTap,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: c.bgSecondary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.borderButton),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: c.textPrimary),
            const SizedBox(width: 6),
            Text(
              label,
              style: FinanceTypography.body(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
