import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_custom_meta.dart';
import 'finance_ui_primitives.dart';

/// Human-readable account type labels matching Web `ACCOUNT_TYPE_LABELS`.
const Map<String, String> kAccountTypeLabels = {
  'bank': 'Bank Account',
  'mobile_wallet': 'Mobile Wallet',
  'online_wallet': 'Online Wallet',
  'cash': 'Cash',
  'credit_card': 'Credit Card',
  'savings': 'Savings',
  'fdr': 'FDR',
  'dps': 'DPS',
  'crypto': 'Crypto',
  'investment': 'Investment',
  'custom': 'Custom',
};

/// Exact port of Web `AccountsCarousel.tsx`:
/// Stacked vertical deck with peek cards, front card actions (Cycle, Funds, Transfer, Edit),
/// Account Detail Bottom Sheet, and Quick Add Funds Modal.
class AccountsCarouselWidget extends ConsumerStatefulWidget {
  final List<FinancialAccount> accounts;
  final String? selectedAccountId;
  final ValueChanged<String?> onSelectAccount;
  final VoidCallback onAddNewAccount;
  final void Function(FinancialAccount acc, String section) onEditAccount; // 'details' | 'style'
  final ValueChanged<FinancialAccount> onTransfer;
  final ValueChanged<FinancialAccount>? onAddFunds;
  final bool isLoading;
  final bool? hideBalances;

  const AccountsCarouselWidget({
    super.key,
    required this.accounts,
    required this.selectedAccountId,
    required this.onSelectAccount,
    required this.onAddNewAccount,
    required this.onEditAccount,
    required this.onTransfer,
    this.onAddFunds,
    this.isLoading = false,
    this.hideBalances,
  });

  @override
  ConsumerState<AccountsCarouselWidget> createState() =>
      _AccountsCarouselWidgetState();
}

