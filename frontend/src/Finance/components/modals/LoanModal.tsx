import React, { useEffect, useId, useMemo, useState } from 'react';
import { parseDate } from '@internationalized/date';
import {
  RiAddLine,
  RiArrowDownSLine,
  RiArrowUpSLine,
} from '@remixicon/react';
import { ArrowDownLeft, ArrowUpRight } from 'lucide-react';
import { Button } from '@/components/base/buttons/button';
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
import {
  DEFAULT_ACCOUNTS,
  useAccounts,
  useCreateLoan,
} from '../../hooks/useFinance';
import { saveLoanExtendedMeta } from '../../utils/financeCustomMeta';

interface LoanModalProps {
  isOpen: boolean;
  onClose: () => void;
}

export const LoanModal: React.FC<LoanModalProps> = ({ isOpen, onClose }) => {
  const formId = useId();
  const [type, setType] = useState<'given' | 'taken'>('given');
  const [personName, setPersonName] = useState('');
  const [principalAmount, setPrincipalAmount] = useState('');
  const [interestRate, setInterestRate] = useState('0');
  const [installmentSchedule, setInstallmentSchedule] = useState<
    'one_time' | 'weekly' | 'monthly'
  >('one_time');
  const [accountId, setAccountId] = useState('');
  const [priority, setPriority] = useState<'normal' | 'urgent'>('normal');
  const [contactInfo, setContactInfo] = useState('');
  const [dueDate, setDueDate] = useState('');
  const [notes, setNotes] = useState('');
  const [showOptional, setShowOptional] = useState(false);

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

  const createMutation = useCreateLoan();

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const numAmount = parseFloat(principalAmount);
    if (!personName.trim()) {
      toast.error('Enter a person name');
      return;
    }
    if (isNaN(numAmount) || numAmount <= 0) {
      toast.error('Enter a valid loan amount');
      return;
    }

    try {
      const res = await createMutation.mutateAsync({
        type,
        personName: personName.trim(),
        contactInfo: contactInfo.trim() || null,
        principalAmount: numAmount,
        interestRate: parseFloat(interestRate) || 0,
        dueDate: dueDate || null,
        notes: notes.trim() || null,
      });

      const meta = {
        installmentSchedule,
        accountId: selectedAccount?.id,
        accountName: selectedAccount?.name,
        priority,
      };
      if (res?.loan?.id) saveLoanExtendedMeta(res.loan.id, meta);
      saveLoanExtendedMeta(personName.trim(), meta);

      toast.success(type === 'given' ? 'Lent loan recorded' : 'Borrowed loan recorded', {
        description: `${personName.trim()} · ${numAmount}`,
      });

      setPersonName('');
      setPrincipalAmount('');
      setInterestRate('0');
      setContactInfo('');
      setDueDate('');
      setNotes('');
      setShowOptional(false);
      onClose();
    } catch (err) {
      toast.error('Could not save loan record', {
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
        title="Record Loan / Debt"
        description="Track receivables & payables with interest, schedule, and counterparty info."
      />

      <ModalBody>
        <form id={formId} onSubmit={handleSubmit} className="space-y-4 py-0.5">
          <SegmentedControl
            aria-label="Loan direction"
            selectedKeys={[type]}
            onSelectionChange={(keys) => {
              const next = Array.from(keys)[0] as 'given' | 'taken' | undefined;
              if (next) setType(next);
            }}
            className="grid w-full grid-cols-2"
          >
            <SegmentedControlItem id="given" className="justify-center">
              <span className="inline-flex items-center gap-1.5">
                <ArrowDownLeft className="size-3.5 text-emerald-500" aria-hidden />
                <span>I Lent Out</span>
              </span>
            </SegmentedControlItem>
            <SegmentedControlItem id="taken" className="justify-center">
              <span className="inline-flex items-center gap-1.5">
                <ArrowUpRight className="size-3.5 text-rose-500" aria-hidden />
                <span>I Borrowed</span>
              </span>
            </SegmentedControlItem>
          </SegmentedControl>

          <Input
            label={type === 'given' ? 'Borrower name' : 'Lender name'}
            placeholder="e.g. David Miller, Sarah Lin"
            value={personName}
            onChange={setPersonName}
            isRequired
          />

          <Input
            label="Principal amount"
            type="number"
            inputMode="decimal"
            placeholder="1000.00"
            value={principalAmount}
            onChange={setPrincipalAmount}
            inputClassName="font-mono font-semibold tabular-nums"
            isRequired
          />

          <button
            type="button"
            onClick={() => setShowOptional((prev) => !prev)}
            className="inline-flex items-center gap-1.5 text-caption-1-semibold text-accent-600 dark:text-accent-400 hover:underline cursor-pointer"
          >
            {showOptional ? (
              <RiArrowUpSLine className="size-4" aria-hidden />
            ) : (
              <RiArrowDownSLine className="size-4" aria-hidden />
            )}
            <span>
              {showOptional
                ? 'Hide advanced loan options'
                : 'Interest, schedule, wallet, due date & notes (optional)'}
            </span>
          </button>

          {showOptional && (
            <div className="td-section-collapse space-y-3.5 rounded-2xl border border-separator-border bg-background-secondary-default p-3.5">
              <div className="grid grid-cols-2 gap-3">
                <Input
                  label="Interest rate (%)"
                  type="number"
                  inputMode="decimal"
                  placeholder="0"
                  value={interestRate}
                  onChange={setInterestRate}
                  inputClassName="font-mono tabular-nums"
                />

                <Select
                  label="Repayment plan"
                  selectedKey={installmentSchedule}
                  onSelectionChange={(key) => {
                    if (key) {
                      setInstallmentSchedule(
                        String(key) as 'one_time' | 'weekly' | 'monthly'
                      );
                    }
                  }}
                  triggerClassName="w-full"
                  popoverClassName="w-(--trigger-width)"
                >
                  <SelectItem id="one_time" textValue="One-time">
                    One-time
                  </SelectItem>
                  <SelectItem id="weekly" textValue="Weekly">
                    Weekly
                  </SelectItem>
                  <SelectItem id="monthly" textValue="Monthly">
                    Monthly
                  </SelectItem>
                </Select>
              </div>

              <Select
                label={type === 'given' ? 'Lent from wallet' : 'Received into wallet'}
                selectedKey={accountId || null}
                onSelectionChange={(key) => {
                  if (key != null) setAccountId(String(key));
                }}
                triggerClassName="w-full"
                popoverClassName="w-(--trigger-width)"
              >
                {accounts.map((acc) => (
                  <SelectItem key={acc.id} id={acc.id} textValue={acc.name}>
                    {acc.name} ({acc.currency})
                  </SelectItem>
                ))}
              </Select>

              <div className="space-y-1.5">
                <Label>Priority</Label>
                <SegmentedControl
                  aria-label="Loan priority"
                  selectedKeys={[priority]}
                  onSelectionChange={(keys) => {
                    const next = Array.from(keys)[0] as 'normal' | 'urgent' | undefined;
                    if (next) setPriority(next);
                  }}
                >
                  <SegmentedControlItem id="normal">Normal</SegmentedControlItem>
                  <SegmentedControlItem id="urgent">Urgent</SegmentedControlItem>
                </SegmentedControl>
              </div>

              <Input
                label="Contact phone or email"
                placeholder="+1 555-0192"
                value={contactInfo}
                onChange={setContactInfo}
              />

              <div className="flex flex-col gap-1">
                <Label>Settlement due date</Label>
                <DatePicker
                  aria-label="Settlement due date"
                  value={dueDate ? parseDate(dueDate) : null}
                  onChange={(d) => setDueDate(d ? d.toString() : '')}
                />
              </div>

              <Input
                label="Agreement notes"
                placeholder="e.g. Zero-interest loan for laptop"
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
          {createMutation.isPending ? 'Saving...' : 'Save Loan'}
        </Button>
      </ModalFooter>
    </Modal>
  );
};
