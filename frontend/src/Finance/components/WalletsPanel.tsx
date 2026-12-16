import React, { useMemo } from 'react';
import {
  ArrowRightLeft,
  CreditCard,
  Palette,
  Pencil,
  Plus,
  Trash2,
  Wallet,
} from 'lucide-react';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import type { FinancialAccount } from '../types';
import { formatCurrency, useDeleteAccount } from '../hooks/useFinance';
import { ACCOUNT_TYPE_LABELS, renderAccountIcon } from './AccountsCarousel';
import { getAccountVisualMeta } from '../utils/financeCustomMeta';

export interface WalletsPanelProps {
  accounts: FinancialAccount[];
  isLoading: boolean;
  currency: string;
  onAddNewWallet: () => void;
  onEditWallet: (account: FinancialAccount, section?: 'details' | 'style') => void;
  onTransfer: (sourceAccount?: FinancialAccount) => void;
}

function parseHexRgb(hex?: string): { r: number; g: number; b: number } {
  const clean = (hex || '').replace('#', '').trim();
  if (/^[0-9a-fA-F]{6}$/.test(clean)) {
    return {
      r: parseInt(clean.slice(0, 2), 16),
      g: parseInt(clean.slice(2, 4), 16),
      b: parseInt(clean.slice(4, 6), 16),
    };
  }
  return { r: 109, g: 40, b: 217 };
}

function getCardGradient(hex?: string): string {
  const { r, g, b } = parseHexRgb(hex);
  const brightness = 0.299 * r + 0.587 * g + 0.114 * b;
  const scale = brightness > 135 ? 135 / brightness : 1;
  const br = Math.max(18, Math.round(r * scale));
  const bg = Math.max(18, Math.round(g * scale));
  const bb = Math.max(24, Math.round(b * scale));
  return `linear-gradient(135deg, rgb(${br}, ${bg}, ${bb}), rgb(${Math.max(10, Math.round(br * 0.58))}, ${Math.max(10, Math.round(bg * 0.58))}, ${Math.max(16, Math.round(bb * 0.58))}))`;
}

