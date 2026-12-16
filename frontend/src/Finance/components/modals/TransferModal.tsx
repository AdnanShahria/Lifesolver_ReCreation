import React, { useState, useEffect, useId, useMemo } from 'react';
import {
  ArrowRightLeft,
  ArrowRight,
  AlertCircle,
  AlertTriangle,
  TrendingDown,
  TrendingUp,
  Sparkles
} from 'lucide-react';
import { Button } from '@/components/base/buttons/button';
import {
  Modal,
  ModalBody,
  ModalFooter,
  ModalHeader,
} from '@/components/base/modal/modal';
import type { FinancialAccount } from '../../types';
import { useCreateTransfer, formatCurrency, useFinanceCurrency } from '../../hooks/useFinance';

export interface TransferModalProps {
  isOpen: boolean;
  onClose: () => void;
  accounts: FinancialAccount[];
  defaultSourceAccountId?: string | null;
  defaultDestinationAccountId?: string | null;
  onSuccess?: () => void;
}

// ── Default Exchange Rates Table (Fallback Multi-currency Presets) ──
const DEFAULT_EXCHANGE_RATES: Record<string, Record<string, number>> = {
  USD: { BDT: 121.5, EUR: 0.92, GBP: 0.78, INR: 86.5, BTC: 0.000015, ETH: 0.00038, CAD: 1.38, AUD: 1.52 },
  BDT: { USD: 0.0082, EUR: 0.0076, GBP: 0.0064, INR: 0.71 },
  EUR: { USD: 1.08, BDT: 131.2, GBP: 0.85, INR: 93.8 },
  GBP: { USD: 1.28, BDT: 155.5, EUR: 1.18, INR: 110.4 },
  BTC: { USD: 68500, BDT: 8322750, EUR: 63400, GBP: 53500 },
  ETH: { USD: 2650, BDT: 321975, EUR: 2450, GBP: 2070 }
};

export function getEstimatedRate(sourceCurr: string, destCurr: string): number {
  if (sourceCurr === destCurr) return 1.0;
  if (DEFAULT_EXCHANGE_RATES[sourceCurr]?.[destCurr]) {
    return DEFAULT_EXCHANGE_RATES[sourceCurr][destCurr];
  }
  if (DEFAULT_EXCHANGE_RATES[destCurr]?.[sourceCurr]) {
    return 1 / DEFAULT_EXCHANGE_RATES[destCurr][sourceCurr];
  }
  return 1.0;
}

