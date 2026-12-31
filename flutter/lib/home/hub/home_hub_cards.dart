part of '../home_hub_screen.dart';

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.c,
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final FinanceColors c;
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: c.isDark ? const Color(0xFF121622) : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: accent.withValues(alpha: 0.30)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExecutivePlannerCard extends StatelessWidget {
  const _ExecutivePlannerCard({
    required this.c,
    required this.lang,
    required this.todayCount,
    required this.overdueCount,
    required this.completedCount,
    required this.previewTasks,
    required this.onOpen,
    required this.onOpenView,
    required this.onToggleTask,
    required this.onAddTask,
  });

  final FinanceColors c;
  final String lang;
  final int todayCount;
  final int overdueCount;
  final int completedCount;
  final List<Task> previewTasks;
  final VoidCallback onOpen;
  final ValueChanged<SmartView> onOpenView;
  final ValueChanged<Task> onToggleTask;
  final VoidCallback onAddTask;

  @override
  Widget build(BuildContext context) {
    final isDark = c.isDark;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111520) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? c.accent.withValues(alpha: 0.22)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.calendarClock, size: 17, color: c.accent),
              const SizedBox(width: 8),
              Text(
                trLang(lang, en: 'Planner', bn: 'প্ল্যানার'),
                style: FinanceTypography.display(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: onOpen,
                icon: Text(trLang(lang, en: 'Open', bn: 'খুলুন')),
                label: const Icon(LucideIcons.chevronRight, size: 15),
                style: TextButton.styleFrom(
                  foregroundColor: c.accent,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatChip(
                c: c,
                label: trLang(lang, en: 'Today', bn: 'আজ'),
                value: '$todayCount',
                color: c.accent,
                onTap: () => onOpenView(SmartView.today),
              ),
              const SizedBox(width: 8),
              _StatChip(
                c: c,
                label: trLang(lang, en: 'Overdue', bn: 'বাকি'),
                value: '$overdueCount',
                color: overdueCount > 0 ? c.rose : c.textSecondary,
                onTap: () => onOpenView(SmartView.today),
              ),
              const SizedBox(width: 8),
              _StatChip(
                c: c,
                label: trLang(lang, en: 'Done', bn: 'সম্পন্ন'),
                value: '$completedCount',
                color: c.emerald,
                onTap: () => onOpenView(SmartView.completed),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (previewTasks.isEmpty)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onAddTask,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: c.accent.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.accent.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.plus, size: 15, color: c.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        trLang(
                          lang,
                          en: 'No open tasks yet. Tap to add your first task.',
                          bn: 'এখনো কোনো কাজ নেই। প্রথম কাজ যোগ করতে ট্যাপ করুন।',
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final t in previewTasks)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  HapticFeedback.lightImpact();
                  onToggleTask(t);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Row(
                    children: [
                      Icon(
                        t.completed
                            ? LucideIcons.checkCircle2
                            : LucideIcons.circle,
                        size: 16,
                        color: t.completed ? c.emerald : c.accent,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          t.title.isEmpty ? 'Untitled task' : t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: c.textPrimary,
                            decoration: t.completed
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                      if (t.dueDate != null && t.dueDate!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            t.dueDate!,
                            style: FinanceTypography.mono(
                              fontSize: 10.5,
                              color: c.textTertiary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _ExecutiveFinanceCard extends StatelessWidget {
  const _ExecutiveFinanceCard({
    required this.c,
    required this.lang,
    required this.symbol,
    required this.netWorth,
    required this.income,
    required this.spent,
    required this.walletCount,
    required this.onOpen,
    required this.onOpenLedger,
    required this.onAddExpense,
  });

  final FinanceColors c;
  final String lang;
  final String symbol;
  final String netWorth;
  final String income;
  final String spent;
  final int walletCount;
  final VoidCallback onOpen;
  final VoidCallback onOpenLedger;
  final VoidCallback onAddExpense;

  @override
  Widget build(BuildContext context) {
    final isDark = c.isDark;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111520) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? c.emerald.withValues(alpha: 0.22)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.walletCards, size: 17, color: c.emerald),
              const SizedBox(width: 8),
              Text(
                trLang(lang, en: 'Finance', bn: 'ফাইন্যান্স'),
                style: FinanceTypography.display(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: onOpen,
                icon: Text(trLang(lang, en: 'Manage', bn: 'দেখুন')),
                label: const Icon(LucideIcons.chevronRight, size: 15),
                style: TextButton.styleFrom(
                  foregroundColor: c.emerald,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '$symbol$netWorth',
            style: FinanceTypography.mono(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            walletCount == 0
                ? trLang(
                    lang,
                    en: 'No wallets added yet — tap Manage to add one',
                    bn: 'এখনো কোনো ওয়ালেট নেই — যোগ করতে দেখুন-এ ট্যাপ করুন',
                  )
                : trLang(
                    lang,
                    en: 'Across $walletCount active wallet${walletCount == 1 ? '' : 's'}',
                    bn: '$walletCountটি ওয়ালেটের মোট ব্যালেন্স',
                  ),
            style: TextStyle(fontSize: 11.5, color: c.textSecondary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatChip(
                c: c,
                label: trLang(lang, en: 'Monthly In', bn: 'মাসিক আয়'),
                value: '+$symbol$income',
                color: c.emerald,
                onTap: onOpenLedger,
              ),
              const SizedBox(width: 8),
              _StatChip(
                c: c,
                label: trLang(lang, en: 'Monthly Out', bn: 'মাসিক খরচ'),
                value: '-$symbol$spent',
                color: c.rose,
                onTap: onAddExpense,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.c,
    required this.label,
    required this.value,
    required this.color,
    this.onTap,
  });

  final FinanceColors c;
  final String label;
  final String value;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: color.withValues(alpha: 0.20)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 10.5, color: c.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FinanceTypography.mono(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VerticalTile extends StatelessWidget {
  const _VerticalTile({
    super.key,
    required this.c,
    required this.icon,
    required this.accent,
    required this.name,
    required this.badge,
    required this.headline,
    required this.subtitle,
    required this.onTap,
    this.muted = false,
  });

  final FinanceColors c;
  final IconData icon;
  final Color accent;
  final String name;
  final String badge;
  final String headline;
  final String subtitle;
  final VoidCallback onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final isDark = c.isDark;
    return Material(
      color: isDark ? const Color(0xFF111520) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: muted
                  ? (isDark ? const Color(0xFF232633) : const Color(0xFFE2E8F0))
                  : accent.withValues(alpha: isDark ? 0.24 : 0.20),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: muted ? c.textTertiary : accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: muted ? c.textSecondary : c.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    badge,
                    style: FinanceTypography.mono(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: muted ? c.textTertiary : accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                headline,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FinanceTypography.display(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: muted ? c.textSecondary : c.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: c.textTertiary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

