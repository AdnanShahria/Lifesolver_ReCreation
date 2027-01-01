import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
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
  Wrench,
  Package,
  Printer,
  RefreshCw,
  CheckCircle2,
  AlertTriangle,
  User,
  Clock,
  Tag,
  Plus,
  Trash2,
} from 'lucide-react';
import { api } from '../_core/api';
import { formatCurrency, getStoredFinanceCurrency } from '../Finance/hooks/finance/financeCurrency';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { buildAssetTagMatrix, buildBarcodeBars } from './qrAndPdf';
import type {
  AssetItem,
  MaintenanceLog,
  RecallCheckResponse,
  RecallMatch,
  WarrantyRecord,
} from './types';

export interface AssetDetailDrawerProps {
  open: boolean;
  item: AssetItem | null;
  warranties: WarrantyRecord[];
  maintenance: MaintenanceLog[];
  kitMembers: AssetItem[];
  onClose: () => void;
  onEdit: (item: AssetItem) => void;
  onCheckout: (item: AssetItem) => void;
  onCheckin: (item: AssetItem) => void;
  onOpenTagModal: (item: AssetItem) => void;
  onProvenancePdf: (item: AssetItem) => void;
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
  warranties,
  maintenance,
  kitMembers,
  onClose,
  onEdit,
  onCheckout,
  onCheckin,
  onOpenTagModal,
  onProvenancePdf,
  onNotify,
  onRefresh,
}) => {
  const [checkingRecalls, setCheckingRecalls] = useState(false);
  const [recallMatches, setRecallMatches] = useState<RecallMatch[] | null>(null);
  const [recallError, setRecallError] = useState('');
  const [creatingReturnTask, setCreatingReturnTask] = useState(false);
  const [creatingMaintTaskId, setCreatingMaintTaskId] = useState<string | null>(null);
  const [showTagPreview, setShowTagPreview] = useState(false);

  // Inline Add Warranty inside drawer
  const [showWarrantyForm, setShowWarrantyForm] = useState(false);
  const [savingWarranty, setSavingWarranty] = useState(false);
  const [wForm, setWForm] = useState({
    providerName: '',
    warrantyType: 'manufacturer',
    startDate: new Date().toISOString().slice(0, 10),
    durationMonths: '12',
    expiryDate: '',
    policyNumber: '',
    claimPhone: '',
    claimUrl: '',
  });

  useEffect(() => {
    setRecallMatches(null);
    setRecallError('');
    setShowTagPreview(false);
    setShowWarrantyForm(false);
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
        onNotify(`Found ${matches.length} potential safety notice(s).`, 'err');
      } else {
        onNotify('No active safety notices matched this item.');
      }
      onRefresh();
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'Safety check is unavailable right now.';
      setRecallError(msg);
      onNotify(msg, 'err');
    } finally {
      setCheckingRecalls(false);
    }
  };

  const handleAddWarranty = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!wForm.providerName.trim()) return;
    setSavingWarranty(true);
    try {
      await api.post('/api/assets/warranties', {
        inventoryId: item.id,
        providerName: wForm.providerName.trim(),
        warrantyType: wForm.warrantyType,
        startDate: wForm.startDate || null,
        durationMonths: wForm.durationMonths ? parseInt(wForm.durationMonths, 10) : null,
        expiryDate: wForm.expiryDate || undefined,
        policyNumber: wForm.policyNumber.trim() || null,
        claimPhone: wForm.claimPhone.trim() || null,
        claimUrl: wForm.claimUrl.trim() || null,
      });
      setWForm({
        providerName: '',
        warrantyType: 'manufacturer',
        startDate: new Date().toISOString().slice(0, 10),
        durationMonths: '12',
        expiryDate: '',
        policyNumber: '',
        claimPhone: '',
        claimUrl: '',
      });
      setShowWarrantyForm(false);
      onNotify('Warranty added.');
      onRefresh();
    } catch (err) {
      onNotify(err instanceof Error ? err.message : 'Could not add warranty.', 'err');
    } finally {
      setSavingWarranty(false);
    }
  };

  const handleDeleteWarranty = async (warrantyId: string) => {
    try {
      await api.delete(`/api/assets/warranties/${warrantyId}`);
      onNotify('Warranty removed.');
      onRefresh();
    } catch (err) {
      onNotify(err instanceof Error ? err.message : 'Could not delete warranty.', 'err');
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

  const inputCls =
    'w-full rounded-lg border border-border-button-default bg-background-primary-default px-2.5 py-1.5 text-xs text-text-primary placeholder:text-text-tertiary outline-none focus:border-cyan-500';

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
        <div className="flex items-start justify-between gap-3 border-b border-separator-border px-5 py-3.5">
          <div className="min-w-0 space-y-1">
            <div className="flex flex-wrap items-center gap-1.5">
              <span className="td-badge-enter rounded-md bg-amber-500/15 px-2 py-0.5 font-mono text-[10px] font-bold text-amber-700 dark:text-amber-300">
                {item.assetTag || 'ITEM'}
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
              {item.recallStatus && item.recallStatus !== 'none' && (
                <span
                  className={`rounded-md border px-2 py-0.5 text-[10px] font-semibold capitalize ${recallBadgeClass}`}
                >
                  Safety: {item.recallStatus.replace('_', ' ')}
                </span>
              )}
            </div>
            <h2 className="text-base font-bold tracking-tight text-text-primary leading-snug">
              {item.itemName}
            </h2>
            <p className="text-xs text-text-secondary">
              {[item.brand, item.modelNumber, item.category].filter(Boolean).join(' · ') || 'Uncategorized item'}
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
        <div className="flex flex-wrap items-center gap-1.5 border-b border-separator-border bg-background-secondary-default/50 px-5 py-2">
          <button
            type="button"
            onClick={() => onEdit(item)}
            className="td-pressable inline-flex items-center gap-1.5 rounded-lg border border-border-button-default bg-background-primary-default px-2.5 py-1.5 text-[11px] font-semibold text-text-primary hover:bg-background-secondary-hover cursor-pointer"
          >
            <Edit3 className="size-3.5" /> Edit
          </button>
          {item.checkedOutTo ? (
            <button
              type="button"
              onClick={() => onCheckin(item)}
              className="td-pressable inline-flex items-center gap-1.5 rounded-lg border border-emerald-500/30 bg-emerald-500/12 px-2.5 py-1.5 text-[11px] font-semibold text-emerald-700 hover:bg-emerald-500/20 dark:text-emerald-300 cursor-pointer"
            >
              <ArrowDownLeft className="size-3.5" /> Return
            </button>
          ) : (
            <button
              type="button"
              onClick={() => onCheckout(item)}
              className="td-pressable inline-flex items-center gap-1.5 rounded-lg border border-amber-500/30 bg-amber-500/12 px-2.5 py-1.5 text-[11px] font-semibold text-amber-700 hover:bg-amber-500/20 dark:text-amber-300 cursor-pointer"
            >
              <ArrowUpRight className="size-3.5" /> Lend Out
            </button>
          )}
          <button
            type="button"
            onClick={() => setShowTagPreview((v) => !v)}
            className="td-pressable inline-flex items-center gap-1.5 rounded-lg border border-border-button-default bg-background-primary-default px-2.5 py-1.5 text-[11px] font-semibold text-text-primary hover:bg-background-secondary-hover cursor-pointer"
          >
            <QrCode className="size-3.5 text-amber-500" /> Tag / QR
          </button>
          <button
            type="button"
            onClick={() => onProvenancePdf(item)}
            className="td-pressable inline-flex items-center gap-1.5 rounded-lg border border-border-button-default bg-background-primary-default px-2.5 py-1.5 text-[11px] font-semibold text-text-primary hover:bg-background-secondary-hover cursor-pointer"
          >
            <FileDown className="size-3.5 text-sky-500" /> Ownership Report
          </button>
          {item.returnDeadline && (
            <button
              type="button"
              disabled={creatingReturnTask}
              onClick={handleCreateReturnTask}
              className="td-pressable inline-flex items-center gap-1.5 rounded-lg border border-cyan-500/30 bg-cyan-500/12 px-2.5 py-1.5 text-[11px] font-semibold text-cyan-700 hover:bg-cyan-500/20 disabled:opacity-50 dark:text-cyan-300 cursor-pointer"
            >
              <CalendarPlus className="size-3.5" />
              {creatingReturnTask ? 'Adding...' : 'Return Reminder'}
            </button>
          )}
          {!item.financeEntryId && (item.cost ?? 0) > 0 && (
            <button
              type="button"
              onClick={async () => {
                try {
                  await api.post(`/api/assets/inventory/${item.id}/create-finance-expense`, {});
                  onNotify('Logged purchase expense to Finance.');
                  onRefresh();
                } catch (err) {
                  onNotify(err instanceof Error ? err.message : 'Failed to log to Finance.', 'err');
                }
              }}
              className="td-pressable inline-flex items-center gap-1.5 rounded-lg border border-emerald-500/30 bg-emerald-500/12 px-2.5 py-1.5 text-[11px] font-semibold text-emerald-700 hover:bg-emerald-500/20 dark:text-emerald-300 cursor-pointer"
            >
              <CheckCircle2 className="size-3.5" /> Log Expense
            </button>
          )}
        </div>

        {/* Scrollable Body */}
        <div className="flex-1 overflow-y-auto px-5 py-4 space-y-4">
          {/* Inline Printable QR & Barcode Preview */}
          {showTagPreview && (
            <AstryxSurface variant="inset" className="td-section-collapse p-3.5 space-y-2.5">
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-text-primary">Printable Item Label</span>
                <button
                  type="button"
                  onClick={() => onOpenTagModal(item)}
                  className="td-pressable inline-flex items-center gap-1 rounded-lg border border-border-button-default bg-background-primary-default px-2 py-1 text-[11px] font-semibold text-text-primary hover:bg-background-secondary-hover cursor-pointer"
                >
                  <Printer className="size-3" /> Print View
                </button>
              </div>
              <div className="flex flex-col sm:flex-row items-center gap-4 rounded-xl bg-white p-3 border border-separator-border">
                <svg
                  width="88"
                  height="88"
                  viewBox="0 0 15 15"
                  aria-label="Item QR code"
                  className="shrink-0"
                >
                  {buildAssetTagMatrix(`${item.assetTag || ''}:${item.id}`).map((row, r) =>
                    row.map((on, c) =>
                      on ? <rect key={`${r}-${c}`} x={c} y={r} width={1} height={1} fill="#09090b" /> : null
                    )
                  )}
                </svg>
                <div className="flex-1 min-w-0 text-center sm:text-left space-y-1">
                  <div className="text-xs font-bold text-zinc-900 truncate">{item.itemName}</div>
                  <svg
                    width="100%"
                    height="32"
                    viewBox={`0 0 ${barcodeData.width} 36`}
                    preserveAspectRatio="none"
                    aria-label={`Barcode ${barcodeCode}`}
                    className="max-w-56 mx-auto sm:mx-0"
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
          <div className="grid grid-cols-2 sm:grid-cols-3 gap-2">
            <AstryxSurface variant="inset" className="p-3">
              <div className="text-[11px] font-medium text-text-tertiary">Purchase Price</div>
              <div className="mt-0.5 font-mono text-sm font-bold text-text-primary tabular-nums">
                {item.cost != null ? money(item.cost, item.currency || 'BDT') : '—'}
              </div>
              {item.purchaseDate && (
                <div className="mt-0.5 text-[10px] font-mono text-text-tertiary tabular-nums">
                  {item.purchaseDate}
                </div>
              )}
            </AstryxSurface>
            <AstryxSurface variant="inset" className="p-3">
              <div className="text-[11px] font-medium text-text-tertiary">Current Value</div>
              <div className="mt-0.5 font-mono text-sm font-bold text-text-primary tabular-nums">
                {money(item.estimatedValue, item.currency || 'BDT')}
              </div>
              {depreciationDiff !== null && depreciationDiff > 0 && (
                <div className="mt-0.5 text-[10px] font-mono text-amber-600 dark:text-amber-400 tabular-nums">
                  -{money(depreciationDiff, item.currency || 'BDT')} dep.
                </div>
              )}
            </AstryxSurface>
            <AstryxSurface variant="inset" className="p-3 col-span-2 sm:col-span-1">
              <div className="text-[11px] font-medium text-text-tertiary">Warranty / Return</div>
              <div className="mt-0.5 font-mono text-xs font-bold text-text-primary tabular-nums">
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

          {/* Lending Banner */}
          {item.checkedOutTo && (
            <div className="flex items-center justify-between gap-3 rounded-xl border border-amber-500/30 bg-amber-500/10 px-3.5 py-2 text-xs text-amber-800 dark:text-amber-200">
              <div className="flex items-center gap-2">
                <User className="size-4 shrink-0 text-amber-600 dark:text-amber-400" />
                <span>
                  Lent to <strong>{item.checkedOutTo}</strong>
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

          {/* Warranties Section (with inline Add + Delete) */}
          <section className="space-y-2">
            <div className="flex items-center justify-between gap-2">
              <h3 className="text-[11px] font-bold uppercase tracking-wider text-text-tertiary flex items-center gap-1.5">
                <ShieldCheck className="size-3.5 text-emerald-500" /> Warranties ({warranties.length})
              </h3>
              <button
                type="button"
                onClick={() => setShowWarrantyForm((v) => !v)}
                className="td-pressable inline-flex items-center gap-1 rounded-lg border border-border-button-default bg-background-secondary-default px-2 py-1 text-[11px] font-semibold text-text-primary hover:bg-background-secondary-hover cursor-pointer"
              >
                <Plus className="size-3" /> {showWarrantyForm ? 'Close' : 'Add Warranty'}
              </button>
            </div>

            {showWarrantyForm && (
              <form
                onSubmit={handleAddWarranty}
                className="rounded-xl border border-separator-border bg-background-secondary-default/60 p-3 space-y-2 td-section-collapse"
              >
                <div className="grid grid-cols-2 gap-2">
                  <input
                    className={`${inputCls} col-span-2`}
                    placeholder="Provider / Brand (e.g. Star Tech, Apple) *"
                    value={wForm.providerName}
                    onChange={(e) => setWForm({ ...wForm, providerName: e.target.value })}
                    required
                  />
                  <select
                    className={inputCls}
                    value={wForm.warrantyType}
                    onChange={(e) => setWForm({ ...wForm, warrantyType: e.target.value })}
                  >
                    <option value="manufacturer">Manufacturer</option>
                    <option value="extended">Extended Plan</option>
                    <option value="retailer">Store / Retailer</option>
                    <option value="service_contract">Service Plan</option>
                    <option value="other">Other</option>
                  </select>
                  <input
                    type="number"
                    className={`${inputCls} font-mono tabular-nums`}
                    placeholder="Months (e.g. 12)"
                    value={wForm.durationMonths}
                    onChange={(e) => setWForm({ ...wForm, durationMonths: e.target.value })}
                  />
                  <div>
                    <label className="text-[10px] text-text-tertiary block mb-0.5">Start Date</label>
                    <input
                      type="date"
                      className={inputCls}
                      value={wForm.startDate}
                      onChange={(e) => setWForm({ ...wForm, startDate: e.target.value })}
                    />
                  </div>
                  <div>
                    <label className="text-[10px] text-text-tertiary block mb-0.5">Expiry (optional)</label>
                    <input
                      type="date"
                      className={inputCls}
                      value={wForm.expiryDate}
                      onChange={(e) => setWForm({ ...wForm, expiryDate: e.target.value })}
                    />
                  </div>
                  <input
                    className={inputCls}
                    placeholder="Policy / Invoice #"
                    value={wForm.policyNumber}
                    onChange={(e) => setWForm({ ...wForm, policyNumber: e.target.value })}
                  />
                  <input
                    className={inputCls}
                    placeholder="Support Phone"
                    value={wForm.claimPhone}
                    onChange={(e) => setWForm({ ...wForm, claimPhone: e.target.value })}
                  />
                </div>
                <div className="flex justify-end gap-1.5 pt-0.5">
                  <button
                    type="button"
                    onClick={() => setShowWarrantyForm(false)}
                    className="rounded-lg border border-border-button-default bg-background-primary-default px-2.5 py-1 text-[11px] font-semibold text-text-secondary cursor-pointer"
                  >
                    Cancel
                  </button>
                  <button
                    type="submit"
                    disabled={savingWarranty}
                    className="rounded-lg bg-emerald-600 px-3 py-1 text-[11px] font-semibold text-white hover:bg-emerald-700 disabled:opacity-50 cursor-pointer"
                  >
                    {savingWarranty ? 'Saving...' : 'Save Warranty'}
                  </button>
                </div>
              </form>
            )}

            {warranties.length === 0 ? (
              <p className="text-xs text-text-tertiary rounded-xl border border-dashed border-separator-border px-3 py-2.5">
                No warranty records yet. Add one above to track expiration dates.
              </p>
            ) : (
              <div className="space-y-1.5">
                {warranties.map((w) => {
                  const days = w.daysLeft ?? 0;
                  const claimHref = safeHttpUrl(w.claimUrl);
                  return (
                    <div
                      key={w.id}
                      className="flex items-center justify-between gap-2 rounded-xl border border-separator-border bg-background-secondary-default/40 px-3 py-2 text-xs"
                    >
                      <div className="min-w-0">
                        <div className="font-semibold text-text-primary truncate">{w.providerName}</div>
                        <div className="text-[11px] text-text-secondary">
                          <span className="capitalize">{(w.warrantyType || 'manufacturer').replace('_', ' ')}</span>
                          {' · '}Expires <span className="font-mono tabular-nums">{w.expiryDate}</span>
                          {w.policyNumber ? ` · #${w.policyNumber}` : ''}
                        </div>
                        {(claimHref || w.claimPhone) && (
                          <div className="flex flex-wrap items-center gap-2 text-[10.5px] text-text-tertiary mt-0.5">
                            {w.claimPhone && <span>{w.claimPhone}</span>}
                            {claimHref && (
                              <a
                                href={claimHref}
                                target="_blank"
                                rel="noopener noreferrer"
                                className="inline-flex items-center gap-1 text-sky-600 hover:underline dark:text-sky-400"
                              >
                                Support page <ExternalLink className="size-3" />
                              </a>
                            )}
                          </div>
                        )}
                      </div>
                      <div className="flex items-center gap-1 shrink-0">
                        <span
                          className={`rounded-full px-2 py-0.5 font-mono text-[10px] font-bold tabular-nums ${
                            days < 0
                              ? 'bg-background-secondary-default text-text-tertiary border border-separator-border'
                              : days <= 30
                                ? 'bg-amber-500/15 text-amber-700 dark:text-amber-300'
                                : 'bg-emerald-500/15 text-emerald-700 dark:text-emerald-300'
                          }`}
                        >
                          {days < 0 ? `Exp ${Math.abs(days)}d` : `${days}d left`}
                        </span>
                        <button
                          type="button"
                          title="Add reminder to Planner"
                          onClick={async () => {
                            try {
                              await api.post(`/api/assets/warranties/${w.id}/create-task`, {});
                              onNotify('Warranty reminder added to Planner.');
                            } catch (err) {
                              onNotify(err instanceof Error ? err.message : 'Failed to create task.', 'err');
                            }
                          }}
                          className="rounded-lg p-1 text-sky-500 hover:bg-sky-500/10 cursor-pointer"
                        >
                          <CalendarPlus className="size-3.5" />
                        </button>
                        <button
                          type="button"
                          title="Delete warranty"
                          aria-label={`Delete warranty ${w.providerName}`}
                          onClick={() => void handleDeleteWarranty(w.id)}
                          className="rounded-lg p-1 text-rose-500 hover:bg-rose-500/10 cursor-pointer"
                        >
                          <Trash2 className="size-3.5" />
                        </button>
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </section>

          {/* Safety Check */}
          <AstryxSurface variant="inset" className="p-3 space-y-2">
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                <ShieldAlert
                  className={`size-4 ${
                    item.recallStatus === 'recalled' ? 'text-rose-500' : 'text-amber-500'
                  }`}
                />
                <h3 className="text-xs font-bold text-text-primary">Safety Check</h3>
              </div>
              <button
                type="button"
                disabled={checkingRecalls}
                onClick={handleCheckRecalls}
                className="td-pressable inline-flex items-center gap-1.5 rounded-lg border border-border-button-default bg-background-primary-default px-2.5 py-1 text-[11px] font-semibold text-text-primary hover:bg-background-secondary-hover disabled:opacity-50 cursor-pointer"
              >
                <RefreshCw className={`size-3 ${checkingRecalls ? 'animate-spin' : ''}`} />
                {checkingRecalls ? 'Checking...' : 'Run Check'}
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
                <span>No safety notices found for this item.</span>
              </div>
            )}
            {recallMatches !== null && recallMatches.length > 0 && (
              <div className="space-y-1.5 pt-0.5">
                {recallMatches.map((m, idx) => {
                  const href = safeHttpUrl(m.url);
                  return (
                    <div
                      key={idx}
                      className="rounded-lg border border-rose-500/30 bg-rose-500/8 p-2.5 text-xs space-y-1"
                    >
                      <div className="flex items-start justify-between gap-2">
                        <span className="font-semibold text-text-primary">{m.title}</span>
                        {(m.recallDate || m.date) && (
                          <span className="shrink-0 font-mono text-[10px] text-text-tertiary tabular-nums">
                            {m.recallDate || m.date}
                          </span>
                        )}
                      </div>
                      {(m.hazard || m.description) && (
                        <p className="text-[11px] text-text-secondary">
                          {m.hazard ? `Issue: ${m.hazard}` : m.description}
                        </p>
                      )}
                      {href && (
                        <a
                          href={href}
                          target="_blank"
                          rel="noopener noreferrer"
                          className="inline-flex items-center gap-1 text-[11px] font-semibold text-sky-600 hover:underline dark:text-sky-400"
                        >
                          View notice <ExternalLink className="size-3" />
                        </a>
                      )}
                    </div>
                  );
                })}
              </div>
            )}
          </AstryxSurface>

          {/* Item Details Grid */}
          <section className="space-y-1.5">
            <h3 className="text-[11px] font-bold uppercase tracking-wider text-text-tertiary">
              Item Details
            </h3>
            <dl className="grid grid-cols-2 gap-x-4 gap-y-2 rounded-xl border border-separator-border bg-background-secondary-default/40 p-3 text-xs">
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
                <dt className="text-[10px] font-medium text-text-tertiary">Store / Seller</dt>
                <dd className="font-medium text-text-primary truncate">{item.store || '—'}</dd>
              </div>
              {item.heirAssignee && (
                <div className="col-span-2">
                  <dt className="text-[10px] font-medium text-text-tertiary">Assigned To</dt>
                  <dd className="font-medium text-text-primary truncate">{item.heirAssignee}</dd>
                </div>
              )}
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
                    className="rounded-full bg-background-secondary-default border border-separator-border px-2.5 py-0.5 text-[11px] font-medium text-text-secondary"
                  >
                    {lbl}
                  </span>
                ))}
              </div>
            </section>
          )}

          {/* Extra Info */}
          {item.customFields.length > 0 && (
            <section className="space-y-1.5">
              <h3 className="text-[11px] font-bold uppercase tracking-wider text-text-tertiary">
                Extra Info
              </h3>
              <div className="divide-y divide-separator-border rounded-xl border border-separator-border bg-background-secondary-default/40">
                {item.customFields.map((cf, idx) => {
                  const linkHref = cf.type === 'url' ? safeHttpUrl(cf.value) : null;
                  return (
                    <div key={idx} className="flex items-center justify-between gap-3 px-3 py-2 text-xs">
                      <span className="text-text-tertiary font-medium">{cf.key}</span>
                      {linkHref ? (
                        <a
                          href={linkHref}
                          target="_blank"
                          rel="noopener noreferrer"
                          className="inline-flex items-center gap-1 text-sky-600 hover:underline truncate max-w-[60%] dark:text-sky-400"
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
            <section className="space-y-1.5">
              <h3 className="text-[11px] font-bold uppercase tracking-wider text-text-tertiary flex items-center gap-1.5">
                <Package className="size-3" /> Bundle Items ({kitMembers.length})
              </h3>
              {kitMembers.length === 0 ? (
                <p className="text-xs text-text-tertiary">No items grouped inside this bundle yet.</p>
              ) : (
                <div className="space-y-1.5">
                  {kitMembers.map((m) => (
                    <div
                      key={m.id}
                      className="flex items-center justify-between rounded-xl border border-separator-border bg-background-secondary-default/40 px-3 py-2 text-xs"
                    >
                      <span className="font-medium text-text-primary truncate">{m.itemName}</span>
                      <span className="font-mono text-[11px] text-text-tertiary tabular-nums">
                        {money(m.estimatedValue, m.currency || 'BDT')}
                      </span>
                    </div>
                  ))}
                </div>
              )}
            </section>
          )}

          {/* Linked Maintenance Logs */}
          <section className="space-y-1.5">
            <h3 className="text-[11px] font-bold uppercase tracking-wider text-text-tertiary flex items-center gap-1.5">
              <Wrench className="size-3" /> Maintenance History ({maintenance.length})
            </h3>
            {maintenance.length === 0 ? (
              <p className="text-xs text-text-tertiary">No maintenance logs recorded yet.</p>
            ) : (
              <div className="space-y-1.5">
                {maintenance.map((m) => (
                  <div
                    key={m.id}
                    className="flex items-center justify-between gap-2 rounded-xl border border-separator-border bg-background-secondary-default/40 px-3 py-2 text-xs"
                  >
                    <div className="min-w-0 space-y-0.5">
                      <div className="font-semibold text-text-primary truncate">{m.title}</div>
                      <div className="text-[11px] text-text-secondary font-mono tabular-nums">
                        {m.status}
                        {m.dueDate ? ` · Due ${m.dueDate}` : ''}
                        {m.cost ? ` · ${money(m.cost, item.currency || 'BDT')}` : ''}
                      </div>
                    </div>
                    {m.status !== 'completed' && (
                      <button
                        type="button"
                        disabled={creatingMaintTaskId === m.id}
                        onClick={() => handleCreateMaintenanceTask(m)}
                        className="td-pressable shrink-0 inline-flex items-center gap-1 rounded-lg border border-cyan-500/30 bg-cyan-500/12 px-2 py-1 text-[10px] font-semibold text-cyan-700 hover:bg-cyan-500/20 disabled:opacity-50 dark:text-cyan-300 cursor-pointer"
                      >
                        <CalendarPlus className="size-3" />
                        {creatingMaintTaskId === m.id ? 'Sending...' : 'Planner'}
                      </button>
                    )}
                  </div>
                ))}
              </div>
            )}
          </section>

          {/* Subtle Private Vault Pointer */}
          <Link
            to="/mind?view=vault"
            className="flex items-center justify-between gap-3 rounded-xl border border-separator-border bg-background-secondary-default/40 px-3 py-2.5 text-xs hover:bg-background-secondary-hover transition-colors"
          >
            <span className="inline-flex items-center gap-2 text-text-secondary">
              <Lock className="size-3.5 text-violet-500 shrink-0" />
              <span>Receipts &amp; private documents live in <strong className="text-text-primary">Second Mind → Private Vault</strong></span>
            </span>
            <ExternalLink className="size-3.5 text-text-tertiary shrink-0" />
          </Link>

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
