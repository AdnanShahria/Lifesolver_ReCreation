import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:lifesolver/_core/ota_updater.dart';
import 'package:lifesolver/finance/models/bill.dart';
import 'package:lifesolver/finance/models/budget.dart';
import 'package:lifesolver/finance/models/finance_analytics.dart';
import 'package:lifesolver/finance/models/financial_account.dart';
import 'package:lifesolver/finance/models/loan.dart';
import 'package:lifesolver/finance/models/savings_pot.dart';
import 'package:lifesolver/finance/models/transaction.dart';
import 'package:lifesolver/finance/providers/finance_providers.dart';
import 'package:lifesolver/finance/screens/finance_analytics_tab.dart';
import 'package:lifesolver/finance/screens/finance_bills_tab.dart';
import 'package:lifesolver/finance/screens/finance_budgets_tab.dart';
import 'package:lifesolver/finance/screens/finance_categories_tab.dart';
import 'package:lifesolver/finance/screens/finance_ledger_tab.dart';
import 'package:lifesolver/finance/screens/finance_loans_tab.dart';
import 'package:lifesolver/finance/screens/finance_overview_tab.dart';
import 'package:lifesolver/finance/screens/finance_savings_tab.dart';
import 'package:lifesolver/finance/screens/finance_wallets_tab.dart';
import 'package:lifesolver/finance/services/finance_api_service.dart';
import 'package:lifesolver/finance/sheets/add_transaction_sheet.dart';
import 'package:lifesolver/finance/sheets/bill_sheet.dart';
import 'package:lifesolver/finance/sheets/budget_sheet.dart';
import 'package:lifesolver/finance/sheets/loan_sheet.dart';
import 'package:lifesolver/finance/sheets/manage_account_sheet.dart';
import 'package:lifesolver/finance/sheets/repayment_sheet.dart';
import 'package:lifesolver/finance/sheets/savings_action_sheet.dart';
import 'package:lifesolver/finance/sheets/savings_pot_sheet.dart';
import 'package:lifesolver/finance/sheets/transfer_funds_sheet.dart';
import 'package:lifesolver/finance/theme/finance_theme.dart';
import 'package:lifesolver/finance/utils/finance_categories.dart';
import 'package:lifesolver/home/finance_shell_screen.dart';

class _TestAccountsNotifier extends AccountsNotifier {
  final List<FinancialAccount> _seed;
  _TestAccountsNotifier(this._seed);

  @override
  Future<List<FinancialAccount>> build() async => _seed;
}

class _TestLedgerNotifier extends LedgerNotifier {
  final LedgerResponse _seed;
  _TestLedgerNotifier(this._seed);

  @override
  Future<LedgerResponse> build() async => _seed;
}

class _TestBudgetsNotifier extends BudgetsNotifier {
  final BudgetsResponse _seed;
  _TestBudgetsNotifier(this._seed);

  @override
  Future<BudgetsResponse> build() async => _seed;
}

class _TestSavingsNotifier extends SavingsNotifier {
  final SavingsResponse _seed;
  _TestSavingsNotifier(this._seed);

  @override
  Future<SavingsResponse> build() async => _seed;
}

class _TestBillsNotifier extends BillsNotifier {
  final BillsResponse _seed;
  _TestBillsNotifier(this._seed);

  @override
  Future<BillsResponse> build() async => _seed;
}

class _TestLoansNotifier extends LoansNotifier {
  final LoansResponse _seed;
  _TestLoansNotifier(this._seed);

  @override
  Future<LoansResponse> build() async => _seed;
}

class _FailingAccountsNotifier extends AccountsNotifier {
  @override
  Future<List<FinancialAccount>> build() async {
    throw Exception('Failed query: simulated D1 error');
  }
}