export const TransferModal: React.FC<TransferModalProps> = ({
  isOpen,
  onClose,
  accounts,
  defaultSourceAccountId,
  defaultDestinationAccountId,
  onSuccess
}) => {
  const formId = useId();
  const [preferredCurrency] = useFinanceCurrency();
  // Filter active accounts only
  const activeAccounts = useMemo(() => accounts.filter((a) => a.isActive !== 0), [accounts]);

  // Account selection states
  const [sourceAccountId, setSourceAccountId] = useState<string>('');
  const [destAccountId, setDestAccountId] = useState<string>('');

  // Transfer parameters
  const [amount, setAmount] = useState<string>('');
  const [feeAmount, setFeeAmount] = useState<string>('0');
  const [exchangeRate, setExchangeRate] = useState<string>('1.0');
  const [date, setDate] = useState<string>(() => new Date().toISOString().slice(0, 10));
  const [notes, setNotes] = useState<string>('');
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  const transferMutation = useCreateTransfer();

  // Find source and destination account objects
  const sourceAccount = activeAccounts.find((a) => a.id === sourceAccountId) || null;
  const destAccount = activeAccounts.find((a) => a.id === destAccountId) || null;

  // Initialize selections when modal opens or defaults change
  useEffect(() => {
    if (isOpen && activeAccounts.length > 0) {
      // Pick source
      let initialSource = defaultSourceAccountId;
      if (!initialSource || !activeAccounts.some((a) => a.id === initialSource)) {
        initialSource = activeAccounts[0].id;
      }
      setSourceAccountId(initialSource);

      // Pick destination (must differ from source)
      let initialDest = defaultDestinationAccountId;
      if (!initialDest || initialDest === initialSource || !activeAccounts.some((a) => a.id === initialDest)) {
        const other = activeAccounts.find((a) => a.id !== initialSource);
        initialDest = other ? other.id : '';
      }
      setDestAccountId(initialDest);

      setAmount('');
      setFeeAmount('0');
      setDate(new Date().toISOString().slice(0, 10));
      setNotes('');
      setErrorMsg(null);
    }
  }, [isOpen, defaultSourceAccountId, defaultDestinationAccountId, activeAccounts]);

  // Update exchange rate automatically when currencies change
  useEffect(() => {
    if (sourceAccount && destAccount) {
      if (sourceAccount.currency === destAccount.currency) {
        setExchangeRate('1.0');
      } else {
        const rate = getEstimatedRate(sourceAccount.currency, destAccount.currency);
        setExchangeRate(String(parseFloat(rate.toFixed(6))));
      }
    }
  }, [sourceAccount?.currency, destAccount?.currency]);

  if (!isOpen) return null;

  // Numerical calculations
  const parsedAmount = parseFloat(amount) || 0;
  const parsedFee = parseFloat(feeAmount) || 0;
  const parsedRate = parseFloat(exchangeRate) || 1.0;
  const totalDeductedFromSource = parsedAmount + parsedFee;
  const convertedDestinationAmount = parsedAmount * parsedRate;

  // Real-time balance projections
  const sourceOldBalance = sourceAccount ? sourceAccount.currentBalance : 0;
  const sourceNewBalance = sourceOldBalance - totalDeductedFromSource;

  const destOldBalance = destAccount ? destAccount.currentBalance : 0;
  const destNewBalance = destOldBalance + convertedDestinationAmount;

  // Validations
  const isSameAccount = Boolean(sourceAccountId && destAccountId && sourceAccountId === destAccountId);
  const isInsufficientBalance = Boolean(sourceAccount && totalDeductedFromSource > sourceAccount.currentBalance);
  const isInvalidAmount = parsedAmount <= 0;
  const canSubmit = !isSameAccount && !isInsufficientBalance && !isInvalidAmount && !transferMutation.isPending;

  // Quick Amount Percentage handlers
  const handleSetPercentage = (percent: number) => {
    if (!sourceAccount) return;
    const maxAvailable = Math.max(0, sourceAccount.currentBalance - parsedFee);
    const calculated = (maxAvailable * (percent / 100)).toFixed(2);
    setAmount(calculated);
  };

  // Quick Swap Handler
  const handleSwapAccounts = () => {
    const temp = sourceAccountId;
    setSourceAccountId(destAccountId);
    setDestAccountId(temp);
  };

  // Quick Fee Presets
  const handleApplyFeePreset = (type: 'none' | 'bkash' | 'flat5' | 'flat15') => {
    if (type === 'none') {
      setFeeAmount('0');
    } else if (type === 'bkash') {
      // 1.85% cashout standard fee
      const fee = ((parsedAmount || 0) * 0.0185).toFixed(2);
      setFeeAmount(fee);
    } else if (type === 'flat5') {
      setFeeAmount('5');
    } else if (type === 'flat15') {
      setFeeAmount('15');
    }
  };

  // Submit Handler
  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!canSubmit) return;

    if (!sourceAccount || !destAccount) {
      setErrorMsg('Please select both source and destination accounts.');
      return;
    }

    try {
      setErrorMsg(null);
      await transferMutation.mutateAsync({
        fromAccountId: sourceAccountId,
        toAccountId: destAccountId,
        amount: parsedAmount,
        destinationAmount: convertedDestinationAmount,
        exchangeRate: parsedRate,
        feeAmount: parsedFee,
        date,
        notes: notes.trim() || undefined
      });

      if (onSuccess) onSuccess();
      onClose();
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : 'Transfer failed. Please try again.';
      setErrorMsg(msg);
    }
  };

  return (
    <Modal
      isOpen={isOpen}
      onOpenChange={(open) => {
        if (!open) onClose();
      }}
      size="lg"
      isDismissable={!transferMutation.isPending}
    >
      <ModalHeader
        title="Transfer Funds"
        titleClassName="text-text-secondary/75"
      />

      <ModalBody>
        <form id={formId} onSubmit={handleSubmit} className="space-y-3 py-0.5">
          {errorMsg && (
            <div className="p-2.5 rounded-xl bg-rose-500/10 border border-rose-500/20 text-rose-600 dark:text-rose-400 text-xs flex items-center space-x-2">
              <AlertCircle className="w-4 h-4 shrink-0" />
              <span>{errorMsg}</span>
            </div>
          )}

          {/* ── Interactive Instant Visual Preview Banner ── */}
          <div className="space-y-1.5">
            <div className="flex items-center justify-between">
              <span className="text-[11px] font-medium text-text-tertiary/75 flex items-center space-x-1.5">
                <Sparkles className="w-3.5 h-3.5 text-violet-500" />
                <span>Instant Balance Preview</span>
              </span>
              {parsedFee > 0 && (
                <span className="text-[10px] text-amber-600 dark:text-amber-400 font-medium">
                  Fee: {sourceAccount ? formatCurrency(parsedFee, sourceAccount.currency) : parsedFee}
                </span>
              )}
            </div>

            <div className="rounded-2xl p-3 border border-separator-border bg-background-secondary-default">
              <div className="grid grid-cols-1 md:grid-cols-11 gap-2 items-center">
                <div className="md:col-span-5 p-2.5 rounded-xl bg-background-primary-default border border-separator-border space-y-1">
                  <div className="flex items-center justify-between">
                    <div className="flex items-center space-x-2 min-w-0">
                      <span
                        className="w-2.5 h-2.5 rounded-full shrink-0"
                        style={{ backgroundColor: sourceAccount?.color || '#8b5cf6' }}
                      />
                      <span className="text-xs font-semibold text-text-primary truncate max-w-35">
                        {sourceAccount ? sourceAccount.name : 'Select Source'}
                      </span>
                    </div>
                    <span className="text-[10px] uppercase font-bold text-rose-600 dark:text-rose-400 flex items-center space-x-0.5 shrink-0">
                      <TrendingDown className="w-3 h-3" />
                      <span>Out</span>
                    </span>
                  </div>

                  <div className="pt-1 flex items-baseline justify-between text-xs">
                    <span className="text-text-tertiary font-mono">
                      {sourceAccount ? formatCurrency(sourceOldBalance, sourceAccount.currency) : formatCurrency(0, preferredCurrency)}
                    </span>
                    <span className="text-text-tertiary font-semibold text-[11px]">➔</span>
                    <span
                      className={`font-mono font-bold ${
                        sourceNewBalance < 0
                          ? 'text-rose-600 dark:text-rose-400'
                          : 'text-text-primary'
                      }`}
                    >
                      {sourceAccount ? formatCurrency(sourceNewBalance, sourceAccount.currency) : formatCurrency(0, preferredCurrency)}
                    </span>
                  </div>
                </div>

                <div className="md:col-span-1 flex flex-col items-center justify-center">
                  <div className="w-7 h-7 rounded-full bg-violet-600 text-white flex items-center justify-center shadow-xs">
                    <ArrowRight className="w-3.5 h-3.5 stroke-[2.5]" />
                  </div>
                  {sourceAccount?.currency !== destAccount?.currency && (
                    <span className="text-[9px] font-mono text-violet-600 dark:text-violet-400 mt-0.5">
                      {parsedRate}
                    </span>
                  )}
                </div>

                <div className="md:col-span-5 p-2.5 rounded-xl bg-background-primary-default border border-separator-border space-y-1">
                  <div className="flex items-center justify-between">
                    <div className="flex items-center space-x-2 min-w-0">
                      <span
                        className="w-2.5 h-2.5 rounded-full shrink-0"
                        style={{ backgroundColor: destAccount?.color || '#10b981' }}
                      />
                      <span className="text-xs font-semibold text-text-primary truncate max-w-35">
                        {destAccount ? destAccount.name : 'Select Destination'}
                      </span>
                    </div>
                    <span className="text-[10px] uppercase font-bold text-emerald-600 dark:text-emerald-400 flex items-center space-x-0.5 shrink-0">
                      <TrendingUp className="w-3 h-3" />
                      <span>In</span>
                    </span>
                  </div>

                  <div className="pt-1 flex items-baseline justify-between text-xs">
                    <span className="text-text-tertiary font-mono">
                      {destAccount ? formatCurrency(destOldBalance, destAccount.currency) : formatCurrency(0, preferredCurrency)}
                    </span>
                    <span className="text-text-tertiary font-semibold text-[11px]">➔</span>
                    <span className="font-mono font-bold text-emerald-600 dark:text-emerald-400">
                      {destAccount ? formatCurrency(destNewBalance, destAccount.currency) : formatCurrency(0, preferredCurrency)}
                    </span>
                  </div>
                </div>
              </div>

              {isInsufficientBalance && (
                <div className="mt-2 p-2 rounded-xl bg-rose-500/10 border border-rose-500/20 text-rose-600 dark:text-rose-400 text-xs flex items-center space-x-2">
                  <AlertCircle className="w-4 h-4 shrink-0" />
                  <span>
                    Insufficient balance: total needed is{' '}
                    <strong>{formatCurrency(totalDeductedFromSource, sourceAccount?.currency)}</strong>, available{' '}
                    <strong>{formatCurrency(sourceOldBalance, sourceAccount?.currency)}</strong>.
                  </span>
                </div>
              )}

              {isSameAccount && (
                <div className="mt-2 p-2 rounded-xl bg-amber-500/10 border border-amber-500/20 text-amber-700 dark:text-amber-300 text-xs flex items-center space-x-2">
                  <AlertTriangle className="w-4 h-4 shrink-0" />
                  <span>Source and Destination accounts cannot be the same.</span>
                </div>
              )}
            </div>
          </div>

          {/* ── Account Selectors Row with Quick Swap ── */}
          <div className="grid grid-cols-11 gap-2 items-end">
            <div className="col-span-5 space-y-1">
              <label className="block text-caption-1-medium text-text-tertiary/75 font-medium">
                From
              </label>
              <select
                value={sourceAccountId}
                onChange={(e) => setSourceAccountId(e.target.value)}
                className="w-full h-9.5 px-2.5 rounded-xl bg-background-secondary-default border border-border-button-default text-xs font-medium text-text-primary focus:outline-none focus:ring-2 focus:ring-border-focus-ring cursor-pointer"
              >
                {activeAccounts.map((acc) => (
                  <option key={acc.id} value={acc.id}>
                    {acc.name} ({formatCurrency(acc.currentBalance, acc.currency)})
                  </option>
                ))}
              </select>
            </div>

            <div className="col-span-1 flex justify-center">
              <button
                type="button"
                onClick={handleSwapAccounts}
                title="Swap source and destination accounts"
                className="size-9.5 rounded-xl flex items-center justify-center bg-background-secondary-default border border-separator-border text-text-secondary hover:text-text-primary transition-all active:scale-90 cursor-pointer"
              >
                <ArrowRightLeft className="w-3.5 h-3.5" />
              </button>
            </div>

            <div className="col-span-5 space-y-1">
              <label className="block text-caption-1-medium text-text-tertiary/75 font-medium">
                To
              </label>
              <select
                value={destAccountId}
                onChange={(e) => setDestAccountId(e.target.value)}
                className="w-full h-9.5 px-2.5 rounded-xl bg-background-secondary-default border border-border-button-default text-xs font-medium text-text-primary focus:outline-none focus:ring-2 focus:ring-border-focus-ring cursor-pointer"
              >
                {activeAccounts.map((acc) => (
                  <option key={acc.id} value={acc.id}>
                    {acc.name} ({formatCurrency(acc.currentBalance, acc.currency)})
                  </option>
                ))}
              </select>
            </div>
          </div>

          {/* ── Transfer Amount & Quick Percentages ── */}
          <div className="space-y-1.5">
            <div className="flex items-center justify-between">
              <label className="text-caption-1-medium text-text-tertiary/75 font-medium">
                Transfer Amount ({sourceAccount?.currency || preferredCurrency})
              </label>
              <div className="flex items-center space-x-1">
                {[25, 50, 75, 100].map((pct) => (
                  <button
                    key={pct}
                    type="button"
                    onClick={() => handleSetPercentage(pct)}
                    className="h-6 px-2 rounded-full text-[10px] font-semibold bg-background-secondary-default border border-separator-border text-text-secondary hover:text-text-primary transition-colors cursor-pointer"
                  >
                    {pct === 100 ? 'MAX' : `${pct}%`}
                  </button>
                ))}
              </div>
            </div>

            <input
              type="number"
              step="any"
              autoFocus={typeof window === 'undefined' || !window.matchMedia('(pointer: coarse)').matches}
              required
              value={amount}
              onChange={(e) => setAmount(e.target.value)}
              placeholder="0.00"
              className="w-full text-xl font-bold font-mono px-3.5 py-2.5 rounded-xl bg-background-tertiary-default text-text-primary focus:outline-none focus:ring-2 focus:ring-border-focus-ring"
            />
          </div>

          {sourceAccount?.currency !== destAccount?.currency && (
            <div className="p-3 rounded-2xl bg-background-secondary-default border border-separator-border space-y-2">
              <div className="flex items-center justify-between text-xs">
                <span className="font-medium text-text-secondary">
                  Cross-Currency Conversion
                </span>
                <span className="text-[11px] text-text-tertiary">
                  1 {sourceAccount?.currency} = {parsedRate} {destAccount?.currency}
                </span>
              </div>

              <div className="grid grid-cols-2 gap-2.5">
                <div>
                  <label className="block text-[11px] font-medium text-text-tertiary/75 mb-1">
                    Exchange Rate
                  </label>
                  <input
                    type="number"
                    step="any"
                    value={exchangeRate}
                    onChange={(e) => setExchangeRate(e.target.value)}
                    className="w-full px-3 py-2 rounded-xl bg-background-primary-default border border-separator-border text-xs font-mono font-bold text-text-primary"
                  />
                </div>

                <div>
                  <label className="block text-[11px] font-medium text-text-tertiary/75 mb-1">
                    Destination Receives ({destAccount?.currency})
                  </label>
                  <div className="w-full px-3 py-2 rounded-xl bg-emerald-500/10 border border-emerald-500/20 text-xs font-mono font-bold text-emerald-700 dark:text-emerald-300">
                    {formatCurrency(convertedDestinationAmount, destAccount?.currency)}
                  </div>
                </div>
              </div>
            </div>
          )}

          {/* ── Transfer Fee & Date Grid ── */}
          <div className="grid grid-cols-2 gap-2.5">
            <div className="space-y-1">
              <div className="flex items-center justify-between">
                <label className="text-caption-1-medium text-text-tertiary/75 font-medium">
                  Fee (Optional)
                </label>
                <div className="flex items-center space-x-1">
                  <button
                    type="button"
                    onClick={() => handleApplyFeePreset('none')}
                    className="text-[10px] text-text-tertiary hover:text-text-primary cursor-pointer"
                  >
                    0
                  </button>
                  <span className="text-text-tertiary text-[10px]">·</span>
                  <button
                    type="button"
                    onClick={() => handleApplyFeePreset('bkash')}
                    className="text-[10px] text-pink-600 hover:text-pink-700 font-semibold cursor-pointer"
                  >
                    bKash 1.85%
                  </button>
                </div>
              </div>
              <input
                type="number"
                step="any"
                value={feeAmount}
                onChange={(e) => setFeeAmount(e.target.value)}
                placeholder="0.00"
                className="w-full h-9.5 px-3 rounded-xl bg-background-tertiary-default text-xs font-semibold font-mono text-text-primary focus:outline-none focus:ring-2 focus:ring-border-focus-ring"
              />
            </div>

            <div className="space-y-1">
              <label className="block text-caption-1-medium text-text-tertiary/75 font-medium">
                Transfer Date
              </label>
              <input
                type="date"
                required
                value={date}
                onChange={(e) => setDate(e.target.value)}
                className="w-full h-9.5 px-3 rounded-xl bg-background-tertiary-default text-xs font-medium text-text-primary focus:outline-none focus:ring-2 focus:ring-border-focus-ring cursor-pointer"
              />
            </div>
          </div>

          <div className="space-y-1">
            <label className="block text-caption-1-medium text-text-tertiary/75 font-medium">
              Notes / Memo (Optional)
            </label>
            <input
              type="text"
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
              placeholder="e.g. Freelance payout, Monthly savings transfer"
              className="w-full h-9.5 px-3.5 rounded-xl bg-background-tertiary-default text-xs text-text-primary focus:outline-none focus:ring-2 focus:ring-border-focus-ring"
            />
          </div>
        </form>
      </ModalBody>

      <ModalFooter>
        <Button
          variant="secondary"
          onClick={onClose}
          disabled={transferMutation.isPending}
        >
          Cancel
        </Button>
        <Button
          type="submit"
          form={formId}
          variant="primary"
          disabled={!canSubmit}
          className="text-text-white"
        >
          {transferMutation.isPending ? 'Transferring...' : 'Confirm Transfer'}
        </Button>
      </ModalFooter>
    </Modal>
  );
};
