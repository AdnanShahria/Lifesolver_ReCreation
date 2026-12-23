import React, { useEffect, useId, useMemo, useState } from 'react';
import { parseDate, type CalendarDate } from '@internationalized/date';
import {
  RiArrowDownLine,
  RiArrowDownSLine,
  RiArrowUpLine,
  RiArrowUpSLine,
  RiCheckLine,
  RiFileTextLine,
} from '@remixicon/react';
import { Button, buttonStyles } from '@/components/base/buttons/button';
import { DatePicker } from '@/components/base/date-picker/date-picker';
import { Input } from '@/components/base/input/input';
import { Label } from '@/components/base/input/label';
import {
  Modal,
  ModalBody,
  ModalFooter,
  ModalHeader,
} from '@/components/base/modal/modal';
import {
  SegmentedControl,
  SegmentedControlItem,
} from '@/components/base/segmented-control/segmented-control';
import { Select, SelectItem } from '@/components/base/select/select';
import { toast } from '@/components/base/toast/toast';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { cx } from '@/utils/cx';
import type { FinancialAccount, Transaction } from '../../types';
import {
  formatCurrency,
  useAccounts,
  useCreateTransaction,
  useFinanceCurrency,
  useLedger,
  useUpdateTransaction,
  type FinanceCurrency,
} from '../../hooks/useFinance';
import { useFinanceCategories } from '../../utils/categories';
import { getCategoryStyle } from '../LedgerTable';

interface TransactionModalProps {
  isOpen: boolean;
  onClose: () => void;
  defaultType?: 'income' | 'expense';
  defaultIsSpecial?: number;
  transactionToEdit?: Transaction | null;
  accountsProp?: FinancialAccount[];
  transactionsProp?: Transaction[];
}

const CURRENCY_SYMBOLS: Record<FinanceCurrency | string, string> = {
  BDT: '৳',
  USD: '$',
  EUR: '€',
  INR: '₹',
  GBP: '£',
  CAD: 'CA$',
  AUD: 'A$',
  JPY: '¥',
  BTC: '₿',
  ETH: 'Ξ',
};

const QUICK_ADD_AMOUNTS = [100, 500, 1000];

// Uniform soft grey label styling matching the modal surface without visual harshness
const SOFT_FIELD_LABEL = 'text-caption-1-medium text-text-tertiary/75 font-medium';
// Even softer opacity for secondary optional section labels
const SOFT_OPTIONAL_LABEL = 'text-[11px] text-text-tertiary/55 font-medium';

