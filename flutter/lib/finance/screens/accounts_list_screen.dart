import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';
import '../sheets/manage_account_sheet.dart';
import 'credit_card_detail_screen.dart';
import 'savings_screen.dart';

class AccountsListScreen extends ConsumerWidget {
  const AccountsListScreen({super.key});

  static const List<String> _groupOrder = [
    'Mobile Wallets',
    'Banks',
    'Cash',
    'Credit Cards',
    'Savings',
    'Online & Crypto',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountsAsync = ref.watch(accountsProvider);
    final hideBalance = ref.watch(hideBalanceProvider);

    return Scaffold(
      backgroundColor: CyberNoirTheme.bgRoot,
      appBar: AppBar(
        title: const Text('My Accounts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: hideBalance ? 'Show balances' : 'Hide balances',
            icon: Icon(
              hideBalance ? LucideIcons.eyeOff : LucideIcons.eye,
              size: 19,
              color: CyberNoirTheme.textSecondary,
            ),
            onPressed: () {
              ref.read(hideBalanceProvider.notifier).state = !hideBalance;
            },
          ),
        ],
      ),
      body: accountsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (_, __) => const Center(child: Text('Failed to load accounts.')),
        data: (accounts) {
          if (accounts.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(LucideIcons.wallet, size: 42, color: CyberNoirTheme.textMuted),
                  const SizedBox(height: 12),
                  const Text('No accounts added yet', style: TextStyle(color: CyberNoirTheme.textSecondary)),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => ManageAccountSheet.show(context),
                    icon: const Icon(LucideIcons.plus, size: 16),
                    label: const Text('Add account'),
                  ),
                ],
              ),
            );
          }

          final Map<String, List<FinancialAccount>> grouped = {};
          for (final acc in accounts) {
            grouped.putIfAbsent(acc.groupKey, () => []).add(acc);
          }

          final activeGroups = _groupOrder.where((g) => grouped.containsKey(g)).toList();

          return ListView.builder(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            itemCount: activeGroups.length,
            itemBuilder: (context, idx) {
              final groupTitle = activeGroups[idx];
              final items = grouped[groupTitle]!;

              return Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          groupTitle,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: CyberNoirTheme.textSecondary,
                          ),
                        ),
                        if (groupTitle == 'Savings')
                          InkWell(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const SavingsScreen()),
                              );
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              child: Text(
                                'See all',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: CyberNoirTheme.emeraldGreen,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: CyberNoirTheme.surfaceCardElevated,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: CyberNoirTheme.borderSubtle),
                      ),
                      child: Column(
                        children: List.generate(items.length, (i) {
                          final acc = items[i];
                          return Column(
                            children: [
                              _AccountRowTile(
                                account: acc,
                                hideBalance: hideBalance,
                                onTap: () {
                                  if (acc.isCreditCard) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => CreditCardDetailScreen(accountId: acc.id),
                                      ),
                                    );
                                  } else if (acc.isSavings) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => const SavingsScreen()),
                                    );
                                  } else {
                                    ManageAccountSheet.show(context, account: acc);
                                  }
                                },
                              ),
                              if (i < items.length - 1)
                                const Divider(height: 1, indent: 68, color: CyberNoirTheme.dividerSubtle),
                            ],
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => ManageAccountSheet.show(context),
        backgroundColor: CyberNoirTheme.emeraldGreen,
        foregroundColor: Colors.black,
        icon: const Icon(LucideIcons.plus, size: 18),
        label: const Text('Add account', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _AccountRowTile extends StatelessWidget {
  final FinancialAccount account;
  final bool hideBalance;
  final VoidCallback onTap;

  const _AccountRowTile({
    required this.account,
    required this.hideBalance,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final balColor = account.isCreditCard ? CyberNoirTheme.roseRed : CyberNoirTheme.textPrimary;
    final balText = hideBalance ? '${account.currencySymbol} ••••••' : account.formattedBalance;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: account.color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: account.color.withValues(alpha: 0.3)),
              ),
              child: Icon(account.iconData, size: 20, color: account.color),
            ),
            const SizedBox(width: 14),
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
                      fontWeight: FontWeight.w600,
                      color: CyberNoirTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    account.typeLabel,
                    style: const TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              balText,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: balColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(LucideIcons.chevronRight, size: 16, color: CyberNoirTheme.textMuted),
          ],
        ),
      ),
    );
  }
}
