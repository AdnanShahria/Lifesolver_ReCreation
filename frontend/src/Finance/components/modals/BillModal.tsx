import React, { useEffect, useId, useMemo, useState } from 'react';
import { parseDate } from '@internationalized/date';
import {
  RiAddLine,
  RiArrowDownSLine,
  RiArrowUpSLine,
  RiCheckLine,
} from '@remixicon/react';
import { Button } from '@/components/base/buttons/button';
import { Checkbox } from '@/components/base/checkbox/checkbox';
import { DatePicker } from '@/components/base/date-picker/date-picker';
import { Input } from '@/components/base/input/input';
import { Label } from '@/components/base/input/label';
import {
  Modal,
  ModalBody,
  ModalFooter,
  ModalHeader,
} from '@/components/base/modal/modal';
import { Select, SelectItem } from '@/components/base/select/select';
import { toast } from '@/components/base/toast/toast';
import type { Bill } from '../../types';
import {
  formatCurrency,
  useAccounts,
  useCreateBill,
  useFinanceCurrency,
  useUpdateBill,
} from '../../hooks/useFinance';
import {
  getBillExtendedMeta,
  saveBillExtendedMeta,
} from '../../utils/financeCustomMeta';
import { useFinanceCategories } from '../../utils/categories';

interface BillModalProps {
  isOpen: boolean;
  onClose: () => void;
  billToEdit?: Bill | null;
}

const BILL_CATEGORIES = [
  'Subscriptions & Software',
  'Utilities & Bills',
  'Home & Rent',
  'Entertainment',
  'Internet & Phone',
  'Insurance',
  'Miscellaneous',
];

const DURATION_PRESETS = [1, 3, 6, 12];

const SOFT_FIELD_LABEL = 'text-caption-1-medium text-text-tertiary/75 font-medium';
const SOFT_OPTIONAL_LABEL = 'text-[11px] text-text-tertiary/60 font-medium';

function getTodayIso(): string {
  return new Date().toISOString().slice(0, 10);
}

