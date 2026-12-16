import React, { useEffect, useId, useMemo, useState } from 'react';
import { parseDate } from '@internationalized/date';
import { RiAddLine, RiArrowDownSLine, RiArrowUpSLine } from '@remixicon/react';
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
import {
  DEFAULT_ACCOUNTS,
  formatCurrency,
  useAccounts,
  useCreateBill,
} from '../../hooks/useFinance';
import { saveBillExtendedMeta } from '../../utils/financeCustomMeta';

interface BillModalProps {
  isOpen: boolean;
  onClose: () => void;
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

export const BillModal: React.FC<BillModalProps> = ({ isOpen, onClose }) => {
  const formId = useId();
  const [name, setName] = useState('');
  const [amount, setAmount] = useState('');
  const [accountId, setAccountId] = useState('');
  const [category, setCategory] = useState('Subscriptions & Software');
  const [recurrencePeriod, setRecurrencePeriod] = useState<'monthly' | 'yearly' | 'weekly'>(
    'monthly'
  );
  const [dueDate, setDueDate] = useState(() => new Date().toISOString().slice(0, 10));
  const [autoPay, setAutoPay] = useState(false);
  const [reminderDays, setReminderDays] = useState('3');
  const [notes, setNotes] = useState('');
  const [showAdvanced, setShowAdvanced] = useState(false);

  const { data: accountsData } = useAccounts({ enabled: isOpen });
  const accounts = useMemo(
    () =>
      accountsData?.accounts && accountsData.accounts.length > 0
        ? accountsData.accounts
        : DEFAULT_ACCOUNTS,
    [accountsData]
  );

  useEffect(() => {
    if (!accountId && accounts.length > 0) {
      setAccountId(accounts[0].id);
    }
  }, [accounts, accountId]);

  const selectedAccount = useMemo(
    () => accounts.find((a) => a.id === accountId),
    [accounts, accountId]
  );

  const createMutation = useCreateBill();

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const numAmount = parseFloat(amount);
    if (!name.trim()) {
      toast.error('Enter a service or bill name');
      return;
    }
    if (isNaN(numAmount) || numAmount <= 0) {
      toast.error('Enter a valid billing amount');
      return;
    }
    if (!dueDate) {
      toast.error('Select a due date');
      return;
    }

    try {
      const res = await createMutation.mutateAsync({
        name: name.trim(),
        amount: numAmount,
        category: category.trim() || 'Subscriptions & Software',
        recurrencePeriod,
        dueDate,
        autoPay,
      });

      const meta = {
        accountId: selectedAccount?.id,
        accountName: selectedAccount?.name,
        accountColor: selectedAccount?.color,
        reminderDays: parseInt(reminderDays, 10) || 3,
        notes: notes.trim() || undefined,
      };
      if (res?.bill?.id) saveBillExtendedMeta(res.bill.id, meta);
      saveBillExtendedMeta(name.trim(), meta);

      toast.success('Recurring bill saved', {
        description: `${name.trim()} · ${selectedAccount?.name || recurrencePeriod}`,
      });

      setName('');
      setAmount('');
      setNotes('');
      setAutoPay(false);
      onClose();
    } catch (err) {
      toast.error('Could not save subscription', {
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
      isDismissable={!createMutation.isPending}
    >
      <ModalHeader
        title="Add Recurring Bill"
        description="Choose the payment wallet, renewal cycle, and optional alerts."
      />

      <ModalBody>
        <form id={formId} onSubmit={handleSubmit} className="space-y-4 py-0.5">
          <Input
            label="Service or bill name"
            placeholder="e.g. Netflix, Wi-Fi, House Rent"
            value={name}
            onChange={setName}
            isRequired
          />

          <Input
            label="Billing amount"
            type="number"
            inputMode="decimal"
            placeholder="1344.00"
            value={amount}
            onChange={setAmount}
            inputClassName="font-mono font-semibold tabular-nums"
            isRequired
          />

          {/* Pay From Account Selector (bKash / Bank / PayPal / Cash) */}
          <Select
            label="Deduct from account"
            selectedKey={accountId || null}
            onSelectionChange={(key) => {
              if (key != null) setAccountId(String(key));
            }}
            className="w-full"
            triggerClassName="w-full"
            popoverClassName="w-(--trigger-width)"
            renderValue={() => {
              if (!selectedAccount) return 'Select account';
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

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <Select
              label="Cycle"
              selectedKey={recurrencePeriod}
              onSelectionChange={(key) => {
                if (key) {
                  setRecurrencePeriod(String(key) as 'monthly' | 'yearly' | 'weekly');
                }
              }}
              triggerClassName="w-full"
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

            <div className="flex flex-col gap-1">
              <Label isRequired>Next due date</Label>
              <DatePicker
                aria-label="Next due date"
                value={dueDate ? parseDate(dueDate) : null}
                onChange={(d) => setDueDate(d ? d.toString() : '')}
              />
            </div>
          </div>

          <div className="rounded-2xl border border-separator-border bg-background-secondary-default p-3">
            <Checkbox isSelected={autoPay} onChange={setAutoPay}>
              <span className="text-body-2-medium text-text-primary">
                Automatic renewal (Auto-Pay)
              </span>
            </Checkbox>
          </div>

          {/* Optional Advanced Details */}
          <button
            type="button"
            onClick={() => setShowAdvanced((prev) => !prev)}
            className="inline-flex items-center gap-1.5 text-caption-1-semibold text-accent-600 dark:text-accent-400 hover:underline cursor-pointer"
          >
            {showAdvanced ? (
              <RiArrowUpSLine className="size-4" aria-hidden />
            ) : (
              <RiArrowDownSLine className="size-4" aria-hidden />
            )}
            <span>
              {showAdvanced
                ? 'Hide optional details'
                : 'Category, reminder lead time & notes (optional)'}
            </span>
          </button>

          {showAdvanced && (
            <div className="td-section-collapse space-y-3 rounded-2xl border border-separator-border bg-background-secondary-default p-3.5">
              <Select
                label="Category"
                selectedKey={category}
                onSelectionChange={(key) => {
                  if (key) setCategory(String(key));
                }}
                triggerClassName="w-full"
                popoverClassName="w-(--trigger-width)"
              >
                {BILL_CATEGORIES.map((cat) => (
                  <SelectItem key={cat} id={cat} textValue={cat}>
                    {cat}
                  </SelectItem>
                ))}
              </Select>

              <Select
                label="Remind before due date"
                selectedKey={reminderDays}
                onSelectionChange={(key) => {
                  if (key) setReminderDays(String(key));
                }}
                triggerClassName="w-full"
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
                label="Merchant or billing note"
                placeholder="e.g. Family UHD plan, Visa ending 4242"
                value={notes}
                onChange={setNotes}
              />
            </div>
          )}
        </form>
      </ModalBody>

      <ModalFooter>
        <Button variant="secondary" onClick={onClose} disabled={createMutation.isPending}>
          Cancel
        </Button>
        <Button
          type="submit"
          form={formId}
          variant="primary"
          leadingIcon={RiAddLine}
          disabled={createMutation.isPending}
          className="text-text-white"
        >
          {createMutation.isPending ? 'Saving...' : 'Save Bill'}
        </Button>
      </ModalFooter>
    </Modal>
  );
};
