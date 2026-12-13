import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesolver/_core/theme.dart';
import 'package:lifesolver/finance/models/financial_account.dart';
import 'package:lifesolver/finance/models/transaction.dart';
import 'package:lifesolver/finance/providers/finance_providers.dart';
import 'package:lifesolver/finance/screens/accounts_list_screen.dart';
import 'package:lifesolver/finance/screens/credit_card_detail_screen.dart';
import 'package:lifesolver/finance/screens/savings_screen.dart';
import 'package:lifesolver/finance/services/finance_api_service.dart';
import 'package:lifesolver/finance/widgets/accounts_carousel_widget.dart';
import 'package:lifesolver/finance/widgets/total_balance_hero_card.dart';

class _TestAccountsNotifier extends AccountsNotifier {
  final List<FinancialAccount> _seed;
  _TestAccountsNotifier(this._seed);

  @override
  Future<List<FinancialAccount>> build() async => _seed;
}

class _TestTransactionsNotifier extends TransactionsNotifier {
  @override
  Future<List<TransactionItem>> build() async => const [];
}

void main() {
  group('FinancialAccount helpers & copyWith', () {
    test('copyWith preserves credit card and savings metadata', () {
      final due = DateTime(2026, 12, 25);
      final maturity = DateTime(2027, 6, 15);
      final card = FinancialAccount(
        id: 'card_1',
        name: 'CityBank Visa',
        type: 'credit_card',
        currency: 'BDT',
        currentBalance: 21500,
        creditLimit: 100000,
        statementBalance: 18500,
        minimumDue: 925,
        unbilledAmount: 3000,
        dueDate: due,
        interestRate: 9.0,
        maturityAmount: 218000,
        maturityDate: maturity,
        monthlyInstallment: 5000,
        paidInstallments: 12,
        totalInstallments: 60,
      );

      final updated = card.copyWith(currentBalance: 15000);
      expect(updated.currentBalance, 15000);
      expect(updated.creditLimit, 100000);
      expect(updated.statementBalance, 18500);
      expect(updated.minimumDue, 925);
      expect(updated.unbilledAmount, 3000);
      expect(updated.dueDate, due);
      expect(updated.interestRate, 9.0);
      expect(updated.maturityAmount, 218000);
      expect(updated.maturityDate, maturity);
      expect(updated.monthlyInstallment, 5000);
      expect(updated.paidInstallments, 12);
      expect(updated.totalInstallments, 60);
    });

    test('computes credit card utilization, savings flags, grouping, and formatting', () {
      final card = FinancialAccount(
        id: 'c1',
        name: 'Visa',
        type: 'credit_card',
        currency: 'BDT',
        currentBalance: 21500,
        creditLimit: 100000,
        statementBalance: 18500,
      );
      expect(card.isCreditCard, true);
      expect(card.creditUsed, 21500);
      expect(card.creditAvailable, 78500);
      expect(card.creditUtilization, closeTo(0.215, 0.0001));
      expect(card.remainingStatement, 18500);
      expect(card.groupKey, 'Credit Cards');
      expect(FinancialAccount.formatAmount(92430, '৳'), '৳92,430');
      expect(FinancialAccount.formatAmount(-500, '৳'), '-৳500');

      const dps = FinancialAccount(
        id: 'd1',
        name: 'DBBL DPS',
        type: 'savings',
        subtype: 'dps',
        currency: 'BDT',
        currentBalance: 60000,
        paidInstallments: 12,
        totalInstallments: 60,
      );
      expect(dps.isDps, true);
      expect(dps.isSavings, true);
      expect(dps.dpsProgress, closeTo(0.2, 0.0001));
      expect(dps.groupKey, 'Savings');
    });
  });

  group('Finance UI widgets & screens smoke tests', () {
    final seed = FinanceApiService.defaultSeedAccounts;

    Widget wrap(Widget child) {
      return ProviderScope(
        overrides: [
          accountsProvider.overrideWith(() => _TestAccountsNotifier(seed)),
          transactionsProvider.overrideWith(() => _TestTransactionsNotifier()),
        ],
        child: MaterialApp(
          theme: CyberNoirTheme.darkTheme,
          home: child,
        ),
      );
    }

    testWidgets('TotalBalanceHeroCard toggles balance visibility', (tester) async {
      await tester.pumpWidget(wrap(Scaffold(body: TotalBalanceHeroCard(accounts: seed))));
      await tester.pumpAndSettle();

      expect(find.text('৳92,430'), findsOneWidget);
      expect(find.text('6 accounts total'), findsOneWidget);

      await tester.tap(find.byType(IconButton).first);
      await tester.pumpAndSettle();

      expect(find.text('৳ ••••••'), findsOneWidget);
    });

    testWidgets('AccountsCarouselWidget renders stacked deck and brings tapped card to front', (tester) async {
      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: SingleChildScrollView(
              child: AccountsCarouselWidget(
                onAddAccount: () {},
                onTransfer: (_) {},
                onAdjust: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('My accounts (6)'), findsOneWidget);
      expect(find.text('bKash'), findsWidgets);

      // Tap bKash (currently peeking at top of stack) to bring it to front
      await tester.tap(find.text('bKash').first);
      await tester.pumpAndSettle();

      expect(find.text('Details →'), findsOneWidget);
    });

    testWidgets('AccountsListScreen renders grouped account sections', (tester) async {
      await tester.pumpWidget(wrap(const AccountsListScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Mobile Wallets'), findsOneWidget);
      expect(find.text('Credit Cards'), findsOneWidget);
      expect(find.text('Savings'), findsOneWidget);
      expect(find.text('Add account'), findsOneWidget);
    });

    testWidgets('CreditCardDetailScreen renders statement and Pay bill CTA', (tester) async {
      await tester.pumpWidget(wrap(const CreditCardDetailScreen(accountId: 'acc_card_1')));
      await tester.pumpAndSettle();

      expect(find.text('CityBank Visa'), findsWidgets);
      expect(find.text('22% of the limit used'), findsOneWidget);
      expect(find.text('Pay bill'), findsOneWidget);
    });

    testWidgets('SavingsScreen renders FDR and DPS sections', (tester) async {
      await tester.pumpWidget(wrap(const SavingsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Total savings'), findsOneWidget);
      expect(find.text('৳260,000'), findsOneWidget);
      expect(find.text('Fixed deposits (1)'), findsOneWidget);
      expect(find.text('DPS (1)'), findsOneWidget);
    });
  });
}
