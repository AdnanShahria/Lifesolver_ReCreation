import React, { useMemo, useState } from 'react';
import {
  ArrowDownLeft,
  ArrowUpRight,
  CreditCard,
  HandCoins,
  PiggyBank,
  Target,
  Wallet,
} from 'lucide-react';
import { RiArrowRightUpLine } from '@remixicon/react';
import { Modal, ModalBody, ModalHeader } from '@/components/base/modal/modal';
import { SearchField } from '@/components/base/search-field/search-field';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { cx } from '@/utils/cx';
import type {
  Bill,
  Budget,
  FinancialAccount,
  Loan,
  SavingsPot,
  Transaction,
} from '../types';
import { formatCurrency } from '../hooks/useFinance';
import { getCategoryStyle } from './LedgerTable';
import { renderAccountIcon } from './AccountsCarousel';
import { getAccountVisualMeta } from '../utils/financeCustomMeta';
import type { FinanceTab } from './FinanceSidebar';

export interface FinanceSearchModalProps {
  isOpen: boolean;
  onClose: () => void;
  defaultScope?: FinanceTab;
  currency: string;
  accounts: FinancialAccount[];
  transactions: Transaction[];
  budgets: Budget[];
  pots: SavingsPot[];
  bills: Bill[];
  loans: Loan[];
  onSelectTab: (tab: FinanceTab) => void;
  onInspectAccount: (account: FinancialAccount) => void;
  onPayBill?: (bill: Bill) => void;
  onRepayLoan?: (loan: Loan) => void;
  onDepositPot?: (pot: SavingsPot) => void;
}

type SearchScope = 'all' | 'ledger' | 'accounts' | 'budgets' | 'savings' | 'bills' | 'loans';

const SCOPE_LABELS: Array<{ id: SearchScope; label: string }> = [
  { id: 'all', label: 'All' },
  { id: 'ledger', label: 'Activity' },
  { id: 'accounts', label: 'Accounts' },
  { id: 'budgets', label: 'Budgets' },
  { id: 'savings', label: 'Pots' },
  { id: 'bills', label: 'Bills' },
  { id: 'loans', label: 'Loans' },
];

function mapTabToScope(tab?: FinanceTab): SearchScope {
  if (tab === 'wallets') return 'accounts';
  if (tab === 'ledger' || tab === 'budgets' || tab === 'savings' || tab === 'bills' || tab === 'loans') {
    return tab;
  }
  return 'all';
}

/**
 * Universal Finance Search with distinct card aesthetics per Finance entity type:
 * - Accounts: tinted wallet strip + custom image/icon
 * - Ledger: category circle + signed mono figure + account chip
 * - Budgets: progress meter + remaining guardrail badge
 * - Savings Pots: emerald reserve accent + target progress
 * - Bills: rose/amber due status + quick Mark Paid
 * - Loans: indigo/emerald counterparty badge + quick Repay
 */