void main() {
  final seedAccounts = FinanceApiService.defaultSeedAccounts;
  final seedTransactions = [
    const TransactionItem(
      id: 'tx_1',
      type: 'income',
      amount: 5000,
      category: 'Salary / Wages',
      payee: 'Acme Corp',
      date: '2026-12-16',
      accountId: 'acc_chase',
      accountName: 'CityBank Checking',
    ),
    const TransactionItem(
      id: 'tx_2',
      type: 'expense',
      amount: 450,
      category: 'Food & Dining',
      payee: 'Coffee & Lunch',
      description: 'Team lunch',
      date: '2026-12-16',
      accountId: 'acc_bkash',
      accountName: 'bKash Personal',
      isSpecial: 1,
    ),
  ];
  final seedLedger = LedgerResponse(
    transactions: seedTransactions,
    summary: const LedgerSummary(
      totalBalance: 83630,
      monthlyIncome: 5000,
      monthlyExpense: 450,
      netSavingsRate: 91,
    ),
  );
  const seedBudgets = BudgetsResponse(
    budgets: [
      BudgetModel(
        id: 'b_1',
        name: 'Dining Out',
        targetAmount: 3000,
        currentAmount: 450,
        period: 'monthly',
        category: 'Food & Dining',
        percentSpent: 15,
        status: 'on-track',
        remaining: 2550,
      ),
    ],
    overview: BudgetsOverview(
      totalTarget: 3000,
      totalSpent: 450,
      totalRemaining: 2550,
      overallPercent: 15,
    ),
  );
  const seedSavings = SavingsResponse(
    savings: [
      SavingsPot(
        id: 'pot_1',
        name: 'Emergency Runway',
        targetAmount: 100000,
        currentAmount: 25000,
        category: 'Emergency Fund',
        progressPercentage: 25,
        remainingTarget: 75000,
      ),
    ],
    summary: SavingsSummary(
      totalSaved: 25000,
      totalTarget: 100000,
      totalRemaining: 75000,
      overallProgress: 25,
      activePotsCount: 1,
    ),
  );
  const seedBills = BillsResponse(
    bills: [
      BillModel(
        id: 'bill_1',
        name: 'Fiber Internet',
        amount: 1200,
        category: 'Utilities & Bills',
        recurrencePeriod: 'monthly',
        dueDate: '2026-12-20',
        autoPay: 1,
        status: 'unpaid',
        daysRemaining: 4,
      ),
    ],
    summary: BillsSummary(
      totalBills: 1,
      totalAmount: 1200,
      paidAmount: 0,
      unpaidAmount: 1200,
      overdueCount: 0,
    ),
  );
  const seedLoans = LoansResponse(
    loans: [
      LoanModel(
        id: 'loan_1',
        type: 'given',
        personName: 'David Miller',
        principalAmount: 5000,
        paidAmount: 1000,
        remainingAmount: 4000,
        progressPercent: 20,
      ),
    ],
    summary: LoansSummary(
      totalReceivable: 4000,
      totalPayable: 0,
      netDebt: -4000,
      totalLoansCount: 1,
      settledCount: 0,
    ),
  );
  const seedAnalytics = FinanceAnalyticsModel(
    monthOverMonth: MonthOverMonth(
      currentIncome: 5000,
      currentExpense: 450,
      currentNet: 4550,
      netSavingsRate: 91,
    ),
    totalExpense: 450,
    totalIncome: 5000,
    topCategories: [
      CategorySpend(
        category: 'Food & Dining',
        currentAmount: 450,
        percentageOfTotal: 100,
        color: Color(0xFFF97316),
      ),
    ],
    cashflowHistory: [
      CashflowPoint(
        month: '2026-12',
        label: 'Dec',
        income: 5000,
        expense: 450,
        net: 4550,
      ),
    ],
  );

  Widget wrap(Widget child) {
    return ProviderScope(
      overrides: [
        financeBootstrapProvider.overrideWith((ref) async => null),
        accountsProvider.overrideWith(() => _TestAccountsNotifier(seedAccounts)),
        ledgerProvider.overrideWith(() => _TestLedgerNotifier(seedLedger)),
        allLedgerTransactionsProvider.overrideWith((ref) async => seedTransactions),
        budgetsProvider.overrideWith(() => _TestBudgetsNotifier(seedBudgets)),
        savingsProvider.overrideWith(() => _TestSavingsNotifier(seedSavings)),
        billsProvider.overrideWith(() => _TestBillsNotifier(seedBills)),
        loansProvider.overrideWith(() => _TestLoansNotifier(seedLoans)),
        financeAnalyticsProvider.overrideWith((ref) async => seedAnalytics),
      ],
      child: MaterialApp(
        theme: FinanceTheme.build(Brightness.light),
        home: child,
      ),
    );
  }

  group('Finance Web-Parity Models & Formatting', () {
    test('formatFinanceCurrency matches Web formatting rules', () {
      expect(formatFinanceCurrency(14500, 'BDT'), '৳14,500');
      expect(formatFinanceCurrency(-250.5, 'USD'), '-\$250.5');
      expect(formatFinanceCurrency(99.9, 'EUR'), '€99.9');
    });

    test('FinanceCategoryUtils maps categories consistently', () {
      final style = FinanceCategoryUtils.getCategoryStyle('Food & Dining');
      expect(style.color, const Color(0xFFF97316));
      final chip = FinanceCategoryUtils.getAccountChipStyle('bKash Personal');
      expect(chip.color, const Color(0xFFEC4899));
    });
  });

  group('Finance Mobile Shell & All 9 Tabs Smoke Tests', () {
    testWidgets('FinanceShellScreen renders 9 top nav tabs and switches cleanly', (tester) async {
      await tester.pumpWidget(wrap(const FinanceShellScreen()));
      await tester.pumpAndSettle();

      // Verify top nav labels
      for (final label in [
        'Overview',
        'Activity',
        'Budget',
        'Pots',
        'Bills',
        'Analytics',
        'Categories',
        'Wallets',
        'Loans',
      ]) {
        expect(find.text(label), findsWidgets);
      }

      // Verify Overview KPI & Carousel
      expect(find.text('My wallets (6)'), findsOneWidget);
      expect(find.text('Recent Activity'), findsOneWidget);

      // Switch to Bills tab
      await tester.tap(find.text('Bills').first);
      await tester.pumpAndSettle();
      expect(find.text('Fiber Internet'), findsOneWidget);

      // Switch to Loans tab (scroll horizontal TopNav pill rail into view first)
      await tester.ensureVisible(find.text('Loans').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Loans').first);
      await tester.pumpAndSettle();
      expect(find.text('David Miller'), findsOneWidget);

      // Open Views Drawer via left circular menu button and verify theme/currency controls
      await tester.tap(find.byIcon(LucideIcons.menu).first);
      await tester.pumpAndSettle();
      expect(find.text('FINANCE VIEWS'), findsOneWidget);
      expect(find.text('APPEARANCE'), findsOneWidget);
      expect(find.text('CURRENCY'), findsOneWidget);

      // Close drawer and open Universal Search sheet
      await tester.tap(find.byIcon(LucideIcons.x).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Search Finance'));
      await tester.pumpAndSettle();
      expect(find.text('Search Finance'), findsOneWidget);
    });

    testWidgets('Individual tab widgets render without overflow or errors', (tester) async {
      await tester.pumpWidget(wrap(
        Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                FinanceOverviewTab(
                  onOpenTransactionModal: (_, [__ = 0]) {},
                  onAddNewAccount: () {},
                  onEditAccount: (_, __) {},
                  onTransfer: (_) {},
                ),
                FinanceLedgerTab(onOpenCreateModal: () {}),
                const FinanceBudgetsTab(),
                const FinanceSavingsTab(),
                const FinanceBillsTab(),
                const FinanceLoansTab(),
                const FinanceCategoriesTab(),
                const FinanceWalletsTab(),
                const FinanceAnalyticsTab(),
              ],
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Active Budgets'), findsOneWidget);
      expect(find.text('1 budget'), findsOneWidget);
      expect(find.text('Category Guardrails'), findsNothing);
      expect(find.text('1 rule'), findsNothing);
      expect(find.text('Emergency Runway'), findsWidgets);
      expect(find.text('Monthly Cashflow'), findsOneWidget);
    });
  });

  group('Finance Action Sheets Field Parity Tests', () {
    testWidgets('All 9 Finance sheets render exact Web fields', (tester) async {
      await tester.pumpWidget(wrap(
        Scaffold(
          body: Builder(
            builder: (ctx) => SingleChildScrollView(
              child: Column(
                children: [
                  ManageAccountSheet(accountToEdit: seedAccounts.first),
                  const TransferFundsSheet(),
                  const AddTransactionSheet(),
                  const BudgetSheet(),
                  const SavingsPotSheet(),
                  SavingsActionSheet(
                    pot: seedSavings.savings.first,
                    action: 'deposit',
                    currency: 'BDT',
                  ),
                  const BillSheet(),
                  const LoanSheet(),
                  RepaymentSheet(
                    loan: seedLoans.loans.first,
                    currency: 'BDT',
                  ),
                ],
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Edit Wallet / Card'), findsOneWidget);
      expect(find.text('Transfer Funds'), findsOneWidget);
      expect(find.text('Record Expense'), findsOneWidget);
      expect(find.text('New Budget'), findsOneWidget);
      expect(find.text('New Savings Pot'), findsOneWidget);
      expect(find.text('Add Bill / Subscription Deal'), findsOneWidget);
      expect(find.text('Record Loan / Debt'), findsOneWidget);
    });

    testWidgets(
      'Overview, Activity, Budget, Bills, and Wallets modals open cleanly even if accountsProvider errored',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              financeBootstrapProvider.overrideWith((ref) async => null),
              accountsProvider.overrideWith(() => _FailingAccountsNotifier()),
              ledgerProvider.overrideWith(() => _TestLedgerNotifier(seedLedger)),
              allLedgerTransactionsProvider.overrideWith((ref) async => seedTransactions),
              budgetsProvider.overrideWith(() => _TestBudgetsNotifier(seedBudgets)),
              savingsProvider.overrideWith(() => _TestSavingsNotifier(seedSavings)),
              billsProvider.overrideWith(() => _TestBillsNotifier(seedBills)),
              loansProvider.overrideWith(() => _TestLoansNotifier(seedLoans)),
              financeAnalyticsProvider.overrideWith((ref) async => seedAnalytics),
            ],
            child: MaterialApp(
              theme: FinanceTheme.build(Brightness.light),
              home: const FinanceShellScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Overview tab -> Add Transaction modal opens
        await tester.tap(find.byTooltip('Add Transaction').first);
        await tester.pumpAndSettle();
        expect(find.text('Record Expense'), findsOneWidget);
        await tester.tap(find.byTooltip('Close').first);
        await tester.pumpAndSettle();

        // 2. Activity tab -> Add Transaction modal opens
        await tester.tap(find.text('Activity').first);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Add Transaction').first);
        await tester.pumpAndSettle();
        expect(find.text('Record Expense'), findsOneWidget);
        await tester.tap(find.byTooltip('Close').first);
        await tester.pumpAndSettle();

        // 3. Budget tab -> New Budget modal opens with Monthly & Category options
        await tester.tap(find.text('Budget').first);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('New Budget').first);
        await tester.pumpAndSettle();
        expect(find.text('New Budget'), findsOneWidget);
        expect(find.text('Monthly Budget'), findsWidgets);
        expect(find.text('Category Budget'), findsOneWidget);
        await tester.tap(find.byTooltip('Close').first);
        await tester.pumpAndSettle();

        // 4. Bills tab -> Add Bill / Subscription Deal modal opens
        await tester.ensureVisible(find.text('Bills').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bills').first);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Add Bill / Deal').first);
        await tester.pumpAndSettle();
        expect(find.text('Add Bill / Subscription Deal'), findsOneWidget);
        await tester.tap(find.byTooltip('Close').first);
        await tester.pumpAndSettle();

        // 5. Wallets tab -> Create Wallet / Card modal opens
        await tester.ensureVisible(find.text('Wallets').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Wallets').first);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('New Wallet').first);
        await tester.pumpAndSettle();
        expect(find.text('Create Wallet / Card'), findsOneWidget);
      },
    );

    test('OtaUpdater.isUpdateAvailable compares semver and build numbers accurately', () {
      const local = InstalledAppInfo(version: '3.2.0', build: 1);
      expect(
        OtaUpdater.isUpdateAvailable(local: local, remoteVersion: '3.2.0', remoteBuild: 1),
        isFalse,
      );
      expect(
        OtaUpdater.isUpdateAvailable(local: local, remoteVersion: '3.2.0', remoteBuild: 2),
        isTrue,
      );
      expect(
        OtaUpdater.isUpdateAvailable(local: local, remoteVersion: '3.3.0', remoteBuild: 1),
        isTrue,
      );
      expect(
        OtaUpdater.isUpdateAvailable(local: local, remoteVersion: '3.1.9', remoteBuild: 99),
        isFalse,
      );
    });
  });

  group('Finance OLED Redesign, Navigation & Core Upgrades Tests', () {
    test('FinanceColors.dark uses pure pitch-black OLED canvasBg', () {
      expect(FinanceColors.dark.canvasBg, const Color(0xFF000000));
    });

    testWidgets('Swiping left on FinanceShellScreen switches from Overview to Activity (#6)', (tester) async {
      await tester.pumpWidget(wrap(const FinanceShellScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Recent Activity'), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pumpAndSettle();

      // Activity tab renders the date header from seedTransactions ('12/16 Wednesday' or similar)
      expect(find.text('Coffee & Lunch'), findsWidgets);
    });

    testWidgets('Push-canvas side menu opens & closes cleanly (#9)', (tester) async {
      await tester.pumpWidget(wrap(const FinanceShellScreen()));
      await tester.pumpAndSettle();

      expect(find.text('FINANCE VIEWS'), findsNothing);

      await tester.tap(find.byIcon(LucideIcons.menu).first);
      await tester.pumpAndSettle();
      expect(find.text('FINANCE VIEWS'), findsOneWidget);

      await tester.tap(find.byIcon(LucideIcons.x).first);
      await tester.pumpAndSettle();
      expect(find.text('FINANCE VIEWS'), findsNothing);
    });

    testWidgets('Thumb-reach inline search opens, filters, and closes cleanly (#2)', (tester) async {
      await tester.pumpWidget(wrap(const FinanceShellScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Search Finance'));
      await tester.pumpAndSettle();
      expect(find.text('Search Finance'), findsOneWidget);
      expect(find.text('Fiber Internet · ৳1,200'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'Coffee');
      await tester.pumpAndSettle();
      expect(find.text('Coffee & Lunch'), findsWidgets);

      await tester.tap(find.byTooltip('Close Search'));
      await tester.pumpAndSettle();
      expect(find.text('Search Finance'), findsNothing);
    });

    testWidgets('Overview Budget card renders with zero overflow under TextScaler 1.2', (tester) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 780),
            textScaler: TextScaler.linear(1.2),
          ),
          child: wrap(
            Scaffold(
              body: SingleChildScrollView(
                child: FinanceOverviewTab(
                  onOpenTransactionModal: (_, [__ = 0]) {},
                  onAddNewAccount: () {},
                  onEditAccount: (_, __) {},
                  onTransfer: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Budget'), findsOneWidget);
      expect(find.text('Savings'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('FinanceBudgetsTab renders real Monthly Budget numbers and opens editor sheet', (tester) async {
      await tester.pumpWidget(wrap(const Scaffold(body: SingleChildScrollView(child: FinanceBudgetsTab()))));
      await tester.pumpAndSettle();

      expect(find.text('Monthly Budget'), findsOneWidget);
      expect(find.text('Set Budget'), findsOneWidget);
      expect(find.text('৳6,000'), findsNothing);
      expect(find.text('৳622'), findsNothing);

      await tester.tap(find.text('Set Budget'));
      await tester.pumpAndSettle();
      expect(find.text('Set Monthly Budget'), findsOneWidget);
      expect(find.text('Save Monthly Budget'), findsOneWidget);
    });

    testWidgets('BudgetSheet switches between Monthly Budget and Category Budget options', (tester) async {
      await tester.pumpWidget(wrap(const Scaffold(body: SingleChildScrollView(child: BudgetSheet()))));
      await tester.pumpAndSettle();

      // Default Monthly Budget hides Matched category
      expect(find.text('Monthly Budget'), findsOneWidget);
      expect(find.text('Category Budget'), findsOneWidget);
      expect(find.text('Matched category'), findsNothing);

      // Switching to Category Budget reveals Matched category
      await tester.tap(find.text('Category Budget'));
      await tester.pumpAndSettle();
      expect(find.text('Matched category'), findsOneWidget);
    });

    testWidgets('FinanceBudgetsTab renders overall weekly/monthly budgets without raw __overall__ tag', (tester) async {
      const periodBudgets = BudgetsResponse(
        budgets: [
          BudgetModel(
            id: 'b_week',
            name: "This Week's Budget",
            targetAmount: 2500,
            currentAmount: 500,
            period: 'weekly',
            category: BudgetModel.overallPeriodCategory,
            startDate: '2026-12-14',
            deadlineDate: '2026-12-21',
            percentSpent: 20,
            status: 'on-track',
            remaining: 2000,
          ),
        ],
        overview: BudgetsOverview(
          totalTarget: 2500,
          totalSpent: 500,
          totalRemaining: 2000,
          overallPercent: 20,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            financeBootstrapProvider.overrideWith((ref) async => null),
            accountsProvider.overrideWith(() => _TestAccountsNotifier(seedAccounts)),
            ledgerProvider.overrideWith(() => _TestLedgerNotifier(seedLedger)),
            allLedgerTransactionsProvider.overrideWith((ref) async => seedTransactions),
            budgetsProvider.overrideWith(() => _TestBudgetsNotifier(periodBudgets)),
          ],
          child: MaterialApp(
            theme: FinanceTheme.build(Brightness.light),
            home: const Scaffold(body: SingleChildScrollView(child: FinanceBudgetsTab())),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Active Budgets'), findsOneWidget);
      expect(find.text('1 budget'), findsOneWidget);
      expect(find.text("This Week's Budget"), findsOneWidget);
      expect(find.textContaining('__overall__'), findsNothing);
      expect(find.textContaining('rule'), findsNothing);
    });

    testWidgets('FinanceWalletsTab shows compact rows with down chevron and expands on tap', (tester) async {
      await tester.pumpWidget(wrap(const Scaffold(body: SingleChildScrollView(child: FinanceWalletsTab()))));
      await tester.pumpAndSettle();

      expect(find.byIcon(LucideIcons.chevronDown), findsNWidgets(seedAccounts.length));
      final rotationsBefore = tester
          .widgetList<AnimatedRotation>(find.byType(AnimatedRotation))
          .toList();
      expect(rotationsBefore.every((r) => r.turns == 0.0), isTrue);
      final crossFadesBefore = tester
          .widgetList<AnimatedCrossFade>(find.byType(AnimatedCrossFade))
          .toList();
      expect(
        crossFadesBefore.every((cf) => cf.crossFadeState == CrossFadeState.showFirst),
        isTrue,
      );

      await tester.tap(find.text('bKash Personal').first);
      await tester.pumpAndSettle();

      final rotationsAfter = tester
          .widgetList<AnimatedRotation>(find.byType(AnimatedRotation))
          .toList();
      expect(rotationsAfter.first.turns, 0.5);
      final crossFadesAfter = tester
          .widgetList<AnimatedCrossFade>(find.byType(AnimatedCrossFade))
          .toList();
      expect(crossFadesAfter.first.crossFadeState, CrossFadeState.showSecond);
      expect(find.text('Transfer').hitTestable(), findsOneWidget);
    });
  });
}