export const BillModal: React.FC<BillModalProps> = ({
  isOpen,
  onClose,
  billToEdit,
}) => {
  const formId = useId();
  const isEditing = Boolean(billToEdit);
  const [preferredCurrency] = useFinanceCurrency();
  const financeCategories = useFinanceCategories();

  const categoryOptions = useMemo(() => {
    const set = new Set<string>([
      ...BILL_CATEGORIES,
      ...financeCategories.map((c) => c.name),
    ]);
    return Array.from(set);
  }, [financeCategories]);

  const [name, setName] = useState('');
  const [baseAmount, setBaseAmount] = useState('');
  const [discountAmount, setDiscountAmount] = useState('0');
  const [accountId, setAccountId] = useState('');
  const [category, setCategory] = useState('Subscriptions & Software');
  const [recurrencePeriod, setRecurrencePeriod] = useState<
    'monthly' | 'yearly' | 'weekly'
  >('monthly');
  const [startedAt, setStartedAt] = useState(getTodayIso);
  const [durationMonths, setDurationMonths] = useState('12');
  const [dueDate, setDueDate] = useState(getTodayIso);
  const [autoPay, setAutoPay] = useState(false);
  const [reminderDays, setReminderDays] = useState('3');
  const [notes, setNotes] = useState('');
  const [showAdvanced, setShowAdvanced] = useState(false);

  const { data: accountsData } = useAccounts({ enabled: isOpen });
  const accounts = useMemo(
    () => accountsData?.accounts ?? [],
    [accountsData],
  );

  useEffect(() => {
    if (!isOpen) return;
    if (billToEdit) {
      const meta = getBillExtendedMeta(billToEdit.id).startedAt ||
        getBillExtendedMeta(billToEdit.id).accountId
        ? getBillExtendedMeta(billToEdit.id)
        : getBillExtendedMeta(billToEdit.name);

      const disc = Number(meta.discountAmount || 0);
      const base =
        meta.baseAmount && meta.baseAmount > 0
          ? meta.baseAmount
          : billToEdit.amount + disc;

      setName(billToEdit.name || '');
      setBaseAmount(String(base));
      setDiscountAmount(String(disc));
      setCategory(billToEdit.category || 'Subscriptions & Software');
      setRecurrencePeriod(billToEdit.recurrencePeriod || 'monthly');
      setDueDate(billToEdit.dueDate || getTodayIso());
      setStartedAt(meta.startedAt || billToEdit.createdAt?.slice(0, 10) || getTodayIso());
      setDurationMonths(String(meta.durationMonths ?? 12));
      setAutoPay(billToEdit.autoPay === 1);
      setReminderDays(String(meta.reminderDays ?? 3));
      setNotes(meta.notes || '');
      if (meta.accountId) {
        setAccountId(meta.accountId);
      }
      setShowAdvanced(Boolean(meta.notes || meta.reminderDays));
    } else {
      setName('');
      setBaseAmount('');
      setDiscountAmount('0');
      setCategory('Subscriptions & Software');
      setRecurrencePeriod('monthly');
      setStartedAt(getTodayIso());
      setDurationMonths('12');
      setDueDate(getTodayIso());
      setAutoPay(false);
      setReminderDays('3');
      setNotes('');
      setShowAdvanced(false);
      const cashAcc =
        accounts.find((a) => a.name.toLowerCase().includes('cash')) ??
        accounts.find((a) => a.currency === preferredCurrency) ??
        accounts[0];
      if (cashAcc) setAccountId(cashAcc.id);
    }
  }, [isOpen, billToEdit, accounts, preferredCurrency]);

  useEffect(() => {
    if (!accountId && accounts.length > 0) {
      const cashAcc =
        accounts.find((a) => a.name.toLowerCase().includes('cash')) ?? accounts[0];
      setAccountId(cashAcc.id);
    }
  }, [accounts, accountId]);

  const selectedAccount = useMemo(
    () => accounts.find((a) => a.id === accountId),
    [accounts, accountId],
  );

  const parsedBase = parseFloat(baseAmount) || 0;
  const parsedDiscount = Math.max(0, parseFloat(discountAmount) || 0);
  const netCycleAmount = Math.max(0, parsedBase - parsedDiscount);
  const parsedMonths = Math.max(1, parseInt(durationMonths, 10) || 1);
  const projectedOverall = netCycleAmount * parsedMonths;
  const totalSavings = parsedDiscount * parsedMonths;

  const createMutation = useCreateBill();
  const updateMutation = useUpdateBill();
  const isSaving = createMutation.isPending || updateMutation.isPending;

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) {
      toast.error('Enter a service or deal name');
      return;
    }
    if (netCycleAmount <= 0) {
      toast.error('Net payable amount must be greater than zero');
      return;
    }
    if (!dueDate) {
      toast.error('Select a due date');
      return;
    }

    const existingMeta = billToEdit
      ? getBillExtendedMeta(billToEdit.id).startedAt
        ? getBillExtendedMeta(billToEdit.id)
        : getBillExtendedMeta(billToEdit.name)
      : {};

    const prevHistory = existingMeta.priceHistory ?? [];
    const nextHistory =
      billToEdit && billToEdit.amount !== netCycleAmount
        ? [
            ...prevHistory,
            {
              date: getTodayIso(),
              amount: netCycleAmount,
              note: `Updated from ${billToEdit.amount}`,
            },
          ]
        : prevHistory.length > 0
          ? prevHistory
          : [{ date: startedAt || getTodayIso(), amount: netCycleAmount, note: 'Initial price' }];

    const meta = {
      ...existingMeta,
      accountId: selectedAccount?.id,
      accountName: selectedAccount?.name,
      accountColor: selectedAccount?.color,
      reminderDays: parseInt(reminderDays, 10) || 3,
      notes: notes.trim() || undefined,
      startedAt: startedAt || getTodayIso(),
      durationMonths: parsedMonths,
      baseAmount: parsedBase,
      discountAmount: parsedDiscount,
      priceHistory: nextHistory,
    };

    try {
      if (isEditing && billToEdit) {
        await updateMutation.mutateAsync({
          id: billToEdit.id,
          name: name.trim(),
          amount: netCycleAmount,
          baseAmount: parsedBase,
          discountAmount: parsedDiscount,
          accountId: selectedAccount?.id || null,
          category: category.trim() || 'Subscriptions & Software',
          recurrencePeriod,
          dueDate,
          startedAt: meta.startedAt,
          durationMonths: parsedMonths,
          reminderDays: meta.reminderDays,
          autoPay,
          notes: meta.notes || null,
          priceHistory: nextHistory,
        });
        saveBillExtendedMeta(billToEdit.id, meta);
        saveBillExtendedMeta(name.trim(), meta);
        toast.success('Deal / bill updated', {
          description: `${name.trim()} · ${formatCurrency(netCycleAmount, preferredCurrency)}`,
        });
      } else {
        const res = await createMutation.mutateAsync({
          name: name.trim(),
          amount: netCycleAmount,
          baseAmount: parsedBase,
          discountAmount: parsedDiscount,
          accountId: selectedAccount?.id || null,
          category: category.trim() || 'Subscriptions & Software',
          recurrencePeriod,
          dueDate,
          startedAt: meta.startedAt,
          durationMonths: parsedMonths,
          reminderDays: meta.reminderDays,
          autoPay,
          notes: meta.notes || null,
          priceHistory: nextHistory,
        });
        if (res?.bill?.id) saveBillExtendedMeta(res.bill.id, meta);
        saveBillExtendedMeta(name.trim(), meta);
        toast.success('Deal / bill saved', {
          description: `${name.trim()} · ${parsedMonths}m plan`,
        });
      }

      onClose();
    } catch (err) {
      toast.error(isEditing ? 'Could not update deal' : 'Could not save deal', {
        description: err instanceof Error ? err.message : 'Please try again.',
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
        title={isEditing ? 'Edit Bill / Subscription Deal' : 'Add Bill / Subscription Deal'}
        titleClassName="text-text-secondary/75"
      />

      <ModalBody>
        <form id={formId} onSubmit={handleSubmit} className="space-y-3 py-0.5">
          <div className="grid grid-cols-2 gap-2.5">
            <Input
              label={<span className={SOFT_FIELD_LABEL}>Service / Deal name</span>}
              placeholder="e.g. Netflix, Wi-Fi, Gym"
              value={name}
              onChange={setName}
              isRequired
            />

            <Select
              label={<span className={SOFT_FIELD_LABEL}>Category</span>}
              selectedKey={categoryOptions.includes(category) ? category : categoryOptions[0]}
              onSelectionChange={(key) => {
                if (key) setCategory(String(key));
              }}
              triggerClassName="w-full h-9"
              popoverClassName="w-(--trigger-width)"
            >
              {categoryOptions.map((cat) => (
                <SelectItem key={cat} id={cat} textValue={cat}>
                  {cat}
                </SelectItem>
              ))}
            </Select>
          </div>

          {/* Pricing & Discount */}
          <div className="rounded-2xl border border-separator-border bg-background-secondary-default p-2.5 space-y-2">
            <div className="grid grid-cols-2 gap-2.5">
              <Input
                label={<span className={SOFT_FIELD_LABEL}>Base Price</span>}
                type="number"
                inputMode="decimal"
                placeholder="1500"
                value={baseAmount}
                onChange={setBaseAmount}
                inputClassName="font-mono font-semibold tabular-nums"
                isRequired
              />
              <Input
                label={<span className={SOFT_FIELD_LABEL}>Discount (optional)</span>}
                type="number"
                inputMode="decimal"
                placeholder="0"
                value={discountAmount}
                onChange={setDiscountAmount}
                inputClassName="font-mono tabular-nums"
              />
            </div>

            {parsedBase > 0 && (
              <div className="flex flex-wrap items-center justify-between gap-2 text-[11px] pt-1.5 border-t border-separator-border">
                <span className="text-text-secondary">
                  Net per cycle:{' '}
                  <strong className="font-mono text-text-primary">
                    {formatCurrency(netCycleAmount, preferredCurrency)}
                  </strong>
                </span>
                <span className="font-mono text-emerald-600 dark:text-emerald-400">
                  {parsedMonths}m total: {formatCurrency(projectedOverall, preferredCurrency)}
                  {totalSavings > 0 ? ` (Save ${formatCurrency(totalSavings, preferredCurrency)})` : ''}
                </span>
              </div>
            )}
          </div>

          {/* Deal Duration & Start Date */}
          <div className="grid grid-cols-2 gap-2.5">
            <div className="flex flex-col gap-1 min-w-0">
              <Label className={SOFT_FIELD_LABEL}>Started on</Label>
              <DatePicker
                aria-label="Deal start date"
                value={startedAt ? parseDate(startedAt) : null}
                onChange={(d) => setStartedAt(d ? d.toString() : getTodayIso())}
                className="h-9 w-full justify-start px-2.5"
              />
            </div>

            <Input
              label={<span className={SOFT_FIELD_LABEL}>Plan duration (months)</span>}
              type="number"
              inputMode="numeric"
              value={durationMonths}
              onChange={setDurationMonths}
              inputClassName="font-mono tabular-nums"
            />
          </div>

          <div className="grid grid-cols-4 gap-1.5">
            {DURATION_PRESETS.map((m) => (
              <button
                key={m}
                type="button"
                onClick={() => setDurationMonths(String(m))}
                className={`td-pressable h-6.5 rounded-full px-2 text-[11px] font-semibold cursor-pointer transition-colors ${
                  Number(durationMonths) === m
                    ? 'bg-rose-600 text-white'
                    : 'border border-separator-border bg-background-secondary-default text-text-secondary hover:text-text-primary'
                }`}
              >
                {m} {m === 1 ? 'mo' : 'mos'}
              </button>
            ))}
          </div>

          {/* Wallet + Cycle + Next Due */}
          {accounts.length > 0 ? (
          <Select
            label={<span className={SOFT_FIELD_LABEL}>Pay from Wallet</span>}
            selectedKey={accountId || null}
            onSelectionChange={(key) => {
              if (key != null) setAccountId(String(key));
            }}
            className="w-full"
            triggerClassName="w-full h-9"
            popoverClassName="w-(--trigger-width)"
            renderValue={() => {
              if (!selectedAccount) return 'Select wallet';
              return (
                <span className="flex w-full items-center justify-between gap-2">
                  <span className="flex items-center gap-2 min-w-0">
                    <span
                      className="size-2.5 shrink-0 rounded-full"
                      style={{ backgroundColor: selectedAccount.color || '#ec4899' }}
                    />
                    <span className="truncate font-medium">{selectedAccount.name}</span>
                  </span>
                  <span className="font-mono text-caption-1-medium text-text-secondary shrink-0 tabular-nums">
                    {formatCurrency(selectedAccount.currentBalance, selectedAccount.currency)}
                  </span>
                </span>
              );
            }}
          >
            {accounts.map((acc) => (
              <SelectItem key={acc.id} id={acc.id} textValue={acc.name}>
                <span
                  className="size-2.5 shrink-0 rounded-full"
                  style={{ backgroundColor: acc.color || '#ec4899' }}
                />
                <span className="flex-1 truncate">{acc.name}</span>
                <span className="font-mono text-caption-1-medium text-text-tertiary tabular-nums">
                  {formatCurrency(acc.currentBalance, acc.currency)}
                </span>
              </SelectItem>
            ))}
          </Select>
          ) : (
            <div className="rounded-xl border border-dashed border-separator-border bg-background-secondary-default/70 px-3 py-2 text-[11px] text-text-secondary">
              No wallet or account yet — you can save this bill now or add a wallet first in Finance.
            </div>
          )}

          <div className="grid grid-cols-2 gap-2.5">
            <Select
              label={<span className={SOFT_FIELD_LABEL}>Cycle</span>}
              selectedKey={recurrencePeriod}
              onSelectionChange={(key) => {
                if (key) {
                  setRecurrencePeriod(String(key) as 'monthly' | 'yearly' | 'weekly');
                }
              }}
              triggerClassName="w-full h-9"
              popoverClassName="w-(--trigger-width)"
            >
              <SelectItem id="monthly" textValue="Monthly">
                Monthly
              </SelectItem>
              <SelectItem id="weekly" textValue="Weekly">
                Weekly
              </SelectItem>
              <SelectItem id="yearly" textValue="Yearly">
                Yearly
              </SelectItem>
            </Select>

            <div className="flex flex-col gap-1 min-w-0">
              <Label isRequired className={SOFT_FIELD_LABEL}>Next due date</Label>
              <DatePicker
                aria-label="Next due date"
                value={dueDate ? parseDate(dueDate) : null}
                onChange={(d) => setDueDate(d ? d.toString() : '')}
                className="h-9 w-full justify-start px-2.5"
              />
            </div>
          </div>

          <div className="rounded-2xl border border-separator-border bg-background-secondary-default px-3 py-2.5">
            <Checkbox isSelected={autoPay} onChange={setAutoPay}>
              <span className="text-body-2-medium text-text-secondary">
                Automatic renewal (Auto-Pay)
              </span>
            </Checkbox>
          </div>

          {/* Optional Advanced Details */}
          <button
            type="button"
            onClick={() => setShowAdvanced((prev) => !prev)}
            className="inline-flex items-center gap-1.5 text-caption-1-medium text-accent-600/85 dark:text-accent-400/85 hover:underline cursor-pointer"
          >
            {showAdvanced ? (
              <RiArrowUpSLine className="size-4" aria-hidden />
            ) : (
              <RiArrowDownSLine className="size-4" aria-hidden />
            )}
            <span>
              {showAdvanced
                ? 'Hide reminder & notes'
                : 'Reminder lead time & notes (optional)'}
            </span>
          </button>

          {showAdvanced && (
            <div className="td-section-collapse space-y-2.5 rounded-2xl border border-separator-border bg-background-secondary-default p-3">
              <Select
                label={<span className={SOFT_OPTIONAL_LABEL}>Remind before due date</span>}
                selectedKey={reminderDays}
                onSelectionChange={(key) => {
                  if (key) setReminderDays(String(key));
                }}
                triggerClassName="w-full h-9"
                popoverClassName="w-(--trigger-width)"
              >
                <SelectItem id="1" textValue="1 day before">
                  1 day before
                </SelectItem>
                <SelectItem id="3" textValue="3 days before">
                  3 days before
                </SelectItem>
                <SelectItem id="7" textValue="7 days before">
                  7 days before
                </SelectItem>
              </Select>

              <Input
                label={<span className={SOFT_OPTIONAL_LABEL}>Deal or billing note</span>}
                placeholder="e.g. Family UHD plan, 10% promo for 6 months"
                value={notes}
                onChange={setNotes}
              />
            </div>
          )}
        </form>
      </ModalBody>

      <ModalFooter>
        <Button variant="secondary" onClick={onClose} disabled={isSaving}>
          Cancel
        </Button>
        <Button
          type="submit"
          form={formId}
          variant="primary"
          leadingIcon={isEditing ? RiCheckLine : RiAddLine}
          disabled={isSaving}
          className="text-text-white"
        >
          {isSaving ? 'Saving...' : isEditing ? 'Update Deal' : 'Save Deal'}
        </Button>
      </ModalFooter>
    </Modal>
  );
};
