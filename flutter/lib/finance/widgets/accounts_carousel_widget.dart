import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';

class AccountsCarouselWidget extends ConsumerStatefulWidget {
  final VoidCallback onAddAccount;
  final Function(FinancialAccount) onTransfer;
  final Function(FinancialAccount) onAdjust;
  final VoidCallback? onSeeAll;
  final Function(FinancialAccount)? onOpenAccount;

  const AccountsCarouselWidget({
    super.key,
    required this.onAddAccount,
    required this.onTransfer,
    required this.onAdjust,
    this.onSeeAll,
    this.onOpenAccount,
  });

  @override
  ConsumerState<AccountsCarouselWidget> createState() => _AccountsCarouselWidgetState();
}

class _AccountsCarouselWidgetState extends ConsumerState<AccountsCarouselWidget> {
  String? _frontAccountId;

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountsProvider);
    final selectedAccountId = ref.watch(selectedAccountFilterProvider);
    final hideBalance = ref.watch(hideBalanceProvider);

    return accountsAsync.when(
      loading: () => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (accounts) {
        if (accounts.isEmpty) {
          return _buildEmptyDeck(context);
        }

        final visible = accounts.take(5).toList();
        final extraCount = accounts.length - visible.length;

        // Ensure front account defaults to the last visible card (bottom-most in stack)
        final effectiveFrontId = visible.any((a) => a.id == _frontAccountId)
            ? _frontAccountId!
            : visible.last.id;

        final ordered = [
          ...visible.where((a) => a.id != effectiveFrontId),
          visible.firstWhere((a) => a.id == effectiveFrontId),
        ];

        const double peekOffset = 40.0;
        const double frontHeight = 148.0;
        final double stackHeight = (ordered.length - 1) * peekOffset + frontHeight;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row: My accounts (N) | See all ->
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'My accounts (${accounts.length})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: CyberNoirTheme.textPrimary,
                    ),
                  ),
                  InkWell(
                    onTap: widget.onSeeAll,
                    borderRadius: BorderRadius.circular(10),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'See all',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: CyberNoirTheme.emeraldGreen,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(LucideIcons.arrowRight, size: 14, color: CyberNoirTheme.emeraldGreen),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Stacked Card Deck (Bencho tactile spring physics)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: CyberNoirTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: CyberNoirTheme.borderSubtle),
                ),
                child: SizedBox(
                  height: stackHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: List.generate(ordered.length, (idx) {
                      final acc = ordered[idx];
                      final isFront = idx == ordered.length - 1;
                      return AnimatedPositioned(
                        key: ValueKey<String>(acc.id),
                        duration: const Duration(milliseconds: 320),
                        curve: const Cubic(0.22, 1, 0.36, 1),
                        top: idx * peekOffset,
                        left: 0,
                        right: 0,
                        height: frontHeight,
                        child: _buildDeckCard(
                          context,
                          account: acc,
                          isFront: isFront,
                          hideBalance: hideBalance,
                          onCycleNext: () {
                            if (ordered.length > 1) {
                              HapticFeedback.selectionClick();
                              setState(() => _frontAccountId = ordered.first.id);
                            }
                          },
                          onTap: () {
                            if (!isFront) {
                              HapticFeedback.selectionClick();
                              setState(() => _frontAccountId = acc.id);
                            } else {
                              widget.onOpenAccount?.call(acc);
                            }
                          },
                          onLongPress: () {
                            HapticFeedback.mediumImpact();
                            widget.onOpenAccount?.call(acc);
                          },
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Hint & +N more footer
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Row(
                      children: [
                        Icon(LucideIcons.hand, size: 12, color: CyberNoirTheme.textMuted),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Tap an account to bring it to the top · hold for details',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: CyberNoirTheme.textMuted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (extraCount > 0)
                    InkWell(
                      onTap: widget.onSeeAll,
                      child: Text(
                        '+$extraCount more',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: CyberNoirTheme.emeraldGreen,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Compact Ledger Filter Pills Bar
            SizedBox(
              height: 34,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                children: [
                  _buildFilterPill(
                    label: 'All Accounts',
                    isSelected: selectedAccountId == null,
                    count: accounts.length,
                    onTap: () => ref.read(selectedAccountFilterProvider.notifier).state = null,
                  ),
                  const SizedBox(width: 8),
                  ...accounts.map(
                    (a) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _buildFilterPill(
                        label: a.name,
                        dotColor: a.color,
                        isSelected: selectedAccountId == a.id,
                        onTap: () {
                          final current = ref.read(selectedAccountFilterProvider);
                          ref.read(selectedAccountFilterProvider.notifier).state =
                              current == a.id ? null : a.id;
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDeckCard(
    BuildContext context, {
    required FinancialAccount account,
    required bool isFront,
    required bool hideBalance,
    required VoidCallback onTap,
    required VoidCallback onLongPress,
    required VoidCallback onCycleNext,
  }) {
    final baseColor = account.color;
    final darker = Color.lerp(baseColor, Colors.black, 0.35) ?? baseColor;
    final balText = hideBalance ? '${account.currencySymbol} ••••••' : account.formattedBalance;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [baseColor, darker],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: isFront ? 0.22 : 0.12),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isFront ? 0.42 : 0.25),
              blurRadius: isFront ? 14 : 6,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            children: [
              // Subtle large background watermark icon
              if (isFront)
                Positioned(
                  right: -12,
                  bottom: -16,
                  child: Icon(
                    account.iconData,
                    size: 112,
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),

              // Card Content
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: isFront ? 14 : 9,
                ),
                child: isFront
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(account.iconData, size: 19, color: Colors.white),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      account.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      account.typeLabel,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.white.withValues(alpha: 0.78),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              InkWell(
                                onTap: onCycleNext,
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    LucideIcons.chevronsUpDown,
                                    size: 15,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    balText,
                                    style: const TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      letterSpacing: -0.5,
                                      fontFeatures: [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text(
                                  'Details →',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Icon(account.iconData, size: 15, color: Colors.white.withValues(alpha: 0.9)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              account.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            balText,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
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

  Widget _buildEmptyDeck(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: InkWell(
        onTap: widget.onAddAccount,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: CyberNoirTheme.surfaceCardElevated,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: CyberNoirTheme.borderSubtle),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.plusCircle, color: CyberNoirTheme.emeraldGreen),
              SizedBox(width: 10),
              Text(
                'Add your first wallet or bank account',
                style: TextStyle(fontWeight: FontWeight.w600, color: CyberNoirTheme.textPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterPill({
    required String label,
    Color? dotColor,
    required bool isSelected,
    int? count,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? CyberNoirTheme.emeraldGreen : CyberNoirTheme.surfaceCardElevated,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? CyberNoirTheme.emeraldGreen : CyberNoirTheme.borderSubtle,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? Colors.black : CyberNoirTheme.textPrimary,
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.black.withValues(alpha: 0.15)
                      : Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  count.toString(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: isSelected ? Colors.black : CyberNoirTheme.textSecondary,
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