function getTodayIsoDate(): string {
  const now = new Date();
  const year = now.getFullYear();
  const month = String(now.getMonth() + 1).padStart(2, '0');
  const day = String(now.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

function safeParseCalendarDate(value: string): CalendarDate {
  try {
    return parseDate(value);
  } catch {
    return parseDate(getTodayIsoDate());
  }
}

function pickDefaultWallet(
  accounts: FinancialAccount[],
  preferredCurrency: FinanceCurrency,
): FinancialAccount | undefined {
  return (
    accounts.find((a) => a.name.toLowerCase().includes('cash')) ??
    accounts.find((a) => a.currency === preferredCurrency) ??
    accounts[0]
  );
}

/**
 * Ranks the user's most frequently used and recent transaction amounts so
 * everyday repeat expenses (e.g., 10 taka daily) appear as 1-tap quick pills.
 */
function getSmartQuickAmounts(
  transactions: Transaction[],
  txType: 'income' | 'expense',
): number[] {
  const relevant = transactions.filter((t) => t.type === txType && Number(t.amount) > 0);
  const pool = relevant.length > 0 ? relevant : transactions.filter((t) => Number(t.amount) > 0);
  if (pool.length === 0) return [];

  const stats = new Map<number, { count: number; lastIndex: number }>();
  pool.forEach((tx, idx) => {
    const val = Math.round(Number(tx.amount) * 100) / 100;
    if (!Number.isFinite(val) || val <= 0) return;
    const prev = stats.get(val);
    if (!prev) {
      stats.set(val, { count: 1, lastIndex: idx });
    } else {
      prev.count += 1;
    }
  });

  return Array.from(stats.entries())
    .sort((a, b) => {
      const scoreA = a[1].count * 3 + (a[1].lastIndex === 0 ? 2 : a[1].lastIndex < 3 ? 1 : 0);
      const scoreB = b[1].count * 3 + (b[1].lastIndex === 0 ? 2 : b[1].lastIndex < 3 ? 1 : 0);
      if (scoreB !== scoreA) return scoreB - scoreA;
      return a[1].lastIndex - b[1].lastIndex;
    })
    .slice(0, 2)
    .map(([val]) => val);
}

export const TransactionModal: React.FC<TransactionModalProps> = ({
  isOpen,
  onClose,
  defaultType = 'expense',
  defaultIsSpecial = 0,
  transactionToEdit = null,
  accountsProp,
  transactionsProp,
}) => {
  const formId = useId();
  const isEditing = Boolean(transactionToEdit);
  const [preferredCurrency] = useFinanceCurrency();

  const { data: accountsData } = useAccounts({
    enabled: isOpen && (!accountsProp || accountsProp.length === 0),
  });
  const { data: ledgerData } = useLedger(
    { limit: 40 },
    { enabled: isOpen && transactionsProp === undefined },
  );

  const accounts = useMemo(() => {
    if (accountsProp && accountsProp.length > 0) return accountsProp;
    if (accountsData?.accounts && accountsData.accounts.length > 0) {
      return accountsData.accounts;
    }
    return [];
  }, [accountsProp, accountsData]);

  const transactions = useMemo(
    () => transactionsProp ?? ledgerData?.transactions ?? [],
    [transactionsProp, ledgerData],
  );

  const txCategoryNames = useMemo(
    () => Array.from(new Set(transactions.map((t) => t.category).filter(Boolean))),
    [transactions],
  );
  const categories = useFinanceCategories(txCategoryNames);

  const [type, setType] = useState<'income' | 'expense'>(
    () => transactionToEdit?.type ?? defaultType,
  );
  const [amount, setAmount] = useState<string>(
    () => (transactionToEdit?.amount !== undefined ? String(transactionToEdit.amount) : ''),
  );
  const [amountError, setAmountError] = useState<string | null>(null);
  const [category, setCategory] = useState<string>(
    () => transactionToEdit?.category || categories[0]?.name || 'Shopping',
  );
  const [accountId, setAccountId] = useState<string>(() => {
    if (transactionToEdit?.accountId) return transactionToEdit.accountId;
    return pickDefaultWallet(accounts, preferredCurrency)?.id ?? '';
  });
  const [title, setTitle] = useState<string>(() => transactionToEdit?.payee || '');
  const [description, setDescription] = useState<string>(
    () => transactionToEdit?.description || '',
  );
  const [date, setDate] = useState<string>(
    () => transactionToEdit?.date || getTodayIsoDate(),
  );
  const [isSpecial, setIsSpecial] = useState<number>(
    () => transactionToEdit?.isSpecial ?? defaultIsSpecial,
  );
  const [showMore, setShowMore] = useState<boolean>(() =>
    Boolean(
      transactionToEdit?.description ||
        (transactionToEdit?.isSpecial ?? defaultIsSpecial) === 1,
    ),
  );

  useEffect(() => {
    if (accounts.length === 0) return;
    const stillExists = accountId && accounts.some((a) => a.id === accountId);
    if (!stillExists) {
      const defaultWallet = pickDefaultWallet(accounts, preferredCurrency);
      if (defaultWallet) setAccountId(defaultWallet.id);
    }
  }, [accounts, accountId, preferredCurrency]);

  useEffect(() => {
    if (categories.length > 0 && !categories.some((c) => c.name === category)) {
      setCategory(categories[0].name);
    }
  }, [categories, category]);

  const createMutation = useCreateTransaction();
  const updateMutation = useUpdateTransaction();
  const isSaving = createMutation.isPending || updateMutation.isPending;

  const selectedAccount = useMemo(
    () => accounts.find((acc) => acc.id === accountId),
    [accounts, accountId],
  );

  const displayCurrency = preferredCurrency;
  const currencySymbol = CURRENCY_SYMBOLS[displayCurrency] ?? displayCurrency;

  const smartAmounts = useMemo(
    () => getSmartQuickAmounts(transactions, type),
    [transactions, type],
  );

  const quickAddChips = useMemo(
    () => (smartAmounts.length > 0 ? QUICK_ADD_AMOUNTS : [...QUICK_ADD_AMOUNTS, 2500]),
    [smartAmounts.length],
  );

  const calendarValue = useMemo(() => safeParseCalendarDate(date), [date]);

  const handleSetQuickAmount = (val: number) => {
    setAmount(String(val));
    if (amountError) setAmountError(null);
  };

  const handleQuickAddAmount = (delta: number) => {
    const current = parseFloat(amount) || 0;
    setAmount(String(current + delta));
    if (amountError) setAmountError(null);
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const trimmedAmount = amount.trim();
    const numAmount = trimmedAmount ? Number(trimmedAmount) : NaN;
    if (!Number.isFinite(numAmount) || numAmount <= 0) {
      setAmountError('Enter an amount greater than zero.');
      return;
    }

    setAmountError(null);
    const finalCategory = category || categories[0]?.name || 'Miscellaneous';

    try {
      if (isEditing && transactionToEdit) {
        await updateMutation.mutateAsync({
          id: transactionToEdit.id,
          type,
          amount: numAmount,
          category: finalCategory,
          description: description.trim() || '',
          payee: title.trim() || null,
          accountId: accountId || null,
          accountName: selectedAccount?.name || null,
          accountColor: selectedAccount?.color || null,
          date,
          isSpecial,
        });

        toast.success('Transaction updated', {
          description: `${formatCurrency(numAmount, displayCurrency)} · ${title.trim() || finalCategory}`,
        });
      } else {
        await createMutation.mutateAsync({
          type,
          amount: numAmount,
          category: finalCategory,
          description: description.trim() || undefined,
          payee: title.trim() || undefined,
          accountId: accountId || undefined,
          accountName: selectedAccount?.name || undefined,
          accountColor: selectedAccount?.color || undefined,
          date,
          isSpecial,
        });

        toast.success(
          type === 'income' ? 'Income recorded' : 'Expense recorded',
          {
            description: `${formatCurrency(numAmount, displayCurrency)} · ${title.trim() || finalCategory}`,
          },
        );
      }

      setAmount('');
      setTitle('');
      setDescription('');
      onClose();
    } catch (error) {
      toast.error(isEditing ? 'Could not update transaction' : 'Could not record transaction', {
        description:
          error instanceof Error ? error.message : 'Please try again.',
      });
    }
  };

  return (
    <Modal
      isOpen={isOpen}
      onOpenChange={(open) => {
        if (!open) onClose();
      }}
      size="md"
      isDismissable={!isSaving}
    >
      <ModalHeader
        titleClassName="text-text-secondary/75"
        title={
          <span className="inline-flex items-center gap-2">
            <span
              className={cx(
                'size-2.5 shrink-0 rounded-full transition-colors duration-150',
                type === 'income' ? 'bg-emerald-500' : 'bg-rose-500',
              )}
              aria-hidden="true"
            />
            <span>
              {isEditing
                ? type === 'income'
                  ? 'Edit Income'
                  : 'Edit Expense'
                : type === 'income'
                  ? 'Record Income'
                  : 'Record Expense'}
            </span>
          </span>
        }
      />

      <ModalBody>
        <form
          id={formId}
          onSubmit={handleSubmit}
          noValidate
          className="space-y-3.5 py-0.5"
        >
          {/* 1. Clean Expense / Income Switcher */}
          <SegmentedControl
            variant="plain"
            aria-label="Transaction type"
            selectedKeys={new Set([type])}
            onSelectionChange={(keys) => {
              const next = Array.from(keys)[0] as 'income' | 'expense' | undefined;
              if (next) setType(next);
            }}
            className="grid w-full grid-cols-2 gap-1 rounded-2xl border border-separator-border bg-background-secondary-default p-1"
          >
            <SegmentedControlItem
              id="expense"
              className={({ isSelected }) =>
                cx(
                  'h-8.5 rounded-xl text-body-medium transition-colors duration-150 justify-center',
                  isSelected
                    ? 'bg-rose-600 text-text-white shadow-xs hover:text-text-white'
                    : 'text-text-secondary hover:text-text-primary',
                )
              }
            >
              <RiArrowUpLine className="size-4" aria-hidden />
              <span>Expense</span>
            </SegmentedControlItem>
            <SegmentedControlItem
              id="income"
              className={({ isSelected }) =>
                cx(
                  'h-8.5 rounded-xl text-body-medium transition-colors duration-150 justify-center',
                  isSelected
                    ? 'bg-emerald-600 text-text-white shadow-xs hover:text-text-white'
                    : 'text-text-secondary hover:text-text-primary',
                )
              }
            >
              <RiArrowDownLine className="size-4" aria-hidden />
              <span>Income</span>
            </SegmentedControlItem>
          </SegmentedControl>

          {/* 2. Slimmer Amount Surface + Smart Frequent/Recent & +100/+500 Chips */}
          <AstryxSurface
            variant="inset"
            className={cx(
              'px-3.5 py-2.5 space-y-2 border transition-colors',
              amountError
                ? 'border-rose-500/60'
                : type === 'income'
                  ? 'border-emerald-500/25'
                  : 'border-rose-500/25',
            )}
          >
            <div className="flex items-center justify-between text-[11px] font-medium text-text-tertiary/80">
              <span>Amount ({displayCurrency})</span>
              {amount && (
                <button
                  type="button"
                  onClick={() => setAmount('')}
                  className="text-[11px] font-semibold text-text-tertiary hover:text-text-primary cursor-pointer"
                >
                  Clear
                </button>
              )}
            </div>

            <div className="flex items-center gap-2">
              <span
                className={cx(
                  'inline-flex h-8 min-w-8 shrink-0 items-center justify-center rounded-lg px-1.5 font-mono text-body-semibold',
                  type === 'income'
                    ? 'bg-emerald-500/15 text-emerald-600 dark:text-emerald-400'
                    : 'bg-rose-500/15 text-rose-600 dark:text-rose-400',
                )}
              >
                {currencySymbol}
              </span>
              <input
                type="number"
                inputMode="decimal"
                step="any"
                placeholder={smartAmounts[0] ? String(smartAmounts[0]) : '0.00'}
                value={amount}
                onChange={(e) => {
                  setAmount(e.target.value);
                  if (amountError) setAmountError(null);
                }}
                aria-label="Transaction amount"
                className="min-w-0 flex-1 bg-transparent font-mono text-2xl font-extrabold tracking-tight text-text-primary placeholder:text-text-quaternary outline-none tabular-nums"
              />
            </div>

            {amountError && (
              <p className="text-caption-1-medium text-rose-600 dark:text-rose-400">
                {amountError}
              </p>
            )}

            <div className="flex items-center gap-1.5 overflow-x-auto scrollbar-none">
              {smartAmounts.map((val) => {
                const isSelected = amount === String(val);
                return (
                  <button
                    key={`smart-${val}`}
                    type="button"
                    onClick={() => handleSetQuickAmount(val)}
                    title="Frequent / recent amount"
                    className={cx(
                      'td-pressable h-6.5 shrink-0 rounded-full border px-2 font-mono text-[10.5px] font-semibold cursor-pointer tabular-nums transition-colors',
                      isSelected
                        ? type === 'income'
                          ? 'border-emerald-500/40 bg-emerald-500/15 text-emerald-700 dark:text-emerald-300'
                          : 'border-rose-500/40 bg-rose-500/15 text-rose-700 dark:text-rose-300'
                        : 'border-accent-500/25 bg-accent-500/8 text-accent-700 dark:text-accent-300 hover:bg-accent-500/15',
                    )}
                  >
                    {currencySymbol}{val.toLocaleString()}
                  </button>
                );
              })}

              {quickAddChips.map((val) => (
                <button
                  key={`add-${val}`}
                  type="button"
                  onClick={() => handleQuickAddAmount(val)}
                  className="td-pressable h-6.5 shrink-0 rounded-full border border-separator-border bg-background-primary-default px-2 font-mono text-[10.5px] font-semibold text-text-secondary hover:text-text-primary cursor-pointer tabular-nums"
                >
                  +{val.toLocaleString()}
                </button>
              ))}
            </div>
          </AstryxSurface>

          {/* 3. Row 1: Title (Left) + Wallet (Right) with uniform soft labels */}
          <div className="grid grid-cols-2 gap-2.5">
            <Input
              label={<span className={SOFT_FIELD_LABEL}>Title</span>}
              placeholder="e.g. Netflix, Coffee"
              value={title}
              onChange={setTitle}
              className="min-w-0"
              fieldClassName="h-10 bg-background-primary-default border border-border-button-default shadow-xs"
            />

            {accounts.length > 0 ? (
              <Select
                label={<span className={SOFT_FIELD_LABEL}>Wallet</span>}
                selectedKey={accountId || null}
                onSelectionChange={(key) => {
                  if (key != null) setAccountId(String(key));
                }}
                className="min-w-0 w-full"
                triggerClassName="w-full h-10"
                popoverClassName="min-w-(--trigger-width) w-max max-w-70"
                aria-label="Wallet"
                renderValue={() => {
                  if (!selectedAccount) return 'Select wallet';
                  return (
                    <span className="flex min-w-0 items-center gap-1.5 w-full">
                      <span
                        className="size-2 shrink-0 rounded-full"
                        style={{
                          backgroundColor:
                            selectedAccount.color || 'var(--color-accent-500)',
                        }}
                      />
                      <span className="truncate font-medium text-body-2-medium">
                        {selectedAccount.name}
                      </span>
                    </span>
                  );
                }}
              >
                {accounts.map((acc) => (
                  <SelectItem
                    key={acc.id}
                    id={acc.id}
                    textValue={`${acc.name} ${acc.currency}`}
                  >
                    <span
                      className="size-2.5 shrink-0 rounded-full"
                      style={{
                        backgroundColor: acc.color || 'var(--color-accent-500)',
                      }}
                    />
                    <span className="min-w-0 flex-1 truncate">{acc.name}</span>
                    <span className="shrink-0 font-mono text-caption-1-medium tabular-nums text-text-tertiary">
                      {formatCurrency(acc.currentBalance, acc.currency)}
                    </span>
                  </SelectItem>
                ))}
              </Select>
            ) : (
              <div className="min-w-0 flex flex-col gap-1">
                <Label className={SOFT_FIELD_LABEL}>Wallet</Label>
                <div className="flex h-10 items-center rounded-xl border border-dashed border-separator-border bg-background-secondary-default/70 px-2.5 text-[11px] text-text-secondary truncate">
                  Add a wallet first (optional)
                </div>
              </div>
            )}
          </div>

          {/* 4. Row 2: Category (Left) + Date (Right) with matching soft faded labels */}
          <div className="grid grid-cols-2 gap-2.5">
            <Select
              label={<span className={SOFT_FIELD_LABEL}>Category</span>}
              aria-label="Category"
              selectedKey={category}
              onSelectionChange={(key) => {
                if (key != null) setCategory(String(key));
              }}
              className="min-w-0 w-full"
              triggerClassName="w-full h-10"
              popoverClassName="min-w-(--trigger-width) w-max max-w-65"
            >
              {categories.map((cat) => {
                const style = getCategoryStyle(cat.name);
                const ItemIcon = style.icon;
                return (
                  <SelectItem key={cat.name} id={cat.name} textValue={cat.name}>
                    <span
                      className="flex size-5 shrink-0 items-center justify-center rounded-full"
                      style={{
                        color: style.color,
                        backgroundColor: `${style.color}1a`,
                      }}
                      aria-hidden="true"
                    >
                      <ItemIcon className="size-3" />
                    </span>
                    <span className="min-w-0 flex-1 truncate">{cat.name}</span>
                  </SelectItem>
                );
              })}
            </Select>

            <div className="min-w-0 flex flex-col gap-1">
              <Label className={SOFT_FIELD_LABEL}>Date</Label>
              <DatePicker
                aria-label="Transaction date"
                value={calendarValue}
                onChange={(next) => {
                  if (next) setDate(next.toString());
                }}
                className="h-10 w-full justify-start px-2.5 overflow-hidden"
              />
            </div>
          </div>

          {/* 5. Progressive Disclosure for Notes & Regular/Capital */}
          <button
            type="button"
            onClick={() => setShowMore((prev) => !prev)}
            className="inline-flex items-center gap-1.5 text-caption-1-medium text-accent-600/85 dark:text-accent-400/85 hover:underline cursor-pointer"
          >
            {showMore ? (
              <RiArrowUpSLine className="size-4" aria-hidden />
            ) : (
              <RiArrowDownSLine className="size-4" aria-hidden />
            )}
            <span>
              {showMore
                ? 'Hide notes & capital tag'
                : 'Add notes or capital tag (optional)'}
            </span>
          </button>

          {showMore && (
            <div className="td-section-collapse space-y-3 rounded-2xl border border-separator-border bg-background-secondary-default p-3.5">
              <Input
                label={<span className={SOFT_OPTIONAL_LABEL}>Notes</span>}
                placeholder="Add any extra details..."
                leadingIcon={RiFileTextLine}
                value={description}
                onChange={setDescription}
                fieldClassName="bg-background-primary-default border border-border-button-default"
              />

              <div className="space-y-1.5">
                <Label className={SOFT_OPTIONAL_LABEL}>Ledger classification</Label>
                <div
                  role="radiogroup"
                  aria-label="Entry classification"
                  className="grid grid-cols-2 gap-2"
                >
                  {[
                    { value: 0, label: 'Regular', dotClass: 'bg-emerald-500' },
                    { value: 1, label: 'Capital', dotClass: 'bg-indigo-500' },
                  ].map((option) => {
                    const selected = isSpecial === option.value;
                    return (
                      <button
                        key={option.value}
                        type="button"
                        role="radio"
                        aria-checked={selected}
                        onClick={() => setIsSpecial(option.value)}
                        className={cx(
                          'flex cursor-pointer items-center justify-between rounded-xl border px-3 py-2 text-left transition-all duration-150',
                          selected
                            ? 'border-border-focus-ring bg-background-primary-default text-text-primary shadow-xs'
                            : 'border-separator-border bg-background-primary-default/50 text-text-secondary hover:text-text-primary',
                        )}
                      >
                        <span className="inline-flex items-center gap-2 text-body-2-medium">
                          <span
                            className={cx(
                              'size-2 shrink-0 rounded-full',
                              selected ? option.dotClass : 'bg-foreground-icon-quaternary',
                            )}
                            aria-hidden="true"
                          />
                          <span>{option.label}</span>
                        </span>
                        {selected && (
                          <RiCheckLine className="size-4 shrink-0 text-accent-600" aria-hidden />
                        )}
                      </button>
                    );
                  })}
                </div>
                <p className="text-[11px] text-text-tertiary/75">
                  {isSpecial === 1
                    ? 'Capital — Assets, savings transfers, or long-term investments.'
                    : 'Regular — Daily cashflow counted in monthly budgets.'}
                </p>
              </div>
            </div>
          )}
        </form>
      </ModalBody>

      <ModalFooter>
        <Button
          variant="secondary"
          onClick={onClose}
          disabled={isSaving}
        >
          Cancel
        </Button>
        <button
          type="submit"
          form={formId}
          disabled={isSaving}
          className={cx(
            buttonStyles.base,
            buttonStyles.size.medium,
            'gap-1.5 px-5 text-text-white cursor-pointer',
            type === 'income'
              ? 'bg-emerald-600 hover:bg-emerald-700 active:bg-emerald-800 shadow-[0_6px_18px_-4px_rgba(16,185,129,0.42),inset_0_1px_0_rgba(255,255,255,0.28)]'
              : 'bg-rose-600 hover:bg-rose-700 active:bg-rose-800 shadow-[0_6px_18px_-4px_rgba(244,63,94,0.42),inset_0_1px_0_rgba(255,255,255,0.28)]',
            'disabled:opacity-50',
          )}
        >
          {!isSaving && (
            <RiCheckLine className="size-4.5 shrink-0" aria-hidden />
          )}
          <span>
            {isSaving
              ? 'Saving...'
              : isEditing
                ? type === 'income'
                  ? 'Update Income'
                  : 'Update Expense'
                : type === 'income'
                  ? 'Save Income'
                  : 'Save Expense'}
          </span>
        </button>
      </ModalFooter>
    </Modal>
  );
};
