import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/financial_account.dart';
import '../models/transaction.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import '../widgets/finance_responsive_grid.dart';
import '../widgets/finance_ui_primitives.dart';
import '../widgets/rollable_calendar_strip.dart';

/// Exact port of Web `LedgerTable.tsx`:
/// RollableCalendarStrip + Filter Transactions Bottom Sheet + Daily grouped sections +
/// Expandable transaction cards with account chip, Capital pill, quick category filter, Edit & Delete.
class FinanceLedgerTab extends ConsumerStatefulWidget {
  final VoidCallback onOpenCreateModal;
  final ValueChanged<TransactionItem>? onEditTransaction;
  final ValueNotifier<int>? filterTrigger;

  const FinanceLedgerTab({
    super.key,
    required this.onOpenCreateModal,
    this.onEditTransaction,
    this.filterTrigger,
  });

  @override
  ConsumerState<FinanceLedgerTab> createState() => FinanceLedgerTabState();
}

class FinanceLedgerTabState extends ConsumerState<FinanceLedgerTab> {
  String _searchTerm = '';
  String _typeFilter = 'all'; // 'all' | 'income' | 'expense'
  String _categoryFilter = 'all';
  String _accountFilter = 'all';
  String _dateFilterMode = 'all'; // 'all' | 'date' | 'month' | 'custom'
  late String _selectedDate;
  late String _selectedMonth;
  late String _customStartDate;
  late String _customEndDate;
  String? _expandedTxId;

  VoidCallback? _sheetRefresh;

  @override
  void initState() {
    super.initState();
    final today = _getTodayIso();
    _selectedDate = today;
    _selectedMonth = today.substring(0, 7);
    _customStartDate = _shiftIsoDate(today, -7);
    _customEndDate = today;
    widget.filterTrigger?.addListener(_onFilterTrigger);
  }

