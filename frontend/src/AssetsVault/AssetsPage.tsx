import React, { useState, useMemo, useEffect, useCallback } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import {
  PackageCheck,
  ShieldCheck,
  Lock,
  Wrench,
  FileText,
  Bell,
  Plus,
  Search,
  Download,
  Upload,
  QrCode,
  CheckCircle2,
  AlertTriangle,
  Trash2,
  Edit3,
  ArrowUpRight,
  ArrowDownLeft,
  FileDown,
  ShieldAlert,
  Clock,
  Printer,
  Check,
  Eye,
  CalendarPlus,
  CheckSquare,
  Square,
  ArrowRight,
  Sparkles,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { api } from '../_core/api';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { useFinanceCurrency, formatCurrency } from '../Finance/hooks/finance/financeCurrency';
import { AssetsSidebar, type AssetsTab } from './AssetsSidebar';
import { AssetsTopNav } from './AssetsTopNav';
import { AssetBatchDock } from './AssetBatchDock';
import { AssetDetailDrawer } from './AssetDetailDrawer';
import { AssetEditorModal } from './AssetEditorModal';
import {
  buildAssetTagMatrix,
  buildBarcodeBars,
  exportInsuranceInventoryPdf,
  exportProvenancePackPdf,
} from './qrAndPdf';
import type {
  AssetAuditLog,
  AssetItem,
  AssetLabel,
  AssetLocation,
  AssetTemplate,
  AssetsSummary,
  MaintenanceLog,
  RecallCheckResponse,
  WarrantyRecord,
} from './types';

const VALID_TABS: AssetsTab[] = ['overview', 'inventory', 'maintenance', 'insurance', 'alerts'];

type InventoryFilterPill =
  | 'all'
  | 'has_warranty'
  | 'expiring_soon'
  | 'expired'
  | 'no_warranty'
  | 'insured'
  | 'lent_out';

interface WarrantyBadgeInfo {
  state: 'active' | 'expiring' | 'expired' | 'none';
  daysLeft: number | null;
  label: string;
  expiryDate: string | null;
}

function daysUntilDate(dateStr: string | null | undefined): number | null {
  if (!dateStr) return null;
  const parsed = new Date(`${dateStr.slice(0, 10)}T00:00:00`);
  if (Number.isNaN(parsed.getTime())) return null;
  const today = new Date();
  today.setHours(0, 0, 0, 0);
  return Math.round((parsed.getTime() - today.getTime()) / (1000 * 60 * 60 * 24));
}

function computeWarrantyInfo(item: AssetItem, linkedWarranties: WarrantyRecord[]): WarrantyBadgeInfo {
  const candidates: Array<{ daysLeft: number; expiryDate: string }> = [];

  for (const w of linkedWarranties) {
    const d = typeof w.daysLeft === 'number' ? w.daysLeft : daysUntilDate(w.expiryDate);
    if (d !== null && w.expiryDate) {
      candidates.push({ daysLeft: d, expiryDate: w.expiryDate });
    }
  }

  if (item.warrantyExpiry) {
    const d = daysUntilDate(item.warrantyExpiry);
    if (d !== null) {
      candidates.push({ daysLeft: d, expiryDate: item.warrantyExpiry });
    }
  }

  if (candidates.length === 0) {
    return { state: 'none', daysLeft: null, label: 'No warranty', expiryDate: null };
  }

  // Prefer active/expiring warranties (longest remaining), else most recently expired
  const nonExpired = candidates.filter((c) => c.daysLeft >= 0).sort((a, b) => b.daysLeft - a.daysLeft);
  const chosen = nonExpired.length > 0
    ? nonExpired[0]
    : candidates.sort((a, b) => b.daysLeft - a.daysLeft)[0];

  if (chosen.daysLeft < 0) {
    return {
      state: 'expired',
      daysLeft: chosen.daysLeft,
      label: `Expired ${Math.abs(chosen.daysLeft)}d`,
      expiryDate: chosen.expiryDate,
    };
  }
  if (chosen.daysLeft <= 30) {
    return {
      state: 'expiring',
      daysLeft: chosen.daysLeft,
      label: chosen.daysLeft === 0 ? 'Expires today' : `${chosen.daysLeft}d left`,
      expiryDate: chosen.expiryDate,
    };
  }
  return {
    state: 'active',
    daysLeft: chosen.daysLeft,
    label: `${chosen.daysLeft}d left`,
    expiryDate: chosen.expiryDate,
  };
}

function normalizeTab(raw: string | null): AssetsTab {
  if (!raw) return 'overview';
  if (raw === 'warranties') return 'inventory';
  if (VALID_TABS.includes(raw as AssetsTab)) return raw as AssetsTab;
  return 'overview';
}

export const AssetsPage: React.FC = () => {
  const qc = useQueryClient();
  const [searchParams, setSearchParams] = useSearchParams();
  const [activeCurrency] = useFinanceCurrency();
  const [isMobileSidebarOpen, setIsMobileSidebarOpen] = useState(false);

  const money = useCallback(
    (val: number | null | undefined, _currency?: string): string => {
      return formatCurrency(Number(val ?? 0), activeCurrency);
    },
    [activeCurrency]
  );

  const rawTab = searchParams.get('tab');
  const [tab, setTabState] = useState<AssetsTab>(() => {
    if (rawTab) return normalizeTab(rawTab);
    return normalizeTab(localStorage.getItem('lifesolver_assets_tab'));
  });

  const setTab = useCallback(
    (next: AssetsTab) => {
      setTabState(next);
      setSearchParams({ tab: next }, { replace: true });
      localStorage.setItem('lifesolver_assets_tab', next);
    },
    [setSearchParams]
  );

  useEffect(() => {
    if (!rawTab) return;
    const normalized = normalizeTab(rawTab);
    if (normalized !== tab) setTabState(normalized);
    if (normalized !== rawTab) {
      setSearchParams({ tab: normalized }, { replace: true });
    }
  }, [rawTab, tab, setSearchParams]);

  // Inventory filters & selection
  const [search, setSearch] = useState('');
  const [filterPill, setFilterPill] = useState<InventoryFilterPill>('all');
  const [selectedIds, setSelectedIds] = useState<string[]>([]);
  const [bulkPending, setBulkPending] = useState(false);

  const [toast, setToast] = useState<{ kind: 'ok' | 'err'; text: string } | null>(null);
  const notify = (text: string, kind: 'ok' | 'err' = 'ok') => {
    setToast({ kind, text });
    window.setTimeout(() => setToast(null), 3500);
  };

  // Modals & Detail Drawer
  const [editorOpen, setEditorOpen] = useState(false);
  const [editingItem, setEditingItem] = useState<AssetItem | null>(null);
  const [detailItemId, setDetailItemId] = useState<string | null>(null);
  const [qrItem, setQrItem] = useState<AssetItem | null>(null);
  const [checkoutItem, setCheckoutItem] = useState<AssetItem | null>(null);
  const [borrowerName, setBorrowerName] = useState('');
  const [borrowDueDate, setBorrowDueDate] = useState('');
  const [csvModalOpen, setCsvModalOpen] = useState(false);
  const [csvText, setCsvText] = useState('');

  // Maintenance quick-add form state
  const [maintForm, setMaintForm] = useState({
    inventoryId: '',
    title: '',
    logType: 'routine',
    dueDate: new Date().toISOString().slice(0, 10),
    recurrenceDays: '90',
    cost: '',
    provider: '',
  });

  // ── Data Queries (lazy-enabled per tab/modal to avoid unnecessary API bursts) ──
  const summaryQ = useQuery({
    queryKey: ['assets', 'summary'],
    queryFn: () => api.get<AssetsSummary>('/api/assets/summary'),
    enabled: tab === 'overview',
    staleTime: 1000 * 60 * 2,
  });
  const itemsQ = useQuery({
    queryKey: ['assets', 'inventory'],
    queryFn: () => api.get<{ items: AssetItem[] }>('/api/assets/inventory'),
    staleTime: 1000 * 60 * 2,
  });
  const labelsQ = useQuery({
    queryKey: ['assets', 'labels'],
    queryFn: () => api.get<{ labels: AssetLabel[] }>('/api/assets/labels'),
    enabled: editorOpen,
    staleTime: 1000 * 60 * 10,
  });
  const templatesQ = useQuery({
    queryKey: ['assets', 'templates'],
    queryFn: () => api.get<{ templates: AssetTemplate[] }>('/api/assets/templates'),
    enabled: editorOpen,
    staleTime: 1000 * 60 * 10,
  });
  const warrantiesQ = useQuery({
    queryKey: ['assets', 'warranties'],
    queryFn: () => api.get<{ warranties: WarrantyRecord[] }>('/api/assets/warranties'),
    enabled: tab === 'overview' || tab === 'inventory' || Boolean(detailItemId),
    staleTime: 1000 * 60 * 2,
  });
  const maintQ = useQuery({
    queryKey: ['assets', 'maintenance'],
    queryFn: () => api.get<{ logs: MaintenanceLog[] }>('/api/assets/maintenance'),
    enabled: tab === 'maintenance' || Boolean(detailItemId),
    staleTime: 1000 * 60 * 2,
  });
  const auditQ = useQuery({
    queryKey: ['assets', 'audit'],
    queryFn: () => api.get<{ logs: AssetAuditLog[] }>('/api/assets/audit'),
    enabled: tab === 'overview',
    staleTime: 1000 * 60 * 2,
  });

  const refreshAll = () => {
    void qc.invalidateQueries({ queryKey: ['assets'] });
  };

  const summary = summaryQ.data;
  const items = itemsQ.data?.items ?? [];
  const labels = labelsQ.data?.labels ?? [];
  const templates = templatesQ.data?.templates ?? [];
  const warranties = warrantiesQ.data?.warranties ?? [];
  const maintLogs = maintQ.data?.logs ?? [];
  const auditLogs = auditQ.data?.logs ?? [];

  const itemMap = useMemo(() => new Map(items.map((i) => [i.id, i])), [items]);
  const detailItem = useMemo(
    () => (detailItemId ? itemMap.get(detailItemId) ?? null : null),
    [detailItemId, itemMap]
  );

  // Index warranties per item for fast lookup
  const warrantiesByItem = useMemo(() => {
    const map = new Map<string, WarrantyRecord[]>();
    for (const w of warranties) {
      if (!w.inventoryId) continue;
      const list = map.get(w.inventoryId);
      if (list) list.push(w);
      else map.set(w.inventoryId, [w]);
    }
    return map;
  }, [warranties]);

  // Compute inline warranty status for every item
  const itemWarrantyMap = useMemo(() => {
    const map = new Map<string, WarrantyBadgeInfo>();
    for (const item of items) {
      map.set(item.id, computeWarrantyInfo(item, warrantiesByItem.get(item.id) ?? []));
    }
    return map;
  }, [items, warrantiesByItem]);

  // Drop deleted IDs from selection automatically
  useEffect(() => {
    if (selectedIds.length === 0) return;
    setSelectedIds((prev) => prev.filter((id) => itemMap.has(id)));
  }, [itemMap, selectedIds.length]);

  // Filter counts for pills
  const pillCounts = useMemo(() => {
    const counts: Record<InventoryFilterPill, number> = {
      all: items.length,
      has_warranty: 0,
      expiring_soon: 0,
      expired: 0,
      no_warranty: 0,
      insured: 0,
      lent_out: 0,
    };
    for (const item of items) {
      const w = itemWarrantyMap.get(item.id);
      if (w?.state === 'active' || w?.state === 'expiring') counts.has_warranty += 1;
      if (w?.state === 'expiring') counts.expiring_soon += 1;
      if (w?.state === 'expired') counts.expired += 1;
      if (!w || w.state === 'none') counts.no_warranty += 1;
      if (item.isInsured) counts.insured += 1;
      if (item.checkedOutTo || item.status === 'checked_out') counts.lent_out += 1;
    }
    return counts;
  }, [items, itemWarrantyMap]);

  const filteredItems = useMemo(() => {
    const q = search.trim().toLowerCase();
    return items.filter((item) => {
      const w = itemWarrantyMap.get(item.id);
      if (filterPill === 'has_warranty' && w?.state !== 'active' && w?.state !== 'expiring') return false;
      if (filterPill === 'expiring_soon' && w?.state !== 'expiring') return false;
      if (filterPill === 'expired' && w?.state !== 'expired') return false;
      if (filterPill === 'no_warranty' && w && w.state !== 'none') return false;
      if (filterPill === 'insured' && !item.isInsured) return false;
      if (filterPill === 'lent_out' && !item.checkedOutTo && item.status !== 'checked_out') return false;
      if (q) {
        const hay = [
          item.itemName,
          item.assetTag,
          item.brand,
          item.modelNumber,
          item.serialNumber,
          item.barcode,
          item.store,
          item.category,
          item.checkedOutTo,
          ...item.labels,
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }, [items, search, filterPill, itemWarrantyMap]);

  const activeReturnWindows = useMemo(
    () => items.filter((i) => i.returnDaysLeft !== null && i.returnDaysLeft >= 0 && i.returnDaysLeft <= 45),
    [items]
  );

  const toggleSelect = (id: string) => {
    setSelectedIds((prev) => (prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id]));
  };

  const toggleSelectAllFiltered = () => {
    const filteredIds = filteredItems.map((i) => i.id);
    const allSelected = filteredIds.length > 0 && filteredIds.every((id) => selectedIds.includes(id));
    if (allSelected) {
      setSelectedIds((prev) => prev.filter((id) => !filteredIds.includes(id)));
    } else {
      setSelectedIds((prev) => Array.from(new Set([...prev, ...filteredIds])));
    }
  };

  // ── Handlers ────────────────────────────────────────
  const handleSaveAsset = async (payload: Record<string, unknown>, id?: string) => {
    if (id) {
      await api.patch(`/api/assets/inventory/${id}`, payload);
      notify('Item updated.');
    } else {
      await api.post('/api/assets/inventory', payload);
      notify('Item added to inventory.');
    }
    refreshAll();
  };

  const handleDeleteAsset = async (item: AssetItem) => {
    if (!window.confirm(`Delete "${item.itemName}"?`)) return;
    await api.delete(`/api/assets/inventory/${item.id}`);
    notify('Item deleted.');
    refreshAll();
  };

  const handleBulkAction = async (action: 'mark_insured' | 'delete') => {
    if (selectedIds.length === 0) return;
    if (action === 'delete' && !window.confirm(`Delete ${selectedIds.length} selected item(s)?`)) return;
    setBulkPending(true);
    try {
      await api.post('/api/assets/inventory/bulk', {
        ids: selectedIds,
        action,
      });
      if (action === 'mark_insured') notify(`Marked ${selectedIds.length} item(s) as insured.`);
      else notify(`Deleted ${selectedIds.length} item(s).`);
      setSelectedIds([]);
      refreshAll();
    } catch (err) {
      notify(err instanceof Error ? err.message : 'Bulk action failed.', 'err');
    } finally {
      setBulkPending(false);
    }
  };

  const handleBulkRecallCheck = async () => {
    if (selectedIds.length === 0) return;
    setBulkPending(true);
    try {
      let totalMatches = 0;
      for (const id of selectedIds) {
        const res = await api.post<RecallCheckResponse>('/api/assets/recalls/check', {
          inventoryId: id,
          autoFlag: true,
        });
        totalMatches += Array.isArray(res.matches) ? res.matches.length : 0;
      }
      if (totalMatches > 0) {
        notify(`Safety check found ${totalMatches} notice(s) across ${selectedIds.length} item(s).`, 'err');
      } else {
        notify(`Checked ${selectedIds.length} item(s); no safety notices matched.`);
      }
      refreshAll();
    } catch (err) {
      notify(err instanceof Error ? err.message : 'Safety check failed.', 'err');
    } finally {
      setBulkPending(false);
    }
  };

  const handleCheckout = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!checkoutItem || !borrowerName.trim()) return;
    await api.post(`/api/assets/inventory/${checkoutItem.id}/checkout`, {
      checkedOutTo: borrowerName.trim(),
      dueBackAt: borrowDueDate || null,
    });
    setCheckoutItem(null);
    setBorrowerName('');
    setBorrowDueDate('');
    notify('Item marked as lent out.');
    refreshAll();
  };

  const handleCheckin = async (item: AssetItem) => {
    await api.post(`/api/assets/inventory/${item.id}/checkin`, {});
    notify('Item marked as returned.');
    refreshAll();
  };

  const handleExportCsv = async () => {
    const token = localStorage.getItem('ls_token');
    const res = await fetch('/api/assets/inventory/export/csv', {
      headers: token ? { Authorization: `Bearer ${token}` } : {},
    });
    if (!res.ok) return notify('CSV export failed.', 'err');
    const blob = await res.blob();
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `lifesolver-assets-${new Date().toISOString().slice(0, 10)}.csv`;
    a.click();
    URL.revokeObjectURL(url);
    notify('CSV exported.');
  };

  const handleImportCsv = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      const res = await api.post<{ imported: number }>('/api/assets/inventory/import/csv', { csv: csvText });
      notify(`Imported ${res.imported} item(s).`);
      setCsvText('');
      setCsvModalOpen(false);
      refreshAll();
    } catch (err) {
      notify(err instanceof Error ? err.message : 'Import failed', 'err');
    }
  };

  const handleOwnershipReport = async (item: AssetItem) => {
    try {
      const bundle = await api.get<{
        item: AssetItem;
        location: AssetLocation | null;
        warranties: WarrantyRecord[];
        maintenance: MaintenanceLog[];
      }>(`/api/assets/inventory/${item.id}/provenance`);
      exportProvenancePackPdf(bundle);
      notify('Ownership Report generated.');
    } catch (err) {
      notify(err instanceof Error ? err.message : 'Failed to export report.', 'err');
    }
  };

  const inputCls =
    'rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-2 text-xs text-text-primary placeholder:text-text-tertiary outline-none transition focus:border-cyan-500';
  const btnPrimary =
    'td-pressable inline-flex items-center gap-1.5 rounded-xl bg-cyan-600 px-3.5 py-2 text-xs font-semibold text-white transition hover:bg-cyan-700 cursor-pointer disabled:opacity-50';
  const btnSecondary =
    'td-pressable inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-primary-default px-3 py-1.5 text-xs font-semibold text-text-primary transition hover:bg-background-secondary-hover cursor-pointer disabled:opacity-50';

  const qrBarcodeCode = qrItem ? qrItem.barcode || qrItem.assetTag || qrItem.id.slice(0, 12) : '';
  const qrBarcodeData = useMemo(
    () => (qrBarcodeCode ? buildBarcodeBars(qrBarcodeCode) : null),
    [qrBarcodeCode]
  );

  const allFilteredSelected =
    filteredItems.length > 0 && filteredItems.every((i) => selectedIds.includes(i.id));

  const warrantyCoveragePct =
    items.length > 0 ? Math.min(100, Math.round((pillCounts.has_warranty / items.length) * 100)) : 0;

  const expiringTotal = summary?.expiringWarranties30 ?? pillCounts.expiring_soon;

  const filterPills: Array<{ id: InventoryFilterPill; label: string }> = [
    { id: 'all', label: 'All' },
    { id: 'has_warranty', label: 'Has Warranty' },
    { id: 'expiring_soon', label: 'Expiring Soon' },
    { id: 'expired', label: 'Expired' },
    { id: 'no_warranty', label: 'No Warranty' },
    { id: 'insured', label: 'Insured' },
    { id: 'lent_out', label: 'Lent Out' },
  ];

  return (
    <div className="flex h-screen overflow-hidden bg-background-secondary-default text-text-primary font-sans">
      {/* Secondary Inner Sidebar */}
      <AssetsSidebar
        activeTab={tab}
        onSelectTab={setTab}
        expiringCount={expiringTotal}
        isMobileOpen={isMobileSidebarOpen}
        onCloseMobile={() => setIsMobileSidebarOpen(false)}
      />

      {/* Right Main Column */}
      <div className="flex-1 flex flex-col min-w-0 overflow-hidden">
        <AssetsTopNav
          activeTab={tab}
          onSelectTab={setTab}
          onOpenMobileSidebar={() => setIsMobileSidebarOpen(true)}
          onAddAsset={() => {
            setEditingItem(null);
            setEditorOpen(true);
          }}
          onExportPdf={() => exportInsuranceInventoryPdf(items, [])}
          expiringCount={expiringTotal}
        />

        {/* Scrollable Content Workspace */}
        <main className="flex-1 overflow-y-auto p-4 md:p-5">
          {/* Toast */}
          {toast && (
            <div
              role="status"
              className={`td-popover-enter fixed bottom-5 right-5 z-50 flex items-center gap-2 rounded-xl border px-4 py-2.5 text-xs font-semibold shadow-sidebar ${
                toast.kind === 'err'
                  ? 'border-rose-500/30 bg-rose-600 text-white'
                  : 'border-emerald-500/30 bg-zinc-900 text-emerald-300'
              }`}
            >
              {toast.kind === 'err' ? (
                <AlertTriangle className="size-3.5 shrink-0" />
              ) : (
                <CheckCircle2 className="size-3.5 shrink-0" />
              )}
              {toast.text}
            </div>
          )}

          {/* ── OVERVIEW TAB ── */}
          {tab === 'overview' && (
            <div className="max-w-6xl mx-auto space-y-4">
              <div data-tour="assets-overview-kpis" className="grid grid-cols-2 lg:grid-cols-4 gap-3">
                <AstryxSurface variant="elevated" className="p-3.5">
                  <div className="text-[11px] font-medium text-text-tertiary">Portfolio Value</div>
                  <div className="mt-1 text-lg sm:text-xl font-bold font-mono tabular-nums text-text-primary">
                    <FlipCounter value={money(summary?.totalCurrentValue ?? 0)} />
                  </div>
                  <div className="mt-0.5 text-[11px] text-text-tertiary font-mono tabular-nums truncate">
                    Cost: {money(summary?.totalPurchaseCost ?? 0)} · Dep: -{money(summary?.depreciationDelta ?? 0)}
                  </div>
                </AstryxSurface>

                <AstryxSurface variant="elevated" className="p-3.5">
                  <div className="text-[11px] font-medium text-text-tertiary">Active Items</div>
                  <div className="mt-1 text-lg sm:text-xl font-bold font-mono tabular-nums text-text-primary flex items-baseline gap-2">
                    <FlipCounter value={summary?.totalItems ?? items.length} />
                    {(summary?.kitCount ?? 0) > 0 && (
                      <span className="text-[11px] font-medium text-sky-600 dark:text-sky-400">
                        {summary?.kitCount} bundles
                      </span>
                    )}
                  </div>
                  <div className="mt-0.5 text-[11px] text-text-tertiary">
                    {pillCounts.insured} insured · {summary?.checkedOutCount ?? pillCounts.lent_out} lent out
                  </div>
                </AstryxSurface>

                <AstryxSurface variant="elevated" className="p-3.5">
                  <div className="text-[11px] font-medium text-text-tertiary">Warranties Expiring (30d)</div>
                  <div className="mt-1 text-lg sm:text-xl font-bold font-mono tabular-nums text-amber-600 dark:text-amber-400">
                    <FlipCounter value={expiringTotal} />
                  </div>
                  <div className="mt-0.5 text-[11px] text-text-tertiary">
                    {pillCounts.has_warranty} active · {summary?.returnWindowsSoon ?? 0} returns closing
                  </div>
                </AstryxSurface>

                <AstryxSurface variant="elevated" className="p-3.5">
                  <div className="text-[11px] font-medium text-text-tertiary">Maintenance Due</div>
                  <div className="mt-1 text-lg sm:text-xl font-bold font-mono tabular-nums text-cyan-600 dark:text-cyan-400">
                    <FlipCounter value={summary?.maintenanceDue ?? 0} />
                  </div>
                  <div className="mt-0.5 text-[11px] text-text-tertiary font-mono tabular-nums">
                    Spend: {money(summary?.totalMaintenanceSpend ?? 0)}
                  </div>
                </AstryxSurface>
              </div>

              <div data-tour="assets-overview-coverage" className="grid grid-cols-1 lg:grid-cols-3 gap-3.5">
                {/* Compact Warranty & Value Snapshot */}
                <SpotlightCard
                  spotlightColor="rgba(14, 165, 233, 0.12)"
                  className="lg:col-span-2 rounded-2xl border border-border-button-default bg-background-primary-default/90 shadow-card"
                >
                  <div className="p-4 space-y-3">
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <div>
                        <h2 className="text-sm font-bold flex items-center gap-2 text-text-primary">
                          <ShieldCheck className="size-4 text-emerald-500" />
                          Warranty &amp; Value Snapshot
                        </h2>
                        <p className="text-[11px] text-text-tertiary mt-0.5">
                          Track protection status and insured value across your items
                        </p>
                      </div>
                      <button
                        type="button"
                        onClick={() => {
                          setFilterPill('expiring_soon');
                          setTab('inventory');
                        }}
                        className="inline-flex items-center gap-1 rounded-full bg-background-secondary-default border border-separator-border px-2.5 py-1 text-[11px] font-semibold text-text-secondary hover:text-text-primary transition-colors cursor-pointer"
                      >
                        <span>View in Inventory</span>
                        <ArrowRight className="size-3" />
                      </button>
                    </div>

                    <div className="grid grid-cols-3 gap-2.5 text-xs">
                      <AstryxSurface variant="inset" className="p-2.5">
                        <div className="text-text-tertiary text-[11px]">Insured Value</div>
                        <div className="mt-0.5 font-mono font-bold tabular-nums text-text-primary truncate">
                          {money(summary?.insuredValue ?? 0)}
                        </div>
                      </AstryxSurface>
                      <AstryxSurface variant="inset" className="p-2.5">
                        <div className="text-text-tertiary text-[11px]">With Warranty</div>
                        <div className="mt-0.5 font-mono font-bold tabular-nums text-emerald-600 dark:text-emerald-400">
                          {pillCounts.has_warranty}
                        </div>
                      </AstryxSurface>
                      <AstryxSurface variant="inset" className="p-2.5">
                        <div className="text-text-tertiary text-[11px]">Expired</div>
                        <div className="mt-0.5 font-mono font-bold tabular-nums text-text-secondary">
                          {pillCounts.expired}
                        </div>
                      </AstryxSurface>
                    </div>

                    <div className="space-y-1">
                      <div className="flex items-center justify-between text-[11px] text-text-tertiary">
                        <span>Active Warranty Coverage</span>
                        <span className="font-mono font-semibold text-text-primary tabular-nums">
                          {warrantyCoveragePct}% ({pillCounts.has_warranty}/{items.length})
                        </span>
                      </div>
                      <div
                        role="progressbar"
                        aria-valuenow={warrantyCoveragePct}
                        aria-valuemin={0}
                        aria-valuemax={100}
                        className="h-2 w-full rounded-full bg-background-secondary-default border border-separator-border overflow-hidden"
                      >
                        <div
                          className="h-full bg-linear-to-r from-sky-500 to-emerald-500 transition-all duration-300"
                          style={{ width: `${warrantyCoveragePct}%` }}
                        />
                      </div>
                    </div>
                  </div>
                </SpotlightCard>

                {/* Attention Needed */}
                <AstryxSurface variant="elevated" className="p-4 space-y-2.5">
                  <h2 className="text-sm font-bold flex items-center gap-2 text-text-primary">
                    <ShieldAlert className="size-4 text-rose-500" /> Attention Needed
                  </h2>
                  <div className="space-y-1.5 text-xs">
                    <div className="flex justify-between items-center py-1.5 border-b border-separator-border">
                      <span className="text-text-secondary">Expiring Warranties</span>
                      <span className="font-mono font-bold text-amber-600 dark:text-amber-400 tabular-nums">
                        {expiringTotal}
                      </span>
                    </div>
                    <div className="flex justify-between items-center py-1.5 border-b border-separator-border">
                      <span className="text-text-secondary">Low-Stock Supplies</span>
                      <span className="font-mono font-bold text-amber-600 dark:text-amber-400 tabular-nums">
                        {summary?.lowStockCount ?? 0}
                      </span>
                    </div>
                    <div className="flex justify-between items-center py-1.5 border-b border-separator-border">
                      <span className="text-text-secondary">Safety Notices</span>
                      <span className="font-mono font-bold text-rose-600 dark:text-rose-400 tabular-nums">
                        {summary?.recallAlertCount ?? 0}
                      </span>
                    </div>
                    <div className="flex justify-between items-center py-1">
                      <span className="text-text-secondary">Lent Out</span>
                      <span className="font-mono font-bold text-text-primary tabular-nums">
                        {pillCounts.lent_out}
                      </span>
                    </div>
                  </div>
                </AstryxSurface>
              </div>

              {/* Active Return Windows + Recent Activity */}
              <div className="grid grid-cols-1 lg:grid-cols-2 gap-3.5">
                <AstryxSurface variant="elevated" className="p-4">
                  <h2 className="text-sm font-bold mb-2.5 flex items-center gap-2 text-text-primary">
                    <Clock className="size-4 text-amber-500" /> Upcoming Return Windows
                  </h2>
                  {activeReturnWindows.length === 0 ? (
                    <p className="text-xs text-text-tertiary">
                      No return deadlines closing in the next 45 days.
                    </p>
                  ) : (
                    <div className="space-y-1.5">
                      {activeReturnWindows.slice(0, 6).map((item) => (
                        <button
                          key={item.id}
                          type="button"
                          onClick={() => setDetailItemId(item.id)}
                          className="td-row-settle w-full flex items-center justify-between rounded-xl border border-separator-border bg-background-secondary-default/40 px-3 py-2 text-left text-xs hover:bg-background-secondary-hover transition-colors cursor-pointer"
                        >
                          <div className="min-w-0">
                            <div className="font-semibold text-text-primary truncate">{item.itemName}</div>
                            <div className="text-[11px] text-text-tertiary truncate">
                              {item.store || 'Store'} · Deadline {item.returnDeadline}
                            </div>
                          </div>
                          <span
                            className={cx(
                              'shrink-0 font-mono font-bold px-2 py-0.5 rounded-full text-[10.5px] tabular-nums',
                              (item.returnDaysLeft ?? 99) <= 3
                                ? 'bg-rose-500/15 text-rose-700 dark:text-rose-300'
                                : 'bg-amber-500/15 text-amber-700 dark:text-amber-300'
                            )}
                          >
                            {item.returnDaysLeft}d left
                          </span>
                        </button>
                      ))}
                    </div>
                  )}
                </AstryxSurface>

                <AstryxSurface variant="elevated" className="p-4">
                  <h2 className="text-sm font-bold mb-2.5 text-text-primary">Recent Activity</h2>
                  {auditLogs.length === 0 ? (
                    <p className="text-xs text-text-tertiary">No recent activity logged yet.</p>
                  ) : (
                    <div className="space-y-1.5">
                      {auditLogs.slice(0, 6).map((log) => (
                        <div
                          key={log.id}
                          className="flex items-start justify-between gap-2 text-xs border-b border-separator-border pb-1.5 last:border-0 last:pb-0"
                        >
                          <span className="text-text-secondary">{log.summary}</span>
                          <span className="shrink-0 font-mono text-[10px] text-text-tertiary tabular-nums">
                            {(log.createdAt || '').slice(0, 10)}
                          </span>
                        </div>
                      ))}
                    </div>
                  )}
                </AstryxSurface>
              </div>

              {/* Subtle pointer to Private Document Vault in Second Mind */}
              <Link
                to="/mind?view=vault"
                className="flex items-center justify-between gap-3 rounded-2xl border border-separator-border bg-background-primary-default/80 px-4 py-3 text-xs hover:bg-background-secondary-hover transition-colors"
              >
                <div className="flex items-center gap-2.5 min-w-0">
                  <div className="flex size-7 items-center justify-center rounded-lg bg-violet-500/12 text-violet-600 dark:text-violet-400 shrink-0">
                    <Lock className="size-3.5" />
                  </div>
                  <div className="min-w-0">
                    <span className="font-semibold text-text-primary">Private Document Vault</span>
                    <span className="text-text-tertiary ml-1.5">
                      has moved to <strong className="text-text-secondary">Second Mind → Private Vault</strong>
                    </span>
                  </div>
                </div>
                <ArrowRight className="size-4 text-text-tertiary shrink-0" />
              </Link>
            </div>
          )}

          {/* ── INVENTORY TAB (Warranties merged inline!) ── */}
          {tab === 'inventory' && (
            <div className="max-w-6xl mx-auto space-y-3 pb-20">
              {/* Compact Search & Actions Bar */}
              <div data-tour="assets-inventory-toolbar" className="space-y-2.5">
                <AstryxSurface variant="elevated" className="p-2.5 flex flex-col sm:flex-row sm:items-center gap-2">
                  <div className="relative flex-1 min-w-0">
                    <Search className="size-3.5 text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2" />
                    <input
                      className={`${inputCls} w-full pl-9 py-1.5`}
                      placeholder="Search name, brand, serial, barcode, borrower, tag..."
                      value={search}
                      onChange={(e) => setSearch(e.target.value)}
                    />
                  </div>
                  <div className="flex items-center gap-1.5 shrink-0">
                    {filteredItems.length > 0 && (
                      <button type="button" onClick={toggleSelectAllFiltered} className={btnSecondary}>
                        {allFilteredSelected ? (
                          <CheckSquare className="size-3.5 text-cyan-600 dark:text-cyan-400" />
                        ) : (
                          <Square className="size-3.5 text-text-tertiary" />
                        )}
                        <span className="hidden sm:inline">{allFilteredSelected ? 'Deselect' : 'Select All'}</span>
                      </button>
                    )}
                    <button type="button" onClick={handleExportCsv} className={btnSecondary}>
                      <Download className="size-3.5" />
                      <span>CSV</span>
                    </button>
                    <button type="button" onClick={() => setCsvModalOpen(true)} className={btnSecondary}>
                      <Upload className="size-3.5" />
                      <span>Import</span>
                    </button>
                  </div>
                </AstryxSurface>

                {/* Horizontal Filter Pills (Warranty + Status) */}
                <div className="flex items-center gap-1.5 overflow-x-auto no-scrollbar pb-0.5">
                  {filterPills.map((pill) => {
                    const active = filterPill === pill.id;
                    const count = pillCounts[pill.id];
                    return (
                      <button
                        key={pill.id}
                        type="button"
                        onClick={() => setFilterPill(pill.id)}
                        className={cx(
                          'shrink-0 inline-flex items-center gap-1.5 rounded-full border px-3 py-1 text-[11px] font-semibold transition-colors cursor-pointer td-pressable',
                          active
                            ? 'border-cyan-500/40 bg-cyan-500/12 text-cyan-700 dark:text-cyan-300 shadow-2xs'
                            : 'border-separator-border bg-background-primary-default text-text-secondary hover:text-text-primary hover:bg-background-secondary-hover'
                        )}
                      >
                        <span>{pill.label}</span>
                        <span
                          className={cx(
                            'rounded-full px-1.5 py-0.2 font-mono text-[10px] tabular-nums',
                            active
                              ? 'bg-cyan-500/20 text-cyan-700 dark:text-cyan-200'
                              : 'bg-background-secondary-default text-text-tertiary'
                          )}
                        >
                          {count}
                        </span>
                      </button>
                    );
                  })}
                </div>
              </div>

              {/* Compact Sleek Inventory Rows */}
              <div data-tour="assets-inventory-grid">
                {filteredItems.length === 0 ? (
                  <AstryxSurface variant="elevated" className="py-8 px-4 text-center space-y-2">
                    <PackageCheck className="size-7 mx-auto text-text-tertiary" />
                    <p className="text-sm font-semibold text-text-primary">No matching items</p>
                    <p className="text-xs text-text-tertiary">
                      {items.length === 0
                        ? 'Add your first item to start tracking value and warranties.'
                        : 'Try clearing the search or picking a different filter.'}
                    </p>
                  </AstryxSurface>
                ) : (
                  <div className="space-y-2">
                    {filteredItems.map((item) => {
                      const isSelected = selectedIds.includes(item.id);
                      const wInfo = itemWarrantyMap.get(item.id) ?? {
                        state: 'none',
                        daysLeft: null,
                        label: 'No warranty',
                        expiryDate: null,
                      };
                      const warrantyBadgeCls =
                        wInfo.state === 'expiring'
                          ? 'bg-amber-500/15 text-amber-700 dark:text-amber-300 border-amber-500/25'
                          : wInfo.state === 'active'
                            ? 'bg-emerald-500/12 text-emerald-700 dark:text-emerald-300 border-emerald-500/25'
                            : wInfo.state === 'expired'
                              ? 'bg-rose-500/12 text-rose-700 dark:text-rose-300 border-rose-500/25'
                              : 'bg-background-secondary-default text-text-tertiary border-separator-border';

                      return (
                        <AstryxSurface
                          key={item.id}
                          variant="elevated"
                          className={cx(
                            'td-row-settle p-3.5 flex flex-col md:flex-row md:items-center justify-between gap-2.5 transition-shadow',
                            isSelected && 'ring-2 ring-cyan-500/60 border-cyan-500/60'
                          )}
                        >
                          {/* Left: Checkbox + Name + Meta */}
                          <div className="flex items-start md:items-center gap-2.5 min-w-0 flex-1">
                            <input
                              type="checkbox"
                              checked={isSelected}
                              onChange={() => toggleSelect(item.id)}
                              aria-label={`Select ${item.itemName}`}
                              className="mt-1 md:mt-0 size-4 rounded accent-cyan-600 cursor-pointer shrink-0"
                            />
                            <div className="min-w-0 flex-1">
                              <div className="flex items-center gap-1.5 flex-wrap">
                                <button
                                  type="button"
                                  onClick={() => setDetailItemId(item.id)}
                                  className="text-left text-[13.5px] font-bold text-text-primary hover:text-cyan-600 dark:hover:text-cyan-400 truncate transition-colors cursor-pointer"
                                >
                                  {item.itemName}
                                </button>
                                {item.assetTag && (
                                  <span className="font-mono text-[10px] font-semibold px-1.5 py-0.5 rounded bg-background-secondary-default text-text-tertiary border border-separator-border">
                                    {item.assetTag}
                                  </span>
                                )}
                                {item.isKit && (
                                  <span className="text-[10px] font-semibold px-1.5 py-0.5 rounded bg-sky-500/12 text-sky-700 dark:text-sky-300">
                                    Bundle
                                  </span>
                                )}
                                {item.isLowStock && (
                                  <span className="text-[10px] font-semibold px-1.5 py-0.5 rounded bg-rose-500/15 text-rose-700 dark:text-rose-300">
                                    Low Stock
                                  </span>
                                )}
                                {item.recallStatus === 'recalled' && (
                                  <span className="text-[10px] font-semibold px-1.5 py-0.5 rounded bg-rose-600 text-white">
                                    Safety Notice
                                  </span>
                                )}
                              </div>
                              <div className="mt-0.5 flex flex-wrap items-center gap-x-2 gap-y-0.5 text-[11px] text-text-tertiary">
                                <span>
                                  {[item.brand, item.category].filter(Boolean).join(' · ') || 'Uncategorized'}
                                </span>
                                {(item.quantity ?? 1) > 1 && (
                                  <span className="font-mono tabular-nums">· Qty {item.quantity}</span>
                                )}
                                {item.checkedOutTo && (
                                  <span className="text-amber-700 dark:text-amber-300 font-medium">
                                    · Lent to {item.checkedOutTo}
                                    {item.dueBackAt ? ` (due ${item.dueBackAt})` : ''}
                                  </span>
                                )}
                              </div>
                            </div>
                          </div>

                          {/* Middle: Compact Status Badges + Price */}
                          <div className="flex flex-wrap md:flex-nowrap items-center gap-2 pl-6 md:pl-0 shrink-0">
                            <button
                              type="button"
                              onClick={() => setDetailItemId(item.id)}
                              title={wInfo.expiryDate ? `Warranty expires ${wInfo.expiryDate}` : 'Click to add warranty'}
                              className={cx(
                                'inline-flex items-center gap-1 rounded-full border px-2 py-0.5 font-mono text-[10.5px] font-semibold tabular-nums cursor-pointer',
                                warrantyBadgeCls
                              )}
                            >
                              <ShieldCheck className="size-3 shrink-0" />
                              <span>{wInfo.label}</span>
                            </button>

                            {item.isInsured && (
                              <span className="inline-flex items-center rounded-full bg-emerald-500/12 px-2 py-0.5 text-[10px] font-semibold text-emerald-700 dark:text-emerald-300">
                                Insured
                              </span>
                            )}

                            <div className="min-w-[82px] text-right font-mono text-xs font-bold tabular-nums text-text-primary">
                              {money(item.estimatedValue, item.currency || 'BDT')}
                            </div>
                          </div>

                          {/* Right: Compact Icon Actions */}
                          <div className="flex items-center gap-0.5 pl-6 md:pl-1.5 md:border-l md:border-separator-border shrink-0">
                            <button
                              type="button"
                              onClick={() => setDetailItemId(item.id)}
                              title="Details & Warranties"
                              aria-label={`View details for ${item.itemName}`}
                              className="td-pressable p-1.5 rounded-lg text-text-secondary hover:bg-background-secondary-hover hover:text-text-primary cursor-pointer"
                            >
                              <Eye className="size-3.5" />
                            </button>
                            <button
                              type="button"
                              onClick={() => {
                                setEditingItem(item);
                                setEditorOpen(true);
                              }}
                              title="Edit"
                              aria-label={`Edit ${item.itemName}`}
                              className="td-pressable p-1.5 rounded-lg text-text-secondary hover:bg-background-secondary-hover hover:text-text-primary cursor-pointer"
                            >
                              <Edit3 className="size-3.5" />
                            </button>
                            <button
                              type="button"
                              onClick={() => setQrItem(item)}
                              title="Tag / QR Code"
                              aria-label={`Print tag for ${item.itemName}`}
                              className="td-pressable p-1.5 rounded-lg text-amber-500 hover:bg-amber-500/10 cursor-pointer"
                            >
                              <QrCode className="size-3.5" />
                            </button>
                            <button
                              type="button"
                              onClick={() => handleOwnershipReport(item)}
                              title="Ownership Report PDF"
                              aria-label={`Export Ownership Report for ${item.itemName}`}
                              className="td-pressable p-1.5 rounded-lg text-sky-500 hover:bg-sky-500/10 cursor-pointer"
                            >
                              <FileDown className="size-3.5" />
                            </button>
                            {item.checkedOutTo ? (
                              <button
                                type="button"
                                onClick={() => handleCheckin(item)}
                                title="Mark Returned"
                                aria-label={`Mark ${item.itemName} returned`}
                                className="td-pressable p-1.5 rounded-lg text-emerald-500 hover:bg-emerald-500/10 cursor-pointer"
                              >
                                <ArrowDownLeft className="size-3.5" />
                              </button>
                            ) : (
                              <button
                                type="button"
                                onClick={() => setCheckoutItem(item)}
                                title="Lend Out"
                                aria-label={`Lend out ${item.itemName}`}
                                className="td-pressable p-1.5 rounded-lg text-amber-500 hover:bg-amber-500/10 cursor-pointer"
                              >
                                <ArrowUpRight className="size-3.5" />
                              </button>
                            )}
                            <button
                              type="button"
                              onClick={() => handleDeleteAsset(item)}
                              title="Delete"
                              aria-label={`Delete ${item.itemName}`}
                              className="td-pressable p-1.5 rounded-lg text-rose-500 hover:bg-rose-500/10 cursor-pointer"
                            >
                              <Trash2 className="size-3.5" />
                            </button>
                          </div>
                        </AstryxSurface>
                      );
                    })}
                  </div>
                )}
              </div>

              {/* Floating Batch Selection Dock */}
              <AssetBatchDock
                selectedCount={selectedIds.length}
                locations={[]}
                isPending={bulkPending}
                onMarkInsured={() => void handleBulkAction('mark_insured')}
                onAssignLocation={() => undefined}
                onCheckRecalls={() => void handleBulkRecallCheck()}
                onDeleteSelected={() => void handleBulkAction('delete')}
                onClearSelection={() => setSelectedIds([])}
              />
            </div>
          )}

          {/* ── MAINTENANCE TAB ── */}
          {tab === 'maintenance' && (
            <div
              data-tour="assets-maintenance-view"
              className="max-w-6xl mx-auto grid grid-cols-1 lg:grid-cols-[320px_1fr] gap-4 items-start"
            >
              <AstryxSurface variant="elevated" className="p-4">
                <form
                  className="space-y-2.5"
                  onSubmit={async (e) => {
                    e.preventDefault();
                    if (!maintForm.title.trim()) return;
                    await api.post('/api/assets/maintenance', {
                      inventoryId: maintForm.inventoryId || null,
                      title: maintForm.title.trim(),
                      logType: maintForm.logType,
                      dueDate: maintForm.dueDate || null,
                      recurrenceDays: maintForm.recurrenceDays ? parseInt(maintForm.recurrenceDays, 10) : null,
                      cost: maintForm.cost ? Number(maintForm.cost) : 0,
                      provider: maintForm.provider || null,
                    });
                    setMaintForm({
                      inventoryId: '',
                      title: '',
                      logType: 'routine',
                      dueDate: new Date().toISOString().slice(0, 10),
                      recurrenceDays: '90',
                      cost: '',
                      provider: '',
                    });
                    notify('Maintenance scheduled.');
                    refreshAll();
                  }}
                >
                  <h2 className="text-sm font-bold text-text-primary flex items-center gap-2">
                    <Wrench className="size-4 text-cyan-500" /> Schedule Care / Repair
                  </h2>
                  <select
                    className={`${inputCls} w-full`}
                    value={maintForm.inventoryId}
                    onChange={(e) => setMaintForm({ ...maintForm, inventoryId: e.target.value })}
                  >
                    <option value="">General Home / Item</option>
                    {items.map((i) => (
                      <option key={i.id} value={i.id}>
                        {i.itemName}
                      </option>
                    ))}
                  </select>
                  <input
                    className={`${inputCls} w-full`}
                    placeholder="Task (e.g. AC Filter Cleaning)"
                    value={maintForm.title}
                    onChange={(e) => setMaintForm({ ...maintForm, title: e.target.value })}
                    required
                  />
                  <select
                    className={`${inputCls} w-full`}
                    value={maintForm.logType}
                    onChange={(e) => setMaintForm({ ...maintForm, logType: e.target.value })}
                  >
                    <option value="routine">Routine Upkeep</option>
                    <option value="repair">Repair</option>
                    <option value="inspection">Inspection</option>
                    <option value="calibration">Calibration</option>
                    <option value="upgrade">Upgrade</option>
                  </select>
                  <div className="grid grid-cols-2 gap-2">
                    <input
                      type="date"
                      className={inputCls}
                      value={maintForm.dueDate}
                      onChange={(e) => setMaintForm({ ...maintForm, dueDate: e.target.value })}
                    />
                    <input
                      type="number"
                      className={`${inputCls} font-mono tabular-nums`}
                      placeholder="Repeat (days)"
                      value={maintForm.recurrenceDays}
                      onChange={(e) => setMaintForm({ ...maintForm, recurrenceDays: e.target.value })}
                    />
                  </div>
                  <div className="grid grid-cols-2 gap-2">
                    <input
                      type="number"
                      step="0.01"
                      className={`${inputCls} font-mono tabular-nums`}
                      placeholder="Cost"
                      value={maintForm.cost}
                      onChange={(e) => setMaintForm({ ...maintForm, cost: e.target.value })}
                    />
                    <input
                      className={inputCls}
                      placeholder="Provider"
                      value={maintForm.provider}
                      onChange={(e) => setMaintForm({ ...maintForm, provider: e.target.value })}
                    />
                  </div>
                  <button type="submit" className={`${btnPrimary} w-full justify-center`}>
                    <Plus className="size-3.5" /> Add Schedule
                  </button>
                </form>
              </AstryxSurface>

              <div className="space-y-2">
                {maintLogs.length === 0 ? (
                  <AstryxSurface variant="elevated" className="py-8 px-4 text-center space-y-1.5">
                    <Wrench className="size-6 mx-auto text-text-tertiary" />
                    <p className="text-sm font-semibold text-text-primary">No maintenance scheduled yet</p>
                    <p className="text-xs text-text-tertiary">
                      Add recurring upkeep or repairs on the left to stay ahead of breakdowns.
                    </p>
                  </AstryxSurface>
                ) : (
                  maintLogs.map((m) => (
                    <AstryxSurface
                      key={m.id}
                      variant="elevated"
                      className="td-row-settle p-3.5 flex flex-wrap items-center justify-between gap-2.5"
                    >
                      <div className="text-xs space-y-0.5 min-w-0">
                        <div className="font-bold flex flex-wrap items-center gap-2 text-text-primary">
                          <span className="truncate">{m.title}</span>
                          <span className="rounded bg-background-secondary-default px-1.5 py-0.5 text-[10px] capitalize text-text-secondary border border-separator-border">
                            {m.logType}
                          </span>
                          <span
                            className={cx(
                              'rounded px-1.5 py-0.5 text-[10px] capitalize font-semibold',
                              m.status === 'completed'
                                ? 'bg-emerald-500/15 text-emerald-700 dark:text-emerald-300'
                                : 'bg-amber-500/15 text-amber-700 dark:text-amber-300'
                            )}
                          >
                            {m.status}
                          </span>
                        </div>
                        <div className="text-[11px] text-text-tertiary font-mono tabular-nums">
                          {m.inventoryId ? `${itemMap.get(m.inventoryId)?.itemName || 'Item'} · ` : ''}
                          {m.dueDate ? `Due ${m.dueDate}` : ''}
                          {m.recurrenceDays ? ` · Every ${m.recurrenceDays}d` : ''}
                          {m.cost ? ` · ${money(m.cost)}` : ''}
                        </div>
                      </div>
                      <div className="flex items-center gap-1.5 shrink-0">
                        {m.status !== 'completed' && (
                          <>
                            <button
                              type="button"
                              onClick={async () => {
                                try {
                                  await api.post(`/api/assets/maintenance/${m.id}/create-task`, {});
                                  notify(`"${m.title}" sent to Planner.`);
                                } catch (err) {
                                  notify(
                                    err instanceof Error ? err.message : 'Failed to create Planner task.',
                                    'err'
                                  );
                                }
                              }}
                              className={btnSecondary}
                            >
                              <CalendarPlus className="size-3.5 text-sky-500" /> Planner
                            </button>
                            <button
                              type="button"
                              onClick={async () => {
                                await api.post(`/api/assets/maintenance/${m.id}/complete`, {});
                                notify(m.recurrenceDays ? 'Completed & next cycle scheduled.' : 'Marked complete.');
                                refreshAll();
                              }}
                              className={btnSecondary}
                            >
                              <Check className="size-3.5 text-emerald-500" /> Done
                            </button>
                          </>
                        )}
                        <button
                          type="button"
                          aria-label={`Delete maintenance task ${m.title}`}
                          onClick={async () => {
                            await api.delete(`/api/assets/maintenance/${m.id}`);
                            refreshAll();
                          }}
                          className="p-1.5 text-rose-500 hover:bg-rose-500/10 rounded-lg cursor-pointer"
                        >
                          <Trash2 className="size-3.5" />
                        </button>
                      </div>
                    </AstryxSurface>
                  ))
                )}
              </div>
            </div>
          )}

          {/* ── INSURANCE TAB (Coming Soon) ── */}
          {tab === 'insurance' && (
            <div data-tour="assets-insurance-view" className="py-10">
              <AstryxSurface variant="elevated" className="max-w-md mx-auto p-6 text-center space-y-3">
                <div className="mx-auto flex size-11 items-center justify-center rounded-2xl bg-indigo-500/12 text-indigo-600 dark:text-indigo-400">
                  <FileText className="size-5" />
                </div>
                <span className="inline-flex items-center gap-1 rounded-full bg-indigo-500/12 px-2.5 py-0.5 text-[10.5px] font-semibold uppercase tracking-wider text-indigo-700 dark:text-indigo-300">
                  <Sparkles className="size-3" /> Coming Soon
                </span>
                <h2 className="text-base font-bold text-text-primary">Insurance Tracking — Coming Soon</h2>
                <p className="text-xs text-text-secondary leading-relaxed">
                  Soon you'll be able to manage policies and file claims right from LifeSolver.
                </p>
              </AstryxSurface>
            </div>
          )}

          {/* ── ALERTS TAB (Coming Soon) ── */}
          {tab === 'alerts' && (
            <div data-tour="assets-alerts-view" className="py-10">
              <AstryxSurface variant="elevated" className="max-w-md mx-auto p-6 text-center space-y-3">
                <div className="mx-auto flex size-11 items-center justify-center rounded-2xl bg-rose-500/12 text-rose-600 dark:text-rose-400">
                  <Bell className="size-5" />
                </div>
                <span className="inline-flex items-center gap-1 rounded-full bg-rose-500/12 px-2.5 py-0.5 text-[10.5px] font-semibold uppercase tracking-wider text-rose-700 dark:text-rose-300">
                  <Sparkles className="size-3" /> Coming Soon
                </span>
                <h2 className="text-base font-bold text-text-primary">Smart Alerts &amp; Sharing — Coming Soon</h2>
                <p className="text-xs text-text-secondary leading-relaxed">
                  Soon you'll get automatic warranty, return, and maintenance notifications.
                </p>
              </AstryxSurface>
            </div>
          )}

          {/* Detail Slide-Over Drawer */}
          <AssetDetailDrawer
            open={Boolean(detailItem)}
            item={detailItem}
            warranties={detailItem ? warrantiesByItem.get(detailItem.id) ?? [] : []}
            maintenance={detailItem ? maintLogs.filter((m) => m.inventoryId === detailItem.id) : []}
            kitMembers={detailItem ? items.filter((m) => m.parentItemId === detailItem.id) : []}
            onClose={() => setDetailItemId(null)}
            onEdit={(item) => {
              setEditingItem(item);
              setEditorOpen(true);
            }}
            onCheckout={(item) => setCheckoutItem(item)}
            onCheckin={(item) => void handleCheckin(item)}
            onOpenTagModal={(item) => setQrItem(item)}
            onProvenancePdf={(item) => void handleOwnershipReport(item)}
            onNotify={notify}
            onRefresh={refreshAll}
          />

          {/* Quick Add / Edit Modal */}
          <AssetEditorModal
            open={editorOpen}
            onClose={() => setEditorOpen(false)}
            initialItem={editingItem}
            labels={labels}
            templates={templates}
            kitCandidates={items.filter((i) => i.isKit)}
            onSave={handleSaveAsset}
          />

          {/* QR & Barcode Tag Modal */}
          {qrItem && qrBarcodeData && (
            <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
              <button
                type="button"
                aria-label="Close printable tag modal"
                onClick={() => setQrItem(null)}
                className="fixed inset-0 bg-black/60 backdrop-blur-[2px] cursor-pointer"
              />
              <div
                role="dialog"
                aria-modal="true"
                aria-label={`Item label for ${qrItem.itemName}`}
                className="td-popover-enter relative z-10 w-full max-w-sm rounded-2xl border border-border-button-default bg-background-primary-default p-5 text-center space-y-3 shadow-sidebar"
              >
                <h3 className="text-sm font-bold text-text-primary">{qrItem.itemName}</h3>
                <div className="mx-auto rounded-xl bg-white p-4 border border-separator-border space-y-3">
                  <svg
                    width="140"
                    height="140"
                    viewBox="0 0 15 15"
                    aria-label="Item QR code"
                    className="mx-auto"
                  >
                    {buildAssetTagMatrix(`${qrItem.assetTag || ''}:${qrItem.id}`).map((row, r) =>
                      row.map((on, c) =>
                        on ? <rect key={`${r}-${c}`} x={c} y={r} width={1} height={1} fill="#09090b" /> : null
                      )
                    )}
                  </svg>
                  <svg
                    width="100%"
                    height="38"
                    viewBox={`0 0 ${qrBarcodeData.width} 38`}
                    preserveAspectRatio="none"
                    aria-label={`Item barcode ${qrBarcodeCode}`}
                    className="max-w-60 mx-auto"
                  >
                    {qrBarcodeData.bars.map((bar, idx) => (
                      <rect key={idx} x={bar.x} y={2} width={bar.width} height={34} fill="#09090b" />
                    ))}
                  </svg>
                  <div className="font-mono text-xs font-bold text-zinc-800 tracking-wider">
                    {qrBarcodeCode}
                  </div>
                </div>
                <div className="flex justify-center gap-2 pt-2">
                  <button type="button" onClick={() => window.print()} className={btnPrimary}>
                    <Printer className="size-3.5" /> Print
                  </button>
                  <button type="button" onClick={() => setQrItem(null)} className={btnSecondary}>
                    Close
                  </button>
                </div>
              </div>
            </div>
          )}

          {/* Lend Out Modal */}
          {checkoutItem && (
            <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
              <button
                type="button"
                aria-label="Close lend out modal"
                onClick={() => setCheckoutItem(null)}
                className="fixed inset-0 bg-black/60 backdrop-blur-[2px] cursor-pointer"
              />
              <form
                onSubmit={handleCheckout}
                role="dialog"
                aria-modal="true"
                aria-label={`Lend out ${checkoutItem.itemName}`}
                className="td-popover-enter relative z-10 w-full max-w-sm rounded-2xl border border-border-button-default bg-background-primary-default p-5 space-y-3 shadow-sidebar"
              >
                <h3 className="text-sm font-bold text-text-primary">Lend Out: {checkoutItem.itemName}</h3>
                <input
                  className={`${inputCls} w-full`}
                  placeholder="Borrower name *"
                  value={borrowerName}
                  onChange={(e) => setBorrowerName(e.target.value)}
                  required
                />
                <div>
                  <label className="text-[11px] text-text-secondary block mb-1">Due Back Date</label>
                  <input
                    type="date"
                    className={`${inputCls} w-full`}
                    value={borrowDueDate}
                    onChange={(e) => setBorrowDueDate(e.target.value)}
                  />
                </div>
                <div className="flex justify-end gap-2">
                  <button type="button" onClick={() => setCheckoutItem(null)} className={btnSecondary}>
                    Cancel
                  </button>
                  <button type="submit" className={btnPrimary}>
                    Confirm
                  </button>
                </div>
              </form>
            </div>
          )}

          {/* CSV Import Modal */}
          {csvModalOpen && (
            <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
              <button
                type="button"
                aria-label="Close CSV import modal"
                onClick={() => setCsvModalOpen(false)}
                className="fixed inset-0 bg-black/60 backdrop-blur-[2px] cursor-pointer"
              />
              <form
                onSubmit={handleImportCsv}
                role="dialog"
                aria-modal="true"
                aria-label="Import items from CSV"
                className="td-popover-enter relative z-10 w-full max-w-lg rounded-2xl border border-border-button-default bg-background-primary-default p-5 space-y-3 shadow-sidebar"
              >
                <h3 className="text-sm font-bold text-text-primary">Import Items from CSV</h3>
                <p className="text-[11px] text-text-secondary">
                  Required column: <code>item_name</code> (or <code>name</code>). Optional:{' '}
                  <code>
                    brand, model_number, serial_number, barcode, category, quantity, cost, purchase_date, warranty_expiry, store, labels, notes
                  </code>
                  .
                </p>
                <textarea
                  rows={7}
                  className={`${inputCls} w-full font-mono`}
                  placeholder={'item_name,brand,cost,category\nSony A7 IV,Sony,249900,Photography & Audio'}
                  value={csvText}
                  onChange={(e) => setCsvText(e.target.value)}
                  required
                />
                <div className="flex justify-end gap-2">
                  <button type="button" onClick={() => setCsvModalOpen(false)} className={btnSecondary}>
                    Cancel
                  </button>
                  <button type="submit" className={btnPrimary}>
                    Import CSV
                  </button>
                </div>
              </form>
            </div>
          )}
        </main>
      </div>
    </div>
  );
};
