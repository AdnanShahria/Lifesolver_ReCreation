import React, { useEffect, useMemo, useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import {
  PackageCheck,
  FileDown,
  ShieldCheck,
  AlertTriangle,
  Search,
  Clock,
  ArrowLeft,
  MapPin,
} from 'lucide-react';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { exportInsuranceInventoryPdf } from './qrAndPdf';
import type { AssetItem, AssetLocation, PublicSharedAssetsPayload } from './types';

import { formatCurrency, getStoredFinanceCurrency } from '../Finance/hooks/finance/financeCurrency';

function money(val: number | null | undefined, _currency?: string): string {
  return formatCurrency(Number(val ?? 0), getStoredFinanceCurrency());
}

export const SharedAssetsPage: React.FC = () => {
  const { token } = useParams<{ token: string }>();
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [data, setData] = useState<PublicSharedAssetsPayload | null>(null);
  const [search, setSearch] = useState('');

  useEffect(() => {
    if (!token) {
      setError('Invalid share link.');
      setLoading(false);
      return;
    }

    let cancelled = false;
    setLoading(true);
    setError('');

    fetch(`/api/assets/shared/${encodeURIComponent(token)}`)
      .then(async (res) => {
        const json = await res.json().catch(() => null);
        if (!res.ok || (json && json.ok === false)) {
          throw new Error(
            res.status === 404
              ? 'This shared inventory link has expired or been revoked.'
              : json?.message || 'Unable to load shared inventory.'
          );
        }
        return (json?.data ?? json) as PublicSharedAssetsPayload;
      })
      .then((payload) => {
        if (!cancelled) setData(payload);
      })
      .catch((err) => {
        if (!cancelled) setError(err instanceof Error ? err.message : 'Unable to load shared link.');
      })
      .finally(() => {
        if (!cancelled) setLoading(false);
      });

    return () => {
      cancelled = true;
    };
  }, [token]);

  const filteredItems = useMemo(() => {
    const items = data?.items ?? [];
    const q = search.trim().toLowerCase();
    if (!q) return items;
    return items.filter((item) =>
      [item.itemName, item.assetTag, item.brand, item.modelNumber, item.serialNumber, item.category, item.locationName]
        .filter(Boolean)
        .join(' ')
        .toLowerCase()
        .includes(q)
    );
  }, [data?.items, search]);

  const handleExportPdf = () => {
    if (!data) return;
    const uniqueLocations = Array.from(
      new Set(data.items.map((i) => i.locationName).filter((x): x is string => Boolean(x)))
    );
    const fakeLocations: AssetLocation[] = uniqueLocations.map((name, idx) => ({
      id: `loc-${idx}`,
      parentId: null,
      name,
      locationType: 'room',
      description: null,
      color: null,
      icon: null,
      movingBoxCode: null,
      paintCode: null,
      sqFt: null,
      sortOrder: idx,
    }));
    const locIdByName = new Map(fakeLocations.map((l) => [l.name, l.id]));

    const pdfItems: AssetItem[] = data.items.map((item) => ({
      id: item.id,
      assetTag: item.assetTag,
      locationId: item.locationName ? locIdByName.get(item.locationName) ?? null : null,
      parentItemId: null,
      isKit: false,
      itemName: item.itemName,
      brand: item.brand,
      modelNumber: item.modelNumber,
      serialNumber: item.serialNumber,
      barcode: null,
      category: item.category,
      description: null,
      labels: [],
      customFields: [],
      quantity: item.quantity ?? 1,
      minQuantity: 0,
      isConsumable: false,
      cost: item.cost ?? null,
      currentValue: item.currentValue ?? null,
      estimatedValue: item.currentValue ?? 0,
      currency: item.currency || 'USD',
      depreciationMethod: 'none',
      usefulLifeYears: null,
      salvageValue: null,
      purchaseDate: item.purchaseDate,
      returnWindowDays: null,
      returnDeadline: null,
      returnDaysLeft: null,
      store: null,
      notes: null,
      condition: item.condition,
      status: item.status,
      checkedOutTo: null,
      checkedOutAt: null,
      dueBackAt: null,
      heirAssignee: null,
      isInsured: item.isInsured,
      isFavorite: false,
      isLowStock: false,
      warrantyExpiry: item.warrantyExpiry,
      warrantyDaysLeft: null,
      photoR2Key: null,
      serialPhotoR2Key: null,
      receiptR2Key: null,
      manualR2Key: null,
      recallStatus: item.recallStatus,
      recallNote: null,
      financeEntryId: null,
      createdAt: null,
      updatedAt: null,
    }));

    exportInsuranceInventoryPdf(pdfItems, fakeLocations);
  };

  if (loading) {
    return (
      <div className="min-h-screen bg-background-secondary-default text-text-primary flex items-center justify-center p-6">
        <AstryxSurface variant="elevated" className="p-8 text-center space-y-2 max-w-sm w-full">
          <PackageCheck className="size-8 mx-auto text-accent-500 animate-pulse" />
          <p className="text-sm font-semibold">Loading shared inventory...</p>
        </AstryxSurface>
      </div>
    );
  }

  if (error || !data) {
    return (
      <div className="min-h-screen bg-background-secondary-default text-text-primary flex items-center justify-center p-6">
        <AstryxSurface variant="elevated" className="td-popover-enter p-8 text-center space-y-4 max-w-md w-full">
          <div className="mx-auto flex size-11 items-center justify-center rounded-full bg-rose-500/12 text-rose-600 dark:text-rose-400">
            <AlertTriangle className="size-5" />
          </div>
          <div className="space-y-1">
            <h1 className="text-base font-bold text-text-primary">Link Unavailable</h1>
            <p className="text-xs text-text-secondary">{error || 'This shared link is no longer active.'}</p>
          </div>
          <Link
            to="/"
            className="td-pressable inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-primary-default px-4 py-2 text-xs font-semibold text-text-primary hover:bg-background-secondary-hover"
          >
            <ArrowLeft className="size-3.5" /> Return to LifeSolver
          </Link>
        </AstryxSurface>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-background-secondary-default text-text-primary p-4 md:p-8">
      <div className="mx-auto max-w-6xl space-y-5">
        {/* Header */}
        <header className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
          <div className="flex items-center gap-3">
            <div className="flex size-10 items-center justify-center rounded-xl border border-amber-500/30 bg-amber-500/15 text-amber-600 dark:text-amber-400 shrink-0">
              <PackageCheck className="size-5" />
            </div>
            <div>
              <div className="flex flex-wrap items-center gap-2">
                <h1 className="text-xl font-bold tracking-tight text-text-primary">
                  {data.title || 'Shared Asset Inventory'}
                </h1>
                <span className="rounded-full border border-separator-border bg-background-primary-default px-2.5 py-0.5 text-[10px] font-semibold uppercase tracking-wide text-text-secondary">
                  Read-Only
                </span>
              </div>
              <p className="mt-0.5 inline-flex items-center gap-1.5 text-xs text-text-tertiary">
                <Clock className="size-3" />
                Expires {data.expiresAt ? data.expiresAt.slice(0, 10) : 'Never'}
                {data.createdAt ? ` · Created ${data.createdAt.slice(0, 10)}` : ''}
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={handleExportPdf}
            className="td-pressable inline-flex items-center justify-center gap-1.5 rounded-xl bg-accent-600 px-4 py-2 text-xs font-semibold text-text-white hover:opacity-95 cursor-pointer shrink-0"
          >
            <FileDown className="size-3.5" /> Export Adjuster PDF
          </button>
        </header>

        {/* Summary KPIs */}
        <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
          <AstryxSurface variant="elevated" className="p-4">
            <div className="text-[11px] font-medium text-text-tertiary">Total Items</div>
            <div className="mt-1 text-xl font-bold text-text-primary">
              <FlipCounter value={data.summary.totalItems} />
            </div>
          </AstryxSurface>
          <AstryxSurface variant="elevated" className="p-4">
            <div className="text-[11px] font-medium text-text-tertiary">Insured Items</div>
            <div className="mt-1 text-xl font-bold font-mono text-emerald-600 dark:text-emerald-400 tabular-nums">
              <FlipCounter value={data.summary.insuredItems} />
            </div>
          </AstryxSurface>
          <AstryxSurface variant="elevated" className="p-4">
            <div className="text-[11px] font-medium text-text-tertiary">Estimated Value</div>
            <div className="mt-1 text-xl font-bold font-mono text-text-primary tabular-nums">
              <FlipCounter
                value={data.includeValues && data.summary.totalValue != null ? money(data.summary.totalValue) : 'Hidden'}
              />
            </div>
          </AstryxSurface>
          <AstryxSurface variant="elevated" className="p-4">
            <div className="text-[11px] font-medium text-text-tertiary">Active Warranties</div>
            <div className="mt-1 text-xl font-bold font-mono text-text-primary tabular-nums">
              <FlipCounter
                value={
                  data.includeWarranties && data.summary.activeWarranties != null
                    ? data.summary.activeWarranties
                    : 'Hidden'
                }
              />
            </div>
          </AstryxSurface>
        </div>

        {/* Search & Items List */}
        <AstryxSurface variant="elevated" className="p-4 space-y-3">
          <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2.5">
            <h2 className="text-sm font-bold text-text-primary">Inventory ({filteredItems.length})</h2>
            <div className="relative w-full sm:w-72">
              <Search className="size-3.5 text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                type="text"
                placeholder="Search item, tag, brand, serial..."
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                className="w-full rounded-xl border border-border-button-default bg-background-secondary-default pl-9 pr-3 py-2 text-xs text-text-primary placeholder:text-text-tertiary outline-none focus:border-accent-500"
              />
            </div>
          </div>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs border-collapse">
              <thead>
                <tr className="border-b border-separator-border text-[11px] font-semibold text-text-tertiary">
                  <th className="py-2 pr-3">Tag</th>
                  <th className="py-2 pr-3">Item</th>
                  <th className="py-2 pr-3">Location</th>
                  <th className="py-2 pr-3">Serial #</th>
                  <th className="py-2 pr-3 text-right">Qty</th>
                  {data.includeValues && <th className="py-2 pr-3 text-right">Est. Value</th>}
                  {data.includeWarranties && <th className="py-2 pr-3">Warranty</th>}
                  <th className="py-2 text-right">Insured</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-separator-border">
                {filteredItems.map((item) => (
                  <tr key={item.id} className="td-row-settle">
                    <td className="py-2.5 pr-3 font-mono text-[11px] text-amber-600 dark:text-amber-400 whitespace-nowrap">
                      {item.assetTag || '—'}
                    </td>
                    <td className="py-2.5 pr-3">
                      <div className="font-semibold text-text-primary">{item.itemName}</div>
                      <div className="text-[11px] text-text-tertiary">
                        {[item.brand, item.modelNumber, item.category].filter(Boolean).join(' · ') || '—'}
                      </div>
                    </td>
                    <td className="py-2.5 pr-3 text-text-secondary whitespace-nowrap">
                      {item.locationName ? (
                        <span className="inline-flex items-center gap-1">
                          <MapPin className="size-3 text-text-tertiary" />
                          {item.locationName}
                        </span>
                      ) : (
                        '—'
                      )}
                    </td>
                    <td className="py-2.5 pr-3 font-mono text-[11px] text-text-secondary whitespace-nowrap">
                      {item.serialNumber || '—'}
                    </td>
                    <td className="py-2.5 pr-3 font-mono text-right text-text-secondary tabular-nums">
                      {item.quantity ?? 1}
                    </td>
                    {data.includeValues && (
                      <td className="py-2.5 pr-3 font-mono font-semibold text-right text-text-primary tabular-nums whitespace-nowrap">
                        {money(item.currentValue ?? 0, item.currency || 'USD')}
                      </td>
                    )}
                    {data.includeWarranties && (
                      <td className="py-2.5 pr-3 font-mono text-[11px] text-text-secondary tabular-nums whitespace-nowrap">
                        {item.warrantyExpiry || '—'}
                      </td>
                    )}
                    <td className="py-2.5 text-right whitespace-nowrap">
                      {item.isInsured ? (
                        <span className="inline-flex items-center gap-1 rounded-full bg-emerald-500/12 px-2 py-0.5 text-[10px] font-semibold text-emerald-700 dark:text-emerald-300">
                          <ShieldCheck className="size-3" /> Yes
                        </span>
                      ) : (
                        <span className="text-[11px] text-text-tertiary">No</span>
                      )}
                    </td>
                  </tr>
                ))}
                {filteredItems.length === 0 && (
                  <tr>
                    <td
                      colSpan={6 + (data.includeValues ? 1 : 0) + (data.includeWarranties ? 1 : 0)}
                      className="py-8 text-center text-xs text-text-tertiary"
                    >
                      No items match your search.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </AstryxSurface>

        {/* Warranties Summary (when included) */}
        {data.includeWarranties && data.warranties.length > 0 && (
          <AstryxSurface variant="elevated" className="p-4 space-y-2.5">
            <h2 className="text-sm font-bold flex items-center gap-2 text-text-primary">
              <ShieldCheck className="size-4 text-emerald-500" /> Registered Warranties ({data.warranties.length})
            </h2>
            <div className="grid grid-cols-1 md:grid-cols-2 gap-2.5">
              {data.warranties.map((w) => (
                <div
                  key={w.id}
                  className="rounded-xl border border-separator-border bg-background-secondary-default/70 px-3.5 py-2.5 text-xs flex items-center justify-between gap-2"
                >
                  <div>
                    <div className="font-semibold text-text-primary">{w.providerName}</div>
                    <div className="text-[11px] text-text-tertiary capitalize">
                      {(w.warrantyType || 'manufacturer').replace('_', ' ')}
                    </div>
                  </div>
                  <div className="text-right font-mono text-[11px] text-text-secondary tabular-nums">
                    Expires {w.expiryDate}
                  </div>
                </div>
              ))}
            </div>
          </AstryxSurface>
        )}

        <footer className="text-center text-[11px] text-text-tertiary pb-4">
          Shared via LifeSolver Assets Vault · Encrypted vault documents and private passphrases are never exposed on public links.
        </footer>
      </div>
    </div>
  );
};