export const FinanceSearchModal: React.FC<FinanceSearchModalProps> = ({
  isOpen,
  onClose,
  defaultScope,
  currency,
  accounts,
  transactions,
  budgets,
  pots,
  bills,
  loans,
  onSelectTab,
  onInspectAccount,
  onPayBill,
  onRepayLoan,
  onDepositPot,
}) => {
  const [query, setQuery] = useState('');
  const [scope, setScope] = useState<SearchScope>(() => mapTabToScope(defaultScope));

  React.useEffect(() => {
    if (isOpen) {
      setScope(mapTabToScope(defaultScope));
    }
  }, [isOpen, defaultScope]);

  const q = query.trim().toLowerCase();

  const results = useMemo(() => {
    const matchText = (...parts: Array<string | null | undefined>) => {
      if (!q) return true;
      return parts.some((p) => (p || '').toLowerCase().includes(q));
    };

    return {
      accounts:
        scope === 'all' || scope === 'accounts'
          ? accounts.filter((a) => matchText(a.name, a.type, a.subtype, a.currency)).slice(0, 6)
          : [],
      transactions:
        scope === 'all' || scope === 'ledger'
          ? transactions
              .filter((t) =>
                matchText(t.payee, t.category, t.description, t.accountName)
              )
              .slice(0, 8)
          : [],
      budgets:
        scope === 'all' || scope === 'budgets'
          ? budgets.filter((b) => matchText(b.name, b.category, b.period)).slice(0, 6)
          : [],
      pots:
        scope === 'all' || scope === 'savings'
          ? pots.filter((p) => matchText(p.name, p.category)).slice(0, 6)
          : [],
      bills:
        scope === 'all' || scope === 'bills'
          ? bills.filter((b) => matchText(b.name, b.category, b.recurrencePeriod)).slice(0, 6)
          : [],
      loans:
        scope === 'all' || scope === 'loans'
          ? loans.filter((l) => matchText(l.personName, l.notes, l.type, l.contactInfo)).slice(0, 6)
          : [],
    };
  }, [accounts, transactions, budgets, pots, bills, loans, q, scope]);

  const totalMatches =
    results.accounts.length +
    results.transactions.length +
    results.budgets.length +
    results.pots.length +
    results.bills.length +
    results.loans.length;

  return (
    <Modal
      isOpen={isOpen}
      onOpenChange={(open) => {
        if (!open) onClose();
      }}
      size="lg"
    >
      <ModalHeader
        title="Search Finance"
        titleClassName="text-text-secondary/75"
      />

      <ModalBody>
        <div className="space-y-4 py-0.5">
          <SearchField
            aria-label="Search across finance"
            placeholder="Search Netflix, Food, bKash, Sarah..."
            value={query}
            onChange={setQuery}
            autoFocus={typeof window === 'undefined' || !window.matchMedia('(pointer: coarse)').matches}
            shape="rounded"
          />

          {/* Scope Filter Chips */}
          <div className="flex items-center gap-1.5 overflow-x-auto scrollbar-none pb-0.5">
            {SCOPE_LABELS.map((item) => {
              const active = scope === item.id;
              return (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => setScope(item.id)}
                  className={cx(
                    'td-pressable h-7 shrink-0 rounded-full px-3 text-caption-1-semibold transition-colors cursor-pointer',
                    active
                      ? 'bg-button-primary text-text-white shadow-xs'
                      : 'border border-separator-border bg-background-secondary-default text-text-secondary hover:text-text-primary'
                  )}
                >
                  {item.label}
                </button>
              );
            })}
          </div>

          {totalMatches === 0 ? (
            <div className="rounded-2xl border border-dashed border-separator-border bg-background-secondary-default/60 py-10 text-center text-body-2-regular text-text-secondary">
              No matching records found for “{query}”.
            </div>
          ) : (
            <div className="space-y-4 max-h-[54vh] overflow-y-auto pr-0.5 custom-scrollbar">
              {/* 1. Account Cards (Signature Wallet Strip Style) */}
              {results.accounts.length > 0 && (
                <div className="space-y-2">
                  <div className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-wider text-text-tertiary">
                    <Wallet className="size-3.5 text-cyan-500" aria-hidden />
                    <span>Accounts</span>
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                    {results.accounts.map((acc) => {
                      const meta = getAccountVisualMeta(acc.id);
                      return (
                        <button
                          key={acc.id}
                          type="button"
                          onClick={() => {
                            onClose();
                            onInspectAccount(acc);
                          }}
                          className="td-card-interactive relative overflow-hidden rounded-2xl p-3 text-left text-white shadow-xs cursor-pointer"
                          style={{
                            backgroundColor: acc.color || '#0a84ff',
                            backgroundImage: meta.customCardImageDataUrl
                              ? `linear-gradient(135deg, rgba(10,12,18,0.58), rgba(10,12,18,0.42)), url(${meta.customCardImageDataUrl})`
                              : undefined,
                            backgroundSize: 'cover',
                            backgroundPosition: 'center',
                          }}
                        >
                          <div className="flex items-center justify-between gap-2">
                            <div className="flex items-center gap-2 min-w-0">
                              <span className="flex size-7 shrink-0 items-center justify-center rounded-lg bg-white/20 overflow-hidden">
                                {meta.customIconDataUrl ? (
                                  <img
                                    src={meta.customIconDataUrl}
                                    alt=""
                                    className="size-full object-cover"
                                  />
                                ) : (
                                  renderAccountIcon(acc.icon, 'size-3.5 text-white')
                                )}
                              </span>
                              <span className="truncate text-body-2-semibold text-white">
                                {acc.name}
                              </span>
                            </div>
                            <span className="font-mono text-body-2-semibold text-white tabular-nums shrink-0">
                              {formatCurrency(acc.currentBalance, acc.currency)}
                            </span>
                          </div>
                        </button>
                      );
                    })}
                  </div>
                </div>
              )}

              {/* 2. Ledger Transaction Cards (Pastel Category Circle + Signed Mono) */}
              {results.transactions.length > 0 && (
                <div className="space-y-2">
                  <div className="flex items-center justify-between">
                    <span className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-wider text-text-tertiary">
                      <Wallet className="size-3.5 text-emerald-500" aria-hidden />
                      <span>Ledger Entries</span>
                    </span>
                    <button
                      type="button"
                      onClick={() => {
                        onClose();
                        onSelectTab('ledger');
                      }}
                      className="inline-flex items-center gap-0.5 text-[11px] font-semibold text-accent-600 dark:text-accent-400 cursor-pointer"
                    >
                      <span>Open Ledger</span>
                      <RiArrowRightUpLine className="size-3.5" aria-hidden />
                    </button>
                  </div>
                  <div className="space-y-1.5">
                    {results.transactions.map((tx) => {
                      const style = getCategoryStyle(tx.category);
                      const Icon = style.icon;
                      const isIncome = tx.type === 'income';
                      const title = tx.payee || tx.description || tx.category;
                      return (
                        <AstryxSurface
                          key={tx.id}
                          variant="inset"
                          onClick={() => {
                            onClose();
                            onSelectTab('ledger');
                          }}
                          className="td-card-interactive flex items-center justify-between gap-3 px-3 py-2.5 cursor-pointer"
                        >
                          <div className="flex items-center gap-2.5 min-w-0">
                            <span
                              className={cx(
                                'flex size-8 shrink-0 items-center justify-center rounded-full border',
                                style.lightBg,
                                style.darkBg
                              )}
                            >
                              <Icon className="size-4" aria-hidden />
                            </span>
                            <div className="min-w-0">
                              <div className="truncate text-body-2-semibold text-text-primary">
                                {title}
                              </div>
                              <div className="flex items-center gap-1.5 text-[11px] text-text-secondary">
                                <span className="truncate">{tx.category}</span>
                                <span>·</span>
                                <span className="tabular-nums">{tx.date}</span>
                              </div>
                            </div>
                          </div>
                          <span
                            className={cx(
                              'font-mono text-body-2-semibold tabular-nums shrink-0',
                              isIncome
                                ? 'text-emerald-600 dark:text-emerald-400'
                                : 'text-rose-600 dark:text-rose-400'
                            )}
                          >
                            {isIncome ? '+' : '-'}
                            {formatCurrency(tx.amount, currency)}
                          </span>
                        </AstryxSurface>
                      );
                    })}
                  </div>
                </div>
              )}

              {/* 3. Budget Guardrail Cards (Amber/Emerald Meter Accent) */}
              {results.budgets.length > 0 && (
                <div className="space-y-2">
                  <div className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-wider text-text-tertiary">
                    <Target className="size-3.5 text-amber-500" aria-hidden />
                    <span>Budgets</span>
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                    {results.budgets.map((b) => (
                      <div
                        key={b.id}
                        onClick={() => {
                          onClose();
                          onSelectTab('budgets');
                        }}
                        className="td-card-interactive rounded-2xl border-l-4 border border-separator-border border-l-amber-500 bg-background-primary-default p-3 space-y-1.5 cursor-pointer"
                      >
                        <div className="flex items-center justify-between gap-2">
                          <span className="truncate text-body-2-semibold text-text-primary">
                            {b.name}
                          </span>
                          <span className="font-mono text-caption-1-semibold text-amber-600 dark:text-amber-400 tabular-nums">
                            {b.percentSpent}%
                          </span>
                        </div>
                        <div className="flex justify-between text-[11px] font-mono text-text-secondary tabular-nums">
                          <span>{formatCurrency(b.currentAmount, currency)} spent</span>
                          <span>Limit {formatCurrency(b.targetAmount, currency)}</span>
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
              )}

              {/* 4. Savings Pot Cards (Teal Vault Accent) */}
              {results.pots.length > 0 && (
                <div className="space-y-2">
                  <div className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-wider text-text-tertiary">
                    <PiggyBank className="size-3.5 text-teal-500" aria-hidden />
                    <span>Savings Pots</span>
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                    {results.pots.map((pot) => (
                      <div
                        key={pot.id}
                        className="rounded-2xl border border-teal-500/25 bg-teal-500/6 p-3 flex items-center justify-between gap-2"
                      >
                        <div
                          onClick={() => {
                            onClose();
                            onSelectTab('savings');
                          }}
                          className="min-w-0 flex-1 cursor-pointer"
                        >
                          <div className="truncate text-body-2-semibold text-text-primary">
                            {pot.name}
                          </div>
                          <div className="font-mono text-[11px] text-teal-700 dark:text-teal-300 tabular-nums">
                            {formatCurrency(pot.currentAmount, currency)} /{' '}
                            {formatCurrency(pot.targetAmount, currency)}
                          </div>
                        </div>
                        {onDepositPot && (
                          <button
                            type="button"
                            onClick={() => {
                              onClose();
                              onDepositPot(pot);
                            }}
                            className="h-7 shrink-0 rounded-full bg-teal-600 px-2.5 text-[11px] font-semibold text-white cursor-pointer"
                          >
                            + Deposit
                          </button>
                        )}
                      </div>
                    ))}
                  </div>
                </div>
              )}

              {/* 5. Bills & Subscriptions Cards (Rose Due Badge + Quick Pay) */}
              {results.bills.length > 0 && (
                <div className="space-y-2">
                  <div className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-wider text-text-tertiary">
                    <CreditCard className="size-3.5 text-rose-500" aria-hidden />
                    <span>Bills &amp; Subscriptions</span>
                  </div>
                  <div className="space-y-1.5">
                    {results.bills.map((bill) => (
                      <div
                        key={bill.id}
                        className="rounded-2xl border border-rose-500/20 bg-rose-500/5 p-3 flex items-center justify-between gap-2"
                      >
                        <div
                          onClick={() => {
                            onClose();
                            onSelectTab('bills');
                          }}
                          className="min-w-0 flex-1 cursor-pointer"
                        >
                          <div className="truncate text-body-2-semibold text-text-primary">
                            {bill.name}
                          </div>
                          <div className="text-[11px] text-text-secondary">
                            {bill.recurrencePeriod} · Due {bill.dueDate}
                          </div>
                        </div>
                        <div className="flex items-center gap-2 shrink-0">
                          <span className="font-mono text-body-2-semibold text-text-primary tabular-nums">
                            {formatCurrency(bill.amount, currency)}
                          </span>
                          {bill.status !== 'paid' && onPayBill && (
                            <button
                              type="button"
                              onClick={() => {
                                onClose();
                                onPayBill(bill);
                              }}
                              className="h-7 rounded-full bg-emerald-600 px-2.5 text-[11px] font-semibold text-white cursor-pointer"
                            >
                              Pay
                            </button>
                          )}
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
              )}

              {/* 6. Loans Cards (Indigo/Emerald Direction Pill + Quick Repay) */}
              {results.loans.length > 0 && (
                <div className="space-y-2">
                  <div className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-wider text-text-tertiary">
                    <HandCoins className="size-3.5 text-indigo-500" aria-hidden />
                    <span>Loans &amp; Debt</span>
                  </div>
                  <div className="space-y-1.5">
                    {results.loans.map((loan) => {
                      const isGiven = loan.type === 'given';
                      return (
                        <div
                          key={loan.id}
                          className="rounded-2xl border border-indigo-500/25 bg-indigo-500/5 p-3 flex items-center justify-between gap-2"
                        >
                          <div
                            onClick={() => {
                              onClose();
                              onSelectTab('loans');
                            }}
                            className="min-w-0 flex-1 cursor-pointer"
                          >
                            <div className="flex items-center gap-1.5">
                              {isGiven ? (
                                <ArrowDownLeft className="size-3.5 text-emerald-500 shrink-0" />
                              ) : (
                                <ArrowUpRight className="size-3.5 text-rose-500 shrink-0" />
                              )}
                              <span className="truncate text-body-2-semibold text-text-primary">
                                {loan.personName}
                              </span>
                            </div>
                            <div className="text-[11px] font-mono text-text-secondary tabular-nums">
                              Remaining: {formatCurrency(loan.remainingAmount, currency)}
                            </div>
                          </div>
                          {loan.status !== 'settled' && onRepayLoan && (
                            <button
                              type="button"
                              onClick={() => {
                                onClose();
                                onRepayLoan(loan);
                              }}
                              className="h-7 rounded-full bg-indigo-600 px-2.5 text-[11px] font-semibold text-white cursor-pointer shrink-0"
                            >
                              Repay
                            </button>
                          )}
                        </div>
                      );
                    })}
                  </div>
                </div>
              )}
            </div>
          )}
        </div>
      </ModalBody>
    </Modal>
  );
};