class _AccountsCarouselWidgetState
    extends ConsumerState<AccountsCarouselWidget> {
  static const double _peekHeight = 42.0;
  static const double _frontCardHeight = 156.0;
  static const int _maxVisibleDeck = 5;

  String? _frontAccountId;
  bool _showAllAccounts = false;

  @override
  void initState() {
    super.initState();
    final active = widget.accounts.where((a) => a.isActive).toList();
    _frontAccountId = widget.selectedAccountId ?? active.firstOrNull?.id;
  }

  @override
  void didUpdateWidget(covariant AccountsCarouselWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final active = widget.accounts.where((a) => a.isActive).toList();
    if (widget.selectedAccountId != null &&
        widget.selectedAccountId != oldWidget.selectedAccountId &&
        active.any((a) => a.id == widget.selectedAccountId)) {
      _frontAccountId = widget.selectedAccountId;
    }
  }

  List<FinancialAccount> get _activeAccounts =>
      widget.accounts.where((a) => a.isActive).toList();

  String? _resolveFrontId(List<FinancialAccount> active) {
    if (active.isEmpty) return null;
    if (_frontAccountId != null && active.any((a) => a.id == _frontAccountId)) {
      return _frontAccountId;
    }
    return active.first.id;
  }

  void _cycleFront(List<FinancialAccount> active, String? resolvedFrontId) {
    if (active.length <= 1) return;
    HapticFeedback.selectionClick();
    final currentIdx = active.indexWhere((a) => a.id == resolvedFrontId);
    final nextIdx = (currentIdx + 1) % active.length;
    final nextId = active[nextIdx].id;
    setState(() => _frontAccountId = nextId);
    widget.onSelectAccount(nextId);
  }

  void _handleOpenAddFunds(FinancialAccount account) {
    if (widget.onAddFunds != null) {
      widget.onAddFunds!(account);
      return;
    }
    _showQuickAddFundsModal(account);
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    ref.watch(financeMetaVersionProvider);
    final bool hideBalances =
        widget.hideBalances ?? ref.watch(hideBalanceProvider);

    final activeAccounts = _activeAccounts;
    final resolvedFrontId = _resolveFrontId(activeAccounts);

    final List<FinancialAccount> deckAccounts;
    if (activeAccounts.isEmpty || resolvedFrontId == null) {
      deckAccounts = const [];
    } else {
      final frontAcc = activeAccounts.firstWhere(
        (a) => a.id == resolvedFrontId,
        orElse: () => activeAccounts.first,
      );
      final backAccounts =
          activeAccounts.where((a) => a.id != frontAcc.id).toList();
      final visibleBack = _showAllAccounts
          ? backAccounts
          : backAccounts.take(_maxVisibleDeck - 1).toList();
      deckAccounts = [...visibleBack, frontAcc];
    }

    final stackHeight = deckAccounts.isNotEmpty
        ? (deckAccounts.length - 1) * _peekHeight + _frontCardHeight
        : _frontCardHeight;
    final hiddenCount = math.max(0, activeAccounts.length - _maxVisibleDeck);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Header Row ──
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'My wallets (${activeAccounts.length})',
                style: FinanceTypography.display(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: c.textPrimary,
                ),
              ),
              TdPressable(
                onTap: widget.onAddNewAccount,
                borderRadius: BorderRadius.circular(999),
                child: FinanceGlassPill(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.plus, size: 14, color: c.textPrimary),
                      const SizedBox(width: 5),
                      Text(
                        'Add',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ── Stacked Vertical Card Deck ──
        if (widget.isLoading && activeAccounts.isEmpty)
          Container(
            height: _frontCardHeight,
            decoration: BoxDecoration(
              color: c.bgSecondary,
              borderRadius: BorderRadius.circular(16),
            ),
          )
        else if (activeAccounts.isEmpty)
          Container(
            constraints: const BoxConstraints(minHeight: _frontCardHeight),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: c.bgSecondary.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: c.separator,
                style: BorderStyle.solid,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'No active wallets yet',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Add your bank, credit card, mobile wallet, or cash vault to get started.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: c.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                BoardButton(
                  label: 'Add Wallet',
                  leadingIcon: LucideIcons.plus,
                  customColor: c.cyan,
                  height: 36,
                  onPressed: widget.onAddNewAccount,
                ),
              ],
            ),
          )
        else
          Column(
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: c.shadowColor,
                      blurRadius: c.isDark ? 24 : 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: const Cubic(0.22, 1, 0.36, 1),
                    height: stackHeight,
                    child: Stack(
                      children: List.generate(deckAccounts.length, (index) {
                        final account = deckAccounts[index];
                        final isFront = index == deckAccounts.length - 1;
                        return AnimatedPositioned(
                          key: ValueKey<String>(account.id),
                          duration: const Duration(milliseconds: 300),
                          curve: const Cubic(0.22, 1, 0.36, 1),
                          top: index * _peekHeight,
                          left: 0,
                          right: 0,
                          height: _frontCardHeight,
                          child: _buildDeckCard(
                            context,
                            account: account,
                            isFront: isFront,
                            hideBalances: hideBalances,
                            canCycle: activeAccounts.length > 1,
                            onCycle: () =>
                                _cycleFront(activeAccounts, resolvedFrontId),
                            onTap: () {
                              if (!isFront) {
                                HapticFeedback.selectionClick();
                                setState(() => _frontAccountId = account.id);
                                widget.onSelectAccount(account.id);
                              } else {
                                HapticFeedback.selectionClick();
                                _showAccountDetailSheet(account, hideBalances);
                              }
                            },
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
              if (hiddenCount > 0) ...[
                const SizedBox(height: 8),
                TdPressable(
                  onTap: () =>
                      setState(() => _showAllAccounts = !_showAllAccounts),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 32),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: c.bgPrimary,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.separator),
                    ),
                    child: Text(
                      _showAllAccounts ? 'Show fewer' : '+$hiddenCount more',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }

  Widget _buildDeckCard(
    BuildContext context, {
    required FinancialAccount account,
    required bool isFront,
    required bool hideBalances,
    required bool canCycle,
    required VoidCallback onCycle,
    required VoidCallback onTap,
  }) {
    final visualMeta = FinanceCustomMetaStore.getAccountVisualMeta(account.id);
    final hasCustomCard = visualMeta.customCardImageDataUrl != null &&
        visualMeta.customCardImageDataUrl!.isNotEmpty;
    final typeLabel = kAccountTypeLabels[account.type] ?? account.typeLabel;
    final formattedBalance = hideBalances
        ? '••••••'
        : formatFinanceCurrency(account.currentBalance, account.currency);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: hasCustomCard ? null : account.cardGradient,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.20)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isFront ? 0.35 : 0.22),
              blurRadius: isFront ? 24 : 12,
              offset: Offset(0, isFront ? 10 : 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              // Custom Card Background Image + Scrim
              if (hasCustomCard) ...[
                Positioned.fill(
                  child: _buildDataOrNetworkImage(
                    visualMeta.customCardImageDataUrl!,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned.fill(
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0x940A0C14),
                          Color(0x610A0C14),
                        ],
                      ),
                    ),
                  ),
                ),
              ] else ...[
                // Diagonal soft sheen + watermark icon
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white.withValues(alpha: 0.16),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.15),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -16,
                  right: -12,
                  child: IgnorePointer(
                    child: Icon(
                      account.iconData,
                      size: 112,
                      color: Colors.white.withValues(alpha: 0.10),
                    ),
                  ),
                ),
              ],

              // Card Content
              if (!isFront)
                SizedBox(
                  height: _peekHeight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              _buildCardAvatar(
                                account,
                                visualMeta,
                                size: 20,
                                iconSize: 15,
                                radius: 6,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  account.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          formattedBalance,
                          style: FinanceTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Top row: avatar + name/subtitle + cycle button
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.20),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            alignment: Alignment.center,
                            child: _buildCardAvatar(
                              account,
                              visualMeta,
                              size: 36,
                              iconSize: 16,
                              radius: 12,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  account.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                    color: Colors.white,
                                    height: 1.15,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  '$typeLabel · Tap card for details',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.85),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (canCycle) ...[
                            const SizedBox(width: 8),
                            TdPressable(
                              onTap: onCycle,
                              borderRadius: BorderRadius.circular(999),
                              child: Tooltip(
                                message: 'Cycle accounts',
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.18),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: const Icon(
                                    LucideIcons.chevronsUpDown,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),

                      // Bottom row: Balance + Funds / Transfer / Edit pills
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                formattedBalance,
                                style: FinanceTypography.mono(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.4,
                                  height: 1.0,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _CardActionPill(
                                icon: LucideIcons.plus,
                                label: 'Funds',
                                onTap: () => _handleOpenAddFunds(account),
                              ),
                              const SizedBox(width: 6),
                              _CardActionPill(
                                icon: LucideIcons.arrowRightLeft,
                                label: 'Transfer',
                                onTap: () => widget.onTransfer(account),
                              ),
                              const SizedBox(width: 6),
                              _CardActionPill(
                                icon: LucideIcons.pencil,
                                tooltip: 'Edit ${account.name}',
                                onTap: () =>
                                    widget.onEditAccount(account, 'details'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardAvatar(
    FinancialAccount account,
    AccountVisualMeta visualMeta, {
    required double size,
    required double iconSize,
    required double radius,
  }) {
    if (visualMeta.customIconDataUrl != null &&
        visualMeta.customIconDataUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: size,
          height: size,
          child: _buildDataOrNetworkImage(
            visualMeta.customIconDataUrl!,
            fit: BoxFit.cover,
          ),
        ),
      );
    }
    return Icon(account.iconData, size: iconSize, color: Colors.white);
  }

  Widget _buildDataOrNetworkImage(String uri, {BoxFit fit = BoxFit.cover}) {
    if (uri.startsWith('data:image')) {
      final commaIdx = uri.indexOf(',');
      if (commaIdx != -1) {
        try {
          final Uint8List bytes = base64Decode(uri.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            fit: fit,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          );
        } catch (_) {
          return const SizedBox.shrink();
        }
      }
    }
    return Image.network(
      uri,
      fit: fit,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );
  }

  // ── Account Detail Bottom Sheet ──
  void _showAccountDetailSheet(FinancialAccount account, bool hideBalances) {
    final typeLabel = kAccountTypeLabels[account.type] ?? account.typeLabel;
    final detailMeta = FinanceCustomMetaStore.getAccountVisualMeta(account.id);
    final hasCustomCard = detailMeta.customCardImageDataUrl != null &&
        detailMeta.customCardImageDataUrl!.isNotEmpty;

    FinanceModalSheet.show<void>(
      context,
      builder: (sheetCtx) {
        final c = FinanceColors.of(sheetCtx);
        final balStr = hideBalances
            ? '••••••'
            : formatFinanceCurrency(account.currentBalance, account.currency);

        return FinanceModalSheet(
          title: account.name,
          footer: Row(
            children: [
              BoardButton(
                label: '+ Funds',
                variant: 'secondary',
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  _handleOpenAddFunds(account);
                },
              ),
              const SizedBox(width: 8),
              BoardButton(
                label: 'Transfer',
                variant: 'secondary',
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  widget.onTransfer(account);
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BoardButton(
                  label: 'Customize / Edit',
                  variant: 'primary',
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    widget.onEditAccount(account, 'details');
                  },
                ),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  '$typeLabel · ${account.currency}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: c.textSecondary,
                  ),
                ),
              ),

              // Visual Card Preview
              Container(
                decoration: BoxDecoration(
                  gradient: hasCustomCard ? null : account.cardGradient,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.20),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    if (hasCustomCard) ...[
                      Positioned.fill(
                        child: _buildDataOrNetworkImage(
                          detailMeta.customCardImageDataUrl!,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned.fill(
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0x990A0C14),
                                Color(0x660A0C14),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.20),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.25),
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      alignment: Alignment.center,
                                      child: _buildCardAvatar(
                                        account,
                                        detailMeta,
                                        size: 40,
                                        iconSize: 20,
                                        radius: 12,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            account.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white,
                                            ),
                                          ),
                                          Text(
                                            (account.subtype != null &&
                                                    account.subtype!.isNotEmpty)
                                                ? account.subtype!.toUpperCase()
                                                : typeLabel,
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
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.20),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  account.currency,
                                  style: FinanceTypography.mono(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'AVAILABLE BALANCE',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.75),
                            ),
                          ),
                          const SizedBox(height: 2),
                          FlipCounter(
                            value: balStr,
                            style: FinanceTypography.mono(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Account Specifications
              Container(
                decoration: BoxDecoration(
                  color: c.bgSecondary,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.separator),
                ),
                child: Column(
                  children: [
                    _SpecRow(
                      label: 'Initial Balance',
                      value: formatFinanceCurrency(
                        account.initialBalance,
                        account.currency,
                      ),
                      isMono: true,
                    ),
                    if ((account.creditLimit ?? 0) > 0) ...[
                      Divider(height: 1, color: c.separator),
                      _SpecRow(
                        label: 'Credit Limit',
                        value: formatFinanceCurrency(
                          account.creditLimit!,
                          account.currency,
                        ),
                        isMono: true,
                      ),
                    ],
                    Divider(height: 1, color: c.separator),
                    _SpecRow(
                      label: 'Net Worth Inclusion',
                      value: account.excludeFromNetWorth
                          ? 'Excluded'
                          : 'Included',
                    ),
                    Divider(height: 1, color: c.separator),
                    InkWell(
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        widget.onEditAccount(account, 'style');
                      },
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Card Design',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: c.textSecondary,
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.image,
                                  size: 14,
                                  color: c.textTertiary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  hasCustomCard
                                      ? 'Custom Image'
                                      : 'Gradient Tone',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── Quick Add Funds Modal ──
  void _showQuickAddFundsModal(FinancialAccount account) {
    FinanceModalSheet.show<void>(
      context,
      builder: (_) => _QuickAddFundsSheetBody(account: account),
    );
  }
}

class _CardActionPill extends StatelessWidget {
  final IconData icon;
  final String? label;
  final String? tooltip;
  final VoidCallback onTap;

  const _CardActionPill({
    required this.icon,
    this.label,
    this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pill = TdPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        constraints: BoxConstraints(
          minHeight: 34,
          minWidth: label == null ? 34 : 0,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: label == null ? 8 : 10,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 12, color: Colors.white),
            if (label != null) ...[
              const SizedBox(width: 4),
              Text(
                label!,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: pill);
    }
    return pill;
  }
}

class _SpecRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isMono;

  const _SpecRow({
    required this.label,
    required this.value,
    this.isMono = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: c.textSecondary,
            ),
          ),
          Text(
            value,
            style: isMono
                ? FinanceTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  )
                : TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: c.textPrimary,
                  ),
          ),
        ],
      ),
    );
  }
}

class _QuickAddFundsSheetBody extends ConsumerStatefulWidget {
  final FinancialAccount account;

  const _QuickAddFundsSheetBody({required this.account});

  @override
  ConsumerState<_QuickAddFundsSheetBody> createState() =>
      _QuickAddFundsSheetBodyState();
}

class _QuickAddFundsSheetBodyState
    extends ConsumerState<_QuickAddFundsSheetBody> {
  final _amountCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController(text: 'Top-up funds');
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amountNum = double.tryParse(_amountCtrl.text.trim());
    if (amountNum == null || amountNum <= 0) {
      setState(() => _error = 'Please enter an amount greater than zero');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final newTotal = widget.account.currentBalance + amountNum;
      final reasonText = _reasonCtrl.text.trim();
      await ref.read(accountsProvider.notifier).adjustBalance(
            widget.account.id,
            newTotal,
            reason: reasonText.isEmpty ? 'Quick funds deposit' : reasonText,
            logTransaction: true,
          );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err.toString().replaceFirst('Exception: ', '');
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final parsedAmount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;

    return FinanceModalSheet(
      title: 'Add Funds · ${widget.account.name}',
      footer: Row(
        children: [
          BoardButton(
            label: 'Cancel',
            variant: 'secondary',
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: BoardButton(
              label: _submitting ? 'Depositing...' : 'Confirm Deposit',
              leadingIcon: LucideIcons.check,
              variant: 'primary',
              loading: _submitting,
              onPressed: _submit,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.roseSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.rose.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.alertCircle, size: 16, color: c.rose),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(fontSize: 12, color: c.rose),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          FieldLabel('Amount (${widget.account.currency})'),
          TextField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: FinanceTypography.mono(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
            decoration: const InputDecoration(hintText: 'e.g. 500'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          const FieldLabel('Reason / Note'),
          TextField(
            controller: _reasonCtrl,
            decoration: const InputDecoration(
              hintText: 'e.g. Bank deposit, Salary split',
            ),
          ),
          if (parsedAmount > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.emeraldSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.emerald.withValues(alpha: 0.25)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Updated balance',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: c.emerald,
                    ),
                  ),
                  Text(
                    formatFinanceCurrency(
                      widget.account.currentBalance + parsedAmount,
                      widget.account.currency,
                    ),
                    style: FinanceTypography.mono(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.emerald,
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
}
