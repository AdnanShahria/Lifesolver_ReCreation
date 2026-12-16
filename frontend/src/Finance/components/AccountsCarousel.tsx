import React, { useEffect, useMemo, useState } from 'react';
import {
  Wallet,
  Building2,
  Smartphone,
  Globe,
  Landmark,
  Coins,
  CreditCard,
  Banknote,
  ShieldCheck,
  Plus,
  ArrowRightLeft,
  Pencil,
  ChevronsUpDown,
  X,
  Check,
  AlertCircle,
  Image as ImageIcon,
} from 'lucide-react';
import { Button } from '@/components/base/buttons/button';
import {
  Drawer,
  DrawerBody,
  DrawerFooter,
  DrawerHeader,
} from '@/components/base/drawer/drawer';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import type { FinancialAccount } from '../types';
import { formatCurrency, useAdjustAccountBalance } from '../hooks/useFinance';
import { getAccountVisualMeta } from '../utils/financeCustomMeta';

// ── Icon Registry ─────────────────────────────────────────────────
export const ACCOUNT_ICONS: Record<string, React.ComponentType<{ className?: string }>> = {
  Wallet,
  Building2,
  Smartphone,
  Globe,
  Landmark,
  Coins,
  CreditCard,
  Banknote,
  ShieldCheck,
};

export function renderAccountIcon(iconName?: string, className = 'w-5 h-5') {
  const IconComponent = (iconName && ACCOUNT_ICONS[iconName]) || Wallet;
  return <IconComponent className={className} />;
}

// ── Human-readable Type Labels ────────────────────────────────────
export const ACCOUNT_TYPE_LABELS: Record<string, string> = {
  bank: 'Bank Account',
  mobile_wallet: 'Mobile Wallet',
  online_wallet: 'Online Wallet',
  cash: 'Cash',
  credit_card: 'Credit Card',
  crypto: 'Crypto',
  investment: 'Investment',
  custom: 'Custom',
};

const PEEK_HEIGHT = 42;
const FRONT_CARD_HEIGHT = 156;
const MAX_VISIBLE_DECK = 5;

function parseHexRgb(hex?: string): { r: number; g: number; b: number } {
  const clean = (hex || '').replace('#', '').trim();
  if (/^[0-9a-fA-F]{6}$/.test(clean)) {
    return {
      r: parseInt(clean.slice(0, 2), 16),
      g: parseInt(clean.slice(2, 4), 16),
      b: parseInt(clean.slice(4, 6), 16),
    };
  }
  if (/^[0-9a-fA-F]{3}$/.test(clean)) {
    return {
      r: parseInt(clean[0] + clean[0], 16),
      g: parseInt(clean[1] + clean[1], 16),
      b: parseInt(clean[2] + clean[2], 16),
    };
  }
  return { r: 109, g: 40, b: 217 };
}

function getCardGradient(hex?: string): string {
  const { r, g, b } = parseHexRgb(hex);

  const brightness = 0.299 * r + 0.587 * g + 0.114 * b;
  const maxAllowedBrightness = 135;
  const scale = brightness > maxAllowedBrightness ? maxAllowedBrightness / brightness : 1;

  const br = Math.max(18, Math.round(r * scale));
  const bg = Math.max(18, Math.round(g * scale));
  const bb = Math.max(24, Math.round(b * scale));

  const dr = Math.max(10, Math.round(br * 0.6));
  const dg = Math.max(10, Math.round(bg * 0.6));
  const db = Math.max(16, Math.round(bb * 0.6));

  return `linear-gradient(135deg, rgb(${br}, ${bg}, ${bb}), rgb(${dr}, ${dg}, ${db}))`;
}

export interface AccountsCarouselProps {
  accounts: FinancialAccount[];
  selectedAccountId: string | null;
  onSelectAccount: (accountId: string | null) => void;
  onAddNewAccount: () => void;
  onEditAccount: (account: FinancialAccount) => void;
  onTransfer: (sourceAccount?: FinancialAccount) => void;
  onAddFunds?: (account: FinancialAccount) => void;
  isLoading?: boolean;
  hideBalances?: boolean;
}

