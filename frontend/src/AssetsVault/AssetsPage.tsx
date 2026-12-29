import React, { useState, useMemo, useEffect, useCallback } from 'react';
import { useSearchParams } from 'react-router-dom';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import {
  PackageCheck,
  LayoutDashboard,
  MapPin,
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
  RefreshCw,
  Tag,
  Layers,
  ShieldAlert,
  Clock,
  Printer,
  X,
  Check,
  Mail,
  Link2,
  Copy,
  Eye,
  CalendarPlus,
  CheckSquare,
  Square,
  ExternalLink,
} from 'lucide-react';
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
import { decryptVaultBlob, encryptFileForVault, formatBytes } from './cryptoVault';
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
  AssetNotification,
  AssetNotificationPrefs,
  AssetShareLink,
  AssetTemplate,
  AssetsSummary,
  ClaimRecord,
  InsurancePolicy,
  MaintenanceLog,
  RecallCheckResponse,
  VaultDoc,
  WarrantyRecord,
} from './types';

type TabKey =
  | 'overview'
  | 'inventory'
  | 'locations'
  | 'warranties'
  | 'vault'
  | 'maintenance'
  | 'insurance'
  | 'alerts';

const TABS: Array<{ key: TabKey; label: string; icon: React.FC<{ className?: string }> }> = [
  { key: 'overview', label: 'Overview', icon: LayoutDashboard },
  { key: 'inventory', label: 'Inventory', icon: PackageCheck },
  { key: 'locations', label: 'Locations & Kits', icon: MapPin },
  { key: 'warranties', label: 'Warranties & Returns', icon: ShieldCheck },
  { key: 'vault', label: 'Encrypted Vault', icon: Lock },
  { key: 'maintenance', label: 'Maintenance', icon: Wrench },
  { key: 'insurance', label: 'Insurance & Claims', icon: FileText },
  { key: 'alerts', label: 'Alerts & Settings', icon: Bell },
];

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

  const rawTab = (searchParams.get('tab') as AssetsTab | null) || null;
  const [tab, setTabState] = useState<TabKey>(() => {
    if (rawTab && TABS.some((t) => t.key === rawTab)) return rawTab;
    const saved = localStorage.getItem('lifesolver_assets_tab') as TabKey | null;
    return saved && TABS.some((t) => t.key === saved) ? saved : 'overview';
  });

  const setTab = useCallback(
    (next: TabKey) => {
      setTabState(next);
      setSearchParams({ tab: next }, { replace: true });
      localStorage.setItem('lifesolver_assets_tab', next);
    },
    [setSearchParams]
  );

  useEffect(() => {
    if (rawTab && TABS.some((t) => t.key === rawTab) && rawTab !== tab) {
      setTabState(rawTab);
    }
  }, [rawTab, tab]);

  // Inventory filters & selection
  const [search, setSearch] = useState('');
  const [filterMode, setFilterMode] = useState('all');
  const [locationFilter, setLocationFilter] = useState('all');
  const [selectedIds, setSelectedIds] = useState<string[]>([]);
  const [bulkPending, setBulkPending] = useState(false);
  const [sendingDigest, setSendingDigest] = useState(false);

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

  // Quick-add form states for secondary tabs
  const [locForm, setLocForm] = useState({ name: '', parentId: '', locationType: 'room', movingBoxCode: '', paintCode: '' });
  const [labelForm, setLabelForm] = useState({ name: '', color: '#8b5cf6' });
  const [tplForm, setTplForm] = useState({ name: '', category: 'Electronics', defaultWarrantyMonths: '12', defaultReturnDays: '30' });
  const [warrantyForm, setWarrantyForm] = useState({
    inventoryId: '',
    providerName: '',
    warrantyType: 'manufacturer',
    startDate: new Date().toISOString().slice(0, 10),
    durationMonths: '12',
    expiryDate: '',
    policyNumber: '',
    claimUrl: '',
    claimPhone: '',
  });
  const [maintForm, setMaintForm] = useState({
    inventoryId: '',
    title: '',
    logType: 'routine',
    dueDate: new Date().toISOString().slice(0, 10),
    recurrenceDays: '90',
    cost: '',
    provider: '',
  });
  const [policyForm, setPolicyForm] = useState({
    providerName: '',
    policyNumber: '',
    policyType: 'homeowners',
    coverageLimit: '',
    deductible: '',
    singleItemCap: '',
    renewalDate: '',
  });
  const [claimForm, setClaimForm] = useState({
    inventoryId: '',
    claimType: 'warranty',
    status: 'draft',
    claimedAmount: '',
    description: '',
  });
  const [shareForm, setShareForm] = useState({
    title: '',
    includeValues: true,
    includeWarranties: true,
    expiresInDays: '30',
  });
  const [creatingShare, setCreatingShare] = useState(false);

  // Vault upload state
  const [vaultFile, setVaultFile] = useState<File | null>(null);
  const [vaultTitle, setVaultTitle] = useState('');
  const [vaultDocType, setVaultDocType] = useState('receipt');
  const [vaultCategory, setVaultCategory] = useState('Asset');
  const [vaultItemId, setVaultItemId] = useState('');
  const [vaultExpiry, setVaultExpiry] = useState('');
  const [vaultCancelBy, setVaultCancelBy] = useState('');
  const [vaultEncrypt, setVaultEncrypt] = useState(true);
  const [vaultPassphrase, setVaultPassphrase] = useState('');
  const [uploadingVault, setUploadingVault] = useState(false);

  // ── Data Queries (cached offline via TanStack Query + IndexedDB) ──
  const summaryQ = useQuery({
    queryKey: ['assets', 'summary'],
    queryFn: () => api.get<AssetsSummary>('/api/assets/summary'),
  });
  const itemsQ = useQuery({
    queryKey: ['assets', 'inventory'],
    queryFn: () => api.get<{ items: AssetItem[] }>('/api/assets/inventory'),
  });
  const locationsQ = useQuery({
    queryKey: ['assets', 'locations'],
    queryFn: () => api.get<{ locations: AssetLocation[] }>('/api/assets/locations'),
  });
  const labelsQ = useQuery({
    queryKey: ['assets', 'labels'],
    queryFn: () => api.get<{ labels: AssetLabel[] }>('/api/assets/labels'),
  });
  const templatesQ = useQuery({
    queryKey: ['assets', 'templates'],
    queryFn: () => api.get<{ templates: AssetTemplate[] }>('/api/assets/templates'),
  });
  const warrantiesQ = useQuery({
    queryKey: ['assets', 'warranties'],
    queryFn: () => api.get<{ warranties: WarrantyRecord[] }>('/api/assets/warranties'),
  });
  const vaultQ = useQuery({
    queryKey: ['assets', 'vault'],
    queryFn: () => api.get<{ documents: VaultDoc[] }>('/api/assets/vault'),
  });
  const maintQ = useQuery({
    queryKey: ['assets', 'maintenance'],
    queryFn: () => api.get<{ logs: MaintenanceLog[] }>('/api/assets/maintenance'),
  });
  const insuranceQ = useQuery({
    queryKey: ['assets', 'insurance'],
    queryFn: () => api.get<{ policies: InsurancePolicy[] }>('/api/assets/insurance'),
  });
  const claimsQ = useQuery({
    queryKey: ['assets', 'claims'],
    queryFn: () => api.get<{ claims: ClaimRecord[] }>('/api/assets/claims'),
  });
  const notifsQ = useQuery({
    queryKey: ['assets', 'notifications'],
    queryFn: () => api.get<{ notifications: AssetNotification[]; unreadCount: number }>('/api/assets/notifications'),
  });
  const prefsQ = useQuery({
    queryKey: ['assets', 'prefs'],
    queryFn: () => api.get<{ prefs: AssetNotificationPrefs }>('/api/assets/notifications/prefs'),
  });
  const auditQ = useQuery({
    queryKey: ['assets', 'audit'],
    queryFn: () => api.get<{ logs: AssetAuditLog[] }>('/api/assets/audit'),
  });
  const sharesQ = useQuery({
    queryKey: ['assets', 'shares'],
    queryFn: () => api.get<{ shares: AssetShareLink[] }>('/api/assets/shares'),
    retry: false,
  });

  const refreshAll = () => {
    void qc.invalidateQueries({ queryKey: ['assets'] });
  };

  const summary = summaryQ.data;
  const items = itemsQ.data?.items ?? [];
  const locations = locationsQ.data?.locations ?? [];
  const labels = labelsQ.data?.labels ?? [];
  const templates = templatesQ.data?.templates ?? [];
  const warranties = warrantiesQ.data?.warranties ?? [];
  const vaultDocs = vaultQ.data?.documents ?? [];
  const maintLogs = maintQ.data?.logs ?? [];
  const policies = insuranceQ.data?.policies ?? [];
  const claims = claimsQ.data?.claims ?? [];
  const notifications = notifsQ.data?.notifications ?? [];
  const unreadCount = notifsQ.data?.unreadCount ?? 0;
  const prefs = prefsQ.data?.prefs;
  const auditLogs = auditQ.data?.logs ?? [];
  const shareLinks = sharesQ.data?.shares ?? [];

  const locationMap = useMemo(() => new Map(locations.map((l) => [l.id, l])), [locations]);
  const itemMap = useMemo(() => new Map(items.map((i) => [i.id, i])), [items]);

  const detailItem = useMemo(
    () => (detailItemId ? itemMap.get(detailItemId) ?? null : null),
    [detailItemId, itemMap]
  );

  // Drop deleted IDs from selection automatically
  useEffect(() => {
    if (selectedIds.length === 0) return;
    setSelectedIds((prev) => prev.filter((id) => itemMap.has(id)));
  }, [itemMap, selectedIds.length]);

  const filteredItems = useMemo(() => {
    const q = search.trim().toLowerCase();
    return items.filter((item) => {
      if (locationFilter !== 'all' && item.locationId !== locationFilter) return false;
      if (filterMode === 'kits' && !item.isKit) return false;
      if (filterMode === 'consumables' && !item.isConsumable) return false;
      if (filterMode === 'low_stock' && !item.isLowStock) return false;
      if (filterMode === 'checked_out' && !item.checkedOutTo && item.status !== 'checked_out') return false;
      if (filterMode === 'insured' && !item.isInsured) return false;
      if (filterMode === 'recalled' && item.recallStatus !== 'recalled' && item.recallStatus !== 'check_needed') return false;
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
  }, [items, search, filterMode, locationFilter]);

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
      notify('Asset updated.');
    } else {
      await api.post('/api/assets/inventory', payload);
      notify('Asset added to inventory.');
    }
    refreshAll();
  };

  const handleDeleteAsset = async (item: AssetItem) => {
    if (!window.confirm(`Delete "${item.itemName}"?`)) return;
    await api.delete(`/api/assets/inventory/${item.id}`);
    notify('Asset deleted.');
    refreshAll();
  };

  const handleBulkAction = async (
    action: 'mark_insured' | 'set_location' | 'delete',
    locationId?: string | null
  ) => {
    if (selectedIds.length === 0) return;
    if (action === 'delete' && !window.confirm(`Delete ${selectedIds.length} selected asset(s)?`)) return;
    setBulkPending(true);
    try {
      await api.post('/api/assets/inventory/bulk', {
        ids: selectedIds,
        action,
        ...(action === 'set_location' ? { locationId: locationId || null } : {}),
      });
      if (action === 'mark_insured') notify(`Marked ${selectedIds.length} asset(s) as insured.`);
      else if (action === 'set_location') notify(`Updated location for ${selectedIds.length} asset(s).`);
      else notify(`Deleted ${selectedIds.length} asset(s).`);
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
        notify(`Recall scan found ${totalMatches} potential notice(s) across ${selectedIds.length} asset(s).`, 'err');
      } else {
        notify(`Checked ${selectedIds.length} asset(s); no active recalls matched.`);
      }
      refreshAll();
    } catch (err) {
      notify(err instanceof Error ? err.message : 'Recall check failed.', 'err');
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
    notify('Asset checked out.');
    refreshAll();
  };

  const handleCheckin = async (item: AssetItem) => {
    await api.post(`/api/assets/inventory/${item.id}/checkin`, {});
    notify('Asset checked back in.');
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
      notify(`Imported ${res.imported} asset(s).`);
      setCsvText('');
      setCsvModalOpen(false);
      refreshAll();
    } catch (err) {
      notify(err instanceof Error ? err.message : 'Import failed', 'err');
    }
  };

  const handleProvenancePdf = async (item: AssetItem) => {
    try {
      const bundle = await api.get<{
        item: AssetItem;
        location: AssetLocation | null;
        warranties: WarrantyRecord[];
        maintenance: MaintenanceLog[];
      }>(`/api/assets/inventory/${item.id}/provenance`);
      exportProvenancePackPdf(bundle);
      notify('Provenance PDF generated.');
    } catch (err) {
      notify(err instanceof Error ? err.message : 'Failed to export PDF', 'err');
    }
  };

  const handleVaultUpload = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!vaultFile) return notify('Choose a file first.', 'err');
    if (vaultEncrypt && !vaultPassphrase.trim()) {
      return notify('Enter an encryption passphrase or disable encryption.', 'err');
    }
    setUploadingVault(true);
    try {
      const form = new FormData();
      if (vaultEncrypt) {
        const enc = await encryptFileForVault(vaultFile, vaultPassphrase);
        form.append('file', new File([enc.blob], `${vaultFile.name}.enc`, { type: 'application/octet-stream' }));
        form.append('ivHex', enc.ivHex);
        form.append('isEncrypted', '1');
        form.append('checksumSha256', enc.checksumSha256);
      } else {
        form.append('file', vaultFile);
        form.append('ivHex', 'plain');
        form.append('isEncrypted', '0');
      }
      form.append('originalMime', vaultFile.type || 'application/octet-stream');
      form.append('title', vaultTitle.trim() || vaultFile.name);
      form.append('docType', vaultDocType);
      form.append('category', vaultCategory);
      if (vaultItemId) form.append('inventoryId', vaultItemId);
      if (vaultExpiry) form.append('expiryDate', vaultExpiry);
      if (vaultCancelBy) form.append('cancelByDate', vaultCancelBy);

      await api.post('/api/assets/vault/upload', form);
      setVaultFile(null);
      setVaultTitle('');
      setVaultPassphrase('');
      setVaultExpiry('');
      setVaultCancelBy('');
      notify(vaultEncrypt ? 'Encrypted & uploaded to Vault.' : 'Uploaded to Vault.');
      refreshAll();
    } catch (err) {
      notify(err instanceof Error ? err.message : 'Upload failed', 'err');
    } finally {
      setUploadingVault(false);
    }
  };

  const handleVaultDownload = async (doc: VaultDoc) => {
    try {
      const token = localStorage.getItem('ls_token');
      const res = await fetch(`/api/assets/vault/${doc.id}/download`, {
        headers: token ? { Authorization: `Bearer ${token}` } : {},
      });
      if (!res.ok) throw new Error('Download failed');
      const buf = await res.arrayBuffer();
      let blob: Blob;
      if (doc.isEncrypted) {
        const pass = window.prompt('Enter your vault passphrase to decrypt this file in your browser:');
        if (!pass) return;
        blob = await decryptVaultBlob(buf, doc.ivHex, pass, doc.mimeType || 'application/octet-stream');
      } else {
        blob = new Blob([buf], { type: doc.mimeType || 'application/octet-stream' });
      }
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = doc.fileName?.replace(/\.enc$/i, '') || doc.title;
      a.click();
      URL.revokeObjectURL(url);
      notify(doc.isEncrypted ? 'Decrypted locally & downloaded.' : 'Downloaded.');
    } catch (err) {
      notify(err instanceof Error ? err.message : 'Failed to decrypt/download', 'err');
    }
  };

  const handleEvaluateAlerts = async () => {
    try {
      const res = await api.post<{ created: number; totalChecked: number }>('/api/assets/notifications/evaluate', {});
      notify(`Checked ${res.totalChecked} record(s); created ${res.created} new alert(s).`);
      refreshAll();
    } catch (err) {
      notify(err instanceof Error ? err.message : 'Alert check failed.', 'err');
    }
  };

  const handleSendDigest = async () => {
    setSendingDigest(true);
    try {
      const res = await api.post<{ alertCount?: number; message?: string }>(
        '/api/assets/notifications/send-digest',
        {}
      );
      notify(
        res.message ||
          `Email digest sent (${res.alertCount ?? 0} alert(s)).`
      );
    } catch (err) {
      notify(err instanceof Error ? err.message : 'Failed to send email digest.', 'err');
    } finally {
      setSendingDigest(false);
    }
  };

  const handleCreateShareLink = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!shareForm.title.trim()) return;
    setCreatingShare(true);
    try {
      const res = await api.post<{ share?: AssetShareLink; sharePath?: string }>('/api/assets/shares', {
        title: shareForm.title.trim(),
        includeValues: shareForm.includeValues,
        includeWarranties: shareForm.includeWarranties,
        expiresInDays: parseInt(shareForm.expiresInDays || '30', 10) || 30,
      });
      setShareForm({ title: '', includeValues: true, includeWarranties: true, expiresInDays: '30' });
      const path = res.sharePath || (res.share?.token ? `/assets/shared/${res.share.token}` : '');
      const url = path ? `${window.location.origin}${path}` : '';
      if (url && navigator.clipboard) {
        await navigator.clipboard.writeText(url).catch(() => undefined);
        notify('Share link created & copied to clipboard.');
      } else {
        notify('Share link created.');
      }
      refreshAll();
    } catch (err) {
      notify(err instanceof Error ? err.message : 'Failed to create share link.', 'err');
    } finally {
      setCreatingShare(false);
    }
  };

  const handleCopyShareUrl = async (share: AssetShareLink) => {
    const url = `${window.location.origin}/assets/shared/${share.token}`;
    try {
      await navigator.clipboard.writeText(url);
      notify('Share link copied.');
    } catch {
      window.prompt('Copy share URL:', url);
    }
  };

  const inputCls =
    'rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-2 text-xs text-text-primary placeholder:text-text-tertiary outline-none transition focus:border-accent-500';
  const btnPrimary =
    'td-pressable inline-flex items-center gap-1.5 rounded-xl bg-accent-600 px-3.5 py-2 text-xs font-semibold text-text-white transition hover:opacity-95 cursor-pointer disabled:opacity-50';
  const btnSecondary =
    'td-pressable inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-primary-default px-3 py-2 text-xs font-semibold text-text-primary transition hover:bg-background-secondary-hover cursor-pointer disabled:opacity-50';

  const qrBarcodeCode = qrItem ? qrItem.barcode || qrItem.assetTag || qrItem.id.slice(0, 12) : '';
  const qrBarcodeData = useMemo(
    () => (qrBarcodeCode ? buildBarcodeBars(qrBarcodeCode) : null),
    [qrBarcodeCode]
  );

  const allFilteredSelected =
    filteredItems.length > 0 && filteredItems.every((i) => selectedIds.includes(i.id));

  const coveragePct = Math.min(
    100,
    (summary?.insuredValue ?? 0) > 0
      ? ((summary?.totalCoverageLimit ?? 0) / (summary?.insuredValue ?? 1)) * 100
      : 100
  );

  return (
    <div className="flex h-screen overflow-hidden bg-background-secondary-default text-text-primary font-sans">
      {/* Secondary Inner Sidebar (exact Finance dual-sidebar architecture) */}
      <AssetsSidebar
        activeTab={tab}
        onSelectTab={setTab}
        unreadAlertsCount={unreadCount}
        expiringCount={summary?.expiringWarranties30 ?? 0}
        isMobileOpen={isMobileSidebarOpen}
        onCloseMobile={() => setIsMobileSidebarOpen(false)}
      />

      {/* Right Main Column */}
      <div className="flex-1 flex flex-col min-w-0 overflow-hidden">
        {/* Clean Top Horizontal Pill Bar (no bulky Assets title banner) */}
        <AssetsTopNav
          activeTab={tab}
          onSelectTab={setTab}
          onOpenMobileSidebar={() => setIsMobileSidebarOpen(true)}
          onAddAsset={() => {
            setEditingItem(null);
            setEditorOpen(true);
          }}
          onEvaluateAlerts={handleEvaluateAlerts}
          onExportPdf={() => exportInsuranceInventoryPdf(items, locations)}
          unreadAlertsCount={unreadCount}
        />

        {/* Scrollable Content Workspace */}
        <main className="flex-1 overflow-y-auto p-4 md:p-6 space-y-5">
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
        <div className="space-y-4">
          <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
            <AstryxSurface variant="elevated" className="p-4">
              <div className="text-[11px] font-medium text-text-tertiary">Current Portfolio Value</div>
              <div className="mt-1 text-xl font-bold font-mono tabular-nums text-text-primary">
                <FlipCounter value={money(summary?.totalCurrentValue ?? 0)} />
              </div>
              <div className="mt-1 text-[11px] text-text-tertiary font-mono tabular-nums">
                Cost: {money(summary?.totalPurchaseCost ?? 0)} · Dep: -{money(summary?.depreciationDelta ?? 0)}
              </div>
            </AstryxSurface>

            <AstryxSurface variant="elevated" className="p-4">
              <div className="text-[11px] font-medium text-text-tertiary">Active Items / Kits</div>
              <div className="mt-1 text-xl font-bold font-mono tabular-nums text-text-primary flex items-baseline gap-2">
                <FlipCounter value={summary?.totalItems ?? 0} />
                <span className="text-xs font-medium text-violet-600 dark:text-violet-400">
                  {summary?.kitCount ?? 0} kits
                </span>
              </div>
              <div className="mt-1 text-[11px] text-text-tertiary">
                {summary?.totalLocations ?? 0} locations · {summary?.checkedOutCount ?? 0} checked out
              </div>
            </AstryxSurface>

            <AstryxSurface variant="elevated" className="p-4">
              <div className="text-[11px] font-medium text-text-tertiary">Warranties Expiring (30d)</div>
              <div className="mt-1 text-xl font-bold font-mono tabular-nums text-amber-600 dark:text-amber-400">
                <FlipCounter value={summary?.expiringWarranties30 ?? 0} />
              </div>
              <div className="mt-1 text-[11px] text-text-tertiary">
                {summary?.activeWarranties ?? 0} active · {summary?.returnWindowsSoon ?? 0} returns closing
              </div>
            </AstryxSurface>

            <AstryxSurface variant="elevated" className="p-4">
              <div className="text-[11px] font-medium text-text-tertiary">Encrypted Vault Docs</div>
              <div className="mt-1 text-xl font-bold font-mono tabular-nums text-emerald-600 dark:text-emerald-400">
                <FlipCounter value={summary?.vaultDocCount ?? 0} />
              </div>
              <div className="mt-1 text-[11px] text-text-tertiary">
                {formatBytes(summary?.vaultBytes ?? 0)} · {summary?.maintenanceDue ?? 0} maintenance due
              </div>
            </AstryxSurface>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
            {/* Aceternity SpotlightCard — ONE signature moment on the Overview Hero */}
            <SpotlightCard
              spotlightColor="rgba(139, 92, 246, 0.14)"
              className="lg:col-span-2 rounded-2xl border border-border-button-default bg-background-primary-default/90 shadow-card"
            >
              <div className="p-5 space-y-4">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div>
                    <h2 className="text-sm font-bold flex items-center gap-2 text-text-primary">
                      <ShieldCheck className="size-4 text-emerald-500" />
                      Insurance Coverage Adequacy
                    </h2>
                    <p className="text-[11px] text-text-tertiary mt-0.5">
                      Live comparison of insured asset value against active policy limits
                    </p>
                  </div>
                  <span
                    className={`td-badge-enter text-[11px] font-semibold px-2.5 py-1 rounded-full tabular-nums ${
                      (summary?.coverageGap ?? 0) > 0
                        ? 'bg-rose-500/15 text-rose-700 dark:text-rose-300'
                        : 'bg-emerald-500/15 text-emerald-700 dark:text-emerald-300'
                    }`}
                  >
                    {(summary?.coverageGap ?? 0) > 0
                      ? `Gap: ${money(summary?.coverageGap)}`
                      : 'Adequately Covered'}
                  </span>
                </div>

                <div className="grid grid-cols-3 gap-3 text-xs">
                  <AstryxSurface variant="inset" className="p-3">
                    <div className="text-text-tertiary text-[11px]">Insured Items Value</div>
                    <div className="mt-1 font-mono font-bold tabular-nums text-text-primary">
                      {money(summary?.insuredValue ?? 0)}
                    </div>
                  </AstryxSurface>
                  <AstryxSurface variant="inset" className="p-3">
                    <div className="text-text-tertiary text-[11px]">Policy Limit Total</div>
                    <div className="mt-1 font-mono font-bold tabular-nums text-emerald-600 dark:text-emerald-400">
                      {money(summary?.totalCoverageLimit ?? 0)}
                    </div>
                  </AstryxSurface>
                  <AstryxSurface variant="inset" className="p-3">
                    <div className="text-text-tertiary text-[11px]">Open Claims</div>
                    <div className="mt-1 font-mono font-bold tabular-nums text-text-primary">
                      {summary?.openClaims ?? 0}
                    </div>
                  </AstryxSurface>
                </div>

                <div className="space-y-1.5">
                  <div className="flex items-center justify-between text-[11px] text-text-tertiary">
                    <span>Coverage Ratio</span>
                    <span className="font-mono font-semibold text-text-primary tabular-nums">
                      {coveragePct.toFixed(0)}%
                    </span>
                  </div>
                  <div
                    role="progressbar"
                    aria-valuenow={Math.round(coveragePct)}
                    aria-valuemin={0}
                    aria-valuemax={100}
                    className="h-2.5 w-full rounded-full bg-background-secondary-default border border-separator-border overflow-hidden"
                  >
                    <div
                      className="h-full bg-linear-to-r from-violet-500 to-emerald-500 transition-all duration-300"
                      style={{ width: `${coveragePct}%` }}
                    />
                  </div>
                </div>
              </div>
            </SpotlightCard>

            {/* Attention Signals */}
            <AstryxSurface variant="elevated" className="p-5 space-y-3">
              <h2 className="text-sm font-bold flex items-center gap-2 text-text-primary">
                <ShieldAlert className="size-4 text-rose-500" /> Attention Needed
              </h2>
              <div className="space-y-2 text-xs">
                <div className="flex justify-between items-center py-1.5 border-b border-separator-border">
                  <span className="text-text-secondary">Unread Alerts</span>
                  <span className="font-mono font-bold text-rose-600 dark:text-rose-400 tabular-nums">
                    {unreadCount}
                  </span>
                </div>
                <div className="flex justify-between items-center py-1.5 border-b border-separator-border">
                  <span className="text-text-secondary">Low-Stock Consumables</span>
                  <span className="font-mono font-bold text-amber-600 dark:text-amber-400 tabular-nums">
                    {summary?.lowStockCount ?? 0}
                  </span>
                </div>
                <div className="flex justify-between items-center py-1.5 border-b border-separator-border">
                  <span className="text-text-secondary">Safety Recalls Flagged</span>
                  <span className="font-mono font-bold text-rose-600 dark:text-rose-400 tabular-nums">
                    {summary?.recallAlertCount ?? 0}
                  </span>
                </div>
                <div className="flex justify-between items-center py-1.5">
                  <span className="text-text-secondary">Maintenance Spend</span>
                  <span className="font-mono font-bold text-text-primary tabular-nums">
                    {money(summary?.totalMaintenanceSpend ?? 0)}
                  </span>
                </div>
              </div>
            </AstryxSurface>
          </div>

          {/* Active Return Windows + Recent Audit */}
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
            <AstryxSurface variant="elevated" className="p-4">
              <h2 className="text-sm font-bold mb-3 flex items-center gap-2 text-text-primary">
                <Clock className="size-4 text-amber-500" /> Upcoming Store Return Windows
              </h2>
              {activeReturnWindows.length === 0 ? (
                <p className="text-xs text-text-tertiary">
                  No active return deadlines closing in the next 45 days.
                </p>
              ) : (
                <div className="space-y-2">
                  {activeReturnWindows.slice(0, 6).map((item) => (
                    <button
                      key={item.id}
                      type="button"
                      onClick={() => setDetailItemId(item.id)}
                      className="td-row-settle w-full flex items-center justify-between rounded-xl border border-separator-border bg-background-secondary-default/40 px-3 py-2 text-left text-xs hover:bg-background-secondary-hover transition-colors cursor-pointer"
                    >
                      <div>
                        <div className="font-semibold text-text-primary">{item.itemName}</div>
                        <div className="text-[11px] text-text-tertiary">
                          {item.store || 'Store'} · Deadline {item.returnDeadline}
                        </div>
                      </div>
                      <span
                        className={`font-mono font-bold px-2 py-0.5 rounded-full text-[11px] tabular-nums ${
                          (item.returnDaysLeft ?? 99) <= 3
                            ? 'bg-rose-500/15 text-rose-700 dark:text-rose-300'
                            : 'bg-amber-500/15 text-amber-700 dark:text-amber-300'
                        }`}
                      >
                        {item.returnDaysLeft}d left
                      </span>
                    </button>
                  ))}
                </div>
              )}
            </AstryxSurface>

            <AstryxSurface variant="elevated" className="p-4">
              <h2 className="text-sm font-bold mb-3 text-text-primary">Recent Activity Trail</h2>
              {auditLogs.length === 0 ? (
                <p className="text-xs text-text-tertiary">No asset activity logged yet.</p>
              ) : (
                <div className="space-y-2">
                  {auditLogs.slice(0, 6).map((log) => (
                    <div
                      key={log.id}
                      className="flex items-start justify-between gap-2 text-xs border-b border-separator-border pb-2 last:border-0"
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
        </div>
      )}

      {/* ── INVENTORY TAB ── */}
      {tab === 'inventory' && (
        <div className="space-y-4 pb-20">
          <AstryxSurface variant="elevated" className="p-3.5 flex flex-col lg:flex-row lg:items-center gap-3">
            <div className="relative flex-1">
              <Search className="size-3.5 text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                className={`${inputCls} w-full pl-9`}
                placeholder="Search by name, tag, serial, barcode, brand, borrower, label..."
                value={search}
                onChange={(e) => setSearch(e.target.value)}
              />
            </div>
            <div className="flex flex-wrap items-center gap-2">
              <select
                aria-label="Filter by location"
                className={inputCls}
                value={locationFilter}
                onChange={(e) => setLocationFilter(e.target.value)}
              >
                <option value="all">All Locations</option>
                {locations.map((l) => (
                  <option key={l.id} value={l.id}>
                    {l.name}
                  </option>
                ))}
              </select>
              <select
                aria-label="Filter by asset mode"
                className={inputCls}
                value={filterMode}
                onChange={(e) => setFilterMode(e.target.value)}
              >
                <option value="all">All Items</option>
                <option value="kits">Kits / Bundles</option>
                <option value="consumables">Consumables</option>
                <option value="low_stock">Low Stock</option>
                <option value="checked_out">Checked Out</option>
                <option value="insured">Insured</option>
                <option value="recalled">Safety Recalls</option>
              </select>
              {filteredItems.length > 0 && (
                <button
                  type="button"
                  onClick={toggleSelectAllFiltered}
                  className={btnSecondary}
                >
                  {allFilteredSelected ? (
                    <CheckSquare className="size-3.5 text-accent-500" />
                  ) : (
                    <Square className="size-3.5 text-text-tertiary" />
                  )}
                  {allFilteredSelected ? 'Deselect' : 'Select All'}
                </button>
              )}
              <button type="button" onClick={handleExportCsv} className={btnSecondary}>
                <Download className="size-3.5" /> CSV
              </button>
              <button type="button" onClick={() => setCsvModalOpen(true)} className={btnSecondary}>
                <Upload className="size-3.5" /> Import
              </button>
            </div>
          </AstryxSurface>

          {filteredItems.length === 0 ? (
            <AstryxSurface variant="elevated" className="py-12 text-center space-y-2">
              <PackageCheck className="size-8 mx-auto text-text-tertiary" />
              <p className="text-sm font-semibold text-text-primary">No assets found</p>
              <p className="text-xs text-text-tertiary">
                Add your first item, appliance, kit, or consumable to start tracking.
              </p>
            </AstryxSurface>
          ) : (
            <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-3">
              {filteredItems.map((item) => {
                const loc = item.locationId ? locationMap.get(item.locationId) : null;
                const isSelected = selectedIds.includes(item.id);
                return (
                  <AstryxSurface
                    key={item.id}
                    variant="elevated"
                    className={`td-row-settle td-card-interactive p-4 flex flex-col justify-between gap-3 ${
                      isSelected ? 'ring-2 ring-accent-500/60 border-accent-500/60' : ''
                    }`}
                  >
                    <div className="space-y-2.5">
                      <div className="flex items-start justify-between gap-2">
                        <div className="flex items-start gap-2.5 min-w-0">
                          <input
                            type="checkbox"
                            checked={isSelected}
                            onChange={() => toggleSelect(item.id)}
                            aria-label={`Select ${item.itemName}`}
                            className="mt-0.5 size-4 rounded accent-violet-600 cursor-pointer shrink-0"
                          />
                          <div className="min-w-0">
                            <div className="flex items-center gap-1.5 flex-wrap">
                              <span className="font-mono text-[10px] font-bold px-1.5 py-0.5 rounded bg-amber-500/15 text-amber-700 dark:text-amber-300">
                                {item.assetTag || 'ASSET'}
                              </span>
                              {item.isKit && (
                                <span className="text-[10px] font-semibold px-1.5 py-0.5 rounded bg-violet-500/15 text-violet-700 dark:text-violet-300">
                                  KIT
                                </span>
                              )}
                              {item.isInsured && (
                                <span className="text-[10px] font-semibold px-1.5 py-0.5 rounded bg-emerald-500/12 text-emerald-700 dark:text-emerald-300">
                                  INSURED
                                </span>
                              )}
                              {item.isLowStock && (
                                <span className="text-[10px] font-semibold px-1.5 py-0.5 rounded bg-rose-500/15 text-rose-700 dark:text-rose-300">
                                  LOW STOCK
                                </span>
                              )}
                              {item.recallStatus === 'recalled' && (
                                <span className="text-[10px] font-semibold px-1.5 py-0.5 rounded bg-rose-600 text-white">
                                  RECALLED
                                </span>
                              )}
                            </div>
                            <button
                              type="button"
                              onClick={() => setDetailItemId(item.id)}
                              className="mt-1 block max-w-full text-left text-sm font-bold text-text-primary hover:text-accent-500 truncate transition-colors cursor-pointer"
                            >
                              {item.itemName}
                            </button>
                            <p className="text-[11px] text-text-tertiary truncate">
                              {[item.brand, item.modelNumber, item.category].filter(Boolean).join(' · ') ||
                                'Uncategorized'}
                            </p>
                          </div>
                        </div>
                        <div className="text-right shrink-0">
                          <div className="text-sm font-bold font-mono tabular-nums text-text-primary">
                            {money(item.estimatedValue, item.currency || 'USD')}
                          </div>
                          <div className="text-[10px] text-text-tertiary font-mono tabular-nums">
                            Qty {item.quantity ?? 1}
                          </div>
                        </div>
                      </div>

                      <div className="grid grid-cols-2 gap-1.5 text-[11px] text-text-tertiary">
                        <div>
                          Location: <span className="text-text-secondary">{loc?.name || '—'}</span>
                        </div>
                        <div>
                          Serial:{' '}
                          <span className="font-mono text-text-secondary">{item.serialNumber || '—'}</span>
                        </div>
                        <div>
                          Warranty:{' '}
                          <span className="font-mono text-text-secondary tabular-nums">
                            {item.warrantyExpiry || '—'}
                          </span>
                        </div>
                        <div>
                          Condition:{' '}
                          <span className="capitalize text-text-secondary">{item.condition || 'good'}</span>
                        </div>
                      </div>

                      {item.checkedOutTo && (
                        <div className="rounded-lg bg-amber-500/10 border border-amber-500/20 px-2.5 py-1.5 text-[11px] text-amber-800 dark:text-amber-300">
                          Checked out to <strong>{item.checkedOutTo}</strong>
                          {item.dueBackAt ? ` · Due ${item.dueBackAt}` : ''}
                        </div>
                      )}

                      {item.labels.length > 0 && (
                        <div className="flex flex-wrap gap-1">
                          {item.labels.map((l) => (
                            <span
                              key={l}
                              className="rounded-full bg-violet-500/10 px-2 py-0.5 text-[10px] font-medium text-violet-700 dark:text-violet-300"
                            >
                              {l}
                            </span>
                          ))}
                        </div>
                      )}

                      {item.customFields.some((f) => f.type === 'url' && /^https?:\/\//i.test(f.value)) && (
                        <div className="flex flex-wrap gap-2">
                          {item.customFields
                            .filter((f) => f.type === 'url' && /^https?:\/\//i.test(f.value))
                            .map((f, i) => (
                              <a
                                key={i}
                                href={f.value}
                                target="_blank"
                                rel="noopener noreferrer"
                                className="inline-flex items-center gap-0.5 text-[11px] text-violet-600 dark:text-violet-400 hover:underline"
                              >
                                {f.key}
                                <ExternalLink className="size-2.5" />
                              </a>
                            ))}
                        </div>
                      )}
                    </div>

                    <div className="flex items-center justify-between gap-1 border-t border-separator-border pt-2.5">
                      <div className="flex items-center gap-1">
                        <button
                          type="button"
                          onClick={() => setDetailItemId(item.id)}
                          aria-label={`View details for ${item.itemName}`}
                          className="td-pressable inline-flex items-center gap-1 rounded-lg px-2 py-1 text-[11px] font-semibold text-text-secondary hover:bg-background-secondary-hover hover:text-text-primary cursor-pointer"
                        >
                          <Eye className="size-3.5" /> Details
                        </button>
                        <button
                          type="button"
                          aria-label={`Edit ${item.itemName}`}
                          title="Edit"
                          onClick={() => {
                            setEditingItem(item);
                            setEditorOpen(true);
                          }}
                          className="td-pressable p-1.5 rounded-lg text-text-secondary hover:bg-background-secondary-hover hover:text-text-primary cursor-pointer"
                        >
                          <Edit3 className="size-3.5" />
                        </button>
                        <button
                          type="button"
                          aria-label={`Print QR and barcode tag for ${item.itemName}`}
                          title="QR & Barcode Tag"
                          onClick={() => setQrItem(item)}
                          className="td-pressable p-1.5 rounded-lg hover:bg-background-secondary-hover cursor-pointer"
                        >
                          <QrCode className="size-3.5 text-amber-500" />
                        </button>
                        <button
                          type="button"
                          aria-label={`Export provenance PDF for ${item.itemName}`}
                          title="Provenance PDF"
                          onClick={() => handleProvenancePdf(item)}
                          className="td-pressable p-1.5 rounded-lg hover:bg-background-secondary-hover cursor-pointer"
                        >
                          <FileDown className="size-3.5 text-violet-500" />
                        </button>
                        {item.checkedOutTo ? (
                          <button
                            type="button"
                            aria-label={`Check in ${item.itemName}`}
                            title="Check In"
                            onClick={() => handleCheckin(item)}
                            className="td-pressable p-1.5 rounded-lg hover:bg-emerald-500/12 text-emerald-500 cursor-pointer"
                          >
                            <ArrowDownLeft className="size-3.5" />
                          </button>
                        ) : (
                          <button
                            type="button"
                            aria-label={`Check out ${item.itemName}`}
                            title="Check Out"
                            onClick={() => setCheckoutItem(item)}
                            className="td-pressable p-1.5 rounded-lg hover:bg-amber-500/12 text-amber-500 cursor-pointer"
                          >
                            <ArrowUpRight className="size-3.5" />
                          </button>
                        )}
                      </div>
                      <button
                        type="button"
                        aria-label={`Delete ${item.itemName}`}
                        title="Delete"
                        onClick={() => handleDeleteAsset(item)}
                        className="td-pressable p-1.5 rounded-lg hover:bg-rose-500/12 text-rose-500 cursor-pointer"
                      >
                        <Trash2 className="size-3.5" />
                      </button>
                    </div>
                  </AstryxSurface>
                );
              })}
            </div>
          )}

          {/* Bencho Floating Batch Selection Dock */}
          <AssetBatchDock
            selectedCount={selectedIds.length}
            locations={locations}
            isPending={bulkPending}
            onMarkInsured={() => void handleBulkAction('mark_insured')}
            onAssignLocation={(locId) =>
              void handleBulkAction('set_location', locId === '__none__' ? null : locId)
            }
            onCheckRecalls={() => void handleBulkRecallCheck()}
            onDeleteSelected={() => void handleBulkAction('delete')}
            onClearSelection={() => setSelectedIds([])}
          />
        </div>
      )}

      {/* ── LOCATIONS & KITS TAB ── */}
      {tab === 'locations' && (
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
          <AstryxSurface variant="elevated" className="p-4 h-fit">
            <form
              className="space-y-3"
              onSubmit={async (e) => {
                e.preventDefault();
                if (!locForm.name.trim()) return;
                await api.post('/api/assets/locations', {
                  name: locForm.name.trim(),
                  parentId: locForm.parentId || null,
                  locationType: locForm.locationType,
                  movingBoxCode: locForm.movingBoxCode || null,
                  paintCode: locForm.paintCode || null,
                });
                setLocForm({ name: '', parentId: '', locationType: 'room', movingBoxCode: '', paintCode: '' });
                notify('Location added.');
                refreshAll();
              }}
            >
              <h2 className="text-sm font-bold text-text-primary">Add Location / Moving Box</h2>
              <input
                className={`${inputCls} w-full`}
                placeholder="Name (e.g. Home Office, Box #4)"
                value={locForm.name}
                onChange={(e) => setLocForm({ ...locForm, name: e.target.value })}
                required
              />
              <select
                className={`${inputCls} w-full`}
                value={locForm.locationType}
                onChange={(e) => setLocForm({ ...locForm, locationType: e.target.value })}
              >
                <option value="property">Property</option>
                <option value="building">Building</option>
                <option value="room">Room</option>
                <option value="shelf">Shelf / Cabinet</option>
                <option value="box">Moving Box</option>
                <option value="storage">Storage Unit</option>
                <option value="vehicle">Vehicle</option>
              </select>
              <select
                className={`${inputCls} w-full`}
                value={locForm.parentId}
                onChange={(e) => setLocForm({ ...locForm, parentId: e.target.value })}
              >
                <option value="">Top-Level Location</option>
                {locations.map((l) => (
                  <option key={l.id} value={l.id}>
                    {l.name}
                  </option>
                ))}
              </select>
              <input
                className={`${inputCls} w-full`}
                placeholder="Moving Box Code (optional)"
                value={locForm.movingBoxCode}
                onChange={(e) => setLocForm({ ...locForm, movingBoxCode: e.target.value })}
              />
              <input
                className={`${inputCls} w-full`}
                placeholder="Paint Color Code (optional)"
                value={locForm.paintCode}
                onChange={(e) => setLocForm({ ...locForm, paintCode: e.target.value })}
              />
              <button type="submit" className={`${btnPrimary} w-full justify-center`}>
                <Plus className="size-3.5" /> Add Location
              </button>
            </form>
          </AstryxSurface>

          <div className="lg:col-span-2 space-y-4">
            <AstryxSurface variant="elevated" className="p-4">
              <h2 className="text-sm font-bold mb-3 flex items-center gap-2 text-text-primary">
                <MapPin className="size-4 text-amber-500" /> Spatial Location Tree
              </h2>
              {locations.length === 0 ? (
                <p className="text-xs text-text-tertiary">
                  No locations yet. Create rooms, shelves, or moving boxes.
                </p>
              ) : (
                <div className="space-y-2">
                  {locations.map((loc) => {
                    const count = items.filter((i) => i.locationId === loc.id).length;
                    const parent = loc.parentId ? locationMap.get(loc.parentId) : null;
                    return (
                      <div
                        key={loc.id}
                        className="td-row-settle flex items-center justify-between rounded-xl border border-separator-border bg-background-secondary-default/40 px-3 py-2.5 text-xs"
                      >
                        <div>
                          <div className="font-semibold text-text-primary">
                            {parent ? `${parent.name} / ` : ''}
                            {loc.name}
                          </div>
                          <div className="text-[11px] text-text-tertiary capitalize">
                            {loc.locationType}
                            {loc.movingBoxCode ? ` · Box ${loc.movingBoxCode}` : ''}
                            {loc.paintCode ? ` · Paint ${loc.paintCode}` : ''}
                          </div>
                        </div>
                        <div className="flex items-center gap-2">
                          <span className="font-mono text-[11px] text-text-tertiary tabular-nums">
                            {count} item(s)
                          </span>
                          <button
                            type="button"
                            aria-label={`Delete location ${loc.name}`}
                            onClick={async () => {
                              await api.delete(`/api/assets/locations/${loc.id}`);
                              refreshAll();
                            }}
                            className="p-1 text-rose-500 hover:bg-rose-500/10 rounded cursor-pointer"
                          >
                            <Trash2 className="size-3.5" />
                          </button>
                        </div>
                      </div>
                    );
                  })}
                </div>
              )}
            </AstryxSurface>

            <AstryxSurface variant="elevated" className="p-4">
              <h2 className="text-sm font-bold mb-3 flex items-center gap-2 text-text-primary">
                <Layers className="size-4 text-violet-500" /> Kits &amp; Grouped Bundles
              </h2>
              {items.filter((i) => i.isKit).length === 0 ? (
                <p className="text-xs text-text-tertiary">
                  Mark an item as a Kit in the Asset editor to bundle accessories inside it.
                </p>
              ) : (
                <div className="space-y-2">
                  {items
                    .filter((i) => i.isKit)
                    .map((kit) => {
                      const members = items.filter((m) => m.parentItemId === kit.id);
                      return (
                        <button
                          key={kit.id}
                          type="button"
                          onClick={() => setDetailItemId(kit.id)}
                          className="w-full text-left rounded-xl border border-violet-500/20 bg-violet-500/5 p-3 text-xs hover:bg-violet-500/10 transition-colors cursor-pointer"
                        >
                          <div className="font-bold text-text-primary">
                            {kit.itemName}{' '}
                            <span className="font-mono text-[10px] text-violet-600 dark:text-violet-400">
                              ({kit.assetTag})
                            </span>
                          </div>
                          <div className="mt-1 text-[11px] text-text-secondary">
                            {members.length === 0
                              ? 'No child items linked yet.'
                              : members.map((m) => m.itemName).join(', ')}
                          </div>
                        </button>
                      );
                    })}
                </div>
              )}
            </AstryxSurface>
          </div>
        </div>
      )}

      {/* ── WARRANTIES & RETURNS TAB ── */}
      {tab === 'warranties' && (
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
          <AstryxSurface variant="elevated" className="p-4 h-fit">
            <form
              className="space-y-3"
              onSubmit={async (e) => {
                e.preventDefault();
                if (!warrantyForm.providerName.trim()) return;
                await api.post('/api/assets/warranties', {
                  inventoryId: warrantyForm.inventoryId || null,
                  providerName: warrantyForm.providerName.trim(),
                  warrantyType: warrantyForm.warrantyType,
                  startDate: warrantyForm.startDate || null,
                  durationMonths: warrantyForm.durationMonths
                    ? parseInt(warrantyForm.durationMonths, 10)
                    : null,
                  expiryDate: warrantyForm.expiryDate || undefined,
                  policyNumber: warrantyForm.policyNumber || null,
                  claimUrl: warrantyForm.claimUrl || null,
                  claimPhone: warrantyForm.claimPhone || null,
                });
                setWarrantyForm({
                  inventoryId: '',
                  providerName: '',
                  warrantyType: 'manufacturer',
                  startDate: new Date().toISOString().slice(0, 10),
                  durationMonths: '12',
                  expiryDate: '',
                  policyNumber: '',
                  claimUrl: '',
                  claimPhone: '',
                });
                notify('Warranty registered.');
                refreshAll();
              }}
            >
              <h2 className="text-sm font-bold text-text-primary">Register Warranty</h2>
              <select
                className={`${inputCls} w-full`}
                value={warrantyForm.inventoryId}
                onChange={(e) => setWarrantyForm({ ...warrantyForm, inventoryId: e.target.value })}
              >
                <option value="">Link to asset (optional)</option>
                {items.map((i) => (
                  <option key={i.id} value={i.id}>
                    {i.itemName}
                  </option>
                ))}
              </select>
              <input
                className={`${inputCls} w-full`}
                placeholder="Provider / Manufacturer *"
                value={warrantyForm.providerName}
                onChange={(e) => setWarrantyForm({ ...warrantyForm, providerName: e.target.value })}
                required
              />
              <select
                className={`${inputCls} w-full`}
                value={warrantyForm.warrantyType}
                onChange={(e) => setWarrantyForm({ ...warrantyForm, warrantyType: e.target.value })}
              >
                <option value="manufacturer">Manufacturer</option>
                <option value="extended">Extended Plan</option>
                <option value="retailer">Retailer</option>
                <option value="credit_card">Credit Card Protection</option>
                <option value="statutory">Statutory</option>
                <option value="service_contract">Service Contract</option>
                <option value="insurance_addon">Insurance Rider</option>
              </select>
              <div className="grid grid-cols-2 gap-2">
                <input
                  type="date"
                  className={inputCls}
                  value={warrantyForm.startDate}
                  onChange={(e) => setWarrantyForm({ ...warrantyForm, startDate: e.target.value })}
                />
                <input
                  type="number"
                  className={`${inputCls} font-mono tabular-nums`}
                  placeholder="Months"
                  value={warrantyForm.durationMonths}
                  onChange={(e) => setWarrantyForm({ ...warrantyForm, durationMonths: e.target.value })}
                />
              </div>
              <input
                type="date"
                className={`${inputCls} w-full`}
                value={warrantyForm.expiryDate}
                onChange={(e) => setWarrantyForm({ ...warrantyForm, expiryDate: e.target.value })}
              />
              <input
                className={`${inputCls} w-full`}
                placeholder="Policy # / Claim Code"
                value={warrantyForm.policyNumber}
                onChange={(e) => setWarrantyForm({ ...warrantyForm, policyNumber: e.target.value })}
              />
              <input
                className={`${inputCls} w-full`}
                placeholder="Claim URL (optional)"
                value={warrantyForm.claimUrl}
                onChange={(e) => setWarrantyForm({ ...warrantyForm, claimUrl: e.target.value })}
              />
              <input
                className={`${inputCls} w-full`}
                placeholder="Claim Phone (optional)"
                value={warrantyForm.claimPhone}
                onChange={(e) => setWarrantyForm({ ...warrantyForm, claimPhone: e.target.value })}
              />
              <button type="submit" className={`${btnPrimary} w-full justify-center`}>
                <Plus className="size-3.5" /> Add Warranty
              </button>
            </form>
          </AstryxSurface>

          <div className="lg:col-span-2 space-y-3">
            {warranties.length === 0 ? (
              <AstryxSurface variant="elevated" className="py-10 text-center text-xs text-text-tertiary">
                No warranties tracked yet.
              </AstryxSurface>
            ) : (
              warranties.map((w) => {
                const linked = w.inventoryId ? itemMap.get(w.inventoryId) : null;
                const days = w.daysLeft ?? 0;
                const badgeCls =
                  days < 0
                    ? 'bg-background-secondary-default text-text-tertiary'
                    : days <= 7
                      ? 'bg-rose-500/15 text-rose-700 dark:text-rose-300'
                      : days <= 30
                        ? 'bg-amber-500/15 text-amber-700 dark:text-amber-300'
                        : days <= 90
                          ? 'bg-cyan-500/15 text-cyan-700 dark:text-cyan-300'
                          : 'bg-emerald-500/15 text-emerald-700 dark:text-emerald-300';
                return (
                  <AstryxSurface
                    key={w.id}
                    variant="elevated"
                    className="td-row-settle p-4 flex items-center justify-between gap-3"
                  >
                    <div className="space-y-1 text-xs">
                      <div className="font-bold text-text-primary">{linked?.itemName || w.providerName}</div>
                      <div className="text-text-secondary">
                        {w.providerName} ·{' '}
                        <span className="capitalize">{(w.warrantyType || 'manufacturer').replace('_', ' ')}</span>
                        {w.policyNumber ? ` · #${w.policyNumber}` : ''}
                      </div>
                      <div className="text-[11px] font-mono text-text-tertiary tabular-nums">
                        Expires {w.expiryDate}
                        {w.claimPhone ? ` · ${w.claimPhone}` : ''}
                      </div>
                    </div>
                    <div className="flex items-center gap-2 shrink-0">
                      <span className={`rounded-full px-2.5 py-1 font-mono text-[11px] font-bold tabular-nums ${badgeCls}`}>
                        {days < 0 ? `Expired (${Math.abs(days)}d)` : `${days}d left`}
                      </span>
                      <button
                        type="button"
                        aria-label={`Delete warranty ${w.providerName}`}
                        onClick={async () => {
                          await api.delete(`/api/assets/warranties/${w.id}`);
                          refreshAll();
                        }}
                        className="p-1.5 text-rose-500 hover:bg-rose-500/10 rounded-lg cursor-pointer"
                      >
                        <Trash2 className="size-3.5" />
                      </button>
                    </div>
                  </AstryxSurface>
                );
              })
            )}
          </div>
        </div>
      )}

      {/* ── ENCRYPTED VAULT TAB (cryptoVault.ts untouched) ── */}
      {tab === 'vault' && (
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
          <AstryxSurface variant="elevated" className="p-4 h-fit">
            <form className="space-y-3" onSubmit={handleVaultUpload}>
              <h2 className="text-sm font-bold flex items-center gap-2 text-text-primary">
                <Lock className="size-4 text-violet-500" /> Upload to R2 Vault
              </h2>
              <input
                type="file"
                className={`${inputCls} w-full`}
                onChange={(e) => setVaultFile(e.target.files?.[0] || null)}
                required
              />
              <input
                className={`${inputCls} w-full`}
                placeholder="Document Title"
                value={vaultTitle}
                onChange={(e) => setVaultTitle(e.target.value)}
              />
              <div className="grid grid-cols-2 gap-2">
                <select
                  className={inputCls}
                  value={vaultDocType}
                  onChange={(e) => setVaultDocType(e.target.value)}
                >
                  <option value="receipt">Receipt</option>
                  <option value="warranty">Warranty Card</option>
                  <option value="manual">User Manual</option>
                  <option value="certificate">Certificate</option>
                  <option value="contract">Contract</option>
                  <option value="deed">Deed / Title</option>
                  <option value="insurance_policy">Insurance Policy</option>
                  <option value="appraisal">Appraisal</option>
                  <option value="identity">Identity Doc</option>
                  <option value="other">Other</option>
                </select>
                <select
                  className={inputCls}
                  value={vaultCategory}
                  onChange={(e) => setVaultCategory(e.target.value)}
                >
                  <option value="Asset">Asset</option>
                  <option value="Identity">Identity</option>
                  <option value="Legal">Legal</option>
                  <option value="Financial">Financial</option>
                  <option value="Health">Health</option>
                  <option value="Home">Home</option>
                </select>
              </div>
              <select
                className={`${inputCls} w-full`}
                value={vaultItemId}
                onChange={(e) => setVaultItemId(e.target.value)}
              >
                <option value="">Attach to asset (optional)</option>
                {items.map((i) => (
                  <option key={i.id} value={i.id}>
                    {i.itemName}
                  </option>
                ))}
              </select>
              <div className="grid grid-cols-2 gap-2">
                <div>
                  <label className="text-[10px] text-text-tertiary block mb-0.5">Expiry / Renewal</label>
                  <input
                    type="date"
                    className={`${inputCls} w-full`}
                    value={vaultExpiry}
                    onChange={(e) => setVaultExpiry(e.target.value)}
                  />
                </div>
                <div>
                  <label className="text-[10px] text-text-tertiary block mb-0.5">Contract Cancel-By</label>
                  <input
                    type="date"
                    className={`${inputCls} w-full`}
                    value={vaultCancelBy}
                    onChange={(e) => setVaultCancelBy(e.target.value)}
                  />
                </div>
              </div>
              <label className="flex items-center gap-2 text-xs text-text-secondary cursor-pointer">
                <input
                  type="checkbox"
                  checked={vaultEncrypt}
                  onChange={(e) => setVaultEncrypt(e.target.checked)}
                  className="accent-violet-600"
                />
                Encrypt locally (AES-256-GCM zero-knowledge)
              </label>
              {vaultEncrypt && (
                <input
                  type="password"
                  className={`${inputCls} w-full`}
                  placeholder="Encryption passphrase (never uploaded)"
                  value={vaultPassphrase}
                  onChange={(e) => setVaultPassphrase(e.target.value)}
                  required
                />
              )}
              <button type="submit" disabled={uploadingVault} className={`${btnPrimary} w-full justify-center`}>
                <Upload className="size-3.5" />
                {uploadingVault ? 'Encrypting & Uploading...' : 'Save to Vault'}
              </button>
            </form>
          </AstryxSurface>

          <div className="lg:col-span-2 space-y-3">
            {vaultDocs.length === 0 ? (
              <AstryxSurface variant="elevated" className="py-10 text-center text-xs text-text-tertiary">
                Vault is empty. Store encrypted receipts, warranties, manuals, deeds, and contracts securely in R2.
              </AstryxSurface>
            ) : (
              vaultDocs.map((doc) => (
                <AstryxSurface
                  key={doc.id}
                  variant="elevated"
                  className="td-row-settle p-4 flex items-center justify-between gap-3"
                >
                  <div className="text-xs space-y-1 min-w-0">
                    <div className="flex items-center gap-2">
                      {doc.isEncrypted ? (
                        <Lock className="size-3.5 text-emerald-500 shrink-0" />
                      ) : (
                        <FileText className="size-3.5 text-text-tertiary shrink-0" />
                      )}
                      <span className="font-bold text-text-primary truncate">{doc.title}</span>
                      <span className="rounded bg-violet-500/12 px-1.5 py-0.5 text-[10px] text-violet-700 dark:text-violet-300 uppercase">
                        {doc.docType}
                      </span>
                    </div>
                    <div className="text-[11px] text-text-tertiary font-mono tabular-nums">
                      {formatBytes(doc.fileSize)} · {doc.category}
                      {doc.expiryDate ? ` · Expires ${doc.expiryDate}` : ''}
                      {doc.cancelByDate ? ` · Cancel by ${doc.cancelByDate}` : ''}
                    </div>
                  </div>
                  <div className="flex items-center gap-1.5 shrink-0">
                    <button
                      type="button"
                      title="Sync receipt note into Second Mind -> Assets folder"
                      onClick={async () => {
                        try {
                          await api.post(`/api/assets/vault/${doc.id}/sync-mind`, {});
                          notify('Synced to Second Mind -> Assets folder.');
                        } catch (err) {
                          notify(err instanceof Error ? err.message : 'Sync failed', 'err');
                        }
                      }}
                      className={btnSecondary}
                    >
                      <Link2 className="size-3.5 text-indigo-500" /> Mind
                    </button>
                    <button type="button" onClick={() => handleVaultDownload(doc)} className={btnSecondary}>
                      <Download className="size-3.5" /> {doc.isEncrypted ? 'Decrypt' : 'Download'}
                    </button>
                    <button
                      type="button"
                      aria-label={`Delete vault document ${doc.title}`}
                      onClick={async () => {
                        await api.delete(`/api/assets/vault/${doc.id}`);
                        refreshAll();
                      }}
                      className="p-2 text-rose-500 hover:bg-rose-500/10 rounded-lg cursor-pointer"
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

      {/* ── MAINTENANCE TAB ── */}
      {tab === 'maintenance' && (
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
          <AstryxSurface variant="elevated" className="p-4 h-fit">
            <form
              className="space-y-3"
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
              <h2 className="text-sm font-bold text-text-primary">Schedule Care / Repair</h2>
              <select
                className={`${inputCls} w-full`}
                value={maintForm.inventoryId}
                onChange={(e) => setMaintForm({ ...maintForm, inventoryId: e.target.value })}
              >
                <option value="">General Home / Asset</option>
                {items.map((i) => (
                  <option key={i.id} value={i.id}>
                    {i.itemName}
                  </option>
                ))}
              </select>
              <input
                className={`${inputCls} w-full`}
                placeholder="Task (e.g. HVAC Filter Replacement)"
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
                <option value="calibration">Calibration</option>
                <option value="inspection">Inspection</option>
                <option value="renovation">Renovation</option>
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

          <div className="lg:col-span-2 space-y-3">
            {maintLogs.length === 0 ? (
              <AstryxSurface variant="elevated" className="py-10 text-center text-xs text-text-tertiary">
                No maintenance or repair records yet.
              </AstryxSurface>
            ) : (
              maintLogs.map((m) => (
                <AstryxSurface
                  key={m.id}
                  variant="elevated"
                  className="td-row-settle p-4 flex flex-wrap items-center justify-between gap-3"
                >
                  <div className="text-xs space-y-1">
                    <div className="font-bold flex flex-wrap items-center gap-2 text-text-primary">
                      {m.title}
                      <span className="rounded bg-background-secondary-default px-1.5 py-0.5 text-[10px] capitalize text-text-secondary border border-separator-border">
                        {m.logType}
                      </span>
                      <span
                        className={`rounded px-1.5 py-0.5 text-[10px] capitalize font-semibold ${
                          m.status === 'completed'
                            ? 'bg-emerald-500/15 text-emerald-700 dark:text-emerald-300'
                            : 'bg-amber-500/15 text-amber-700 dark:text-amber-300'
                        }`}
                      >
                        {m.status}
                      </span>
                    </div>
                    <div className="text-[11px] text-text-tertiary font-mono tabular-nums">
                      {m.inventoryId ? `${itemMap.get(m.inventoryId)?.itemName || 'Asset'} · ` : ''}
                      {m.dueDate ? `Due ${m.dueDate}` : ''}
                      {m.recurrenceDays ? ` · Every ${m.recurrenceDays}d` : ''}
                      {m.cost ? ` · ${money(m.cost)}` : ''}
                    </div>
                  </div>
                  <div className="flex items-center gap-1.5">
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
                          <CalendarPlus className="size-3.5 text-violet-500" /> Planner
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
                          <Check className="size-3.5 text-emerald-500" /> Complete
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

      {/* ── INSURANCE & CLAIMS TAB ── */}
      {tab === 'insurance' && (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
          <div className="space-y-4">
            <AstryxSurface variant="elevated" className="p-4">
              <form
                className="space-y-3"
                onSubmit={async (e) => {
                  e.preventDefault();
                  if (!policyForm.providerName.trim()) return;
                  await api.post('/api/assets/insurance', {
                    providerName: policyForm.providerName.trim(),
                    policyNumber: policyForm.policyNumber || null,
                    policyType: policyForm.policyType,
                    coverageLimit: Number(policyForm.coverageLimit || 0),
                    deductible: Number(policyForm.deductible || 0),
                    singleItemCap: policyForm.singleItemCap ? Number(policyForm.singleItemCap) : null,
                    renewalDate: policyForm.renewalDate || null,
                  });
                  setPolicyForm({
                    providerName: '',
                    policyNumber: '',
                    policyType: 'homeowners',
                    coverageLimit: '',
                    deductible: '',
                    singleItemCap: '',
                    renewalDate: '',
                  });
                  notify('Insurance policy saved.');
                  refreshAll();
                }}
              >
                <h2 className="text-sm font-bold text-text-primary">Add Insurance Policy</h2>
                <div className="grid grid-cols-2 gap-2">
                  <input
                    className={inputCls}
                    placeholder="Provider *"
                    value={policyForm.providerName}
                    onChange={(e) => setPolicyForm({ ...policyForm, providerName: e.target.value })}
                    required
                  />
                  <input
                    className={inputCls}
                    placeholder="Policy #"
                    value={policyForm.policyNumber}
                    onChange={(e) => setPolicyForm({ ...policyForm, policyNumber: e.target.value })}
                  />
                  <select
                    className={inputCls}
                    value={policyForm.policyType}
                    onChange={(e) => setPolicyForm({ ...policyForm, policyType: e.target.value })}
                  >
                    <option value="homeowners">Homeowners</option>
                    <option value="renters">Renters</option>
                    <option value="auto">Auto</option>
                    <option value="valuables">Valuables Rider</option>
                    <option value="business">Business</option>
                  </select>
                  <input
                    type="number"
                    className={`${inputCls} font-mono tabular-nums`}
                    placeholder="Coverage Limit"
                    value={policyForm.coverageLimit}
                    onChange={(e) => setPolicyForm({ ...policyForm, coverageLimit: e.target.value })}
                  />
                  <input
                    type="number"
                    className={`${inputCls} font-mono tabular-nums`}
                    placeholder="Deductible"
                    value={policyForm.deductible}
                    onChange={(e) => setPolicyForm({ ...policyForm, deductible: e.target.value })}
                  />
                  <input
                    type="number"
                    className={`${inputCls} font-mono tabular-nums`}
                    placeholder="Single-Item Cap"
                    value={policyForm.singleItemCap}
                    onChange={(e) => setPolicyForm({ ...policyForm, singleItemCap: e.target.value })}
                  />
                </div>
                <button type="submit" className={btnPrimary}>
                  <Plus className="size-3.5" /> Add Policy
                </button>
              </form>
            </AstryxSurface>

            <div className="space-y-2">
              {policies.map((p) => (
                <AstryxSurface
                  key={p.id}
                  variant="elevated"
                  className="td-row-settle p-4 flex justify-between items-center text-xs"
                >
                  <div>
                    <div className="font-bold text-text-primary">
                      {p.providerName} ({p.policyType})
                    </div>
                    <div className="text-[11px] font-mono text-text-tertiary tabular-nums">
                      Limit {money(p.coverageLimit)} · Deductible {money(p.deductible)}
                      {p.singleItemCap ? ` · Cap ${money(p.singleItemCap)}` : ''}
                    </div>
                  </div>
                  <button
                    type="button"
                    aria-label={`Delete policy ${p.providerName}`}
                    onClick={async () => {
                      await api.delete(`/api/assets/insurance/${p.id}`);
                      refreshAll();
                    }}
                    className="p-1.5 text-rose-500 hover:bg-rose-500/10 rounded-lg cursor-pointer"
                  >
                    <Trash2 className="size-3.5" />
                  </button>
                </AstryxSurface>
              ))}
            </div>
          </div>

          <div className="space-y-4">
            <AstryxSurface variant="elevated" className="p-4">
              <form
                className="space-y-3"
                onSubmit={async (e) => {
                  e.preventDefault();
                  await api.post('/api/assets/claims', {
                    inventoryId: claimForm.inventoryId || null,
                    claimType: claimForm.claimType,
                    status: claimForm.status,
                    claimedAmount: Number(claimForm.claimedAmount || 0),
                    description: claimForm.description || null,
                    incidentDate: new Date().toISOString().slice(0, 10),
                  });
                  setClaimForm({ inventoryId: '', claimType: 'warranty', status: 'draft', claimedAmount: '', description: '' });
                  notify('Claim logged.');
                  refreshAll();
                }}
              >
                <h2 className="text-sm font-bold text-text-primary">
                  Open Claim (Warranty / Insurance / Return)
                </h2>
                <div className="grid grid-cols-2 gap-2">
                  <select
                    className={inputCls}
                    value={claimForm.inventoryId}
                    onChange={(e) => setClaimForm({ ...claimForm, inventoryId: e.target.value })}
                  >
                    <option value="">Select Asset...</option>
                    {items.map((i) => (
                      <option key={i.id} value={i.id}>
                        {i.itemName}
                      </option>
                    ))}
                  </select>
                  <select
                    className={inputCls}
                    value={claimForm.claimType}
                    onChange={(e) => setClaimForm({ ...claimForm, claimType: e.target.value })}
                  >
                    <option value="warranty">Warranty</option>
                    <option value="insurance">Insurance</option>
                    <option value="return">Return</option>
                    <option value="recall">Recall</option>
                  </select>
                  <select
                    className={inputCls}
                    value={claimForm.status}
                    onChange={(e) => setClaimForm({ ...claimForm, status: e.target.value })}
                  >
                    <option value="draft">Draft</option>
                    <option value="submitted">Submitted</option>
                    <option value="under_review">Under Review</option>
                    <option value="approved">Approved</option>
                    <option value="paid">Paid</option>
                  </select>
                  <input
                    type="number"
                    className={`${inputCls} font-mono tabular-nums`}
                    placeholder="Amount"
                    value={claimForm.claimedAmount}
                    onChange={(e) => setClaimForm({ ...claimForm, claimedAmount: e.target.value })}
                  />
                </div>
                <input
                  className={`${inputCls} w-full`}
                  placeholder="Description / issue summary"
                  value={claimForm.description}
                  onChange={(e) => setClaimForm({ ...claimForm, description: e.target.value })}
                />
                <button type="submit" className={btnPrimary}>
                  <Plus className="size-3.5" /> File Claim
                </button>
              </form>
            </AstryxSurface>

            <div className="space-y-2">
              {claims.map((cl) => (
                <AstryxSurface
                  key={cl.id}
                  variant="elevated"
                  className="td-row-settle p-4 flex justify-between items-center text-xs"
                >
                  <div>
                    <div className="font-bold capitalize text-text-primary">
                      {cl.claimType} Claim · {cl.status.replace('_', ' ')}
                    </div>
                    <div className="text-[11px] text-text-tertiary tabular-nums">
                      {cl.description || 'No description'} · {money(cl.claimedAmount)}
                    </div>
                  </div>
                  <button
                    type="button"
                    aria-label="Delete claim"
                    onClick={async () => {
                      await api.delete(`/api/assets/claims/${cl.id}`);
                      refreshAll();
                    }}
                    className="p-1.5 text-rose-500 hover:bg-rose-500/10 rounded-lg cursor-pointer"
                  >
                    <Trash2 className="size-3.5" />
                  </button>
                </AstryxSurface>
              ))}
            </div>
          </div>
        </div>
      )}

      {/* ── ALERTS & SETTINGS TAB ── */}
      {tab === 'alerts' && (
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
          <div className="lg:col-span-2 space-y-4">
            <AstryxSurface variant="elevated" className="p-4 flex flex-wrap items-center justify-between gap-2">
              <h2 className="text-sm font-bold flex items-center gap-2 text-text-primary">
                <Bell className="size-4 text-violet-500" />
                Notification Center ({unreadCount} unread)
              </h2>
              <div className="flex flex-wrap gap-2">
                <button
                  type="button"
                  disabled={sendingDigest}
                  onClick={handleSendDigest}
                  className={btnSecondary}
                >
                  <Mail className="size-3.5 text-violet-500" />
                  {sendingDigest ? 'Sending...' : 'Send Email Digest'}
                </button>
                <button type="button" onClick={handleEvaluateAlerts} className={btnSecondary}>
                  <RefreshCw className="size-3.5" /> Scan Now
                </button>
                <button
                  type="button"
                  onClick={async () => {
                    await api.post('/api/assets/notifications/read-all', {});
                    refreshAll();
                  }}
                  className={btnSecondary}
                >
                  Mark All Read
                </button>
              </div>
            </AstryxSurface>

            {notifications.length === 0 ? (
              <AstryxSurface variant="elevated" className="py-10 text-center text-xs text-text-tertiary">
                All clear! Click "Scan Now" to evaluate warranties, return windows, maintenance, consumables, and recalls.
              </AstryxSurface>
            ) : (
              <div className="space-y-2.5">
                {notifications.map((n) => (
                  <AstryxSurface
                    key={n.id}
                    variant="elevated"
                    className={`td-row-settle p-4 flex items-start justify-between gap-3 ${
                      n.isRead === 0 ? 'border-s-4 border-s-violet-500' : 'opacity-70'
                    }`}
                  >
                    <div className="text-xs space-y-0.5">
                      <div className="font-bold text-text-primary">{n.title}</div>
                      <div className="text-text-secondary">{n.message}</div>
                    </div>
                    <div className="flex gap-1 shrink-0">
                      {n.isRead === 0 && (
                        <button
                          type="button"
                          aria-label={`Mark ${n.title} read`}
                          onClick={async () => {
                            await api.patch(`/api/assets/notifications/${n.id}/read`, {});
                            refreshAll();
                          }}
                          className="p-1.5 text-emerald-500 hover:bg-emerald-500/10 rounded cursor-pointer"
                        >
                          <Check className="size-3.5" />
                        </button>
                      )}
                      <button
                        type="button"
                        aria-label={`Dismiss ${n.title}`}
                        onClick={async () => {
                          await api.delete(`/api/assets/notifications/${n.id}`);
                          refreshAll();
                        }}
                        className="p-1.5 text-text-tertiary hover:text-rose-500 hover:bg-rose-500/10 rounded cursor-pointer"
                      >
                        <X className="size-3.5" />
                      </button>
                    </div>
                  </AstryxSurface>
                ))}
              </div>
            )}

            {/* Shared Household / Adjuster Links Manager */}
            <AstryxSurface variant="elevated" className="p-4 space-y-3">
              <div>
                <h2 className="text-sm font-bold flex items-center gap-2 text-text-primary">
                  <Link2 className="size-4 text-amber-500" />
                  Shared Household / Adjuster Links
                </h2>
                <p className="text-[11px] text-text-tertiary mt-0.5">
                  Create expiring read-only inventory links for family members or insurance adjusters. Encrypted vault documents are never shared.
                </p>
              </div>
              <form onSubmit={handleCreateShareLink} className="space-y-2.5">
                <div className="grid grid-cols-1 sm:grid-cols-12 gap-2">
                  <input
                    className={`${inputCls} sm:col-span-7`}
                    placeholder="Title (e.g. StateFarm Claim #442)"
                    value={shareForm.title}
                    onChange={(e) => setShareForm({ ...shareForm, title: e.target.value })}
                    required
                  />
                  <select
                    aria-label="Link expiration"
                    className={`${inputCls} sm:col-span-3`}
                    value={shareForm.expiresInDays}
                    onChange={(e) => setShareForm({ ...shareForm, expiresInDays: e.target.value })}
                  >
                    <option value="7">7 days</option>
                    <option value="30">30 days</option>
                    <option value="90">90 days</option>
                  </select>
                  <button
                    type="submit"
                    disabled={creatingShare}
                    className={`${btnPrimary} sm:col-span-2 justify-center`}
                  >
                    <Plus className="size-3.5" /> Create
                  </button>
                </div>
                <div className="flex flex-wrap gap-4 text-xs text-text-secondary">
                  <label className="inline-flex items-center gap-2 cursor-pointer">
                    <input
                      type="checkbox"
                      checked={shareForm.includeValues}
                      onChange={(e) => setShareForm({ ...shareForm, includeValues: e.target.checked })}
                      className="accent-violet-600"
                    />
                    Include item costs &amp; values
                  </label>
                  <label className="inline-flex items-center gap-2 cursor-pointer">
                    <input
                      type="checkbox"
                      checked={shareForm.includeWarranties}
                      onChange={(e) => setShareForm({ ...shareForm, includeWarranties: e.target.checked })}
                      className="accent-violet-600"
                    />
                    Include warranty details
                  </label>
                </div>
              </form>

              {shareLinks.length === 0 ? (
                <p className="text-xs text-text-tertiary">No active share links created yet.</p>
              ) : (
                <div className="space-y-2">
                  {shareLinks.map((sh) => (
                    <div
                      key={sh.id}
                      className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-separator-border bg-background-secondary-default/50 px-3 py-2 text-xs"
                    >
                      <div className="min-w-0">
                        <div className="font-semibold text-text-primary truncate flex items-center gap-2">
                          <span>{sh.title}</span>
                          {sh.isExpired && (
                            <span className="rounded bg-rose-500/15 px-1.5 py-0.2 text-[10px] font-semibold text-rose-600 dark:text-rose-400">
                              Expired
                            </span>
                          )}
                        </div>
                        <div className="text-[11px] font-mono text-text-tertiary tabular-nums">
                          {sh.includeValues ? 'Values' : 'No Values'} ·{' '}
                          {sh.includeWarranties ? 'Warranties' : 'No Warranties'} · Expires{' '}
                          {(sh.expiresAt || '').slice(0, 10)}
                        </div>
                      </div>
                      <div className="flex items-center gap-1.5 shrink-0">
                        <button
                          type="button"
                          onClick={() => void handleCopyShareUrl(sh)}
                          className={btnSecondary}
                        >
                          <Copy className="size-3" /> Copy Link
                        </button>
                        <button
                          type="button"
                          aria-label={`Revoke share link ${sh.title}`}
                          onClick={async () => {
                            await api.delete(`/api/assets/shares/${sh.id}`);
                            notify('Share link revoked.');
                            refreshAll();
                          }}
                          className="p-2 text-rose-500 hover:bg-rose-500/10 rounded-lg cursor-pointer"
                        >
                          <Trash2 className="size-3.5" />
                        </button>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </AstryxSurface>
          </div>

          <div className="space-y-4">
            {/* Labels */}
            <AstryxSurface variant="elevated" className="p-4">
              <form
                className="space-y-2.5"
                onSubmit={async (e) => {
                  e.preventDefault();
                  if (!labelForm.name.trim()) return;
                  await api.post('/api/assets/labels', labelForm);
                  setLabelForm({ name: '', color: '#8b5cf6' });
                  notify('Label created.');
                  refreshAll();
                }}
              >
                <h3 className="text-xs font-bold flex items-center gap-1.5 text-text-primary">
                  <Tag className="size-3.5 text-violet-500" /> Manage Labels
                </h3>
                <div className="flex gap-2">
                  <input
                    className={`${inputCls} flex-1`}
                    placeholder="Fragile, Work, Insured..."
                    value={labelForm.name}
                    onChange={(e) => setLabelForm({ ...labelForm, name: e.target.value })}
                  />
                  <button type="submit" className={btnPrimary}>
                    Add
                  </button>
                </div>
                <div className="flex flex-wrap gap-1.5">
                  {labels.map((l) => (
                    <span
                      key={l.id}
                      className="inline-flex items-center gap-1 rounded-full bg-violet-500/10 px-2.5 py-0.5 text-[11px] font-medium text-violet-700 dark:text-violet-300"
                    >
                      {l.name}
                      <button
                        type="button"
                        aria-label={`Delete label ${l.name}`}
                        onClick={async () => {
                          await api.delete(`/api/assets/labels/${l.id}`);
                          refreshAll();
                        }}
                        className="cursor-pointer"
                      >
                        <X className="size-3" />
                      </button>
                    </span>
                  ))}
                </div>
              </form>
            </AstryxSurface>

            {/* Templates */}
            <AstryxSurface variant="elevated" className="p-4">
              <form
                className="space-y-2.5"
                onSubmit={async (e) => {
                  e.preventDefault();
                  if (!tplForm.name.trim()) return;
                  await api.post('/api/assets/templates', {
                    name: tplForm.name.trim(),
                    category: tplForm.category,
                    defaultWarrantyMonths: parseInt(tplForm.defaultWarrantyMonths || '12', 10),
                    defaultReturnDays: parseInt(tplForm.defaultReturnDays || '30', 10),
                  });
                  setTplForm({
                    name: '',
                    category: 'Electronics',
                    defaultWarrantyMonths: '12',
                    defaultReturnDays: '30',
                  });
                  notify('Template saved.');
                  refreshAll();
                }}
              >
                <h3 className="text-xs font-bold text-text-primary">Reusable Item Templates</h3>
                <input
                  className={`${inputCls} w-full`}
                  placeholder="Template name (e.g. Laptop)"
                  value={tplForm.name}
                  onChange={(e) => setTplForm({ ...tplForm, name: e.target.value })}
                />
                <div className="grid grid-cols-2 gap-2">
                  <input
                    type="number"
                    className={`${inputCls} font-mono tabular-nums`}
                    placeholder="Warranty (mo)"
                    value={tplForm.defaultWarrantyMonths}
                    onChange={(e) => setTplForm({ ...tplForm, defaultWarrantyMonths: e.target.value })}
                  />
                  <input
                    type="number"
                    className={`${inputCls} font-mono tabular-nums`}
                    placeholder="Return (days)"
                    value={tplForm.defaultReturnDays}
                    onChange={(e) => setTplForm({ ...tplForm, defaultReturnDays: e.target.value })}
                  />
                </div>
                <button type="submit" className={`${btnPrimary} w-full justify-center`}>
                  Save Template
                </button>
                <div className="space-y-1 text-[11px]">
                  {templates.map((t) => (
                    <div
                      key={t.id}
                      className="flex justify-between items-center py-1 border-b border-separator-border last:border-0 text-text-secondary"
                    >
                      <span>
                        {t.name} ({t.defaultWarrantyMonths}m / {t.defaultReturnDays}d)
                      </span>
                      <button
                        type="button"
                        aria-label={`Delete template ${t.name}`}
                        onClick={async () => {
                          await api.delete(`/api/assets/templates/${t.id}`);
                          refreshAll();
                        }}
                        className="text-rose-500 cursor-pointer"
                      >
                        <Trash2 className="size-3" />
                      </button>
                    </div>
                  ))}
                </div>
              </form>
            </AstryxSurface>

            {/* Alert Prefs */}
            {prefs && (
              <AstryxSurface variant="elevated" className="p-4 space-y-2 text-xs">
                <h3 className="font-bold text-text-primary">Alert Rules</h3>
                <div className="text-[11px] text-text-tertiary">
                  Warranty tiers: <span className="font-mono tabular-nums">{prefs.warrantyDays.join(' / ')} days</span>
                </div>
                <div className="text-[11px] text-text-tertiary">
                  Return tiers: <span className="font-mono tabular-nums">{prefs.returnDays.join(' / ')} days</span>
                </div>
                <div className="flex items-center justify-between pt-1 text-text-secondary">
                  <span>Recall Alerts</span>
                  <input
                    type="checkbox"
                    checked={prefs.recallAlertsEnabled}
                    onChange={async (e) => {
                      await api.put('/api/assets/notifications/prefs', { recallAlertsEnabled: e.target.checked });
                      refreshAll();
                    }}
                    className="accent-violet-600 cursor-pointer"
                  />
                </div>
                <div className="flex items-center justify-between text-text-secondary">
                  <span>Email Queue Fan-Out</span>
                  <input
                    type="checkbox"
                    checked={prefs.emailEnabled}
                    onChange={async (e) => {
                      await api.put('/api/assets/notifications/prefs', { emailEnabled: e.target.checked });
                      refreshAll();
                    }}
                    className="accent-violet-600 cursor-pointer"
                  />
                </div>
              </AstryxSurface>
            )}
          </div>
        </div>
      )}

      {/* Detail Slide-Over Drawer */}
      <AssetDetailDrawer
        open={Boolean(detailItem)}
        item={detailItem}
        location={detailItem?.locationId ? locationMap.get(detailItem.locationId) ?? null : null}
        warranties={detailItem ? warranties.filter((w) => w.inventoryId === detailItem.id) : []}
        maintenance={detailItem ? maintLogs.filter((m) => m.inventoryId === detailItem.id) : []}
        vaultDocs={detailItem ? vaultDocs.filter((d) => d.inventoryId === detailItem.id) : []}
        kitMembers={detailItem ? items.filter((m) => m.parentItemId === detailItem.id) : []}
        onClose={() => setDetailItemId(null)}
        onEdit={(item) => {
          setEditingItem(item);
          setEditorOpen(true);
        }}
        onCheckout={(item) => setCheckoutItem(item)}
        onCheckin={(item) => void handleCheckin(item)}
        onOpenTagModal={(item) => setQrItem(item)}
        onProvenancePdf={(item) => void handleProvenancePdf(item)}
        onDownloadVaultDoc={(doc) => void handleVaultDownload(doc)}
        onNotify={notify}
        onRefresh={refreshAll}
      />

      {/* Editor Modal */}
      <AssetEditorModal
        open={editorOpen}
        onClose={() => setEditorOpen(false)}
        initialItem={editingItem}
        locations={locations}
        labels={labels}
        templates={templates}
        kitCandidates={items.filter((i) => i.isKit)}
        onSave={handleSaveAsset}
      />

      {/* QR & Barcode Asset Tag Printable Modal */}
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
            aria-label={`Asset tag for ${qrItem.itemName}`}
            className="td-popover-enter relative z-10 w-full max-w-sm rounded-2xl border border-border-button-default bg-background-primary-default p-5 text-center space-y-3 shadow-sidebar"
          >
            <h3 className="text-sm font-bold text-text-primary">{qrItem.itemName}</h3>
            <div className="mx-auto rounded-xl bg-white p-4 border border-separator-border space-y-3">
              <svg
                width="140"
                height="140"
                viewBox="0 0 15 15"
                aria-label="Asset tag QR matrix"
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
                aria-label={`Asset barcode ${qrBarcodeCode}`}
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

      {/* Check-Out Custody Modal */}
      {checkoutItem && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
          <button
            type="button"
            aria-label="Close check-out modal"
            onClick={() => setCheckoutItem(null)}
            className="fixed inset-0 bg-black/60 backdrop-blur-[2px] cursor-pointer"
          />
          <form
            onSubmit={handleCheckout}
            role="dialog"
            aria-modal="true"
            aria-label={`Check out ${checkoutItem.itemName}`}
            className="td-popover-enter relative z-10 w-full max-w-sm rounded-2xl border border-border-button-default bg-background-primary-default p-5 space-y-3 shadow-sidebar"
          >
            <h3 className="text-sm font-bold text-text-primary">Check Out: {checkoutItem.itemName}</h3>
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
                Confirm Check-Out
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
            aria-label="Import assets from CSV"
            className="td-popover-enter relative z-10 w-full max-w-lg rounded-2xl border border-border-button-default bg-background-primary-default p-5 space-y-3 shadow-sidebar"
          >
            <h3 className="text-sm font-bold text-text-primary">Import Assets from CSV</h3>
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
              placeholder={'item_name,brand,cost,category\nSony A7 IV,Sony,2499,Photography & Audio'}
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