  @override
  void didUpdateWidget(covariant FinanceLedgerTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filterTrigger != widget.filterTrigger) {
      oldWidget.filterTrigger?.removeListener(_onFilterTrigger);
      widget.filterTrigger?.addListener(_onFilterTrigger);
    }
  }

  @override
  void dispose() {
    widget.filterTrigger?.removeListener(_onFilterTrigger);
    super.dispose();
  }

  void _onFilterTrigger() {
    if (mounted) {
      showFilterSheet(context);
    }
  }

  static String _getTodayIso() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static String _shiftIsoDate(String iso, int deltaDays) {
    final parts = iso.split('-').map(int.tryParse).toList();
    final y = parts.isNotEmpty ? (parts[0] ?? DateTime.now().year) : DateTime.now().year;
    final m = parts.length > 1 ? (parts[1] ?? 1) : 1;
    final d = parts.length > 2 ? (parts[2] ?? 1) : 1;
    final dt = DateTime(y, m, d + deltaDays);
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  static String _shiftMonthKey(String monthKey, int deltaMonths) {
    final parts = monthKey.split('-').map(int.tryParse).toList();
    final y = parts.isNotEmpty ? (parts[0] ?? DateTime.now().year) : DateTime.now().year;
    final m = parts.length > 1 ? (parts[1] ?? 1) : 1;
    final dt = DateTime(y, m + deltaMonths, 1);
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
  }

  static String _formatMonthLabel(String monthKey) {
    final parts = monthKey.split('-').map(int.tryParse).toList();
    final y = parts.isNotEmpty ? (parts[0] ?? DateTime.now().year) : DateTime.now().year;
    final m = parts.length > 1 ? (parts[1] ?? 1) : 1;
    return DateFormat('MMM yyyy').format(DateTime(y, m, 1));
  }

  static String _formatDailyHeader(String dateStr) {
    try {
      final parts = dateStr.split('-');
      if (parts.length == 3) {
        final year = int.parse(parts[0]);
        final month = int.parse(parts[1]);
        final day = int.parse(parts[2]);
        final dt = DateTime(year, month, day);
        final weekday = DateFormat('EEEE').format(dt);
        return '$month/$day $weekday';
      }
      final dt = DateTime.parse(dateStr);
      return '${dt.month}/${dt.day} ${DateFormat('EEEE').format(dt)}';
    } catch (_) {
      return dateStr;
    }
  }

  static DateTime _safeParseDate(String iso) {
    return DateTime.tryParse(iso) ?? DateTime.now();
  }

  int get _activeFilterCount =>
      (_typeFilter != 'all' ? 1 : 0) +
      (_categoryFilter != 'all' ? 1 : 0) +
      (_accountFilter != 'all' ? 1 : 0) +
      (_dateFilterMode != 'all' ? 1 : 0);

  bool get _hasActiveFilters =>
      _searchTerm.trim().isNotEmpty || _activeFilterCount > 0;

  void _syncHasFiltersProvider() {
    final active = _activeFilterCount > 0 || _searchTerm.trim().isNotEmpty;
    if (ref.read(financeLedgerHasFiltersProvider) != active) {
      ref.read(financeLedgerHasFiltersProvider.notifier).state = active;
    }
  }

  void _updateFilterState(VoidCallback fn) {
    setState(fn);
    _syncHasFiltersProvider();
    _sheetRefresh?.call();
  }

  void _resetFilters() {
    _updateFilterState(() {
      _searchTerm = '';
      _typeFilter = 'all';
      _categoryFilter = 'all';
      _accountFilter = 'all';
      _dateFilterMode = 'all';
    });
  }

  List<TransactionItem> _computeFiltered(
    List<TransactionItem> transactions,
    Map<String, FinancialAccount> accountMap,
  ) {
    final normalizedSearch = _searchTerm.trim().toLowerCase();
    return transactions.where((tx) {
      final accName = tx.accountName ??
          (tx.accountId != null ? accountMap[tx.accountId]?.name : null) ??
          '';
      final matchesSearch = normalizedSearch.isEmpty ||
          tx.category.toLowerCase().contains(normalizedSearch) ||
          (tx.description?.toLowerCase().contains(normalizedSearch) ?? false) ||
          (tx.payee?.toLowerCase().contains(normalizedSearch) ?? false) ||
          accName.toLowerCase().contains(normalizedSearch);

      final matchesType = _typeFilter == 'all' || tx.type == _typeFilter;
      final matchesCategory =
          _categoryFilter == 'all' || tx.category == _categoryFilter;
      final matchesAccount = _accountFilter == 'all' ||
          tx.accountId == _accountFilter ||
          accName == _accountFilter;

      final rawDate = tx.date.isNotEmpty
          ? tx.date
          : (tx.createdAt != null && tx.createdAt!.length >= 10
              ? tx.createdAt!.substring(0, 10)
              : '');
      final txDate = rawDate.length >= 10 ? rawDate.substring(0, 10) : rawDate;

      var matchesDate = true;
      if (_dateFilterMode == 'date') {
        matchesDate = txDate == _selectedDate;
      } else if (_dateFilterMode == 'month') {
        matchesDate = txDate.startsWith(_selectedMonth);
      } else if (_dateFilterMode == 'custom') {
        final start = _customStartDate.compareTo(_customEndDate) <= 0
            ? _customStartDate
            : _customEndDate;
        final end = _customStartDate.compareTo(_customEndDate) <= 0
            ? _customEndDate
            : _customStartDate;
        matchesDate =
            txDate.compareTo(start) >= 0 && txDate.compareTo(end) <= 0;
      }

      return matchesSearch &&
          matchesType &&
          matchesCategory &&
          matchesAccount &&
          matchesDate;
    }).toList();
  }

  /// Opens the Filter Transactions Bottom Sheet (called from FinanceActionDock or parent).
  void showFilterSheet(BuildContext context) {
    FinanceModalSheet.show<void>(
      context,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            _sheetRefresh = () {
              if (ctx.mounted) setSheetState(() {});
            };
            return _buildFilterSheetContent(ctx);
          },
        );
      },
    ).whenComplete(() {
      _sheetRefresh = null;
    });
  }

  Future<String?> _pickIsoDate(BuildContext ctx, String initialIso) async {
    final c = FinanceColors.of(ctx);
    final picked = await showDatePicker(
      context: ctx,
      initialDate: _safeParseDate(initialIso),
      firstDate: DateTime(2015),
      lastDate: DateTime(2035),
      builder: (dCtx, child) {
        return Theme(
          data: Theme.of(dCtx).copyWith(
            colorScheme: Theme.of(dCtx).colorScheme.copyWith(
                  primary: c.accent,
                  surface: c.bgPrimary,
                  onSurface: c.textPrimary,
                ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null) return null;
    return '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
  }

  Widget _buildFilterSheetContent(BuildContext ctx) {
    final c = FinanceColors.of(ctx);
    final transactions =
        ref.read(ledgerProvider).valueOrNull?.transactions ?? const [];
    final accounts = ref.read(accountsProvider).valueOrNull ?? const [];
    final accountMap = {for (final a in accounts) a.id: a};

    final categories = transactions
        .map((t) => t.category)
        .where((cat) => cat.trim().isNotEmpty)
        .toSet()
        .toList();

    final monthSet = <String>{};
    final baseMonth = _getTodayIso().substring(0, 7);
    for (int i = -5; i <= 2; i++) {
      monthSet.add(_shiftMonthKey(baseMonth, i));
    }
    for (final tx in transactions) {
      final d = tx.date.isNotEmpty ? tx.date : (tx.createdAt ?? '');
      if (d.length >= 7) {
        final mk = d.substring(0, 7);
        if (RegExp(r'^\d{4}-\d{2}$').hasMatch(mk)) monthSet.add(mk);
      }
    }
    final monthOptions = monthSet.toList()..sort((a, b) => b.compareTo(a));

    final filteredCount = _computeFiltered(transactions, accountMap).length;

    return FinanceModalSheet(
      title: 'Filter Transactions',
      footer: Row(
        children: [
          BoardButton(
            label: 'Reset',
            variant: 'secondary',
            onPressed: _resetFilters,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: BoardButton(
              label: 'Show $filteredCount entries',
              variant: 'primary',
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Search Field
          TextFormField(
            initialValue: _searchTerm,
            onChanged: (val) => _updateFilterState(() => _searchTerm = val),
            decoration: InputDecoration(
              hintText: 'Search title, payee, category, wallet...',
              prefixIcon: Icon(
                LucideIcons.search,
                size: 16,
                color: c.textTertiary,
              ),
              suffixIcon: _searchTerm.isNotEmpty
                  ? IconButton(
                      icon: Icon(
                        LucideIcons.x,
                        size: 15,
                        color: c.textSecondary,
                      ),
                      onPressed: () => _updateFilterState(() => _searchTerm = ''),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 14),

          // Date Range Mode
          const FieldLabel('Date Range'),
          BoardSegmentedControl<String>(
            value: _dateFilterMode,
            items: const [
              (value: 'all', label: 'All', icon: null, activeColor: null),
              (value: 'date', label: 'Date', icon: null, activeColor: null),
              (value: 'month', label: 'Month', icon: null, activeColor: null),
              (value: 'custom', label: 'Custom', icon: null, activeColor: null),
            ],
            onChanged: (val) => _updateFilterState(() => _dateFilterMode = val),
          ),

          if (_dateFilterMode == 'date') ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.separator),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TdPressable(
                      onTap: () async {
                        final iso = await _pickIsoDate(ctx, _selectedDate);
                        if (iso != null) {
                          _updateFilterState(() {
                            _selectedDate = iso;
                            _selectedMonth = iso.substring(0, 7);
                          });
                        }
                      },
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: c.bgPrimary,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.separator),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.calendar,
                              size: 14,
                              color: c.textSecondary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _selectedDate,
                              style: FinanceTypography.mono(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TdPressable(
                    onTap: () {
                      final today = _getTodayIso();
                      _updateFilterState(() {
                        _selectedDate = today;
                        _selectedMonth = today.substring(0, 7);
                      });
                    },
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: c.bgPrimary,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.separator),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Today',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (_dateFilterMode == 'month') ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.separator),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TdPressable(
                        onTap: () => _updateFilterState(
                          () => _selectedMonth = _shiftMonthKey(_selectedMonth, -1),
                        ),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: c.bgPrimary,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.separator),
                          ),
                          child: Icon(
                            LucideIcons.chevronLeft,
                            size: 16,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                      Text(
                        _formatMonthLabel(_selectedMonth),
                        style: FinanceTypography.mono(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                      TdPressable(
                        onTap: () => _updateFilterState(
                          () => _selectedMonth = _shiftMonthKey(_selectedMonth, 1),
                        ),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: c.bgPrimary,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.separator),
                          ),
                          child: Icon(
                            LucideIcons.chevronRight,
                            size: 16,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 30,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: monthOptions.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (_, idx) {
                        final mk = monthOptions[idx];
                        final active = _selectedMonth == mk;
                        return TdPressable(
                          onTap: () =>
                              _updateFilterState(() => _selectedMonth = mk),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: active ? c.accent : c.bgPrimary,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: active ? c.accent : c.separator,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _formatMonthLabel(mk),
                              style: FinanceTypography.mono(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: active ? Colors.white : c.textSecondary,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (_dateFilterMode == 'custom') ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.separator),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'From',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: c.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        TdPressable(
                          onTap: () async {
                            final iso =
                                await _pickIsoDate(ctx, _customStartDate);
                            if (iso != null) {
                              _updateFilterState(() => _customStartDate = iso);
                            }
                          },
                          child: Container(
                            height: 36,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: c.bgPrimary,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.separator),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.calendar,
                                  size: 13,
                                  color: c.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _customStartDate,
                                    overflow: TextOverflow.ellipsis,
                                    style: FinanceTypography.mono(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'To',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: c.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        TdPressable(
                          onTap: () async {
                            final iso = await _pickIsoDate(ctx, _customEndDate);
                            if (iso != null) {
                              _updateFilterState(() => _customEndDate = iso);
                            }
                          },
                          child: Container(
                            height: 36,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: c.bgPrimary,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.separator),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.calendar,
                                  size: 13,
                                  color: c.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _customEndDate,
                                    overflow: TextOverflow.ellipsis,
                                    style: FinanceTypography.mono(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: c.textPrimary,
                                    ),
                                  ),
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
            ),
          ],

          const SizedBox(height: 14),

          // Type Filter
          const FieldLabel('Type'),
          BoardSegmentedControl<String>(
            value: _typeFilter,
            items: const [
              (value: 'all', label: 'All', icon: null, activeColor: null),
              (value: 'income', label: 'Income', icon: null, activeColor: null),
              (value: 'expense', label: 'Expense', icon: null, activeColor: null),
            ],
            onChanged: (val) => _updateFilterState(() => _typeFilter = val),
          ),

          if (categories.isNotEmpty) ...[
            const SizedBox(height: 14),
            const FieldLabel('Category'),
            DropdownButtonFormField<String>(
              initialValue: categories.contains(_categoryFilter) ||
                      _categoryFilter == 'all'
                  ? _categoryFilter
                  : 'all',
              isExpanded: true,
              dropdownColor: c.bgPrimary,
              items: [
                const DropdownMenuItem(
                  value: 'all',
                  child: Text('All Categories'),
                ),
                ...categories.map(
                  (cat) => DropdownMenuItem(value: cat, child: Text(cat)),
                ),
              ],
              onChanged: (val) {
                if (val != null) {
                  _updateFilterState(() => _categoryFilter = val);
                }
              },
            ),
          ],

          if (accounts.isNotEmpty) ...[
            const SizedBox(height: 14),
            const FieldLabel('Account'),
            DropdownButtonFormField<String>(
              initialValue: accounts.any((a) => a.id == _accountFilter) ||
                      _accountFilter == 'all'
                  ? _accountFilter
                  : 'all',
              isExpanded: true,
              dropdownColor: c.bgPrimary,
              items: [
                const DropdownMenuItem(
                  value: 'all',
                  child: Text('All Accounts'),
                ),
                ...accounts.map(
                  (acc) => DropdownMenuItem(value: acc.id, child: Text(acc.name)),
                ),
              ],
              onChanged: (val) {
                if (val != null) {
                  _updateFilterState(() => _accountFilter = val);
                }
              },
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _handleDeleteTx(TransactionItem tx) async {
    final c = FinanceColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: c.bgPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Delete transaction?',
          style: FinanceTypography.display(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
          ),
        ),
        content: Text(
          'Are you sure you want to delete this transaction record?',
          style: TextStyle(fontSize: 13.5, color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: Text(
              'Delete',
              style: TextStyle(color: c.rose, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(ledgerProvider.notifier).deleteTransaction(tx.id);
      if (mounted && _expandedTxId == tx.id) {
        setState(() => _expandedTxId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    ref.watch(financeMetaVersionProvider);

    final ledgerAsync = ref.watch(ledgerProvider);
    final accountsAsync = ref.watch(accountsProvider);
    final currency = ref.watch(financeCurrencyProvider);
    final isSpecialMode = ref.watch(financeLedgerSubModeProvider) == 1;
    final hideBalances = ref.watch(hideBalanceProvider);

    final transactions =
        ledgerAsync.valueOrNull?.transactions ?? const <TransactionItem>[];
    final accounts = accountsAsync.valueOrNull ?? const <FinancialAccount>[];
    final accountMap = {for (final a in accounts) a.id: a};

    final filtered = _computeFiltered(transactions, accountMap);

    double totalFilteredExpense = 0;
    double totalFilteredIncome = 0;
    for (final tx in filtered) {
      if (tx.isIncome) {
        totalFilteredIncome += tx.amount;
      } else {
        totalFilteredExpense += tx.amount;
      }
    }

    final txDatesSet = <String>{};
    for (final tx in transactions) {
      final raw = tx.date.isNotEmpty ? tx.date : (tx.createdAt ?? '');
      if (raw.length >= 10) txDatesSet.add(raw.substring(0, 10));
    }

    // Group filtered transactions by YYYY-MM-DD descending
    final groupedMap =
        <String, ({String date, String header, double income, double expense, List<TransactionItem> items})>{};
    for (final tx in filtered) {
      final dateKey = tx.date.isNotEmpty
          ? (tx.date.length >= 10 ? tx.date.substring(0, 10) : tx.date)
          : (tx.createdAt != null && tx.createdAt!.length >= 10
              ? tx.createdAt!.substring(0, 10)
              : _getTodayIso());
      final existing = groupedMap[dateKey];
      if (existing == null) {
        groupedMap[dateKey] = (
          date: dateKey,
          header: _formatDailyHeader(dateKey),
          income: tx.isIncome ? tx.amount : 0.0,
          expense: tx.isIncome ? 0.0 : tx.amount,
          items: [tx],
        );
      } else {
        existing.items.add(tx);
        groupedMap[dateKey] = (
          date: dateKey,
          header: existing.header,
          income: existing.income + (tx.isIncome ? tx.amount : 0.0),
          expense: existing.expense + (tx.isIncome ? 0.0 : tx.amount),
          items: existing.items,
        );
      }
    }
    final dailyGroups = groupedMap.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final todayIso = _getTodayIso();
    final activeRollerMonth =
        _dateFilterMode == 'date' ? _selectedDate.substring(0, 7) : _selectedMonth;
    final isLoading = ledgerAsync.isLoading && transactions.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
          // ── 1. RollableCalendarStrip ──
          RollableCalendarStrip(
            monthKey: activeRollerMonth,
            selectedDate: _dateFilterMode == 'date' ? _selectedDate : null,
            markedDates: txDatesSet,
            todayIso: todayIso,
            expenseLabel: hideBalances
                ? '••••••'
                : '-${formatFinanceCurrency(totalFilteredExpense, currency)}',
            incomeLabel: hideBalances
                ? '••••••'
                : formatFinanceCurrency(totalFilteredIncome, currency),
            onPrevMonth: () {
              final prev = _shiftMonthKey(activeRollerMonth, -1);
              _updateFilterState(() {
                _selectedMonth = prev;
                if (_dateFilterMode == 'date') {
                  _selectedDate = '$prev-01';
                }
              });
            },
            onNextMonth: () {
              final next = _shiftMonthKey(activeRollerMonth, 1);
              _updateFilterState(() {
                _selectedMonth = next;
                if (_dateFilterMode == 'date') {
                  _selectedDate = '$next-01';
                }
              });
            },
            onSelectDate: (iso) {
              _updateFilterState(() {
                _selectedMonth = iso.substring(0, 7);
                _selectedDate = iso;
                _dateFilterMode = 'date';
              });
            },
            onClearDate: () => _updateFilterState(() => _dateFilterMode = 'all'),
          ),
          const SizedBox(height: 10),

          // ── 2. Loading / Empty / Daily Grouped Stream ──
          if (isLoading)
            FinanceGlassCard(
              borderRadius: 24,
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
              child: Center(
                child: Text(
                  'Loading daily financial ledger...',
                  style: TextStyle(fontSize: 13.5, color: c.textSecondary),
                ),
              ),
            )
          else if (dailyGroups.isEmpty)
            FinanceGlassCard(
              borderRadius: 24,
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: c.bgSecondary,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.separator),
                    ),
                    child: Icon(LucideIcons.layers, size: 20, color: c.accent),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No transactions recorded',
                    style: FinanceTypography.display(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: Text(
                      _hasActiveFilters
                          ? 'No transactions matched your current search or filter criteria.'
                          : isSpecialMode
                              ? 'Your capital investment vault is empty. Log high-ticket capital expenditures or asset buys here.'
                              : 'Start tracking your daily operational cashflow by logging your first income or expense.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: c.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      if (_hasActiveFilters)
                        BoardButton(
                          label: 'Reset Filters',
                          leadingIcon: LucideIcons.rotateCcw,
                          variant: 'secondary',
                          height: 38,
                          onPressed: _resetFilters,
                        ),
                      BoardButton(
                        label: 'Create First Entry',
                        leadingIcon: LucideIcons.plus,
                        variant: 'secondary',
                        height: 38,
                        onPressed: widget.onOpenCreateModal,
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final isMultiCol = constraints.maxWidth >= 500;
                final dayWidgets = List.generate(dailyGroups.length, (gIdx) {
                  final group = dailyGroups[gIdx];
                  final groupHeader = Padding(
                    padding: EdgeInsets.fromLTRB(
                      isMultiCol ? 4 : 14,
                      11,
                      isMultiCol ? 4 : 14,
                      10,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          group.header,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (group.income > 0) ...[
                              Text(
                                hideBalances
                                    ? '••••'
                                    : '+${formatFinanceCurrency(group.income, currency)}',
                                style: FinanceTypography.mono(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: c.emerald,
                                ),
                              ),
                              if (group.expense > 0) const SizedBox(width: 8),
                            ],
                            if (group.expense > 0)
                              Text(
                                hideBalances
                                    ? '••••'
                                    : '-${formatFinanceCurrency(group.expense, currency)}',
                                style: FinanceTypography.mono(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: c.rose,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );

                  final txWidgets = List.generate(group.items.length, (tIdx) {
                        final tx = group.items[tIdx];
                        final catStyle =
                            FinanceCategoryUtils.getCategoryStyle(tx.category);
                        final isExpanded = _expandedTxId == tx.id;
                        final accountName = tx.accountName ??
                            (tx.accountId != null
                                ? accountMap[tx.accountId]?.name
                                : null) ??
                            'Cash Wallet';
                        final accountChip =
                            FinanceCategoryUtils.getAccountChipStyle(accountName);
                        final noteText = tx.displayNote.trim();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TdPressable(
                              onTap: () {
                                setState(() {
                                  _expandedTxId = isExpanded ? null : tx.id;
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    // Compact Default Row
                                    Row(
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: c.isDark
                                                ? catStyle.darkBg
                                                : catStyle.lightBg,
                                            border: Border.all(
                                              color: catStyle.borderColor,
                                            ),
                                          ),
                                          child: Icon(
                                            catStyle.icon,
                                            size: 16,
                                            color: catStyle.color,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                tx.displayTitle,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  color: c.textPrimary,
                                                  height: 1.2,
                                                ),
                                              ),
                                              if (tx.category.isNotEmpty) ...[
                                                const SizedBox(height: 2),
                                                Text(
                                                  tx.category,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w500,
                                                    color: c.textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              hideBalances
                                                  ? '••••••'
                                                  : '${tx.isIncome ? '+' : '-'}${formatFinanceCurrency(tx.amount, currency)}',
                                              style: FinanceTypography.mono(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: tx.isIncome
                                                    ? c.emerald
                                                    : c.rose,
                                                height: 1.2,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                  maxWidth: 112),
                                              child: Text(
                                                accountChip.label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: c.textTertiary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),

                                    // Expanded Details
                                    TdSectionCollapse(
                                      expanded: isExpanded,
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 10),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Divider(height: 1, color: c.separator),
                                            const SizedBox(height: 10),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.spaceBetween,
                                              children: [
                                                Flexible(
                                                  child: Wrap(
                                                    spacing: 6,
                                                    runSpacing: 4,
                                                    crossAxisAlignment:
                                                        WrapCrossAlignment.center,
                                                    children: [
                                                      Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 8,
                                                          vertical: 3,
                                                        ),
                                                        decoration: BoxDecoration(
                                                          color:
                                                              accountChip.bgColor,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(999),
                                                          border: Border.all(
                                                            color: accountChip
                                                                .borderColor,
                                                          ),
                                                        ),
                                                        child: Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Icon(
                                                              accountChip.icon,
                                                              size: 12,
                                                              color: accountChip
                                                                  .color,
                                                            ),
                                                            const SizedBox(
                                                                width: 4),
                                                            Text(
                                                              accountChip.label,
                                                              style: TextStyle(
                                                                fontSize: 10.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w500,
                                                                color:
                                                                    accountChip
                                                                        .color,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      if (tx.isSpecial == 1)
                                                        Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            horizontal: 6,
                                                            vertical: 2,
                                                          ),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: c.indigoSoft,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        999),
                                                            border: Border.all(
                                                              color: c.indigo
                                                                  .withValues(
                                                                      alpha:
                                                                          0.25),
                                                            ),
                                                          ),
                                                          child: Text(
                                                            'Capital',
                                                            style:
                                                                FinanceTypography
                                                                    .mono(
                                                              fontSize: 10,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500,
                                                              color: c.indigo,
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                                if (tx.category.isNotEmpty) ...[
                                                  const SizedBox(width: 8),
                                                  TdPressable(
                                                    onTap: () {
                                                      _updateFilterState(() {
                                                        _categoryFilter =
                                                            _categoryFilter ==
                                                                    tx.category
                                                                ? 'all'
                                                                : tx.category;
                                                      });
                                                    },
                                                    child: Text(
                                                      'Filter: ${tx.category}',
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                        color: c.accent,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            if (noteText.isNotEmpty) ...[
                                              const SizedBox(height: 8),
                                              Text(
                                                noteText,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: c.textSecondary,
                                                ),
                                              ),
                                            ],
                                            const SizedBox(height: 8),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.end,
                                              children: [
                                                if (widget.onEditTransaction !=
                                                    null) ...[
                                                  _LedgerActionBtn(
                                                    icon: LucideIcons.pencil,
                                                    label: 'Edit',
                                                    textColor: c.textPrimary,
                                                    bgColor: c.bgSecondary,
                                                    borderColor: c.separator,
                                                    onTap: () =>
                                                        widget.onEditTransaction!(
                                                            tx),
                                                  ),
                                                  const SizedBox(width: 6),
                                                ],
                                                _LedgerActionBtn(
                                                  icon: LucideIcons.trash2,
                                                  label: 'Delete',
                                                  textColor: c.rose,
                                                  bgColor: c.roseSoft,
                                                  borderColor: c.rose
                                                      .withValues(alpha: 0.22),
                                                  onTap: () => _handleDeleteTx(tx),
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
                            ),
                            if (!isMultiCol && tIdx < group.items.length - 1)
                              Padding(
                                padding: const EdgeInsets.only(left: 60, right: 14),
                                child: Divider(
                                  height: 1,
                                  thickness: 0.8,
                                  color: c.separator,
                                ),
                              ),
                          ],
                        );
                      });

                  if (isMultiCol) {
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: gIdx == dailyGroups.length - 1 ? 0 : 14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          groupHeader,
                          FinanceResponsiveGrid(
                            spacing: 10,
                            children: txWidgets
                                .map(
                                  (w) => FinanceGlassCard(
                                    borderRadius: 16,
                                    padding: EdgeInsets.zero,
                                    child: w,
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    );
                  }

                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: gIdx == dailyGroups.length - 1 ? 0 : 12,
                    ),
                    child: FinanceGlassCard(
                      borderRadius: 18,
                      padding: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          groupHeader,
                          Divider(height: 1, thickness: 0.8, color: c.separator),
                          ...txWidgets,
                        ],
                      ),
                    ),
                  );
                });

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: dayWidgets,
                );
              },
            ),
        ],
    );
  }
}

class _LedgerActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color textColor;
  final Color bgColor;
  final Color borderColor;
  final VoidCallback onTap;

  const _LedgerActionBtn({
    required this.icon,
    required this.label,
    required this.textColor,
    required this.bgColor,
    required this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TdPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: textColor),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
