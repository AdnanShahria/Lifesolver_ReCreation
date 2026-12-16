import React, { useEffect, useId, useMemo, useState } from 'react';
import { parseDate, type CalendarDate } from '@internationalized/date';
import {
  RiAddLine,
  RiArrowDownLine,
  RiArrowDownSLine,
  RiArrowUpLine,
  RiArrowUpSLine,
  RiCheckLine,
  RiFileTextLine,
  RiListUnordered,
  RiUser3Line,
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
import {
  DEFAULT_ACCOUNTS,
  formatCurrency,
  useAccounts,
  useCreateTransaction,
  useFinanceCurrency,
  type FinanceCurrency,
} from '../../hooks/useFinance';
import { getCategoryStyle } from '../LedgerTable';

interface TransactionModalProps {
  isOpen: boolean;
  onClose: () => void;
  defaultType?: 'income' | 'expense';
  defaultIsSpecial?: number;
}

const DEFAULT_CATEGORIES = [
  'Shopping',
  'Food & Dining',
  'Snacks & Coffee',
  'Beauty & Health',
  'Pets',
  'Home & Rent',
  'Utilities & Bills',
  'Subscriptions & Software',
  'Travel & Transport',
  'Entertainment',
  'Investments',
  'Salary / Wages',
  'Freelance / Client',
  'Gift',
  'Donate & Charity',
  'Miscellaneous',
];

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

const QUICK_AMOUNTS = [100, 500, 1000, 2500];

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

export const TransactionModal: React.FC<TransactionModalProps> = ({
  isOpen,
  onClose,
  defaultType = 'expense',
  defaultIsSpecial = 0,
}) => {
  const formId = useId();
  const [preferredCurrency] = useFinanceCurrency();

  const [type, setType] = useState<'income' | 'expense'>(defaultType);
  const [amount, setAmount] = useState('');
  const [amountError, setAmountError] = useState<string | null>(null);
  const [category, setCategory] = useState(DEFAULT_CATEGORIES[0]);
  const [customCategory, setCustomCategory] = useState('');
  const [isCustomCategory, setIsCustomCategory] = useState(false);
  const [accountId, setAccountId] = useState('');
  const [payee, setPayee] = useState('');
  const [description, setDescription] = useState('');
  const [date, setDate] = useState<string>(getTodayIsoDate);
  const [isSpecial, setIsSpecial] = useState<number>(defaultIsSpecial);
  const [showMore, setShowMore] = useState<boolean>(defaultIsSpecial === 1);

  const { data: accountsData } = useAccounts({ enabled: isOpen });
  const accounts = useMemo(
    () =>
      accountsData?.accounts && accountsData.accounts.length > 0
        ? accountsData.accounts
        : DEFAULT_ACCOUNTS,
    [accountsData],
  );

  useEffect(() => {
    if (!accountId && accounts.length > 0) {
      setAccountId(accounts[0].id);
    }
  }, [accounts, accountId]);

  useEffect(() => {
    if (isOpen) {
      setType(defaultType);
      setIsSpecial(defaultIsSpecial);
      setShowMore(defaultIsSpecial === 1);
      setAmountError(null);
    }
  }, [isOpen, defaultType, defaultIsSpecial]);

  const createMutation = useCreateTransaction();

  const selectedAccount = useMemo(
    () => accounts.find((acc) => acc.id === accountId),
    [accounts, accountId],
  );

  const displayCurrency = selectedAccount?.currency || preferredCurrency;
  const currencySymbol = CURRENCY_SYMBOLS[displayCurrency] ?? displayCurrency;

  const selectedCategoryStyle = getCategoryStyle(
    isCustomCategory ? customCategory : category,
  );
  const CategoryIcon = selectedCategoryStyle.icon;

  const calendarValue = useMemo(() => safeParseCalendarDate(date), [date]);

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
    const finalCategory = isCustomCategory
      ? customCategory.trim() || 'General'
      : category;

    try {
      await createMutation.mutateAsync({
        type,
        amount: numAmount,
        category: finalCategory,
        description: description.trim() || undefined,
        payee: payee.trim() || undefined,
        accountId: accountId || undefined,
        accountName: selectedAccount?.name || undefined,
        accountColor: selectedAccount?.color || undefined,
        date,
        isSpecial,
      });

      toast.success(
        type === 'income' ? 'Income recorded' : 'Expense recorded',
        {
          description: `${formatCurrency(numAmount, displayCurrency)} · ${finalCategory}`,
        },
      );

      setAmount('');
      setPayee('');
      setDescription('');
      setCustomCategory('');
      setIsCustomCategory(false);
      onClose();
    } catch (error) {
      toast.error('Could not record transaction', {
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
      isDismissable={!createMutation.isPending}
    >
      <ModalHeader
        title={
          <span className="inline-flex items-center gap-2">
            <span
              className={cx(
                'size-2.5 shrink-0 rounded-full transition-colors duration-150',
                type === 'income' ? 'bg-emerald-500' : 'bg-rose-500',
              )}
              aria-hidden="true"
            />
            <span>{type === 'income' ? 'Record Income' : 'Record Expense'}</span>
          </span>
        }
      />

      <ModalBody>
        <form
          id={formId}
          onSubmit={handleSubmit}
          noValidate
          className="space-y-4 py-0.5"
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
                  'h-9 rounded-xl text-body-medium transition-all duration-150 justify-center',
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
                  'h-9 rounded-xl text-body-medium transition-all duration-150 justify-center',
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

          {/* 2. Hero Amount Surface + Quick Chips (No cramped side-by-side truncation) */}
          <AstryxSurface
            variant="inset"
            className={cx(
              'p-4 space-y-3 border transition-colors',
              amountError
                ? 'border-rose-500/60'
                : type === 'income'
                  ? 'border-emerald-500/25'
                  : 'border-rose-500/25'
            )}
          >
            <div className="flex items-center justify-between text-caption-1-medium text-text-secondary">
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

            <div className="flex items-center gap-2.5">
              <span
                className={cx(
                  'inline-flex h-10 min-w-10 shrink-0 items-center justify-center rounded-xl font-mono text-title-3-bold',
                  type === 'income'
                    ? 'bg-emerald-500/15 text-emerald-600 dark:text-emerald-400'
                    : 'bg-rose-500/15 text-rose-600 dark:text-rose-400'
                )}
              >
                {currencySymbol}
              </span>
              <input
                type="number"
                inputMode="decimal"
                step="any"
                autoFocus
                placeholder="0.00"
                value={amount}
                onChange={(e) => {
                  setAmount(e.target.value);
                  if (amountError) setAmountError(null);
                }}
                aria-label="Transaction amount"
                className="min-w-0 flex-1 bg-transparent font-mono text-3xl font-extrabold tracking-tight text-text-primary placeholder:text-text-quaternary outline-none tabular-nums"
              />
            </div>

            {amountError && (
              <p className="text-caption-1-medium text-rose-600 dark:text-rose-400">
                {amountError}
              </p>
            )}

            <div className="flex items-center gap-1.5 overflow-x-auto scrollbar-none pt-0.5">
              {QUICK_AMOUNTS.map((val) => (
                <button
                  key={val}
                  type="button"
                  onClick={() => handleQuickAddAmount(val)}
                  className="td-pressable h-7 shrink-0 rounded-full border border-separator-border bg-background-primary-default px-2.5 font-mono text-[11px] font-semibold text-text-secondary hover:text-text-primary cursor-pointer tabular-nums"
                >
                  +{val.toLocaleString()}
                </button>
              ))}
            </div>
          </AstryxSurface>

          {/* 3. Full-Width Account / Wallet Picker */}
          <Select
            label="Account / Wallet"
            selectedKey={accountId || null}
            onSelectionChange={(key) => {
              if (key != null) setAccountId(String(key));
            }}
            className="w-full"
            triggerClassName="w-full h-10"
            popoverClassName="w-(--trigger-width)"
            aria-label="Account or Wallet"
            renderValue={() => {
              if (!selectedAccount) return 'Select account';
              return (
                <span className="flex min-w-0 items-center justify-between gap-2 w-full">
                  <span className="flex items-center gap-2 min-w-0">
                    <span
                      className="size-2.5 shrink-0 rounded-full"
                      style={{
                        backgroundColor:
                          selectedAccount.color || 'var(--color-accent-500)',
                      }}
                    />
                    <span className="truncate font-medium">{selectedAccount.name}</span>
                  </span>
                  <span className="shrink-0 font-mono text-caption-1-medium tabular-nums text-text-secondary">
                    {formatCurrency(selectedAccount.currentBalance, selectedAccount.currency)}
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

          {/* 4. Category (Full Width Pill/Select) + Date */}
          <div className="space-y-3">
            <div className="space-y-1.5">
              <div className="flex items-center justify-between">
                <Label>Category</Label>
                <Button
                  variant="ghost"
                  size="xs"
                  leadingIcon={isCustomCategory ? RiListUnordered : RiAddLine}
                  onClick={() => setIsCustomCategory((prev) => !prev)}
                  className="h-6 px-2"
                >
                  {isCustomCategory ? 'Use Presets' : 'Custom'}
                </Button>
              </div>

              {isCustomCategory ? (
                <Input
                  aria-label="Custom category name"
                  placeholder="Enter custom category..."
                  value={customCategory}
                  onChange={setCustomCategory}
                  leadingAddon={
                    <span
                      className="flex size-6 shrink-0 items-center justify-center rounded-full"
                      style={{
                        color: selectedCategoryStyle.color,
                        backgroundColor: `${selectedCategoryStyle.color}1a`,
                      }}
                    >
                      <CategoryIcon className="size-3.5" />
                    </span>
                  }
                />
              ) : (
                <Select
                  aria-label="Category"
                  selectedKey={category}
                  onSelectionChange={(key) => {
                    if (key != null) setCategory(String(key));
                  }}
                  className="w-full"
                  triggerClassName="w-full h-10"
                  popoverClassName="w-(--trigger-width)"
                >
                  {DEFAULT_CATEGORIES.map((cat) => {
                    const style = getCategoryStyle(cat);
                    const ItemIcon = style.icon;
                    return (
                      <SelectItem key={cat} id={cat} textValue={cat}>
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
                        <span className="min-w-0 flex-1 truncate">{cat}</span>
                      </SelectItem>
                    );
                  })}
                </Select>
              )}
            </div>

            <div className="flex flex-col gap-1">
              <Label>Date</Label>
              <DatePicker
                aria-label="Transaction date"
                value={calendarValue}
                onChange={(next) => {
                  if (next) setDate(next.toString());
                }}
                className="h-10 w-full justify-start"
              />
            </div>
          </div>

          {/* 5. Progressive Disclosure for Payee, Notes & Regular/Capital */}
          <button
            type="button"
            onClick={() => setShowMore((prev) => !prev)}
            className="inline-flex items-center gap-1.5 text-caption-1-semibold text-accent-600 dark:text-accent-400 hover:underline cursor-pointer"
          >
            {showMore ? (
              <RiArrowUpSLine className="size-4" aria-hidden />
            ) : (
              <RiArrowDownSLine className="size-4" aria-hidden />
            )}
            <span>
              {showMore
                ? 'Hide payee, notes & tag'
                : 'Add payee, notes or capital tag (optional)'}
            </span>
          </button>

          {showMore && (
            <div className="td-section-collapse space-y-3 rounded-2xl border border-separator-border bg-background-secondary-default p-3.5">
              <Input
                label="Payee / Merchant"
                placeholder="e.g. Unimart, Steam, Netflix"
                leadingIcon={RiUser3Line}
                value={payee}
                onChange={setPayee}
              />
              <Input
                label="Notes"
                placeholder="Add any extra details..."
                leadingIcon={RiFileTextLine}
                value={description}
                onChange={setDescription}
              />

              <div className="space-y-1.5">
                <Label>Ledger classification</Label>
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
                <p className="text-[11px] text-text-secondary">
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
          disabled={createMutation.isPending}
        >
          Cancel
        </Button>
        <button
          type="submit"
          form={formId}
          disabled={createMutation.isPending}
          className={cx(
            buttonStyles.base,
            buttonStyles.size.medium,
            'gap-1.5 px-5 text-text-white shadow-xs cursor-pointer',
            type === 'income'
              ? 'bg-emerald-600 hover:bg-emerald-700 active:bg-emerald-800'
              : 'bg-rose-600 hover:bg-rose-700 active:bg-rose-800',
            'disabled:opacity-50',
          )}
        >
          {!createMutation.isPending && (
            <RiCheckLine className="size-4.5 shrink-0" aria-hidden />
          )}
          <span>
            {createMutation.isPending
              ? 'Saving...'
              : type === 'income'
                ? 'Save Income'
                : 'Save Expense'}
          </span>
        </button>
      </ModalFooter>
    </Modal>
  );
};