export const WalletsPanel: React.FC<WalletsPanelProps> = ({
  accounts,
  isLoading,
  currency,
  onAddNewWallet,
  onEditWallet,
  onTransfer,
}) => {
  const deleteAccountMutation = useDeleteAccount();

  const activeWallets = useMemo(
    () => accounts.filter((a) => a.isActive !== 0),
    [accounts],
  );

  const creditCards = useMemo(
    () => activeWallets.filter((a) => a.type === 'credit_card'),
    [activeWallets],
  );

  const totalCreditLimit = useMemo(
    () => creditCards.reduce((sum, c) => sum + Number(c.creditLimit || 0), 0),
    [creditCards],
  );

  const handleDelete = async (acc: FinancialAccount) => {
    if (
      window.confirm(
        `Delete wallet "${acc.name}"? Existing ledger transactions remain intact.`,
      )
    ) {
      await deleteAccountMutation.mutateAsync(acc.id);
    }
  };

  return (
    <div className="space-y-4">
      {/* ── Glass Summary Strip ── */}
      <SpotlightCard
        spotlightColor="rgba(14, 165, 233, 0.14)"
        className="finance-glass-card rounded-3xl border bg-linear-to-br from-sky-500/[0.04] via-transparent to-indigo-500/[0.04] overflow-hidden"
      >
        <div className="grid grid-cols-3 divide-x divide-separator-border">
          <div className="min-w-0 px-3 py-3 sm:px-4">
            <div className="flex items-center gap-1 text-[11px] font-medium text-text-secondary">
              <Wallet className="size-3 text-sky-500 shrink-0" aria-hidden />
              <span className="truncate">Wallets</span>
            </div>
            <div className="mt-1 font-mono text-body-semibold sm:text-title-3-semibold text-text-primary tabular-nums truncate">
              <FlipCounter value={String(activeWallets.length)} />
            </div>
          </div>

          <div className="min-w-0 px-3 py-3 sm:px-4">
            <div className="flex items-center gap-1 text-[11px] font-medium text-text-secondary">
              <CreditCard className="size-3 text-indigo-500 shrink-0" aria-hidden />
              <span className="truncate">Credit Cards</span>
            </div>
            <div className="mt-1 font-mono text-body-semibold sm:text-title-3-semibold text-text-primary tabular-nums truncate">
              {creditCards.length}
            </div>
          </div>

          <div className="min-w-0 px-3 py-3 sm:px-4">
            <div className="flex items-center gap-1 text-[11px] font-medium text-text-secondary">
              <Palette className="size-3 text-fuchsia-500 shrink-0" aria-hidden />
              <span className="truncate">Credit Limit</span>
            </div>
            <div className="mt-1 font-mono text-body-semibold sm:text-title-3-semibold text-text-primary tabular-nums truncate">
              {formatCurrency(totalCreditLimit, currency)}
            </div>
          </div>
        </div>
      </SpotlightCard>

      {/* ── Wallets & Credit Cards Grid ── */}
      {isLoading && activeWallets.length === 0 ? (
        <div className="rounded-3xl border border-black/10 dark:border-white/12 bg-background-primary-default p-10 text-center shadow-card">
          <p className="text-body-2-regular text-text-secondary">Loading wallets...</p>
        </div>
      ) : activeWallets.length === 0 ? (
        <div className="rounded-3xl border border-black/10 dark:border-white/12 bg-background-primary-default p-10 text-center shadow-card space-y-2.5">
          <CreditCard className="size-7 text-text-tertiary mx-auto" />
          <div className="text-body-semibold text-text-primary">No wallets yet</div>
          <p className="text-caption-1-regular text-text-secondary">
            Add a credit card, bank account, cash wallet, or mobile wallet.
          </p>
          <button
            type="button"
            onClick={onAddNewWallet}
            className="inline-flex h-9 items-center gap-1.5 rounded-full bg-button-primary px-4 text-xs font-semibold text-text-white cursor-pointer"
          >
            <Plus className="size-3.5" aria-hidden />
            <span>Add Wallet</span>
          </button>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {activeWallets.map((acc) => {
            const meta = getAccountVisualMeta(acc.id);
            const cardBg = meta.customCardImageDataUrl
              ? `linear-gradient(135deg, rgba(10,12,20,0.58), rgba(10,12,20,0.38)), url(${meta.customCardImageDataUrl})`
              : getCardGradient(acc.color);
            const typeLabel = ACCOUNT_TYPE_LABELS[acc.type] || acc.type;
            const creditLimit = Number(acc.creditLimit || 0);
            const creditUsed =
              acc.type === 'credit_card' && acc.currentBalance < 0
                ? Math.abs(acc.currentBalance)
                : 0;
            const utilization =
              creditLimit > 0
                ? Math.min(100, Math.round((creditUsed / creditLimit) * 100))
                : 0;

            return (
              <article
                key={acc.id}
                className="td-card-interactive finance-glass-card rounded-3xl border p-3.5 space-y-3"
              >
                <div
                  className="hisab-card relative overflow-hidden rounded-2xl p-4 text-white border border-white/20 shadow-md"
                  style={{
                    color: '#ffffff',
                    backgroundImage: cardBg,
                    backgroundSize: 'cover',
                    backgroundPosition: 'center',
                  }}
                >
                  <div className="flex items-start justify-between gap-2">
                    <div className="flex items-center gap-2.5 min-w-0">
                      <div className="size-9 rounded-xl bg-white/20 border border-white/25 flex items-center justify-center overflow-hidden shrink-0">
                        {meta.customIconDataUrl ? (
                          <img
                            src={meta.customIconDataUrl}
                            alt=""
                            className="size-full object-cover"
                          />
                        ) : (
                          renderAccountIcon(acc.icon, 'size-4 text-white')
                        )}
                      </div>
                      <div className="min-w-0">
                        <h3 className="truncate text-sm font-bold text-white">
                          {acc.name}
                        </h3>
                        <div className="text-[11px] text-white/80">
                          {typeLabel} · {acc.currency}
                        </div>
                      </div>
                    </div>

                    <div className="flex items-center gap-1 shrink-0">
                      <button
                        type="button"
                        onClick={() => onEditWallet(acc, 'style')}
                        title="Customize card design"
                        aria-label={`Customize ${acc.name} card design`}
                        className="size-7 rounded-full bg-white/18 hover:bg-white/30 flex items-center justify-center text-white cursor-pointer"
                      >
                        <Palette className="size-3.5" aria-hidden />
                      </button>
                      <button
                        type="button"
                        onClick={() => onEditWallet(acc, 'details')}
                        title={`Edit ${acc.name}`}
                        aria-label={`Edit ${acc.name}`}
                        className="size-7 rounded-full bg-white/18 hover:bg-white/30 flex items-center justify-center text-white cursor-pointer"
                      >
                        <Pencil className="size-3.5" aria-hidden />
                      </button>
                    </div>
                  </div>

                  <div className="mt-5 flex items-end justify-between gap-2">
                    <div className="font-mono text-xl font-extrabold text-white tabular-nums">
                      {formatCurrency(acc.currentBalance, acc.currency)}
                    </div>
                    {creditLimit > 0 && (
                      <span className="rounded-full bg-white/20 px-2 py-0.5 font-mono text-[10px] font-semibold text-white">
                        Limit {formatCurrency(creditLimit, acc.currency)}
                      </span>
                    )}
                  </div>
                </div>

                {creditLimit > 0 && (
                  <div className="px-1 space-y-1">
                    <div className="flex justify-between text-[11px] text-text-secondary font-mono tabular-nums">
                      <span>Credit utilization</span>
                      <span>{utilization}%</span>
                    </div>
                    <div className="h-1.5 w-full rounded-full bg-background-tertiary-default overflow-hidden">
                      <div
                        className="h-full rounded-full bg-indigo-500"
                        style={{ width: `${utilization}%` }}
                      />
                    </div>
                  </div>
                )}

                <div className="flex items-center justify-between gap-2 px-0.5">
                  <div className="flex items-center gap-1.5">
                    <button
                      type="button"
                      onClick={() => onTransfer(acc)}
                      className="td-pressable h-8 px-3 rounded-xl border border-border-button-default bg-background-secondary-default hover:bg-background-secondary-hover text-caption-1-semibold text-text-primary inline-flex items-center gap-1.5 cursor-pointer"
                    >
                      <ArrowRightLeft className="size-3.5" aria-hidden />
                      <span>Transfer</span>
                    </button>
                    <button
                      type="button"
                      onClick={() => onEditWallet(acc, 'details')}
                      className="td-pressable h-8 px-3 rounded-xl border border-border-button-default bg-background-secondary-default hover:bg-background-secondary-hover text-caption-1-semibold text-text-primary inline-flex items-center gap-1.5 cursor-pointer"
                    >
                      <Pencil className="size-3.5" aria-hidden />
                      <span>Edit</span>
                    </button>
                  </div>

                  <button
                    type="button"
                    onClick={() => handleDelete(acc)}
                    disabled={deleteAccountMutation.isPending}
                    aria-label={`Delete ${acc.name}`}
                    title={`Delete ${acc.name}`}
                    className="size-8 rounded-xl flex items-center justify-center text-text-tertiary hover:bg-rose-500/10 hover:text-rose-600 dark:hover:text-rose-400 transition-colors cursor-pointer disabled:opacity-50"
                  >
                    <Trash2 className="size-3.5" aria-hidden />
                  </button>
                </div>
              </article>
            );
          })}
        </div>
      )}
    </div>
  );
};
