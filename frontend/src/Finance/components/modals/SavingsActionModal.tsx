import React, { useId, useState } from 'react';
import { Button } from '@/components/base/buttons/button';
import { Checkbox } from '@/components/base/checkbox/checkbox';
import { Input } from '@/components/base/input/input';
import {
  Modal,
  ModalBody,
  ModalFooter,
  ModalHeader,
} from '@/components/base/modal/modal';
import { toast } from '@/components/base/toast/toast';
import type { SavingsPot } from '../../types';
import { useDepositSavings, useWithdrawSavings, formatCurrency } from '../../hooks/useFinance';

interface SavingsActionModalProps {
  isOpen: boolean;
  onClose: () => void;
  pot: SavingsPot | null;
  action: 'deposit' | 'withdraw';
  currency: string;
}

export const SavingsActionModal: React.FC<SavingsActionModalProps> = ({
  isOpen,
  onClose,
  pot,
  action,
  currency,
}) => {
  const formId = useId();
  const [amount, setAmount] = useState('');
  const [description, setDescription] = useState('');
  const [logToLedger, setLogToLedger] = useState(true);

  const depositMutation = useDepositSavings();
  const withdrawMutation = useWithdrawSavings();

  if (!pot) return null;

  const isDeposit = action === 'deposit';
  const isPending = depositMutation.isPending || withdrawMutation.isPending;

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const numAmount = parseFloat(amount);
    if (isNaN(numAmount) || numAmount <= 0) {
      toast.error('Enter a valid amount');
      return;
    }
    if (!isDeposit && numAmount > pot.currentAmount) {
      toast.error('Withdrawal exceeds available pot balance');
      return;
    }

    try {
      if (isDeposit) {
        await depositMutation.mutateAsync({
          id: pot.id,
          amount: numAmount,
          description: description.trim(),
          logToLedger,
        });
        toast.success('Deposited into pot', {
          description: `${formatCurrency(numAmount, currency)} → ${pot.name}`,
        });
      } else {
        await withdrawMutation.mutateAsync({
          id: pot.id,
          amount: numAmount,
          description: description.trim(),
          logToLedger,
        });
        toast.success('Withdrawn from pot', {
          description: `${formatCurrency(numAmount, currency)} ← ${pot.name}`,
        });
      }

      setAmount('');
      setDescription('');
      onClose();
    } catch (err) {
      toast.error('Transfer failed', {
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
      isDismissable={!isPending}
    >
      <ModalHeader
        title={`${isDeposit ? 'Deposit into Pot' : 'Withdraw from Pot'} · ${pot.name}`}
        titleClassName="text-text-secondary/75"
      />

      <ModalBody>
        <form id={formId} onSubmit={handleSubmit} className="space-y-3 py-0.5">
          <div className="flex items-center justify-between rounded-2xl border border-separator-border bg-background-secondary-default px-3.5 py-2 text-caption-1-medium">
            <span className="text-text-tertiary">Current pot balance</span>
            <span className="font-mono text-body-semibold text-text-primary tabular-nums">
              {formatCurrency(pot.currentAmount, currency)}
            </span>
          </div>

          <Input
            label={<span className="text-caption-1-medium text-text-tertiary/75 font-medium">{isDeposit ? 'Deposit amount' : 'Withdrawal amount'}</span>}
            type="number"
            inputMode="decimal"
            placeholder="0.00"
            value={amount}
            onChange={setAmount}
            inputClassName="font-mono font-semibold tabular-nums"
            isRequired
          />

          <Input
            label={<span className="text-caption-1-medium text-text-tertiary/75 font-medium">Note (optional)</span>}
            placeholder={
              isDeposit ? 'e.g. Monthly savings transfer' : 'e.g. Unforeseen repair'
            }
            value={description}
            onChange={setDescription}
          />

          <div className="rounded-2xl border border-separator-border bg-background-secondary-default p-3">
            <Checkbox isSelected={logToLedger} onChange={setLogToLedger}>
              <div>
                <div className="text-body-2-medium text-text-primary">
                  {isDeposit
                    ? 'Record as expense in cash ledger'
                    : 'Record as income in cash ledger'}
                </div>
                <div className="text-caption-1-regular text-text-secondary">
                  {isDeposit
                    ? 'Deducts from your operational cash balance.'
                    : 'Returns this amount to your everyday wallet.'}
                </div>
              </div>
            </Checkbox>
          </div>
        </form>
      </ModalBody>

      <ModalFooter>
        <Button variant="secondary" onClick={onClose} disabled={isPending}>
          Cancel
        </Button>
        <Button
          type="submit"
          form={formId}
          variant="primary"
          disabled={isPending}
          className="text-text-white"
        >
          {isPending
            ? 'Processing...'
            : isDeposit
              ? 'Confirm Deposit'
              : 'Confirm Withdrawal'}
        </Button>
      </ModalFooter>
    </Modal>
  );
};
