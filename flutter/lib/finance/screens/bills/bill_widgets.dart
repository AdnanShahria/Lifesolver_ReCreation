part of '../finance_bills_tab.dart';

class _BillSummaryCell extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _BillSummaryCell({
    required this.label,
    required this.value,
    required this.color,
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
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FinanceTypography.body(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: c.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            FlipCounter(
              value: value,
              style: FinanceTypography.mono(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return TdPressable(
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? c.accent : c.bgPrimary,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? c.accent : c.borderButton,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 12,
                color: selected ? Colors.white : c.textSecondary,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillCard extends StatelessWidget {
  final BillModel bill;
  final BillExtendedMeta meta;
  final String currency;
  final bool isExpanded;
  final bool isMutating;
  final VoidCallback onToggleExpand;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;
  final VoidCallback onLogMonth;
  final VoidCallback onMarkPaid;

  const _BillCard({
    required this.bill,
    required this.meta,
    required this.currency,
    required this.isExpanded,
    required this.isMutating,
    required this.onToggleExpand,
    this.onEdit,
    required this.onDelete,
    required this.onLogMonth,
    required this.onMarkPaid,
  });

  String _getCountdownText() {
    if (bill.status == 'paid') return 'Paid for current cycle';
    if (bill.isOverdue) {
      final days = bill.daysRemaining.abs();
      return '$days ${days == 1 ? 'day' : 'days'} overdue';
    }
    if (bill.daysRemaining == 0) return 'Due today';
    if (bill.daysRemaining == 1) return 'Due tomorrow';
    return 'In ${bill.daysRemaining} days';
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final bool isPaid = bill.status == 'paid';
    final bool isOverdue = bill.isOverdue || bill.status == 'overdue';

    late final String badgeLabel;
    late final Color badgeColor;
    late final Color badgeBg;
    late final IconData badgeIcon;
    if (isPaid) {
      badgeLabel = 'Paid';
      badgeColor = c.emerald;
      badgeBg = c.emeraldSoft;
      badgeIcon = LucideIcons.checkCircle2;
    } else if (isOverdue) {
      badgeLabel = 'Overdue';
      badgeColor = c.rose;
      badgeBg = c.roseSoft;
      badgeIcon = LucideIcons.alertCircle;
    } else if (bill.daysRemaining <= 3) {
      badgeLabel = 'Due soon';
      badgeColor = c.amber;
      badgeBg = c.amberSoft;
      badgeIcon = LucideIcons.clock;
    } else {
      badgeLabel = '${bill.daysRemaining}d left';
      badgeColor = c.textSecondary;
      badgeBg = c.bgSecondary;
      badgeIcon = LucideIcons.clock;
    }

    final double discount = meta.discountAmount ?? 0.0;
    final double basePrice = meta.baseAmount ?? (bill.amount + discount);
    final int durationMonths = meta.durationMonths ?? 12;
    final String startedAt = meta.startedAt ??
        (bill.createdAt != null && bill.createdAt!.length >= 10
            ? bill.createdAt!.substring(0, 10)
            : bill.dueDate);
    final monthlyPayments = meta.monthlyPayments;
    final int paidMonthsCount =
        monthlyPayments.isNotEmpty ? monthlyPayments.length : (isPaid ? 1 : 0);
    final int remainingMonths = math.max(0, durationMonths - paidMonthsCount);
    final double overallPaid = monthlyPayments.isNotEmpty
        ? monthlyPayments.fold<double>(0.0, (s, p) => s + p.amountPaid)
        : (isPaid ? bill.amount : 0.0);
    final double projectedTotal = bill.amount * durationMonths;
    final int monthProgress =
        ((paidMonthsCount / math.max(1, durationMonths)) * 100).round().clamp(0, 100);
    final priceHistory = meta.priceHistory;
    final double priceDelta = priceHistory.length >= 2
        ? priceHistory.last.price - priceHistory.first.price
        : 0.0;

    final String recPeriod = bill.recurrencePeriod.isNotEmpty
        ? '${bill.recurrencePeriod[0].toUpperCase()}${bill.recurrencePeriod.substring(1)}'
        : 'Monthly';

    return FinanceGlassCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      borderColor: isOverdue ? c.rose.withValues(alpha: 0.45) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card Top
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          bill.name,
                          style: FinanceTypography.display(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                        if (bill.autoPay == 1)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(LucideIcons.zap, size: 10, color: c.accent),
                                const SizedBox(width: 3),
                                Text(
                                  'Auto-Pay',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: c.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          bill.category,
                          style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                        ),
                        Text('·', style: TextStyle(color: c.textTertiary)),
                        Text(
                          recPeriod,
                          style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                        ),
                        if (meta.accountName != null && meta.accountName!.isNotEmpty) ...[
                          Text('·', style: TextStyle(color: c.textTertiary)),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.bgSecondary,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: c.separator),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: FinanceCategoryUtils.parseColor(
                                      meta.accountColor ?? '#EC4899',
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 110),
                                  child: Text(
                                    meta.accountName!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(999),
                      border: (!isPaid && !isOverdue && bill.daysRemaining > 3)
                          ? Border.all(color: c.separator)
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(badgeIcon, size: 12, color: badgeColor),
                        const SizedBox(width: 4),
                        Text(
                          badgeLabel,
                          style: FinanceTypography.mono(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: badgeColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onEdit != null)
                    TdPressable(
                      onTap: onEdit,
                      child: SizedBox(
                        width: 30,
                        height: 30,
                        child: Center(
                          child: Icon(
                            LucideIcons.pencil,
                            size: 14,
                            color: c.textTertiary,
                          ),
                        ),
                      ),
                    ),
                  TdPressable(
                    onTap: onDelete,
                    child: SizedBox(
                      width: 30,
                      height: 30,
                      child: Center(
                        child: Icon(
                          LucideIcons.trash2,
                          size: 14,
                          color: c.textTertiary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: c.separator),
          const SizedBox(height: 10),

          // Amount, Discount & Due Date
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          formatFinanceCurrency(bill.amount, currency),
                          style: FinanceTypography.mono(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                            letterSpacing: -0.5,
                          ),
                        ),
                        if (discount > 0)
                          Text(
                            formatFinanceCurrency(basePrice, currency),
                            style: FinanceTypography.mono(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: c.textTertiary,
                            ).copyWith(decoration: TextDecoration.lineThrough),
                          ),
                      ],
                    ),
                    if (discount > 0 || priceDelta != 0) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (discount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.emeraldSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Discount -${formatFinanceCurrency(discount, currency)}',
                                style: FinanceTypography.mono(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: c.emerald,
                                ),
                              ),
                            ),
                          if (priceDelta != 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: priceDelta > 0 ? c.roseSoft : c.emeraldSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    priceDelta > 0
                                        ? LucideIcons.trendingUp
                                        : LucideIcons.trendingDown,
                                    size: 11,
                                    color: priceDelta > 0 ? c.rose : c.emerald,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${priceDelta > 0 ? '+' : '-'}${formatFinanceCurrency(priceDelta.abs(), currency)} change',
                                    style: FinanceTypography.mono(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: priceDelta > 0 ? c.rose : c.emerald,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.calendar, size: 12, color: c.textTertiary),
                      const SizedBox(width: 4),
                      Text(
                        bill.dueDate,
                        style: FinanceTypography.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _getCountdownText(),
                    style: FinanceTypography.body(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: isOverdue
                          ? c.rose
                          : (isPaid
                              ? c.emerald
                              : (bill.daysRemaining <= 3 ? c.amber : c.textTertiary)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Deal Timeline Box
          AstryxInsetSurface(
            borderRadius: 12,
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Started $startedAt',
                      style: FinanceTypography.body(fontSize: 11, color: c.textSecondary),
                    ),
                    Text(
                      '$paidMonthsCount/${durationMonths}m (${remainingMonths}m left)',
                      style: FinanceTypography.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 6,
                    width: double.infinity,
                    color: c.bgTertiary,
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: monthProgress / 100.0,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: FinanceCategoryUtils.dynamicGradient(c.rose),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Paid: ${formatFinanceCurrency(overallPaid, currency)}',
                      style: FinanceTypography.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: c.textSecondary,
                      ),
                    ),
                    Text(
                      'Plan total: ${formatFinanceCurrency(projectedTotal, currency)}',
                      style: FinanceTypography.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Expandable Month Payments + Log Month
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TdPressable(
                onTap: onToggleExpand,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isExpanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                      size: 14,
                      color: c.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Month Payments (${monthlyPayments.length})',
                      style: FinanceTypography.body(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              TdPressable(
                onTap: onLogMonth,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.separator),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.plus, size: 12, color: c.textPrimary),
                      const SizedBox(width: 4),
                      Text(
                        'Log Month',
                        style: FinanceTypography.body(
                          fontSize: 11,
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

          TdSectionCollapse(
            expanded: isExpanded,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: monthlyPayments.isEmpty
                  ? Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.separator),
                      ),
                      child: Text(
                        'No monthly payments logged yet.',
                        textAlign: TextAlign.center,
                        style: FinanceTypography.body(
                          fontSize: 11,
                          color: c.textTertiary,
                        ),
                      ),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 144),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: monthlyPayments.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (context, idx) {
                          final mp = monthlyPayments[idx];
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: c.bgSecondary,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: c.separator),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: RichText(
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    text: TextSpan(
                                      style: FinanceTypography.body(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: c.textPrimary,
                                      ),
                                      children: [
                                        TextSpan(text: mp.monthLabel),
                                        if (mp.note != null && mp.note!.isNotEmpty)
                                          TextSpan(
                                            text: ' · ${mp.note}',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w400,
                                              color: c.textTertiary,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  formatFinanceCurrency(mp.amountPaid, currency),
                                  style: FinanceTypography.mono(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                                if (mp.discountApplied != null &&
                                    mp.discountApplied! > 0) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '(-${formatFinanceCurrency(mp.discountApplied!, currency)})',
                                    style: FinanceTypography.mono(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: c.emerald,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ),

          const SizedBox(height: 12),
          Divider(height: 1, color: c.separator),
          const SizedBox(height: 10),

          // Footer 1-Tap Action
          if (isPaid)
            Container(
              height: 38,
              width: double.infinity,
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.separator),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(LucideIcons.checkCircle2, size: 14, color: c.emerald),
                  const SizedBox(width: 6),
                  Text(
                    'Expense logged in ledger',
                    style: FinanceTypography.body(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: c.emerald,
                    ),
                  ),
                ],
              ),
            )
          else
            TdPressable(
              onTap: isMutating ? null : onMarkPaid,
              child: Opacity(
                opacity: isMutating ? 0.6 : 1.0,
                child: Container(
                  height: 38,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFF059669),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(LucideIcons.checkCircle2, size: 16, color: Colors.white),
                      SizedBox(width: 6),
                      Text(
                        'Mark Paid',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

