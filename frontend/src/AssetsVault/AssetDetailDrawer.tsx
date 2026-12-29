import React, { useEffect, useState } from 'react';
import {
  X,
  Edit3,
  QrCode,
  FileDown,
  ArrowUpRight,
  ArrowDownLeft,
  ShieldAlert,
  ShieldCheck,
  CalendarPlus,
  ExternalLink,
  Lock,
  FileText,
  Wrench,
  MapPin,
  Package,
  Printer,
  RefreshCw,
  CheckCircle2,
  AlertTriangle,
  Download,
  User,
  Clock,
  Tag,
} from 'lucide-react';
import { api } from '../_core/api';
import { formatCurrency, getStoredFinanceCurrency } from '../Finance/hooks/finance/financeCurrency';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { formatBytes } from './cryptoVault';
import { buildAssetTagMatrix, buildBarcodeBars } from './qrAndPdf';
import type {
  AssetItem,
  AssetLocation,
  MaintenanceLog,
  RecallCheckResponse,
  RecallMatch,
  VaultDoc,
  WarrantyRecord,
} from './types';

export interface AssetDetailDrawerProps {
  open: boolean;
  item: AssetItem | null;
  location: AssetLocation | null;
  warranties: WarrantyRecord[];
  maintenance: MaintenanceLog[];
  vaultDocs: VaultDoc[];
  kitMembers: AssetItem[];
  onClose: () => void;
  onEdit: (item: AssetItem) => void;
  onCheckout: (item: AssetItem) => void;
  onCheckin: (item: AssetItem) => void;
  onOpenTagModal: (item: AssetItem) => void;
  onProvenancePdf: (item: AssetItem) => void;
  onDownloadVaultDoc: (doc: VaultDoc) => void;
  onNotify: (text: string, kind?: 'ok' | 'err') => void;
  onRefresh: () => void;
}

function money(val: number | null | undefined, _currency?: string): string {
  return formatCurrency(Number(val ?? 0), getStoredFinanceCurrency());
}

function safeHttpUrl(url: string | null | undefined): string | null {
  if (!url) return null;
  const trimmed = url.trim();
  return /^https?:\/\//i.test(trimmed) ? trimmed : null;
}

