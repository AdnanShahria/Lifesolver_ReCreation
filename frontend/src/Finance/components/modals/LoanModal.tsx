import React, { useEffect, useId, useMemo, useState } from 'react';
import { parseDate } from '@internationalized/date';
import {
  RiAddLine,
  RiArrowDownSLine,
  RiArrowUpSLine,
  RiCheckLine,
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
import type { Loan } from '../../types';
import {
  useAccounts,
  useCreateLoan,
  useUpdateLoan,
} from '../../hooks/useFinance';
import { getLoanExtendedMeta, saveLoanExtendedMeta } from '../../utils/financeCustomMeta';

interface LoanModalProps {
  isOpen: boolean;
  onClose: () => void;
  loanToEdit?: Loan | null;
}

const SOFT_FIELD_LABEL = 'text-caption-1-medium text-text-tertiary/75 font-medium';
const SOFT_OPTIONAL_LABEL = 'text-[11px] text-text-tertiary/60 font-medium';

export const LoanModal: React.FC<LoanModalProps> = ({
  isOpen,
  onClose,
  loanToEdit,
}) => {
  const formId = useId();
  const isEditing = Boolean(loanToEdit);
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
    () => accountsData?.accounts ?? [],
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
  const updateMutation = useUpdateLoan();
  const isSaving = createMutation.isPending || updateMutation.isPending;

  useEffect(() => {
    if (!isOpen) return;
    if (loanToEdit) {
      setType(loanToEdit.type);
      setPersonName(loanToEdit.personName || '');
      setPrincipalAmount(String(loanToEdit.principalAmount ?? ''));
      setInterestRate(String(loanToEdit.interestRate ?? 0));
      setContactInfo(loanToEdit.contactInfo || '');
      setDueDate(loanToEdit.dueDate || '');
      setNotes(loanToEdit.notes || '');
      const meta = getLoanExtendedMeta(loanToEdit.id).installmentSchedule
        ? getLoanExtendedMeta(loanToEdit.id)
        : getLoanExtendedMeta(loanToEdit.personName);
      setInstallmentSchedule(meta.installmentSchedule || 'one_time');
      if (meta.accountId) setAccountId(meta.accountId);
      setPriority(meta.priority || 'normal');
      setShowOptional(Boolean(loanToEdit.interestRate || loanToEdit.contactInfo || loanToEdit.dueDate || loanToEdit.notes));
    } else {
      setType('given');
      setPersonName('');
      setPrincipalAmount('');
      setInterestRate('0');
      setInstallmentSchedule('one_time');
      setPriority('normal');
      setContactInfo('');
      setDueDate('');
      setNotes('');
      setShowOptional(false);
    }
  }, [isOpen, loanToEdit]);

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
      const meta = {
        installmentSchedule,
        accountId: selectedAccount?.id,
        accountName: selectedAccount?.name,
        priority,
      };

      if (isEditing && loanToEdit) {
        await updateMutation.mutateAsync({
          id: loanToEdit.id,
          type,
          personName: personName.trim(),
          contactInfo: contactInfo.trim() || null,
          principalAmount: numAmount,
          interestRate: parseFloat(interestRate) || 0,
          accountId: selectedAccount?.id || null,
          installmentSchedule,
          priority,
          dueDate: dueDate || null,
          notes: notes.trim() || null,
        });
        saveLoanExtendedMeta(loanToEdit.id, meta);
        saveLoanExtendedMeta(personName.trim(), meta);
        toast.success('Loan record updated', {
          description: `${personName.trim()} · ${numAmount}`,
        });
      } else {
        const res = await createMutation.mutateAsync({
          type,
          personName: personName.trim(),
          contactInfo: contactInfo.trim() || null,
          principalAmount: numAmount,
          interestRate: parseFloat(interestRate) || 0,
          accountId: selectedAccount?.id || null,
          installmentSchedule,
          priority,
          dueDate: dueDate || null,
          notes: notes.trim() || null,
        });
        if (res?.loan?.id) saveLoanExtendedMeta(res.loan.id, meta);
        saveLoanExtendedMeta(personName.trim(), meta);
        toast.success(type === 'given' ? 'Lent loan recorded' : 'Borrowed loan recorded', {
          description: `${personName.trim()} · ${numAmount}`,
        });
      }

      setPersonName('');
      setPrincipalAmount('');
      setInterestRate('0');
      setContactInfo('');
      setDueDate('');
      setNotes('');
      setShowOptional(false);
      onClose();
    } catch (err) {
      toast.error(isEditing ? 'Could not update loan record' : 'Could not save loan record', {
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
        title={isEditing ? 'Edit Loan / Debt' : 'Record Loan / Debt'}
        titleClassName="text-text-secondary/75"
      />

      <ModalBody>
        <form id={formId} onSubmit={handleSubmit} className="space-y-3 py-0.5">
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

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
            <Input
              label={<span className={SOFT_FIELD_LABEL}>{type === 'given' ? 'Borrower name' : 'Lender name'}</span>}
              placeholder="e.g. David Miller, Sarah Lin"
              value={personName}
              onChange={setPersonName}
              isRequired
            />

            <Input
              label={<span className={SOFT_FIELD_LABEL}>Principal amount</span>}
              type="number"
              inputMode="decimal"
              placeholder="1000.00"
              value={principalAmount}
              onChange={setPrincipalAmount}
              inputClassName="font-mono font-semibold tabular-nums"
              isRequired
            />
          </div>

          <button
            type="button"
            onClick={() => setShowOptional((prev) => !prev)}
            className="inline-flex items-center gap-1.5 text-caption-1-medium text-accent-600/85 dark:text-accent-400/85 hover:underline cursor-pointer"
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
            <div className="td-section-collapse space-y-2.5 rounded-2xl border border-separator-border bg-background-secondary-default p-3">
              <div className="grid grid-cols-2 gap-2.5">
                <Input
                  label={<span className={SOFT_OPTIONAL_LABEL}>Interest rate (%)</span>}
                  type="number"
                  inputMode="decimal"
                  placeholder="0"
                  value={interestRate}
                  onChange={setInterestRate}
                  inputClassName="font-mono tabular-nums"
                />

                <Select
                  label={<span className={SOFT_OPTIONAL_LABEL}>Repayment plan</span>}
                  selectedKey={installmentSchedule}
                  onSelectionChange={(key) => {
                    if (key) {
                      setInstallmentSchedule(
                        String(key) as 'one_time' | 'weekly' | 'monthly'
                      );
                    }
                  }}
                  triggerClassName="w-full h-9"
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

              {accounts.length > 0 ? (
                <Select
                  label={<span className={SOFT_OPTIONAL_LABEL}>{type === 'given' ? 'Lent from wallet' : 'Received into wallet'}</span>}
                  selectedKey={accountId || null}
                  onSelectionChange={(key) => {
                    if (key != null) setAccountId(String(key));
                  }}
                  triggerClassName="w-full h-9"
                  popoverClassName="w-(--trigger-width)"
                >
                  {accounts.map((acc) => (
                    <SelectItem key={acc.id} id={acc.id} textValue={acc.name}>
                      {acc.name} ({acc.currency})
                    </SelectItem>
                  ))}
                </Select>
              ) : (
                <div className="rounded-xl border border-dashed border-separator-border bg-background-primary-default/60 px-3 py-2 text-[11px] text-text-secondary">
                  Add a wallet or account first to link this loan to a balance (optional).
                </div>
              )}

              <div className="space-y-1">
                <Label className={SOFT_OPTIONAL_LABEL}>Priority</Label>
                <SegmentedControl
                  aria-label="Loan priority"
                  selectedKeys={[priority]}
                  onSelectionChange={(keys) => {
                    const next = Array.from(keys)[0] as 'normal' | 'urgent' | undefined;
                    if (next) setPriority(next);
                  }}
                  className="grid w-full grid-cols-2"
                >
                  <SegmentedControlItem id="normal" className="justify-center">Normal</SegmentedControlItem>
                  <SegmentedControlItem id="urgent" className="justify-center">Urgent</SegmentedControlItem>
                </SegmentedControl>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                <Input
                  label={<span className={SOFT_OPTIONAL_LABEL}>Contact phone or email</span>}
                  placeholder="+1 555-0192"
                  value={contactInfo}
                  onChange={setContactInfo}
                />

                <div className="flex flex-col gap-1">
                  <Label className={SOFT_OPTIONAL_LABEL}>Settlement due date</Label>
                  <DatePicker
                    aria-label="Settlement due date"
                    value={dueDate ? parseDate(dueDate) : null}
                    onChange={(d) => setDueDate(d ? d.toString() : '')}
                    className="w-full justify-start"
                  />
                </div>
              </div>

              <Input
                label={<span className={SOFT_OPTIONAL_LABEL}>Agreement notes</span>}
                placeholder="e.g. Zero-interest loan for laptop"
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
          {isSaving ? 'Saving...' : isEditing ? 'Update Loan' : 'Save Loan'}
        </Button>
      </ModalFooter>
    </Modal>
  );
};