export const AccountsCarousel: React.FC<AccountsCarouselProps> = ({
  accounts,
  selectedAccountId,
  onSelectAccount: _onSelectAccount,
  onAddNewAccount,
  onEditAccount,
  onTransfer,
  onAddFunds,
  isLoading = false,
  hideBalances = false,
}) => {
  const activeAccounts = useMemo(
    () => accounts.filter((a) => a.isActive !== 0),
    [accounts]
  );

  const [frontAccountId, setFrontAccountId] = useState<string | null>(
    () => selectedAccountId ?? activeAccounts[0]?.id ?? null
  );
  const [showAllAccounts, setShowAllAccounts] = useState(false);
  const [detailAccount, setDetailAccount] = useState<FinancialAccount | null>(null);
  const [, setMetaVersion] = useState(0);

  // Quick Add Funds Modal State
  const [quickFundsAccount, setQuickFundsAccount] = useState<FinancialAccount | null>(null);
  const [fundsAmount, setFundsAmount] = useState<string>('');
  const [fundsReason, setFundsReason] = useState<string>('Quick deposit');
  const [isSubmittingFunds, setIsSubmittingFunds] = useState<boolean>(false);
  const [fundsError, setFundsError] = useState<string | null>(null);

  const adjustMutation = useAdjustAccountBalance();

  useEffect(() => {
    const onMetaUpdated = () => setMetaVersion((v) => v + 1);
    window.addEventListener('lifesolver-finance-meta-updated', onMetaUpdated);
    return () => window.removeEventListener('lifesolver-finance-meta-updated', onMetaUpdated);
  }, []);

  useEffect(() => {
    if (selectedAccountId && activeAccounts.some((a) => a.id === selectedAccountId)) {
      setFrontAccountId(selectedAccountId);
    }
  }, [selectedAccountId, activeAccounts]);

  const resolvedFrontId = useMemo(() => {
    if (activeAccounts.length === 0) return null;
    if (frontAccountId && activeAccounts.some((a) => a.id === frontAccountId)) {
      return frontAccountId;
    }
    return activeAccounts[0].id;
  }, [activeAccounts, frontAccountId]);

  const deckAccounts = useMemo(() => {
    if (activeAccounts.length === 0 || !resolvedFrontId) return [];

    const frontAcc =
      activeAccounts.find((a) => a.id === resolvedFrontId) ?? activeAccounts[0];
    const backAccounts = activeAccounts.filter((a) => a.id !== frontAcc.id);
    const visibleBack = showAllAccounts
      ? backAccounts
      : backAccounts.slice(0, MAX_VISIBLE_DECK - 1);

    return [...visibleBack, frontAcc];
  }, [activeAccounts, resolvedFrontId, showAllAccounts]);

  const stackHeight =
    deckAccounts.length > 0
      ? (deckAccounts.length - 1) * PEEK_HEIGHT + FRONT_CARD_HEIGHT
      : FRONT_CARD_HEIGHT;

  const hiddenCount = Math.max(0, activeAccounts.length - MAX_VISIBLE_DECK);

  const handleCycleFront = () => {
    if (activeAccounts.length <= 1) return;
    const currentIdx = activeAccounts.findIndex((a) => a.id === resolvedFrontId);
    const nextIdx = (currentIdx + 1) % activeAccounts.length;
    setFrontAccountId(activeAccounts[nextIdx].id);
  };

  const handleOpenAddFunds = (account: FinancialAccount) => {
    if (onAddFunds) {
      onAddFunds(account);
    } else {
      setQuickFundsAccount(account);
      setFundsAmount('');
      setFundsReason('Top-up funds');
      setFundsError(null);
    }
  };

  const handleQuickFundsSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!quickFundsAccount) return;

    const amountNum = parseFloat(fundsAmount);
    if (isNaN(amountNum) || amountNum <= 0) {
      setFundsError('Please enter an amount greater than zero');
      return;
    }

    try {
      setIsSubmittingFunds(true);
      setFundsError(null);
      const newTotal = (quickFundsAccount.currentBalance || 0) + amountNum;
      await adjustMutation.mutateAsync({
        accountId: quickFundsAccount.id,
        newBalance: newTotal,
        reason: fundsReason.trim() || 'Quick funds deposit',
        logTransaction: true,
      });
      setQuickFundsAccount(null);
      setFundsAmount('');
    } catch (err: unknown) {
      const errorMsg = err instanceof Error ? err.message : 'Failed to adjust balance';
      setFundsError(errorMsg);
    } finally {
      setIsSubmittingFunds(false);
    }
  };

  const renderCardAvatar = (account: FinancialAccount, sizeClass = 'size-4') => {
    const meta = getAccountVisualMeta(account.id);
    if (meta.customIconDataUrl) {
      return (
        <img
          src={meta.customIconDataUrl}
          alt={account.name}
          className="size-full object-cover rounded-[inherit]"
        />
      );
    }
    return renderAccountIcon(account.icon, sizeClass);
  };

  const detailMeta = detailAccount ? getAccountVisualMeta(detailAccount.id) : {};

  return (
    <div className="space-y-3 font-sans select-none">
      {/* ── Header Row ── */}
      <div className="flex items-center justify-between px-1">
        <h2 className="text-sm font-semibold text-text-primary tracking-tight">
          My accounts ({activeAccounts.length})
        </h2>

        <button
          type="button"
          onClick={onAddNewAccount}
          className="inline-flex items-center gap-1.5 min-h-8.5 px-3 py-1.5 rounded-full text-xs font-semibold bg-background-primary-default hover:bg-background-secondary-default text-text-primary border border-separator-border shadow-card transition-colors cursor-pointer"
        >
          <Plus className="w-3.5 h-3.5 stroke-[2.5]" />
          <span>Add</span>
        </button>
      </div>

      {/* ── Stacked Vertical Card Deck ── */}
      <div className="rounded-3xl p-2.5 bg-background-primary-default border border-separator-border">
        {isLoading && activeAccounts.length === 0 ? (
          <div
            className="w-full rounded-2xl bg-background-secondary-default animate-pulse"
            style={{ height: FRONT_CARD_HEIGHT }}
          />
        ) : activeAccounts.length === 0 ? (
          <div
            className="w-full rounded-2xl border border-dashed border-separator-border bg-background-secondary-default/50 flex flex-col items-center justify-center text-center p-6"
            style={{ minHeight: FRONT_CARD_HEIGHT }}
          >
            <p className="text-sm font-semibold text-text-primary">No active accounts yet</p>
            <p className="text-xs text-text-secondary mt-1">
              Add your bank, mobile wallet, or cash vault to get started.
            </p>
            <button
              type="button"
              onClick={onAddNewAccount}
              className="mt-3 inline-flex items-center gap-1.5 min-h-9 px-3.5 py-1.5 rounded-full text-xs font-semibold bg-cyan-500 hover:bg-cyan-400 text-zinc-950 transition-colors cursor-pointer"
            >
              <Plus className="w-3.5 h-3.5 stroke-[2.5]" />
              <span>Add Account</span>
            </button>
          </div>
        ) : (
          <div
            className="relative w-full overflow-hidden rounded-2xl"
            style={{ height: stackHeight }}
          >
            {deckAccounts.map((account, index) => {
              const isFront = index === deckAccounts.length - 1;
              const typeLabel = ACCOUNT_TYPE_LABELS[account.type] || account.type;
              const formattedBalance = hideBalances
                ? '••••••'
                : formatCurrency(account.currentBalance, account.currency);
              const visualMeta = getAccountVisualMeta(account.id);

              const cardBackground = visualMeta.customCardImageDataUrl
                ? `linear-gradient(135deg, rgba(10,12,20,0.58), rgba(10,12,20,0.38)), url(${visualMeta.customCardImageDataUrl})`
                : getCardGradient(account.color);

              return (
                <div
                  key={account.id}
                  onClick={() => {
                    if (!isFront) {
                      setFrontAccountId(account.id);
                    } else {
                      setDetailAccount(account);
                    }
                  }}
                  role="button"
                  tabIndex={0}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter' || e.key === ' ') {
                      e.preventDefault();
                      if (!isFront) setFrontAccountId(account.id);
                      else setDetailAccount(account);
                    }
                  }}
                  aria-label={
                    isFront
                      ? `Open details for ${account.name}`
                      : `Bring ${account.name} to front`
                  }
                  className={`hisab-card absolute inset-x-0 rounded-2xl overflow-hidden text-text-white border border-white/20 transition-[top,transform,box-shadow] duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] cursor-pointer ${
                    isFront
                      ? 'p-4 flex flex-col justify-between'
                      : 'hover:-translate-y-0.5'
                  }`}
                  style={{
                    top: index * PEEK_HEIGHT,
                    height: FRONT_CARD_HEIGHT,
                    zIndex: index + 1,
                    color: '#ffffff',
                    backgroundImage: cardBackground,
                    backgroundSize: 'cover',
                    backgroundPosition: 'center',
                    boxShadow: isFront
                      ? '0 10px 24px -8px rgba(0, 0, 0, 0.35), inset 0 1px 0 rgba(255, 255, 255, 0.22)'
                      : '0 4px 12px -4px rgba(0, 0, 0, 0.22), inset 0 1px 0 rgba(255, 255, 255, 0.2)',
                  }}
                >
                  {!visualMeta.customCardImageDataUrl && (
                    <div
                      aria-hidden="true"
                      className="absolute -bottom-4 -right-3 text-text-white opacity-10 pointer-events-none select-none"
                      style={{ color: '#ffffff' }}
                    >
                      {renderAccountIcon(account.icon, 'w-28 h-28 stroke-[1.3]')}
                    </div>
                  )}

                  {!isFront ? (
                    <div className="relative z-10 h-10.5 px-4 flex items-center justify-between gap-3">
                      <div className="flex items-center gap-2 min-w-0">
                        <span
                          className="size-5 rounded-md overflow-hidden flex items-center justify-center text-text-white shrink-0"
                          style={{ color: '#ffffff' }}
                        >
                          {renderCardAvatar(account, 'w-4 h-4 stroke-[2.1]')}
                        </span>
                        <span
                          className="text-xs font-semibold text-text-white truncate"
                          style={{ color: '#ffffff' }}
                        >
                          {account.name}
                        </span>
                      </div>

                      <span
                        className="text-xs font-bold font-mono tabular-nums text-text-white shrink-0"
                        style={{ color: '#ffffff' }}
                      >
                        {formattedBalance}
                      </span>
                    </div>
                  ) : (
                    <>
                      <div className="relative z-10 flex items-center justify-between gap-2">
                        <div className="flex items-center gap-2.5 min-w-0">
                          <div
                            className="w-9 h-9 rounded-xl bg-white/20 border border-white/25 flex items-center justify-center text-text-white shrink-0 overflow-hidden"
                            style={{ color: '#ffffff' }}
                          >
                            {renderCardAvatar(account, 'w-4 h-4 stroke-[2.2]')}
                          </div>

                          <div className="min-w-0">
                            <h4
                              className="text-sm font-bold text-text-white tracking-tight truncate leading-tight"
                              style={{ color: '#ffffff' }}
                            >
                              {account.name}
                            </h4>
                            <span
                              className="text-[11px] font-medium text-text-white/85 block truncate"
                              style={{ color: 'rgba(255, 255, 255, 0.85)' }}
                            >
                              {typeLabel} · Tap card for details
                            </span>
                          </div>
                        </div>

                        {activeAccounts.length > 1 && (
                          <button
                            type="button"
                            onClick={(e) => {
                              e.stopPropagation();
                              handleCycleFront();
                            }}
                            title="Cycle accounts"
                            aria-label="Cycle accounts"
                            className="min-h-8 min-w-8 px-2 rounded-full bg-white/20 hover:bg-white/30 border border-white/25 text-text-white flex items-center justify-center transition-colors cursor-pointer shrink-0"
                            style={{ color: '#ffffff' }}
                          >
                            <ChevronsUpDown className="w-3.5 h-3.5 stroke-[2.2]" />
                          </button>
                        )}
                      </div>

                      <div className="relative z-10 flex flex-wrap items-end justify-between gap-2">
                        <div
                          className="text-xl sm:text-2xl font-extrabold font-mono tabular-nums text-text-white tracking-tight leading-none"
                          style={{ color: '#ffffff' }}
                        >
                          {formattedBalance}
                        </div>

                        <div
                          className="flex items-center gap-1.5 shrink-0"
                          onClick={(e) => e.stopPropagation()}
                        >
                          <button
                            type="button"
                            onClick={() => handleOpenAddFunds(account)}
                            title="Add funds to this account"
                            className="min-h-9 px-2.5 py-1 rounded-full text-[11px] font-semibold bg-white/20 hover:bg-white/30 border border-white/25 text-text-white inline-flex items-center gap-1 transition-colors cursor-pointer"
                            style={{ color: '#ffffff' }}
                          >
                            <Plus className="w-3 h-3 stroke-[2.5]" />
                            <span>Funds</span>
                          </button>

                          <button
                            type="button"
                            onClick={() => onTransfer(account)}
                            title="Transfer from this account"
                            className="min-h-9 px-2.5 py-1 rounded-full text-[11px] font-semibold bg-white/20 hover:bg-white/30 border border-white/25 text-text-white inline-flex items-center gap-1 transition-colors cursor-pointer"
                            style={{ color: '#ffffff' }}
                          >
                            <ArrowRightLeft className="w-3 h-3 stroke-[2.2]" />
                            <span>Transfer</span>
                          </button>

                          <button
                            type="button"
                            onClick={() => onEditAccount(account)}
                            title="Edit account"
                            aria-label={`Edit ${account.name}`}
                            className="min-h-9 min-w-9 px-2.5 py-1 rounded-full text-[11px] font-semibold bg-white/20 hover:bg-white/30 border border-white/25 text-text-white inline-flex items-center justify-center gap-1 transition-colors cursor-pointer"
                            style={{ color: '#ffffff' }}
                          >
                            <Pencil className="w-3 h-3 stroke-[2.2]" />
                            <span className="hidden sm:inline">Edit</span>
                          </button>
                        </div>
                      </div>
                    </>
                  )}
                </div>
              );
            })}
          </div>
        )}

        {hiddenCount > 0 && (
          <div className="mt-2.5 flex justify-center">
            <button
              type="button"
              onClick={() => setShowAllAccounts((prev) => !prev)}
              className="min-h-8 px-3 py-1 rounded-full text-xs font-semibold text-text-secondary hover:text-text-primary bg-background-secondary-default hover:bg-background-secondary-hover border border-separator-border transition-colors cursor-pointer"
            >
              {showAllAccounts ? 'Show fewer' : `+${hiddenCount} more`}
            </button>
          </div>
        )}
      </div>

      {/* ── Account Card Details Sheet (Opened by tapping front card) ── */}
      <Drawer
        placement="bottom"
        isOpen={Boolean(detailAccount)}
        onOpenChange={(open) => {
          if (!open) setDetailAccount(null);
        }}
      >
        {({ close }) =>
          detailAccount ? (
            <>
              <DrawerHeader
                title={detailAccount.name}
                description={`${ACCOUNT_TYPE_LABELS[detailAccount.type] || detailAccount.type} · ${detailAccount.currency}`}
              />
              <DrawerBody>
                <div className="space-y-4 py-1">
                  {/* Visual Card Preview */}
                  <div
                    className="hisab-card relative overflow-hidden rounded-3xl p-5 text-white border border-white/20 shadow-md"
                    style={{
                      color: '#ffffff',
                      backgroundImage: detailMeta.customCardImageDataUrl
                        ? `linear-gradient(135deg, rgba(10,12,20,0.6), rgba(10,12,20,0.4)), url(${detailMeta.customCardImageDataUrl})`
                        : getCardGradient(detailAccount.color),
                      backgroundSize: 'cover',
                      backgroundPosition: 'center',
                    }}
                  >
                    <div className="flex items-center justify-between gap-3">
                      <div className="flex items-center gap-3">
                        <div className="size-10 rounded-xl bg-white/20 border border-white/25 flex items-center justify-center overflow-hidden">
                          {renderCardAvatar(detailAccount, 'size-5 text-white')}
                        </div>
                        <div>
                          <div className="text-body-semibold text-white">{detailAccount.name}</div>
                          <div className="text-[11px] text-white/80">
                            {detailAccount.subtype
                              ? detailAccount.subtype.toUpperCase()
                              : ACCOUNT_TYPE_LABELS[detailAccount.type] || detailAccount.type}
                          </div>
                        </div>
                      </div>
                      <span className="rounded-full bg-white/20 px-2.5 py-0.5 font-mono text-[11px] font-bold text-white">
                        {detailAccount.currency}
                      </span>
                    </div>

                    <div className="mt-5">
                      <div className="text-[11px] uppercase tracking-wider text-white/75">
                        Available Balance
                      </div>
                      <div className="mt-0.5 font-mono text-2xl font-extrabold text-white tabular-nums">
                        <FlipCounter
                          value={
                            hideBalances
                              ? '••••••'
                              : formatCurrency(detailAccount.currentBalance, detailAccount.currency)
                          }
                        />
                      </div>
                    </div>
                  </div>

                  {/* Account Specifications */}
                  <div className="rounded-2xl border border-separator-border bg-background-secondary-default divide-y divide-separator-border text-caption-1-medium">
                    <div className="flex items-center justify-between px-4 py-2.5">
                      <span className="text-text-secondary">Initial Balance</span>
                      <span className="font-mono text-text-primary tabular-nums">
                        {formatCurrency(detailAccount.initialBalance ?? 0, detailAccount.currency)}
                      </span>
                    </div>
                    {detailAccount.creditLimit ? (
                      <div className="flex items-center justify-between px-4 py-2.5">
                        <span className="text-text-secondary">Credit Limit</span>
                        <span className="font-mono text-text-primary tabular-nums">
                          {formatCurrency(detailAccount.creditLimit, detailAccount.currency)}
                        </span>
                      </div>
                    ) : null}
                    <div className="flex items-center justify-between px-4 py-2.5">
                      <span className="text-text-secondary">Net Worth Inclusion</span>
                      <span className="text-text-primary">
                        {detailAccount.excludeFromNetWorth ? 'Excluded' : 'Included'}
                      </span>
                    </div>
                    <div className="flex items-center justify-between px-4 py-2.5">
                      <span className="text-text-secondary">Card Design</span>
                      <span className="inline-flex items-center gap-1 text-text-primary">
                        <ImageIcon className="size-3.5 text-text-tertiary" aria-hidden />
                        <span>
                          {detailMeta.customCardImageDataUrl ? 'Custom Image' : 'Gradient Tone'}
                        </span>
                      </span>
                    </div>
                  </div>
                </div>
              </DrawerBody>
              <DrawerFooter>
                <Button
                  variant="secondary"
                  onClick={() => {
                    const target = detailAccount;
                    close();
                    handleOpenAddFunds(target);
                  }}
                >
                  + Funds
                </Button>
                <Button
                  variant="secondary"
                  onClick={() => {
                    const target = detailAccount;
                    close();
                    onTransfer(target);
                  }}
                >
                  Transfer
                </Button>
                <Button
                  variant="primary"
                  onClick={() => {
                    const target = detailAccount;
                    close();
                    onEditAccount(target);
                  }}
                  className="text-text-white"
                >
                  Customize / Edit
                </Button>
              </DrawerFooter>
            </>
          ) : null
        }
      </Drawer>

      {/* ── Quick Add Funds Inline Modal ── */}
      {quickFundsAccount && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
          <div
            className="fixed inset-0 bg-black/50"
            onClick={() => setQuickFundsAccount(null)}
          />

          <div
            className="relative w-full max-w-sm bg-background-full border border-separator-border rounded-3xl p-6 shadow-2xl z-10"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between pb-3 border-b border-separator-border">
              <div className="flex items-center space-x-2.5">
                <div
                  className="w-9 h-9 rounded-xl flex items-center justify-center text-text-white overflow-hidden"
                  style={{
                    backgroundColor: quickFundsAccount.color || '#8b5cf6',
                    color: '#ffffff',
                  }}
                >
                  {renderCardAvatar(quickFundsAccount, 'w-4 h-4')}
                </div>
                <div>
                  <h3 className="text-sm font-bold text-text-primary">Add Funds</h3>
                  <p className="text-[11px] text-text-secondary truncate max-w-45">
                    {quickFundsAccount.name}
                  </p>
                </div>
              </div>

              <button
                type="button"
                onClick={() => setQuickFundsAccount(null)}
                className="min-h-11 min-w-11 rounded-full flex items-center justify-center text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            <form onSubmit={handleQuickFundsSubmit} className="mt-4 space-y-4">
              {fundsError && (
                <div className="p-3 rounded-xl bg-rose-500/10 border border-rose-500/20 text-rose-600 dark:text-rose-400 text-xs flex items-center space-x-2">
                  <AlertCircle className="w-4 h-4 shrink-0" />
                  <span>{fundsError}</span>
                </div>
              )}

              <div>
                <label className="block text-caption-1-semibold text-text-primary mb-1.5">
                  Amount to Deposit ({quickFundsAccount.currency})
                </label>
                <input
                  type="number"
                  step="any"
                  autoFocus
                  required
                  value={fundsAmount}
                  onChange={(e) => setFundsAmount(e.target.value)}
                  placeholder="e.g. 500"
                  className="w-full text-lg font-bold font-mono px-4 py-3 rounded-2xl bg-background-secondary-default border border-separator-border text-text-primary focus:outline-none focus:ring-2 focus:ring-border-focus-ring"
                />
              </div>

              <div>
                <label className="block text-caption-1-semibold text-text-primary mb-1.5">
                  Reason / Note
                </label>
                <input
                  type="text"
                  value={fundsReason}
                  onChange={(e) => setFundsReason(e.target.value)}
                  placeholder="e.g. Bank deposit, Salary split"
                  className="w-full text-xs px-4 py-2.5 rounded-xl bg-background-secondary-default border border-separator-border text-text-primary focus:outline-none focus:ring-2 focus:ring-border-focus-ring"
                />
              </div>

              {parseFloat(fundsAmount) > 0 && (
                <div className="p-3 rounded-2xl bg-emerald-500/10 border border-emerald-500/20 text-xs">
                  <div className="text-[11px] text-emerald-700 dark:text-emerald-300 font-medium">
                    Updated Balance Preview:
                  </div>
                  <div className="font-bold font-mono tabular-nums text-emerald-800 dark:text-emerald-200 mt-0.5">
                    {formatCurrency(
                      quickFundsAccount.currentBalance + (parseFloat(fundsAmount) || 0),
                      quickFundsAccount.currency
                    )}
                  </div>
                </div>
              )}

              <div className="flex items-center justify-end space-x-2 pt-2">
                <Button variant="secondary" onClick={() => setQuickFundsAccount(null)}>
                  Cancel
                </Button>
                <Button
                  type="submit"
                  variant="primary"
                  leadingIcon={Check}
                  disabled={isSubmittingFunds}
                  className="text-text-white"
                >
                  {isSubmittingFunds ? 'Depositing...' : 'Confirm Deposit'}
                </Button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};