export const AssetDetailDrawer: React.FC<AssetDetailDrawerProps> = ({
  open,
  item,
  location,
  warranties,
  maintenance,
  vaultDocs,
  kitMembers,
  onClose,
  onEdit,
  onCheckout,
  onCheckin,
  onOpenTagModal,
  onProvenancePdf,
  onDownloadVaultDoc,
  onNotify,
  onRefresh,
}) => {
  const [checkingRecalls, setCheckingRecalls] = useState(false);
  const [recallMatches, setRecallMatches] = useState<RecallMatch[] | null>(null);
  const [recallError, setRecallError] = useState('');
  const [creatingReturnTask, setCreatingReturnTask] = useState(false);
  const [creatingMaintTaskId, setCreatingMaintTaskId] = useState<string | null>(null);
  const [showTagPreview, setShowTagPreview] = useState(false);

  useEffect(() => {
    setRecallMatches(null);
    setRecallError('');
    setShowTagPreview(false);
  }, [item?.id, open]);

  useEffect(() => {
    if (!open) return;
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [open, onClose]);

  if (!open || !item) return null;

  const handleCheckRecalls = async () => {
    setCheckingRecalls(true);
    setRecallError('');
    try {
      const res = await api.post<RecallCheckResponse>('/api/assets/recalls/check', {
        inventoryId: item.id,
        query: [item.brand, item.modelNumber, item.itemName].filter(Boolean).join(' '),
        autoFlag: true,
      });
      const matches = Array.isArray(res.matches) ? res.matches : [];
      setRecallMatches(matches);
      if (res.warning) {
        setRecallError(res.warning);
        onNotify(res.warning, 'err');
      } else if (matches.length > 0) {
        onNotify(`Found ${matches.length} potential CPSC recall notice(s).`, 'err');
      } else {
        onNotify('No active CPSC safety recalls matched this asset.');
      }
      onRefresh();
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'Recall check unavailable.';
      setRecallError(msg);
      onNotify(msg, 'err');
    } finally {
      setCheckingRecalls(false);
    }
  };

  const handleCreateReturnTask = async () => {
    setCreatingReturnTask(true);
    try {
      await api.post(`/api/assets/inventory/${item.id}/create-return-task`, {});
      onNotify('Return deadline reminder added to Planner.');
    } catch (err) {
      onNotify(err instanceof Error ? err.message : 'Failed to create Planner task.', 'err');
    } finally {
      setCreatingReturnTask(false);
    }
  };

  const handleCreateMaintenanceTask = async (log: MaintenanceLog) => {
    setCreatingMaintTaskId(log.id);
    try {
      await api.post(`/api/assets/maintenance/${log.id}/create-task`, {});
      onNotify(`"${log.title}" sent to Planner.`);
    } catch (err) {
      onNotify(err instanceof Error ? err.message : 'Failed to create Planner task.', 'err');
    } finally {
      setCreatingMaintTaskId(null);
    }
  };

  const recallBadgeClass =
    item.recallStatus === 'recalled'
      ? 'bg-rose-500/15 text-rose-700 border-rose-500/30 dark:text-rose-300'
      : item.recallStatus === 'check_needed'
        ? 'bg-amber-500/15 text-amber-700 border-amber-500/30 dark:text-amber-300'
        : item.recallStatus === 'resolved'
          ? 'bg-emerald-500/15 text-emerald-700 border-emerald-500/30 dark:text-emerald-300'
          : 'bg-background-secondary-default text-text-secondary border-separator-border';

  const barcodeCode = item.barcode || item.assetTag || item.id.slice(0, 12);
  const barcodeData = buildBarcodeBars(barcodeCode);
  const depreciationDiff =
    item.cost != null ? Math.max(0, Number(item.cost) - Number(item.estimatedValue)) : null;

  return (
    <div className="fixed inset-0 z-50 flex justify-end">
      {/* Backdrop */}
      <button
        type="button"
        aria-label="Close detail drawer"
        onClick={onClose}
        className="fixed inset-0 bg-black/50 backdrop-blur-[2px] cursor-pointer"
      />

      {/* Slide-over Panel */}
      <aside
        role="dialog"
        aria-modal="true"
        aria-label={`${item.itemName} details`}
        className="td-popover-enter relative z-10 flex h-full w-full max-w-xl flex-col border-s border-border-button-default bg-background-primary-default text-text-primary shadow-sidebar"
      >
        {/* Header */}
        <div className="flex items-start justify-between gap-3 border-b border-separator-border px-5 py-4">
          <div className="min-w-0 space-y-1.5">
            <div className="flex flex-wrap items-center gap-1.5">
              <span className="td-badge-enter rounded-md bg-amber-500/15 px-2 py-0.5 font-mono text-[10px] font-bold text-amber-700 dark:text-amber-300">
                {item.assetTag || 'UNTAGGED'}
              </span>
              {item.isKit && (
                <span className="rounded-md bg-violet-500/15 px-2 py-0.5 text-[10px] font-semibold text-violet-700 dark:text-violet-300">
                  KIT
                </span>
              )}
              {item.isInsured && (
                <span className="inline-flex items-center gap-1 rounded-md bg-emerald-500/15 px-2 py-0.5 text-[10px] font-semibold text-emerald-700 dark:text-emerald-300">
                  <ShieldCheck className="size-3" /> Insured
                </span>
              )}
              {item.isLowStock && (
                <span className="rounded-md bg-rose-500/15 px-2 py-0.5 text-[10px] font-semibold text-rose-700 dark:text-rose-300">
                  Low Stock
                </span>
              )}
              <span
                className={`rounded-md border px-2 py-0.5 text-[10px] font-semibold capitalize ${recallBadgeClass}`}
              >
                Recall: {(item.recallStatus || 'none').replace('_', ' ')}
              </span>
            </div>
            <h2 className="text-lg font-bold tracking-tight text-text-primary leading-snug">
              {item.itemName}
            </h2>
            <p className="text-xs text-text-secondary">
              {[item.brand, item.modelNumber, item.category].filter(Boolean).join(' · ') || 'Uncategorized asset'}
            </p>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close drawer"
            className="td-pressable rounded-lg p-1.5 text-text-tertiary hover:bg-background-secondary-default hover:text-text-primary cursor-pointer"
          >
            <X className="size-4" />
          </button>
        </div>

        {/* Quick Actions Bar */}
        <div className="flex flex-wrap items-center gap-1.5 border-b border-separator-border bg-background-secondary-default/50 px-5 py-2.5">
          <button
            type="button"
            onClick={() => onEdit(item)}
            className="td-pressable inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-primary-default px-2.5 py-1.5 text-[11px] font-semibold text-text-primary hover:bg-background-secondary-hover cursor-pointer"
          >
            <Edit3 className="size-3.5" /> Edit
          </button>
          {item.checkedOutTo ? (
            <button
              type="button"
              onClick={() => onCheckin(item)}
              className="td-pressable inline-flex items-center gap-1.5 rounded-xl border border-emerald-500/30 bg-emerald-500/12 px-2.5 py-1.5 text-[11px] font-semibold text-emerald-700 hover:bg-emerald-500/20 dark:text-emerald-300 cursor-pointer"
            >
              <ArrowDownLeft className="size-3.5" /> Check In
            </button>
          ) : (
            <button
              type="button"
              onClick={() => onCheckout(item)}
              className="td-pressable inline-flex items-center gap-1.5 rounded-xl border border-amber-500/30 bg-amber-500/12 px-2.5 py-1.5 text-[11px] font-semibold text-amber-700 hover:bg-amber-500/20 dark:text-amber-300 cursor-pointer"
            >
              <ArrowUpRight className="size-3.5" /> Check Out
            </button>
          )}
          <button
            type="button"
            onClick={() => setShowTagPreview((v) => !v)}
            className="td-pressable inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-primary-default px-2.5 py-1.5 text-[11px] font-semibold text-text-primary hover:bg-background-secondary-hover cursor-pointer"
          >
            <QrCode className="size-3.5 text-amber-500" /> QR / Barcode
          </button>
          <button
            type="button"
            onClick={() => onProvenancePdf(item)}
            className="td-pressable inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-primary-default px-2.5 py-1.5 text-[11px] font-semibold text-text-primary hover:bg-background-secondary-hover cursor-pointer"
          >
            <FileDown className="size-3.5 text-violet-500" /> Provenance PDF
          </button>
          {item.returnDeadline && (
            <button
              type="button"
              disabled={creatingReturnTask}
              onClick={handleCreateReturnTask}
              className="td-pressable inline-flex items-center gap-1.5 rounded-xl border border-violet-500/30 bg-violet-500/12 px-2.5 py-1.5 text-[11px] font-semibold text-violet-700 hover:bg-violet-500/20 disabled:opacity-50 dark:text-violet-300 cursor-pointer"
            >
              <CalendarPlus className="size-3.5" />
              {creatingReturnTask ? 'Adding...' : 'Return to Planner'}
            </button>
          )}
          {!item.financeEntryId && (item.cost ?? 0) > 0 && (
            <button
              type="button"
              onClick={async () => {
                try {
                  await api.post(`/api/assets/inventory/${item.id}/create-finance-expense`, {});
                  onNotify('Logged purchase expense to Finance ledger.');
                  onRefresh();
                } catch (err) {
                  onNotify(err instanceof Error ? err.message : 'Failed to log to Finance.', 'err');
                }
              }}
              className="td-pressable inline-flex items-center gap-1.5 rounded-xl border border-emerald-500/30 bg-emerald-500/12 px-2.5 py-1.5 text-[11px] font-semibold text-emerald-700 hover:bg-emerald-500/20 dark:text-emerald-300 cursor-pointer"
            >
              <CheckCircle2 className="size-3.5" /> Log to Finance
            </button>
          )}
        </div>

        {/* Scrollable Body */}
        <div className="flex-1 overflow-y-auto px-5 py-4 space-y-5">
          {/* Inline Printable QR & Barcode Preview */}
          {showTagPreview && (
            <AstryxSurface variant="inset" className="td-section-collapse p-4 space-y-3">
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-text-primary">Printable Asset Tag</span>
                <div className="flex items-center gap-1.5">
                  <button
                    type="button"
                    onClick={() => onOpenTagModal(item)}
                    className="td-pressable inline-flex items-center gap-1 rounded-lg border border-border-button-default bg-background-primary-default px-2 py-1 text-[11px] font-semibold text-text-primary hover:bg-background-secondary-hover cursor-pointer"
                  >
                    <Printer className="size-3" /> Print View
                  </button>
                </div>
              </div>
              <div className="flex flex-col sm:flex-row items-center gap-4 rounded-xl bg-white p-3 border border-separator-border">
                <svg
                  width="92"
                  height="92"
                  viewBox="0 0 15 15"
                  aria-label="Asset QR tag"
                  className="shrink-0"
                >
                  {buildAssetTagMatrix(`${item.assetTag || ''}:${item.id}`).map((row, r) =>
                    row.map((on, c) =>
                      on ? <rect key={`${r}-${c}`} x={c} y={r} width={1} height={1} fill="#09090b" /> : null
                    )
                  )}
                </svg>
                <div className="flex-1 min-w-0 text-center sm:text-left space-y-1.5">
                  <div className="text-xs font-bold text-zinc-900 truncate">{item.itemName}</div>
                  <svg
                    width="100%"
                    height="36"
                    viewBox={`0 0 ${barcodeData.width} 36`}
                    preserveAspectRatio="none"
                    aria-label={`Barcode ${barcodeCode}`}
                    className="max-w-60 mx-auto sm:mx-0"
                  >
                    {barcodeData.bars.map((bar, idx) => (
                      <rect key={idx} x={bar.x} y={2} width={bar.width} height={32} fill="#09090b" />
                    ))}
                  </svg>
                  <div className="font-mono text-[10px] font-semibold text-zinc-700 tracking-wider">
                    {barcodeCode}
                  </div>
                </div>
              </div>
            </AstryxSurface>
          )}

          {/* Valuation Summary */}
          <div className="grid grid-cols-2 sm:grid-cols-3 gap-2.5">
            <AstryxSurface variant="inset" className="p-3">
              <div className="text-[11px] font-medium text-text-tertiary">Purchase Cost</div>
              <div className="mt-1 font-mono text-sm font-bold text-text-primary tabular-nums">
                {item.cost != null ? money(item.cost, item.currency || 'USD') : '—'}
              </div>
              {item.purchaseDate && (
                <div className="mt-0.5 text-[10px] font-mono text-text-tertiary tabular-nums">
                  {item.purchaseDate}
                </div>
              )}
            </AstryxSurface>
            <AstryxSurface variant="inset" className="p-3">
              <div className="text-[11px] font-medium text-text-tertiary">Estimated Value</div>
              <div className="mt-1 font-mono text-sm font-bold text-text-primary tabular-nums">
                {money(item.estimatedValue, item.currency || 'USD')}
              </div>
              {depreciationDiff !== null && depreciationDiff > 0 && (
                <div className="mt-0.5 text-[10px] font-mono text-amber-600 dark:text-amber-400 tabular-nums">
                  -{money(depreciationDiff, item.currency || 'USD')} dep.
                </div>
              )}
            </AstryxSurface>
            <AstryxSurface variant="inset" className="p-3 col-span-2 sm:col-span-1">
              <div className="text-[11px] font-medium text-text-tertiary">Return / Warranty</div>
              <div className="mt-1 font-mono text-xs font-bold text-text-primary tabular-nums">
                {item.warrantyExpiry || 'No warranty'}
              </div>
              {item.returnDeadline && (
                <div
                  className={`mt-0.5 inline-flex items-center gap-1 text-[10px] font-mono tabular-nums ${
                    (item.returnDaysLeft ?? 99) >= 0 && (item.returnDaysLeft ?? 99) <= 7
                      ? 'text-rose-600 dark:text-rose-400 font-semibold'
                      : 'text-text-tertiary'
                  }`}
                >
                  <Clock className="size-3" />
                  Return {item.returnDeadline}
                </div>
              )}
            </AstryxSurface>
          </div>

          {/* Custody Banner */}
          {item.checkedOutTo && (
            <div className="flex items-center justify-between gap-3 rounded-xl border border-amber-500/30 bg-amber-500/10 px-3.5 py-2.5 text-xs text-amber-800 dark:text-amber-200">
              <div className="flex items-center gap-2">
                <User className="size-4 shrink-0 text-amber-600 dark:text-amber-400" />
                <span>
                  Checked out to <strong>{item.checkedOutTo}</strong>
                  {item.dueBackAt ? ` · Due back ${item.dueBackAt}` : ''}
                </span>
              </div>
              <button
                type="button"
                onClick={() => onCheckin(item)}
                className="td-pressable rounded-lg bg-amber-600 px-2.5 py-1 text-[11px] font-semibold text-white hover:bg-amber-700 cursor-pointer shrink-0"
              >
                Mark Returned
              </button>
            </div>
          )}

          {/* Safety Recall Live Check */}
          <AstryxSurface variant="inset" className="p-3.5 space-y-2.5">
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                <ShieldAlert
                  className={`size-4 ${
                    item.recallStatus === 'recalled' ? 'text-rose-500' : 'text-amber-500'
                  }`}
                />
                <h3 className="text-xs font-bold text-text-primary">CPSC Safety Recall Check</h3>
              </div>
              <button
                type="button"
                disabled={checkingRecalls}
                onClick={handleCheckRecalls}
                className="td-pressable inline-flex items-center gap-1.5 rounded-lg border border-border-button-default bg-background-primary-default px-2.5 py-1 text-[11px] font-semibold text-text-primary hover:bg-background-secondary-hover disabled:opacity-50 cursor-pointer"
              >
                <RefreshCw className={`size-3 ${checkingRecalls ? 'animate-spin' : ''}`} />
                {checkingRecalls ? 'Checking...' : 'Check Recalls'}
              </button>
            </div>
            {item.recallNote && (
              <p className="text-[11px] text-text-secondary">{item.recallNote}</p>
            )}
            {recallError && (
              <div className="flex items-center gap-1.5 text-[11px] text-rose-600 dark:text-rose-400">
                <AlertTriangle className="size-3.5 shrink-0" />
                <span>{recallError}</span>
              </div>
            )}
            {recallMatches !== null && recallMatches.length === 0 && (
              <div className="flex items-center gap-1.5 text-[11px] text-emerald-700 dark:text-emerald-300">
                <CheckCircle2 className="size-3.5 shrink-0" />
                <span>No matching recall notices returned by CPSC SaferProducts.</span>
              </div>
            )}
            {recallMatches !== null && recallMatches.length > 0 && (
              <div className="space-y-2 pt-1">
                {recallMatches.map((m, idx) => {
                  const href = safeHttpUrl(m.url);
                  return (
                    <div
                      key={idx}
                      className="rounded-xl border border-rose-500/30 bg-rose-500/8 p-2.5 text-xs space-y-1"
                    >
                      <div className="flex items-start justify-between gap-2">
                        <span className="font-semibold text-text-primary">{m.title}</span>
                        {(m.recallDate || m.date) && (
                          <span className="shrink-0 font-mono text-[10px] text-text-tertiary tabular-nums">
                            {m.recallDate || m.date}
                          </span>
                        )}
                      </div>
                      {m.manufacturer && (
                        <p className="text-[10px] text-text-tertiary">
                          Manufacturer: {m.manufacturer}
                          {m.recallNumber ? ` · #${m.recallNumber}` : ''}
                        </p>
                      )}
                      {(m.hazard || m.description) && (
                        <p className="text-[11px] text-text-secondary">
                          {m.hazard ? `Hazard: ${m.hazard}` : m.description}
                        </p>
                      )}
                      {href && (
                        <a
                          href={href}
                          target="_blank"
                          rel="noopener noreferrer"
                          className="inline-flex items-center gap-1 text-[11px] font-semibold text-violet-600 hover:underline dark:text-violet-400"
                        >
                          Official notice <ExternalLink className="size-3" />
                        </a>
                      )}
                    </div>
                  );
                })}
              </div>
            )}
          </AstryxSurface>

          {/* Identification & Provenance Grid */}
          <section className="space-y-2">
            <h3 className="text-[11px] font-bold uppercase tracking-wider text-text-tertiary">
              Identification &amp; Provenance
            </h3>
            <dl className="grid grid-cols-2 gap-x-4 gap-y-2 rounded-xl border border-separator-border bg-background-secondary-default/40 p-3.5 text-xs">
              <div>
                <dt className="text-[10px] font-medium text-text-tertiary">Brand / Model</dt>
                <dd className="font-medium text-text-primary truncate">
                  {[item.brand, item.modelNumber].filter(Boolean).join(' / ') || '—'}
                </dd>
              </div>
              <div>
                <dt className="text-[10px] font-medium text-text-tertiary">Serial Number</dt>
                <dd className="font-mono text-text-primary truncate">{item.serialNumber || '—'}</dd>
              </div>
              <div>
                <dt className="text-[10px] font-medium text-text-tertiary">Barcode / UPC</dt>
                <dd className="font-mono text-text-primary truncate">{item.barcode || '—'}</dd>
              </div>
              <div>
                <dt className="text-[10px] font-medium text-text-tertiary">Location</dt>
                <dd className="inline-flex items-center gap-1 font-medium text-text-primary truncate">
                  <MapPin className="size-3 text-amber-500 shrink-0" />
                  <span>{location?.name || 'Unassigned'}</span>
                </dd>
              </div>
              <div>
                <dt className="text-[10px] font-medium text-text-tertiary">Condition / Status</dt>
                <dd className="capitalize font-medium text-text-primary">
                  {item.condition || 'good'} · {(item.status || 'active').replace('_', ' ')}
                </dd>
              </div>
              <div>
                <dt className="text-[10px] font-medium text-text-tertiary">Quantity</dt>
                <dd className="font-mono text-text-primary tabular-nums">
                  {item.quantity ?? 1}
                  {item.isConsumable && (item.minQuantity ?? 0) > 0 ? ` (min ${item.minQuantity})` : ''}
                </dd>
              </div>
              <div>
                <dt className="text-[10px] font-medium text-text-tertiary">Store / Vendor</dt>
                <dd className="font-medium text-text-primary truncate">{item.store || '—'}</dd>
              </div>
              <div>
                <dt className="text-[10px] font-medium text-text-tertiary">Heir / Estate Assignee</dt>
                <dd className="font-medium text-text-primary truncate">{item.heirAssignee || '—'}</dd>
              </div>
            </dl>
          </section>

          {/* Labels */}
          {item.labels.length > 0 && (
            <section className="space-y-1.5">
              <h3 className="text-[11px] font-bold uppercase tracking-wider text-text-tertiary flex items-center gap-1.5">
                <Tag className="size-3" /> Labels
              </h3>
              <div className="flex flex-wrap gap-1.5">
                {item.labels.map((lbl) => (
                  <span
                    key={lbl}
                    className="rounded-full bg-violet-500/12 px-2.5 py-0.5 text-[11px] font-medium text-violet-700 dark:text-violet-300"
                  >
                    {lbl}
                  </span>
                ))}
              </div>
            </section>
          )}

          {/* Custom Fields (clickable URLs) */}
          {item.customFields.length > 0 && (
            <section className="space-y-2">
              <h3 className="text-[11px] font-bold uppercase tracking-wider text-text-tertiary">
                Custom Fields
              </h3>
              <div className="divide-y divide-separator-border rounded-xl border border-separator-border bg-background-secondary-default/40">
                {item.customFields.map((cf, idx) => {
                  const linkHref = cf.type === 'url' ? safeHttpUrl(cf.value) : null;
                  return (
                    <div key={idx} className="flex items-center justify-between gap-3 px-3.5 py-2 text-xs">
                      <span className="text-text-tertiary font-medium">{cf.key}</span>
                      {linkHref ? (
                        <a
                          href={linkHref}
                          target="_blank"
                          rel="noopener noreferrer"
                          className="inline-flex items-center gap-1 text-violet-600 hover:underline truncate max-w-[60%] dark:text-violet-400"
                        >
                          <span className="truncate">{cf.value}</span>
                          <ExternalLink className="size-3 shrink-0" />
                        </a>
                      ) : (
                        <span className="text-text-primary font-medium truncate max-w-[60%]">
                          {cf.value || '—'}
                        </span>
                      )}
                    </div>
                  );
                })}
              </div>
            </section>
          )}

          {/* Kit Members */}
          {item.isKit && (
            <section className="space-y-2">
              <h3 className="text-[11px] font-bold uppercase tracking-wider text-text-tertiary flex items-center gap-1.5">
                <Package className="size-3" /> Kit Members ({kitMembers.length})
              </h3>
              {kitMembers.length === 0 ? (
                <p className="text-xs text-text-tertiary">No child items assigned to this kit yet.</p>
              ) : (
                <div className="space-y-1.5">
                  {kitMembers.map((m) => (
                    <div
                      key={m.id}
                      className="flex items-center justify-between rounded-xl border border-separator-border bg-background-secondary-default/40 px-3 py-2 text-xs"
                    >
                      <span className="font-medium text-text-primary truncate">{m.itemName}</span>
                      <span className="font-mono text-[11px] text-text-tertiary tabular-nums">
                        {money(m.estimatedValue, m.currency || 'USD')}
                      </span>
                    </div>
                  ))}
                </div>
              )}
            </section>
          )}

          {/* Linked Warranties */}
          <section className="space-y-2">
            <h3 className="text-[11px] font-bold uppercase tracking-wider text-text-tertiary flex items-center gap-1.5">
              <ShieldCheck className="size-3" /> Linked Warranties ({warranties.length})
            </h3>
            {warranties.length === 0 ? (
              <p className="text-xs text-text-tertiary">No warranties linked to this asset.</p>
            ) : (
              <div className="space-y-2">
                {warranties.map((w) => {
                  const days = w.daysLeft ?? 0;
                  const claimHref = safeHttpUrl(w.claimUrl);
                  return (
                    <div
                      key={w.id}
                      className="flex items-center justify-between gap-2 rounded-xl border border-separator-border bg-background-secondary-default/40 px-3 py-2.5 text-xs"
                    >
                      <div className="min-w-0">
                        <div className="font-semibold text-text-primary truncate">{w.providerName}</div>
                        <div className="text-[11px] text-text-secondary">
                          <span className="capitalize">{(w.warrantyType || 'manufacturer').replace('_', ' ')}</span>
                          {' · '}Expires <span className="font-mono tabular-nums">{w.expiryDate}</span>
                        </div>
                        {claimHref && (
                          <a
                            href={claimHref}
                            target="_blank"
                            rel="noopener noreferrer"
                            className="inline-flex items-center gap-1 text-[11px] text-violet-600 hover:underline dark:text-violet-400"
                          >
                            Claim portal <ExternalLink className="size-3" />
                          </a>
                        )}
                      </div>
                      <div className="flex items-center gap-1.5 shrink-0">
                        <button
                          type="button"
                          title="Create Planner reminder task 30 days before expiry"
                          onClick={async () => {
                            try {
                              await api.post(`/api/assets/warranties/${w.id}/create-task`, {});
                              onNotify('Warranty reminder added to Planner.');
                            } catch (err) {
                              onNotify(err instanceof Error ? err.message : 'Failed to create task.', 'err');
                            }
                          }}
                          className="rounded-lg border border-border-button-default bg-background-primary-default p-1.5 text-violet-500 hover:bg-violet-500/10 cursor-pointer"
                        >
                          <CalendarPlus className="size-3.5" />
                        </button>
                        <span
                          className={`rounded-full px-2 py-0.5 font-mono text-[10px] font-bold tabular-nums ${
                            days < 0
                              ? 'bg-background-secondary-default text-text-tertiary'
                              : days <= 30
                                ? 'bg-amber-500/15 text-amber-700 dark:text-amber-300'
                                : 'bg-emerald-500/15 text-emerald-700 dark:text-emerald-300'
                          }`}
                        >
                          {days < 0 ? `Exp ${Math.abs(days)}d` : `${days}d left`}
                        </span>
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </section>

          {/* Linked Maintenance Logs */}
          <section className="space-y-2">
            <h3 className="text-[11px] font-bold uppercase tracking-wider text-text-tertiary flex items-center gap-1.5">
              <Wrench className="size-3" /> Maintenance History ({maintenance.length})
            </h3>
            {maintenance.length === 0 ? (
              <p className="text-xs text-text-tertiary">No maintenance logs recorded yet.</p>
            ) : (
              <div className="space-y-2">
                {maintenance.map((m) => (
                  <div
                    key={m.id}
                    className="flex items-center justify-between gap-2 rounded-xl border border-separator-border bg-background-secondary-default/40 px-3 py-2.5 text-xs"
                  >
                    <div className="min-w-0 space-y-0.5">
                      <div className="font-semibold text-text-primary truncate">{m.title}</div>
                      <div className="text-[11px] text-text-secondary font-mono tabular-nums">
                        {m.status}
                        {m.dueDate ? ` · Due ${m.dueDate}` : ''}
                        {m.cost ? ` · ${money(m.cost, item.currency || 'USD')}` : ''}
                      </div>
                    </div>
                    {m.status !== 'completed' && (
                      <button
                        type="button"
                        disabled={creatingMaintTaskId === m.id}
                        onClick={() => handleCreateMaintenanceTask(m)}
                        className="td-pressable shrink-0 inline-flex items-center gap-1 rounded-lg border border-violet-500/30 bg-violet-500/12 px-2 py-1 text-[10px] font-semibold text-violet-700 hover:bg-violet-500/20 disabled:opacity-50 dark:text-violet-300 cursor-pointer"
                      >
                        <CalendarPlus className="size-3" />
                        {creatingMaintTaskId === m.id ? 'Sending...' : 'Send to Planner'}
                      </button>
                    )}
                  </div>
                ))}
              </div>
            )}
          </section>

          {/* Linked Encrypted Vault Documents */}
          <section className="space-y-2">
            <h3 className="text-[11px] font-bold uppercase tracking-wider text-text-tertiary flex items-center gap-1.5">
              <Lock className="size-3" /> Linked Vault Docs ({vaultDocs.length})
            </h3>
            {vaultDocs.length === 0 ? (
              <p className="text-xs text-text-tertiary">No receipts, manuals, or deeds attached yet.</p>
            ) : (
              <div className="space-y-2">
                {vaultDocs.map((doc) => (
                  <div
                    key={doc.id}
                    className="flex items-center justify-between gap-2 rounded-xl border border-separator-border bg-background-secondary-default/40 px-3 py-2.5 text-xs"
                  >
                    <div className="flex items-center gap-2 min-w-0">
                      {doc.isEncrypted ? (
                        <Lock className="size-3.5 text-emerald-500 shrink-0" />
                      ) : (
                        <FileText className="size-3.5 text-text-tertiary shrink-0" />
                      )}
                      <div className="min-w-0">
                        <div className="font-semibold text-text-primary truncate">{doc.title}</div>
                        <div className="text-[10px] font-mono text-text-tertiary tabular-nums">
                          {doc.docType || 'document'} · {formatBytes(doc.fileSize)}
                          {doc.expiryDate ? ` · Exp ${doc.expiryDate}` : ''}
                        </div>
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => onDownloadVaultDoc(doc)}
                      aria-label={`Download ${doc.title}`}
                      className="td-pressable shrink-0 inline-flex items-center gap-1 rounded-lg border border-border-button-default bg-background-primary-default px-2 py-1 text-[10px] font-semibold text-text-primary hover:bg-background-secondary-hover cursor-pointer"
                    >
                      <Download className="size-3" />
                      {doc.isEncrypted ? 'Decrypt' : 'Get'}
                    </button>
                  </div>
                ))}
              </div>
            )}
          </section>

          {/* Notes */}
          {item.notes && (
            <section className="space-y-1.5">
              <h3 className="text-[11px] font-bold uppercase tracking-wider text-text-tertiary">Notes</h3>
              <p className="whitespace-pre-wrap rounded-xl border border-separator-border bg-background-secondary-default/40 p-3 text-xs text-text-secondary">
                {item.notes}
              </p>
            </section>
          )}
        </div>
      </aside>
    </div>
  );
};
