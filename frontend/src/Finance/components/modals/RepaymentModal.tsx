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
import { cx } from '@/utils/cx';
import type { Loan } from '../../types';
import { useRepayLoan, formatCurrency } from '../../hooks/useFinance';

interface RepaymentModalProps {
  isOpen: boolean;
  onClose: () => void;
  loan: Loan | null;
  currency: string;
}

export const RepaymentModal: React.FC<RepaymentModalProps> = ({
  isOpen,
  onClose,
  loan,
  currency,
}) => {
  const formId = useId();
  const [repaymentAmount, setRepaymentAmount] = useState('');
  const [logToLedger, setLogToLedger] = useState(true);

  const repayMutation = useRepayLoan();

  if (!loan) return null;

  const isGiven = loan.type === 'given';

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const numAmount = parseFloat(repaymentAmount);
    if (isNaN(numAmount) || numAmount <= 0) {
      toast.error('Enter a valid repayment amount');
      return;
    }

    if (numAmount > loan.remainingAmount) {
      toast.error('Repayment exceeds remaining balance', {
        description: `Remaining: ${formatCurrency(loan.remainingAmount, currency)}`,
      });
      return;
    }

    try {
      await repayMutation.mutateAsync({
        id: loan.id,
        repaymentAmount: numAmount,
        logToLedger,
      });

      toast.success('Repayment recorded', {
        description: `${loan.personName} · ${formatCurrency(numAmount, currency)}`,
      });

      setRepaymentAmount('');
      onClose();
    } catch (err) {
      toast.error('Could not record repayment', {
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
      isDismissable={!repayMutation.isPending}
    >
      <ModalHeader
        title="Record Loan Repayment"
        description={`${loan.personName} (${isGiven ? 'Lent out' : 'Borrowed'})`}
      />

      <ModalBody>
        <form id={formId} onSubmit={handleSubmit} className="space-y-4 py-0.5">
          <div className="rounded-2xl border border-separator-border bg-background-secondary-default p-3.5 space-y-1.5 text-caption-1-regular">
            <div className="flex items-center justify-between">
              <span className="text-text-secondary">Total principal</span>
              <span className="font-mono text-text-primary tabular-nums">
                {formatCurrency(loan.principalAmount, currency)}
              </span>
            </div>
            <div className="flex items-center justify-between">
              <span className="text-text-secondary">Already repaid</span>
              <span className="font-mono text-text-secondary tabular-nums">
                {formatCurrency(loan.paidAmount, currency)}
              </span>
            </div>
            <div className="flex items-center justify-between pt-1.5 border-t border-separator-border font-semibold">
              <span className="text-text-primary">Remaining</span>
              <span
                className={cx(
                  'font-mono text-body-semibold tabular-nums',
                  isGiven
                    ? 'text-emerald-600 dark:text-emerald-400'
                    : 'text-rose-600 dark:text-rose-400'
                )}
              >
                {formatCurrency(loan.remainingAmount, currency)}
              </span>
            </div>
          </div>

          <div className="space-y-1.5">
            <div className="flex items-center justify-between">
              <span className="text-caption-1-semibold text-text-primary">
                Repayment amount
              </span>
              <button
                type="button"
                onClick={() => setRepaymentAmount(String(loan.remainingAmount))}
                className="text-caption-1-semibold text-accent-600 dark:text-accent-400 hover:underline cursor-pointer"
              >
                Pay full ({formatCurrency(loan.remainingAmount, currency)})
              </button>
            </div>

            <Input
              aria-label="Repayment amount"
              type="number"
              inputMode="decimal"
              placeholder="0.00"
              value={repaymentAmount}
              onChange={setRepaymentAmount}
              inputClassName="font-mono font-semibold tabular-nums"
              isRequired
            />
          </div>

          <div className="rounded-2xl border border-separator-border bg-background-secondary-default p-3">
            <Checkbox isSelected={logToLedger} onChange={setLogToLedger}>
              <div>
                <div className="text-body-2-medium text-text-primary">
                  {isGiven
                    ? 'Record as income in cash ledger'
                    : 'Record as expense in cash ledger'}
                </div>
                <div className="text-caption-1-regular text-text-secondary">
                  {isGiven
                    ? 'Adds this repayment into your active cash balance.'
                    : 'Deducts this repayment from your active cash balance.'}
                </div>
              </div>
            </Checkbox>
          </div>
        </form>
      </ModalBody>

      <ModalFooter>
        <Button variant="secondary" onClick={onClose} disabled={repayMutation.isPending}>
          Cancel
        </Button>
        <Button
          type="submit"
          form={formId}
          variant="primary"
          disabled={repayMutation.isPending}
          className="text-text-white"
        >
          {repayMutation.isPending ? 'Saving...' : 'Confirm Repayment'}
        </Button>
      </ModalFooter>
    </Modal>
  );
};
