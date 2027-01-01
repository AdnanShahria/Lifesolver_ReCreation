import React, { useState, useEffect, useRef } from 'react';
import { useQuery } from '@tanstack/react-query';
import {
  X,
  Plus,
  Trash2,
  Shield,
  Package,
  AlertTriangle,
  Sparkles,
  ScanBarcode,
  Camera,
  ChevronDown,
  ChevronRight,
  Link2,
  Loader2,
  CheckCircle2,
  Check
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { api } from '../_core/api';
import { useFinanceCurrency, formatCurrency } from '../Finance/hooks/finance/financeCurrency';
import { parseReceiptTextLocally } from './receiptParser';
import type {
  AssetItem,
  AssetLabel,
  AssetTemplate,
  BarcodeLookupResult,
  CustomField,
  FinanceEntryOption
} from './types';

interface Props {
  open: boolean;
  onClose: () => void;
  initialItem: AssetItem | null;
  labels: AssetLabel[];
  templates: AssetTemplate[];
  kitCandidates: AssetItem[];
  onSave: (payload: Record<string, unknown>, id?: string) => Promise<void>;
}

const CATEGORIES = [
  'Electronics',
  'Appliances',
  'Furniture',
  'Tools',
  'Vehicles',
  'Jewelry & Valuables',
  'Photography & Audio',
  'Collectibles',
  'Home & Garden',
  'Health & Fitness',
  'Documents & Media',
  'Other'
];

type OptionalSectionKey =
  | 'ocr'
  | 'identity'
  | 'warranty'
  | 'lifecycle'
  | 'extras'
  | 'notes';

interface DetectedBarcode {
  rawValue: string;
}

interface BarcodeDetectorLike {
  detect: (source: ImageBitmapSource) => Promise<DetectedBarcode[]>;
}

type BarcodeDetectorConstructor = new (options?: { formats?: string[] }) => BarcodeDetectorLike;

const CURRENCY_SYMBOLS: Record<string, string> = {
  BDT: '৳',
  USD: '$',
  EUR: '€',
  INR: '₹',
  GBP: '£'
};

export const AssetEditorModal: React.FC<Props> = ({
  open,
  onClose,
  initialItem,
  labels,
  templates,
  kitCandidates,
  onSave
}) => {
  const [defaultCurrency] = useFinanceCurrency();
  const [saving, setSaving] = useState(false);

  // Quick-add essential fields (4 clean essentials)
  const [itemName, setItemName] = useState('');
  const [cost, setCost] = useState('');
  const [purchaseDate, setPurchaseDate] = useState('');
  const [category, setCategory] = useState('Electronics');
  const [currency, setCurrency] = useState<string>(defaultCurrency || 'BDT');

  // Optional progressive-disclosure fields
  const [assetTag, setAssetTag] = useState('');
  const [brand, setBrand] = useState('');
  const [modelNumber, setModelNumber] = useState('');
  const [serialNumber, setSerialNumber] = useState('');
  const [barcode, setBarcode] = useState('');
  const [store, setStore] = useState('');
  const [parentItemId, setParentItemId] = useState('');
  const [isKit, setIsKit] = useState(false);
  const [quantity, setQuantity] = useState('1');
  const [minQuantity, setMinQuantity] = useState('0');
  const [isConsumable, setIsConsumable] = useState(false);
  const [currentValue, setCurrentValue] = useState('');
  const [depreciationMethod, setDepreciationMethod] = useState<'none' | 'straight_line' | 'declining_balance'>('straight_line');
  const [usefulLifeYears, setUsefulLifeYears] = useState('5');
  const [salvageValue, setSalvageValue] = useState('0');
  const [returnWindowDays, setReturnWindowDays] = useState('30');
  const [warrantyExpiry, setWarrantyExpiry] = useState('');
  const [condition, setCondition] = useState<'new' | 'excellent' | 'good' | 'fair' | 'poor' | 'broken'>('good');
  const [status, setStatus] = useState<'active' | 'maintenance' | 'checked_out' | 'sold' | 'discarded' | 'lost'>('active');
  const [heirAssignee, setHeirAssignee] = useState('');
  const [isInsured, setIsInsured] = useState(true);
  const [recallStatus, setRecallStatus] = useState<'none' | 'check_needed' | 'recalled' | 'resolved'>('none');
  const [recallNote, setRecallNote] = useState('');
  const [selectedLabels, setSelectedLabels] = useState<string[]>([]);
  const [customFields, setCustomFields] = useState<CustomField[]>([]);
  const [financeEntryId, setFinanceEntryId] = useState('');
  const [notes, setNotes] = useState('');
  const [error, setError] = useState('');

  // Collapsible optional sections (ALL closed by default for 5-second quick entry!)
  const [openSections, setOpenSections] = useState<Record<OptionalSectionKey, boolean>>({
    ocr: false,
    identity: false,
    warranty: false,
    lifecycle: false,
    extras: false,
    notes: false
  });

  const toggleSection = (key: OptionalSectionKey) => {
    setOpenSections((prev) => ({ ...prev, [key]: !prev[key] }));
  };

  // AI OCR & Barcode state
  const [ocrText, setOcrText] = useState('');
  const [ocrLoading, setOcrLoading] = useState(false);
  const [ocrStatus, setOcrStatus] = useState<{ text: string; kind: 'ok' | 'info' | 'err' } | null>(null);
  const [barcodeLoading, setBarcodeLoading] = useState(false);
  const [barcodeStatus, setBarcodeStatus] = useState<{ text: string; kind: 'ok' | 'info' | 'err' } | null>(null);
  const [scannerOpen, setScannerOpen] = useState(false);
  const [showAdvancedRecall, setShowAdvancedRecall] = useState(false);
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);

  const financeQ = useQuery({
    queryKey: ['assets', 'finance-entries'],
    queryFn: () => api.get<{ entries: FinanceEntryOption[] }>('/api/assets/finance-entries'),
    enabled: open && openSections.extras,
    staleTime: 60_000
  });
  const financeEntries = financeQ.data?.entries ?? [];

  const stopCamera = () => {
    if (streamRef.current) {
      streamRef.current.getTracks().forEach((track) => track.stop());
      streamRef.current = null;
    }
    setScannerOpen(false);
  };

  useEffect(() => {
    if (!open) {
      stopCamera();
      return;
    }
    setError('');
    setOcrStatus(null);
    setBarcodeStatus(null);
    setOcrText('');
    setShowAdvancedRecall(Boolean(initialItem && initialItem.recallStatus && initialItem.recallStatus !== 'none'));
    setOpenSections({
      ocr: false,
      identity: false,
      warranty: false,
      lifecycle: false,
      extras: false,
      notes: false
    });

    if (initialItem) {
      setItemName(initialItem.itemName);
      setAssetTag(initialItem.assetTag || '');
      setBrand(initialItem.brand || '');
      setModelNumber(initialItem.modelNumber || '');
      setSerialNumber(initialItem.serialNumber || '');
      setBarcode(initialItem.barcode || '');
      setCategory(initialItem.category || 'Other');
      setParentItemId(initialItem.parentItemId || '');
      setIsKit(Boolean(initialItem.isKit));
      setQuantity(String(initialItem.quantity ?? 1));
      setMinQuantity(String(initialItem.minQuantity ?? 0));
      setIsConsumable(Boolean(initialItem.isConsumable));
      setCost(initialItem.cost != null ? String(initialItem.cost) : '');
      setCurrentValue(initialItem.currentValue != null ? String(initialItem.currentValue) : '');
      setCurrency(initialItem.currency || defaultCurrency);
      setDepreciationMethod(initialItem.depreciationMethod || 'none');
      setUsefulLifeYears(initialItem.usefulLifeYears != null ? String(initialItem.usefulLifeYears) : '');
      setSalvageValue(initialItem.salvageValue != null ? String(initialItem.salvageValue) : '0');
      setPurchaseDate(initialItem.purchaseDate || '');
      setReturnWindowDays(initialItem.returnWindowDays != null ? String(initialItem.returnWindowDays) : '');
      setWarrantyExpiry(initialItem.warrantyExpiry || '');
      setStore(initialItem.store || '');
      setCondition(initialItem.condition || 'good');
      setStatus(initialItem.status || 'active');
      setHeirAssignee(initialItem.heirAssignee || '');
      setIsInsured(Boolean(initialItem.isInsured));
      setRecallStatus(initialItem.recallStatus || 'none');
      setRecallNote(initialItem.recallNote || '');
      setSelectedLabels(initialItem.labels || []);
      setCustomFields(initialItem.customFields || []);
      setFinanceEntryId(initialItem.financeEntryId || '');
      setNotes(initialItem.notes || '');
    } else {
      setItemName('');
      setAssetTag('');
      setBrand('');
      setModelNumber('');
      setSerialNumber('');
      setBarcode('');
      setCategory('Electronics');
      setParentItemId('');
      setIsKit(false);
      setQuantity('1');
      setMinQuantity('0');
      setIsConsumable(false);
      setCost('');
      setCurrentValue('');
      setCurrency(defaultCurrency || 'BDT');
      setDepreciationMethod('straight_line');
      setUsefulLifeYears('5');
      setSalvageValue('0');
      setPurchaseDate(new Date().toISOString().slice(0, 10));
      setReturnWindowDays('30');
      setWarrantyExpiry('');
      setStore('');
      setCondition('new');
      setStatus('active');
      setHeirAssignee('');
      setIsInsured(true);
      setRecallStatus('none');
      setRecallNote('');
      setSelectedLabels([]);
      setCustomFields([]);
      setFinanceEntryId('');
      setNotes('');
    }
  }, [open, initialItem, defaultCurrency]);

  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        if (scannerOpen) stopCamera();
        else onClose();
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, scannerOpen, onClose]);

  if (!open) return null;

  const applyTemplate = (tplId: string) => {
    const tpl = templates.find((t) => t.id === tplId);
    if (!tpl) return;
    setCategory(tpl.category);
    if (tpl.defaultReturnDays != null) setReturnWindowDays(String(tpl.defaultReturnDays));
    if (tpl.defaultDepreciationMethod) setDepreciationMethod(tpl.defaultDepreciationMethod);
    if (tpl.defaultUsefulLifeYears != null) setUsefulLifeYears(String(tpl.defaultUsefulLifeYears));
    if (tpl.fieldsSchema?.length) setCustomFields(tpl.fieldsSchema.map((f) => ({ ...f })));
  };

  const addMonthsToWarranty = (months: number, additive = false) => {
    const baseStr = additive && warrantyExpiry
      ? warrantyExpiry
      : purchaseDate || new Date().toISOString().slice(0, 10);
    const [y, m, d] = baseStr.split('-').map(Number);
    if (!y || !m || !d) return;
    const dt = new Date(y, m - 1 + months, d);
    const yy = dt.getFullYear();
    const mm = String(dt.getMonth() + 1).padStart(2, '0');
    const dd = String(dt.getDate()).padStart(2, '0');
    setWarrantyExpiry(`${yy}-${mm}-${dd}`);
  };

  const handleOcrExtract = () => {
    if (!ocrText.trim()) {
      setOcrStatus({ text: 'Paste receipt or invoice text first.', kind: 'err' });
      return;
    }
    setOcrLoading(true);
    setOcrStatus(null);
    try {
      const p = parseReceiptTextLocally(ocrText);
      if (p.itemName) setItemName(p.itemName);
      if (p.brand) setBrand(p.brand);
      if (p.modelNumber) setModelNumber(p.modelNumber);
      if (p.serialNumber) setSerialNumber(p.serialNumber);
      if (p.store) setStore(p.store);
      if (p.cost != null && Number.isFinite(Number(p.cost))) setCost(String(p.cost));
      if (p.currency) setCurrency(p.currency);
      if (p.purchaseDate) setPurchaseDate(p.purchaseDate);
      if (p.returnWindowDays != null) setReturnWindowDays(String(p.returnWindowDays));
      if (p.warrantyExpiry) setWarrantyExpiry(p.warrantyExpiry);
      if (p.category && CATEGORIES.includes(p.category)) setCategory(p.category);

      if (p.matchedFields.length > 0) {
        setOcrStatus({
          text: `Auto-filled (Free · Offline): ${p.matchedFields.join(', ')}`,
          kind: 'ok'
        });
      } else {
        setOcrStatus({
          text: 'Could not detect known fields. Try adding lines like "Price: 1670" or "Date: 2026-12-01".',
          kind: 'info'
        });
      }
    } catch (err) {
      setOcrStatus({ text: err instanceof Error ? err.message : 'Extraction failed.', kind: 'err' });
    } finally {
      setOcrLoading(false);
    }
  };

  const handleBarcodeLookup = async (overrideCode?: string) => {
    const code = (overrideCode ?? barcode).trim();
    if (!code) {
      setBarcodeStatus({ text: 'Enter a barcode first.', kind: 'err' });
      return;
    }
    setBarcodeLoading(true);
    setBarcodeStatus(null);
    try {
      const res = await api.post<BarcodeLookupResult>('/api/assets/barcode/lookup', { barcode: code });
      if (res.found && res.product) {
        if (res.product.itemName) setItemName(res.product.itemName);
        if (res.product.brand) setBrand(res.product.brand);
        if (res.product.category && CATEGORIES.includes(res.product.category)) setCategory(res.product.category);
        setBarcodeStatus({ text: `Found via ${res.source}.`, kind: 'ok' });
      } else {
        setBarcodeStatus({ text: 'No match found. Fill manually.', kind: 'info' });
      }
    } catch (err) {
      setBarcodeStatus({ text: err instanceof Error ? err.message : 'Lookup failed.', kind: 'err' });
    } finally {
      setBarcodeLoading(false);
    }
  };

  const startCameraScanner = async () => {
    const Detector = (window as unknown as { BarcodeDetector?: BarcodeDetectorConstructor }).BarcodeDetector;
    if (!Detector || !navigator.mediaDevices?.getUserMedia) {
      setBarcodeStatus({
        text: 'Live camera barcode scanning is not built into Windows desktop Chrome/Firefox. Type or paste the barcode number above and click the scan/lookup button — or open LifeSolver on Android Chrome to use your phone camera.',
        kind: 'info'
      });
      return;
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment' } });
      streamRef.current = stream;
      setScannerOpen(true);
      const detector = new Detector({ formats: ['ean_13', 'ean_8', 'upc_a', 'upc_e', 'code_128', 'qr_code'] });
      window.setTimeout(() => {
        if (videoRef.current) {
          videoRef.current.srcObject = stream;
          void videoRef.current.play();
        }
        const scan = async () => {
          if (!streamRef.current || !videoRef.current) return;
          try {
            const codes = await detector.detect(videoRef.current);
            if (codes.length > 0 && codes[0].rawValue) {
              const found = codes[0].rawValue.trim();
              setBarcode(found);
              stopCamera();
              void handleBarcodeLookup(found);
              return;
            }
          } catch {
            // keep scanning
          }
          window.requestAnimationFrame(() => void scan());
        };
        void scan();
      }, 150);
    } catch {
      setBarcodeStatus({ text: 'Camera permission denied.', kind: 'err' });
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!itemName.trim()) {
      setError('Item name is required.');
      return;
    }
    setSaving(true);
    setError('');
    try {
      await onSave(
        {
          itemName: itemName.trim(),
          assetTag: assetTag.trim() || null,
          brand: brand.trim() || null,
          modelNumber: modelNumber.trim() || null,
          serialNumber: serialNumber.trim() || null,
          barcode: barcode.trim() || null,
          category,
          locationId: initialItem?.locationId ?? null,
          parentItemId: parentItemId || null,
          isKit,
          quantity: Math.max(0, parseInt(quantity || '1', 10) || 1),
          minQuantity: Math.max(0, parseInt(minQuantity || '0', 10) || 0),
          isConsumable,
          cost: cost ? Number(cost) : null,
          currentValue: currentValue ? Number(currentValue) : null,
          currency: currency || defaultCurrency,
          depreciationMethod,
          usefulLifeYears: usefulLifeYears ? Number(usefulLifeYears) : null,
          salvageValue: salvageValue ? Number(salvageValue) : 0,
          purchaseDate: purchaseDate || null,
          returnWindowDays: returnWindowDays ? parseInt(returnWindowDays, 10) : null,
          warrantyExpiry: warrantyExpiry || null,
          store: store.trim() || null,
          condition,
          status,
          heirAssignee: heirAssignee.trim() || null,
          isInsured,
          recallStatus,
          recallNote: recallNote.trim() || null,
          labels: selectedLabels,
          customFields: customFields.filter((f) => f.key.trim()),
          financeEntryId: financeEntryId || null,
          notes: notes.trim() || null
        },
        initialItem?.id
      );
      onClose();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to save asset.');
    } finally {
      setSaving(false);
    }
  };

  const inputCls =
    'w-full rounded-xl border border-border-button-default bg-background-primary-default px-3 py-2 text-xs text-text-primary outline-none transition focus:border-cyan-500';
  const labelCls = 'block text-[11px] font-semibold text-text-secondary mb-1';
  const symbol = CURRENCY_SYMBOLS[currency] || currency;

  const sectionChips: Array<{ key: OptionalSectionKey; label: string; filled: boolean }> = [
    { key: 'ocr', label: 'Auto Fill (Free)', filled: Boolean(ocrText) },
    { key: 'identity', label: 'Brand / Serial', filled: Boolean(brand || modelNumber || serialNumber || barcode) },
    { key: 'warranty', label: 'Warranty & Return', filled: Boolean(warrantyExpiry || store) },
    { key: 'lifecycle', label: 'Kit / Estate / Dep.', filled: Boolean(isKit || isConsumable || parentItemId || heirAssignee) },
    { key: 'extras', label: 'Labels & Extra Info', filled: Boolean(selectedLabels.length || customFields.length || financeEntryId) },
    { key: 'notes', label: 'Notes', filled: Boolean(notes || recallStatus !== 'none') }
  ];

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/55 backdrop-blur-xs p-3"
      onClick={(e) => {
        if (e.target === e.currentTarget) {
          stopCamera();
          onClose();
        }
      }}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-label={initialItem ? 'Edit Asset' : 'Add Asset'}
        className="w-full max-w-xl max-h-[90vh] overflow-hidden rounded-3xl border border-border-button-default bg-background-primary-default shadow-2xl flex flex-col td-popover-enter"
      >
        {/* Clean Compact Header */}
        <div className="flex items-center justify-between border-b border-separator-border px-5 py-3.5 shrink-0">
          <div className="flex items-center gap-2.5">
            <div className="flex size-8 items-center justify-center rounded-xl bg-amber-500/12 text-amber-600 dark:text-amber-400">
              <Package className="size-4" />
            </div>
            <div>
              <h2 className="text-sm font-bold text-text-primary leading-tight">
                {initialItem ? `Edit · ${initialItem.assetTag || 'Item'}` : 'Quick Add Item'}
              </h2>
              <p className="text-[11px] text-text-tertiary">
                Fill essentials in seconds — expand optional details only if needed.
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={() => {
              stopCamera();
              onClose();
            }}
            aria-label="Close modal"
            className="inline-flex size-8 items-center justify-center rounded-xl text-text-tertiary hover:bg-background-secondary-default hover:text-text-primary cursor-pointer"
          >
            <X className="size-4" />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="overflow-y-auto flex-1 p-5 space-y-4">
          {error && (
            <div className="rounded-xl border border-rose-500/30 bg-rose-500/10 px-3 py-2 text-xs text-rose-600 dark:text-rose-300 flex items-center gap-2">
              <AlertTriangle className="size-3.5 shrink-0" />
              {error}
            </div>
          )}

          {/* ── 1. Essentials (4 clean fields + Insured checkbox) ── */}
          <div className="space-y-3">
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div className="sm:col-span-2">
                <label className={labelCls}>Item Name *</label>
                <input
                  autoFocus
                  className={inputCls}
                  value={itemName}
                  onChange={(e) => setItemName(e.target.value)}
                  placeholder="e.g. Sony WH-1000XM5 or Fridge"
                  required
                />
              </div>
              <div>
                <label className={labelCls}>Price / Cost ({symbol})</label>
                <input
                  type="number"
                  step="0.01"
                  className={`${inputCls} font-mono tabular-nums`}
                  value={cost}
                  onChange={(e) => setCost(e.target.value)}
                  placeholder="0"
                />
              </div>
              <div>
                <label className={labelCls}>Purchase Date</label>
                <input
                  type="date"
                  className={inputCls}
                  value={purchaseDate}
                  onChange={(e) => setPurchaseDate(e.target.value)}
                />
              </div>
              <div className="sm:col-span-2">
                <label className={labelCls}>Category</label>
                <select className={inputCls} value={category} onChange={(e) => setCategory(e.target.value)}>
                  {CATEGORIES.map((c) => <option key={c} value={c}>{c}</option>)}
                </select>
              </div>
            </div>

            <div className="flex items-center justify-between gap-2 pt-0.5">
              <label className="inline-flex items-center gap-2 text-xs text-text-secondary cursor-pointer">
                <input
                  type="checkbox"
                  checked={isInsured}
                  onChange={(e) => setIsInsured(e.target.checked)}
                  className="rounded accent-cyan-600"
                />
                <Shield className="size-3.5 text-emerald-500" />
                <span>Covered by insurance</span>
              </label>

              {!initialItem && templates.length > 0 && (
                <select
                  defaultValue=""
                  onChange={(e) => applyTemplate(e.target.value)}
                  className="rounded-lg border border-border-button-default bg-background-secondary-default px-2.5 py-1 text-[11px] font-medium text-text-secondary outline-none"
                >
                  <option value="">Use template...</option>
                  {templates.map((t) => (
                    <option key={t.id} value={t.id}>{t.name}</option>
                  ))}
                </select>
              )}
            </div>
          </div>

          {/* ── 2. Optional Details Toggle Pills (Progressive Disclosure) ── */}
          <div className="border-t border-separator-border pt-3 space-y-2.5">
            <div className="text-[10.5px] font-semibold uppercase tracking-wider text-text-tertiary">
              Optional Details (tap to expand)
            </div>
            <div className="flex flex-wrap gap-1.5">
              {sectionChips.map((chip) => {
                const isOpen = openSections[chip.key];
                return (
                  <button
                    key={chip.key}
                    type="button"
                    onClick={() => toggleSection(chip.key)}
                    className={cx(
                      'inline-flex items-center gap-1 rounded-full border px-2.5 py-1 text-[11px] font-semibold transition cursor-pointer td-pressable',
                      isOpen
                        ? 'border-cyan-500/40 bg-cyan-500/12 text-cyan-700 dark:text-cyan-300'
                        : 'border-border-button-default bg-background-secondary-default/70 text-text-secondary hover:text-text-primary'
                    )}
                  >
                    {isOpen ? <ChevronDown className="size-3" /> : <ChevronRight className="size-3" />}
                    <span>{chip.label}</span>
                    {chip.filled && !isOpen && <Check className="size-3 text-emerald-500" />}
                  </button>
                );
              })}
            </div>

            {/* Free Local Receipt Extractor (zero API calls) */}
            {openSections.ocr && (
              <div className="rounded-2xl border border-separator-border bg-background-secondary-default/60 p-3 space-y-2 td-section-collapse">
                <div className="flex items-center justify-between text-xs font-semibold text-text-primary">
                  <span className="inline-flex items-center gap-1.5">
                    <Sparkles className="size-3.5 text-emerald-500" /> Free Receipt / Invoice Auto-Fill
                  </span>
                  <div className="flex items-center gap-2">
                    <span className="rounded-full bg-emerald-500/12 px-2 py-0.5 text-[10px] font-semibold text-emerald-600 dark:text-emerald-400">
                      100% Free · Offline
                    </span>
                    <label className="text-[11px] text-cyan-600 cursor-pointer hover:underline">
                      Load .txt
                      <input
                        type="file"
                        accept=".txt,text/plain"
                        className="hidden"
                        onChange={async (e) => {
                          const file = e.target.files?.[0];
                          if (file) setOcrText(await file.text());
                        }}
                      />
                    </label>
                  </div>
                </div>
                <p className="text-[10.5px] text-text-tertiary leading-snug">
                  Paste any SMS, Daraz/Star Tech/Ryans invoice, or receipt text below. Runs locally on your device and auto-fills name, price, date, store, serial &amp; warranty.
                </p>
                <textarea
                  rows={3}
                  className={inputCls}
                  value={ocrText}
                  onChange={(e) => setOcrText(e.target.value)}
                  placeholder={'Example:\nStar Tech\nLogitech G102 Mouse\nTotal: 1670 BDT\nDate: 2027-01-01\n2 Years Warranty'}
                />
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <button
                    type="button"
                    disabled={ocrLoading}
                    onClick={handleOcrExtract}
                    className="inline-flex items-center gap-1.5 rounded-xl bg-emerald-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-emerald-700 disabled:opacity-50 cursor-pointer"
                  >
                    {ocrLoading ? <Loader2 className="size-3.5 animate-spin" /> : <Sparkles className="size-3.5" />}
                    <span>Extract Fields (Free)</span>
                  </button>
                  {ocrStatus && (
                    <span className={cx('text-[11px] font-medium flex items-center gap-1', ocrStatus.kind === 'err' ? 'text-rose-500' : 'text-emerald-600 dark:text-emerald-400')}>
                      <CheckCircle2 className="size-3 shrink-0" /> <span>{ocrStatus.text}</span>
                    </span>
                  )}
                </div>
              </div>
            )}

            {/* Brand, Serial, Model & Barcode */}
            {openSections.identity && (
              <div className="rounded-2xl border border-separator-border bg-background-secondary-default/60 p-3 grid grid-cols-2 gap-2.5 td-section-collapse">
                <div>
                  <label className={labelCls}>Brand</label>
                  <input className={inputCls} value={brand} onChange={(e) => setBrand(e.target.value)} placeholder="Apple, Sony..." />
                </div>
                <div>
                  <label className={labelCls}>Model #</label>
                  <input className={inputCls} value={modelNumber} onChange={(e) => setModelNumber(e.target.value)} placeholder="Model code" />
                </div>
                <div>
                  <label className={labelCls}>Serial #</label>
                  <input className={`${inputCls} font-mono`} value={serialNumber} onChange={(e) => setSerialNumber(e.target.value)} placeholder="Serial" />
                </div>
                <div>
                  <label className={labelCls}>Item Code (auto)</label>
                  <input className={`${inputCls} font-mono`} value={assetTag} onChange={(e) => setAssetTag(e.target.value)} placeholder="AST-0001" />
                </div>
                <div className="col-span-2 space-y-1.5">
                  <label className={labelCls}>Barcode / UPC / EAN</label>
                  <div className="flex gap-1.5">
                    <input className={`${inputCls} font-mono flex-1`} value={barcode} onChange={(e) => setBarcode(e.target.value)} placeholder="Scan or type code" />
                    <button type="button" onClick={() => void handleBarcodeLookup()} disabled={barcodeLoading} className="inline-flex items-center gap-1 rounded-xl border border-border-button-default bg-background-primary-default px-2.5 text-xs font-semibold text-text-primary hover:bg-background-tertiary-default cursor-pointer">
                      {barcodeLoading ? <Loader2 className="size-3.5 animate-spin" /> : <ScanBarcode className="size-3.5" />}
                    </button>
                    <button type="button" onClick={() => void (scannerOpen ? stopCamera() : startCameraScanner())} className="inline-flex items-center justify-center rounded-xl border border-border-button-default bg-background-primary-default px-2.5 text-text-primary hover:bg-background-tertiary-default cursor-pointer" aria-label="Scan with camera">
                      <Camera className="size-3.5" />
                    </button>
                  </div>
                  {barcodeStatus && <p className={cx('text-[11px]', barcodeStatus.kind === 'err' ? 'text-rose-500' : 'text-text-secondary')}>{barcodeStatus.text}</p>}
                  {scannerOpen && <video ref={videoRef} className="w-full h-36 rounded-xl bg-black object-cover" muted playsInline />}
                </div>
              </div>
            )}

            {/* Warranty, Store & Return Window */}
            {openSections.warranty && (
              <div className="rounded-2xl border border-separator-border bg-background-secondary-default/60 p-3 space-y-2.5 td-section-collapse">
                <div className="grid grid-cols-2 gap-2.5">
                  <div>
                    <label className={labelCls}>Store / Vendor</label>
                    <input className={inputCls} value={store} onChange={(e) => setStore(e.target.value)} placeholder="Star Tech, Ryans, Daraz..." />
                  </div>
                  <div>
                    <label className={labelCls}>Return Window (days)</label>
                    <input type="number" className={`${inputCls} font-mono`} value={returnWindowDays} onChange={(e) => setReturnWindowDays(e.target.value)} placeholder="30" />
                  </div>
                  <div>
                    <label className={labelCls}>Warranty Expiry</label>
                    <input type="date" className={inputCls} value={warrantyExpiry} onChange={(e) => setWarrantyExpiry(e.target.value)} />
                  </div>
                  <div>
                    <label className={labelCls}>Currency</label>
                    <select className={`${inputCls} font-mono`} value={currency} onChange={(e) => setCurrency(e.target.value)}>
                      <option value="BDT">BDT (৳)</option>
                      <option value="USD">USD ($)</option>
                      <option value="EUR">EUR (€)</option>
                      <option value="INR">INR (₹)</option>
                      <option value="GBP">GBP (£)</option>
                    </select>
                  </div>
                </div>
                <div className="flex flex-wrap items-center gap-1.5 pt-0.5">
                  <span className="text-[10.5px] font-medium text-text-tertiary mr-1">Quick Warranty:</span>
                  {[
                    { label: '6m', months: 6, add: false },
                    { label: '1 Year', months: 12, add: false },
                    { label: '2 Years', months: 24, add: false },
                    { label: '3 Years', months: 36, add: false },
                    { label: '+1 Year', months: 12, add: true },
                  ].map((btn) => (
                    <button
                      key={btn.label}
                      type="button"
                      onClick={() => addMonthsToWarranty(btn.months, btn.add)}
                      className={cx(
                        'rounded-full border px-2.5 py-0.5 text-[10.5px] font-semibold transition cursor-pointer td-pressable',
                        btn.add
                          ? 'border-cyan-500/40 bg-cyan-500/12 text-cyan-700 dark:text-cyan-300 hover:bg-cyan-500/20'
                          : 'border-border-button-default bg-background-primary-default text-text-secondary hover:text-text-primary hover:bg-background-tertiary-default'
                      )}
                    >
                      {btn.label}
                    </button>
                  ))}
                  {warrantyExpiry && (
                    <button
                      type="button"
                      onClick={() => setWarrantyExpiry('')}
                      className="rounded-full px-2 py-0.5 text-[10.5px] font-medium text-rose-500 hover:bg-rose-500/10 cursor-pointer"
                    >
                      Clear
                    </button>
                  )}
                </div>
              </div>
            )}

            {/* Depreciation, Kits, Consumables & Estate */}
            {openSections.lifecycle && (
              <div className="rounded-2xl border border-separator-border bg-background-secondary-default/60 p-3 space-y-2.5 td-section-collapse">
                <div className="grid grid-cols-2 gap-2.5">
                  <div>
                    <label className={labelCls}>Condition</label>
                    <select className={inputCls} value={condition} onChange={(e) => setCondition(e.target.value as any)}>
                      <option value="new">New</option>
                      <option value="excellent">Excellent</option>
                      <option value="good">Good</option>
                      <option value="fair">Fair</option>
                      <option value="poor">Poor</option>
                      <option value="broken">Broken</option>
                    </select>
                  </div>
                  <div>
                    <label className={labelCls}>Status</label>
                    <select className={inputCls} value={status} onChange={(e) => setStatus(e.target.value as any)}>
                      <option value="active">Active</option>
                      <option value="maintenance">Maintenance</option>
                      <option value="checked_out">Checked Out</option>
                      <option value="sold">Sold</option>
                      <option value="discarded">Discarded</option>
                    </select>
                  </div>
                  <div>
                    <label className={labelCls}>Quantity</label>
                    <input type="number" min="0" className={`${inputCls} font-mono`} value={quantity} onChange={(e) => setQuantity(e.target.value)} />
                  </div>
                  <div>
                    <label className={labelCls}>Min Stock Alert</label>
                    <input type="number" min="0" className={`${inputCls} font-mono`} value={minQuantity} onChange={(e) => setMinQuantity(e.target.value)} />
                  </div>
                  <div>
                    <label className={labelCls}>Depreciation</label>
                    <select className={inputCls} value={depreciationMethod} onChange={(e) => setDepreciationMethod(e.target.value as any)}>
                      <option value="none">None</option>
                      <option value="straight_line">Straight Line</option>
                      <option value="declining_balance">Declining Balance</option>
                    </select>
                  </div>
                  <div>
                    <label className={labelCls}>Useful Life (yrs)</label>
                    <input type="number" step="0.5" className={`${inputCls} font-mono`} value={usefulLifeYears} onChange={(e) => setUsefulLifeYears(e.target.value)} />
                  </div>
                  <div>
                    <label className={labelCls}>Manual Value ({symbol})</label>
                    <input type="number" step="0.01" className={`${inputCls} font-mono`} value={currentValue} onChange={(e) => setCurrentValue(e.target.value)} placeholder="Auto" />
                  </div>
                  <div>
                    <label className={labelCls}>Heir / Assignee</label>
                    <input className={inputCls} value={heirAssignee} onChange={(e) => setHeirAssignee(e.target.value)} placeholder="Optional" />
                  </div>
                  <div className="col-span-2">
                    <label className={labelCls}>Parent Kit Bundle</label>
                    <select className={inputCls} value={parentItemId} onChange={(e) => setParentItemId(e.target.value)}>
                      <option value="">Standalone Item</option>
                      {kitCandidates.filter((k) => k.id !== initialItem?.id).map((k) => (
                        <option key={k.id} value={k.id}>{k.itemName}</option>
                      ))}
                    </select>
                  </div>
                </div>
                <div className="flex flex-wrap gap-4 text-xs text-text-secondary">
                  <label className="inline-flex items-center gap-1.5 cursor-pointer">
                    <input type="checkbox" checked={isKit} onChange={(e) => setIsKit(e.target.checked)} className="accent-cyan-600" />
                    Kit / Bundle Parent
                  </label>
                  <label className="inline-flex items-center gap-1.5 cursor-pointer">
                    <input type="checkbox" checked={isConsumable} onChange={(e) => setIsConsumable(e.target.checked)} className="accent-cyan-600" />
                    Consumable
                  </label>
                </div>
              </div>
            )}

            {/* Labels, Finance Link & Extra Info */}
            {openSections.extras && (
              <div className="rounded-2xl border border-separator-border bg-background-secondary-default/60 p-3 space-y-3 td-section-collapse">
                <div>
                  <label className={labelCls}>
                    <span className="inline-flex items-center gap-1"><Link2 className="size-3" /> Link to a Finance Expense (optional)</span>
                  </label>
                  <p className="text-[10.5px] text-text-tertiary mb-1.5">
                    Already logged this purchase in Finance? Select it here so both records stay connected.
                  </p>
                  <select className={inputCls} value={financeEntryId} onChange={(e) => setFinanceEntryId(e.target.value)}>
                    <option value="">Not linked to any expense</option>
                    {financeEntries.map((fe) => (
                      <option key={fe.id} value={fe.id}>
                        {(fe.payee || fe.description || fe.category || 'Expense')} · {formatCurrency(fe.amount, defaultCurrency)} · {(fe.date || '').slice(0, 10)}
                      </option>
                    ))}
                  </select>
                </div>

                {labels.length > 0 && (
                  <div className="space-y-1">
                    <span className="text-[11px] font-semibold text-text-secondary">Tags / Labels</span>
                    <div className="flex flex-wrap gap-1.5">
                      {labels.map((l) => {
                        const active = selectedLabels.includes(l.name);
                        return (
                          <button
                            key={l.id}
                            type="button"
                            onClick={() => setSelectedLabels((prev) => (prev.includes(l.name) ? prev.filter((x) => x !== l.name) : [...prev, l.name]))}
                            className={cx(
                              'rounded-full border px-2.5 py-0.5 text-[11px] font-semibold cursor-pointer',
                              active ? 'border-violet-500 bg-violet-500/15 text-violet-700 dark:text-violet-300' : 'border-border-button-default text-text-secondary'
                            )}
                          >
                            {l.name}
                          </button>
                        );
                      })}
                    </div>
                  </div>
                )}

                <div className="space-y-2">
                  <div className="flex items-center justify-between gap-2">
                    <div>
                      <span className="text-[11px] font-semibold text-text-secondary block">Extra Info (optional)</span>
                      <span className="text-[10px] text-text-tertiary">Add anything extra like Order ID, Shop Phone, or Invoice Link.</span>
                    </div>
                    <button
                      type="button"
                      onClick={() => setCustomFields((prev) => [...prev, { key: '', type: 'text', value: '' }])}
                      className="shrink-0 inline-flex items-center gap-1 rounded-lg bg-background-primary-default border border-border-button-default px-2 py-1 text-[11px] font-semibold text-text-primary cursor-pointer"
                    >
                      <Plus className="size-3" /> Add Field
                    </button>
                  </div>
                  {customFields.map((field, idx) => (
                    <div key={idx} className="grid grid-cols-12 gap-1.5 items-center">
                      <input className={`${inputCls} col-span-4`} placeholder="e.g. Order ID" value={field.key} onChange={(e) => { const next = [...customFields]; next[idx] = { ...field, key: e.target.value }; setCustomFields(next); }} />
                      <select className={`${inputCls} col-span-3`} value={field.type} onChange={(e) => { const next = [...customFields]; next[idx] = { ...field, type: e.target.value as CustomField['type'] }; setCustomFields(next); }}>
                        <option value="text">Text</option>
                        <option value="url">Link (URL)</option>
                        <option value="number">Number</option>
                        <option value="date">Date</option>
                      </select>
                      <input className={`${inputCls} col-span-4`} placeholder={field.type === 'url' ? 'https://...' : 'Value'} value={field.value} onChange={(e) => { const next = [...customFields]; next[idx] = { ...field, value: e.target.value }; setCustomFields(next); }} />
                      <button type="button" aria-label="Remove field" onClick={() => setCustomFields((prev) => prev.filter((_, i) => i !== idx))} className="col-span-1 flex justify-center text-rose-500 cursor-pointer"><Trash2 className="size-3.5" /></button>
                    </div>
                  ))}
                </div>
              </div>
            )}

            {/* Notes (clean by default; Safety Recall tucked inside subtle advanced toggle) */}
            {openSections.notes && (
              <div className="rounded-2xl border border-separator-border bg-background-secondary-default/60 p-3 space-y-2.5 td-section-collapse">
                <div>
                  <label className={labelCls}>Notes</label>
                  <textarea rows={3} className={inputCls} value={notes} onChange={(e) => setNotes(e.target.value)} placeholder="Any helpful details — repair history, where the box/receipt is kept, password hints..." />
                </div>

                <div className="pt-1 border-t border-separator-border/60">
                  <button
                    type="button"
                    onClick={() => setShowAdvancedRecall((v) => !v)}
                    className="inline-flex items-center gap-1 text-[10.5px] font-medium text-text-tertiary hover:text-text-secondary cursor-pointer"
                  >
                    {showAdvancedRecall ? <ChevronDown className="size-3" /> : <ChevronRight className="size-3" />}
                    <span>Safety recall tracking (optional / advanced)</span>
                  </button>
                  {showAdvancedRecall && (
                    <div className="mt-2 grid grid-cols-2 gap-2.5">
                      <div>
                        <label className={labelCls}>Recall Status</label>
                        <select className={inputCls} value={recallStatus} onChange={(e) => setRecallStatus(e.target.value as any)}>
                          <option value="none">None / Safe</option>
                          <option value="check_needed">Check Needed</option>
                          <option value="recalled">Recalled</option>
                          <option value="resolved">Resolved</option>
                        </select>
                      </div>
                      <div>
                        <label className={labelCls}>Recall Notice #</label>
                        <input className={inputCls} value={recallNote} onChange={(e) => setRecallNote(e.target.value)} placeholder="Optional notice #" />
                      </div>
                    </div>
                  )}
                </div>
              </div>
            )}
          </div>

          <div className="flex justify-end gap-2 border-t border-separator-border pt-3.5">
            <button
              type="button"
              onClick={() => {
                stopCamera();
                onClose();
              }}
              className="rounded-xl border border-border-button-default bg-background-primary-default px-4 py-2 text-xs font-semibold text-text-secondary hover:text-text-primary cursor-pointer"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={saving}
              className="rounded-xl bg-cyan-600 px-5 py-2 text-xs font-semibold text-white hover:bg-cyan-700 disabled:opacity-50 cursor-pointer"
            >
              {saving ? 'Saving...' : initialItem ? 'Save Changes' : 'Add Asset'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
};
