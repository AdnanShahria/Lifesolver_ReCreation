import React, { useId, useMemo, useState } from 'react';
import {
  ArrowDownLeft,
  ArrowUpRight,
  Layers,
  Pencil,
  Plus,
  Tags,
  Trash2,
} from 'lucide-react';
import { RiCheckLine } from '@remixicon/react';
import { Button } from '@/components/base/buttons/button';
import { Input } from '@/components/base/input/input';
import {
  Modal,
  ModalBody,
  ModalFooter,
  ModalHeader,
} from '@/components/base/modal/modal';
import { SearchField } from '@/components/base/search-field/search-field';
import { toast } from '@/components/base/toast/toast';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { cx } from '@/utils/cx';
import type { Transaction } from '../types';
import { formatCurrency, useRenameCategory } from '../hooks/useFinance';
import { getCategoryStyle } from './LedgerTable';
import {
  CATEGORY_COLOR_PRESETS,
  CATEGORY_ICON_KEYS,
  CATEGORY_ICON_MAP,
  createCategoryMeta,
  deleteCategoryMeta,
  updateCategoryMeta,
  useFinanceCategories,
  type FinanceCategoryItem,
} from '../utils/categories';

export interface CategoriesPanelProps {
  transactions: Transaction[];
  isLoading: boolean;
  currency: string;
  isCreateModalOpen?: boolean;
  onCreateModalOpenChange?: (open: boolean) => void;
}

type CategoryFilterMode = 'all' | 'active' | 'custom';

interface CategoryStatsRow {
  item: FinanceCategoryItem;
  income: number;
  expense: number;
  net: number;
  count: number;
  volume: number;
}

export const CategoriesPanel: React.FC<CategoriesPanelProps> = ({
  transactions,
  isLoading,
  currency,
  isCreateModalOpen: controlledCreateOpen,
  onCreateModalOpenChange,
}) => {
  const formId = useId();
  const [filterMode, setFilterMode] = useState<CategoryFilterMode>('all');
  const [searchTerm, setSearchTerm] = useState('');
  const [internalCreateOpen, setInternalCreateOpen] = useState(false);
  const [editingCategory, setEditingCategory] = useState<FinanceCategoryItem | null>(null);

  const isModalOpen = Boolean(controlledCreateOpen || internalCreateOpen || editingCategory);

  const setModalClosed = () => {
    setInternalCreateOpen(false);
    setEditingCategory(null);
    onCreateModalOpenChange?.(false);
  };

  // Modal form state
  const [catName, setCatName] = useState('');
  const [catColor, setCatColor] = useState<string>(CATEGORY_COLOR_PRESETS[0].hex);
  const [catIconKey, setCatIconKey] = useState<string>('Tag');

  const renameMutation = useRenameCategory();

  const txCategoryNames = useMemo(
    () => Array.from(new Set(transactions.map((t) => t.category).filter(Boolean))),
    [transactions]
  );

  const categories = useFinanceCategories(txCategoryNames);

  const statsMap = useMemo(() => {
    const map = new Map<string, { income: number; expense: number; count: number }>();
    for (const tx of transactions) {
      const key = (tx.category || 'Miscellaneous').trim().toLowerCase();
      const prev = map.get(key) ?? { income: 0, expense: 0, count: 0 };
      if (tx.type === 'income') {
        prev.income += Number(tx.amount || 0);
      } else {
        prev.expense += Number(tx.amount || 0);
      }
      prev.count += 1;
      map.set(key, prev);
    }
    return map;
  }, [transactions]);

  const rows: CategoryStatsRow[] = useMemo(() => {
    return categories.map((item) => {
      const stats = statsMap.get(item.name.trim().toLowerCase()) ?? {
        income: 0,
        expense: 0,
        count: 0,
      };
      return {
        item,
        income: stats.income,
        expense: stats.expense,
        net: stats.income - stats.expense,
        count: stats.count,
        volume: stats.income + stats.expense,
      };
    });
  }, [categories, statsMap]);

  const totals = useMemo(() => {
    let totalInflow = 0;
    let totalOutflow = 0;
    let activeCount = 0;
    for (const r of rows) {
      totalInflow += r.income;
      totalOutflow += r.expense;
      if (r.count > 0) activeCount += 1;
    }
    return {
      totalInflow,
      totalOutflow,
      netFlow: totalInflow - totalOutflow,
      activeCount,
      maxVolume: Math.max(1, ...rows.map((r) => r.volume)),
    };
  }, [rows]);

  const filteredRows = useMemo(() => {
    const q = searchTerm.trim().toLowerCase();
    return rows
      .filter((r) => {
        if (filterMode === 'active' && r.count === 0) return false;
        if (filterMode === 'custom' && !r.item.isCustom) return false;
        if (q && !r.item.name.toLowerCase().includes(q)) return false;
        return true;
      })
      .sort((a, b) => b.volume - a.volume || a.item.name.localeCompare(b.item.name));
  }, [rows, filterMode, searchTerm]);

  const openCreate = () => {
    setEditingCategory(null);
    setCatName('');
    setCatColor(CATEGORY_COLOR_PRESETS[5].hex);
    setCatIconKey('Tag');
    setInternalCreateOpen(true);
  };

  const openEdit = (item: FinanceCategoryItem) => {
    const style = getCategoryStyle(item.name);
    setEditingCategory(item);
    setCatName(item.name);
    setCatColor(item.color || style.color || CATEGORY_COLOR_PRESETS[0].hex);
    setCatIconKey(item.iconKey || 'Tag');
  };

  // Sync controlled open trigger from FinanceActionDock
  React.useEffect(() => {
    if (controlledCreateOpen && !editingCategory) {
      setCatName('');
      setCatColor(CATEGORY_COLOR_PRESETS[5].hex);
      setCatIconKey('Tag');
    }
  }, [controlledCreateOpen, editingCategory]);

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = catName.trim();
    if (!trimmed) {
      toast.error('Enter a category name');
      return;
    }

    if (editingCategory) {
      const oldName = editingCategory.name;
      const hasNameChanged = oldName.trim() !== trimmed;
      try {
        if (hasNameChanged) {
          await renameMutation.mutateAsync({ oldName, newName: trimmed });
        }
        updateCategoryMeta(oldName, {
          name: trimmed,
          color: catColor,
          iconKey: catIconKey,
        });
        toast.success('Category updated', { description: trimmed });
        setModalClosed();
      } catch (err) {
        toast.error('Could not update category', {
          description: err instanceof Error ? err.message : 'Please try again.',
        });
      }
    } else {
      const duplicate = categories.some(
        (c) => c.name.trim().toLowerCase() === trimmed.toLowerCase()
      );
      if (duplicate) {
        toast.error('Category already exists', { description: trimmed });
        return;
      }
      createCategoryMeta({
        name: trimmed,
        color: catColor,
        iconKey: catIconKey,
      });
      toast.success('Category created', { description: trimmed });
      setModalClosed();
    }
  };

  const handleDelete = (row: CategoryStatsRow) => {
    const msg =
      row.count > 0
        ? `Hide "${row.item.name}" from your category list? Existing ${row.count} transactions will remain in your ledger.`
        : `Delete category "${row.item.name}"?`;
    if (window.confirm(msg)) {
      deleteCategoryMeta(row.item.name);
      toast.success('Category removed', { description: row.item.name });
    }
  };

  const PreviewIcon = CATEGORY_ICON_MAP[catIconKey] || Tags;

  return (
    <div className="space-y-4">
      {/* ── Compact 3-Column Glass Summary Strip ── */}
      <SpotlightCard
        spotlightColor="rgba(217, 70, 239, 0.12)"
        className="finance-glass-card rounded-3xl border bg-linear-to-br from-fuchsia-500/[0.04] via-transparent to-emerald-500/[0.03] overflow-hidden"
      >
        <div className="grid grid-cols-3 divide-x divide-separator-border">
          <div className="min-w-0 px-3 py-3 sm:px-4">
            <div className="flex items-center gap-1 text-[11px] font-medium text-text-secondary">
              <Tags className="size-3 text-fuchsia-500 shrink-0" aria-hidden />
              <span className="truncate">Categories</span>
            </div>
            <div className="mt-1 flex items-baseline gap-1.5 font-mono text-body-semibold sm:text-title-3-semibold text-text-primary tabular-nums">
              <span>{categories.length}</span>
              <span className="text-[10px] font-medium text-text-tertiary truncate">
                {totals.activeCount} active
              </span>
            </div>
          </div>

          <div className="min-w-0 px-3 py-3 sm:px-4">
            <div className="flex items-center gap-1 text-[11px] font-medium text-text-secondary">
              <ArrowDownLeft className="size-3 text-emerald-500 shrink-0" aria-hidden />
              <span className="truncate">Inflow</span>
            </div>
            <div className="mt-1 font-mono text-body-semibold sm:text-title-3-semibold text-emerald-600 dark:text-emerald-400 tabular-nums truncate">
              +{formatCurrency(totals.totalInflow, currency)}
            </div>
          </div>

          <div className="min-w-0 px-3 py-3 sm:px-4">
            <div className="flex items-center gap-1 text-[11px] font-medium text-text-secondary">
              <ArrowUpRight className="size-3 text-rose-500 shrink-0" aria-hidden />
              <span className="truncate">Net Total</span>
            </div>
            <div
              className={cx(
                'mt-1 font-mono text-body-semibold sm:text-title-3-semibold tabular-nums truncate',
                totals.netFlow >= 0
                  ? 'text-emerald-600 dark:text-emerald-400'
                  : 'text-rose-600 dark:text-rose-400'
              )}
            >
              {totals.netFlow > 0 ? '+' : totals.netFlow < 0 ? '-' : ''}
              {formatCurrency(Math.abs(totals.netFlow), currency)}
            </div>
          </div>
        </div>
      </SpotlightCard>

      {/* ── Filter, Search & Add Category Toolbar ── */}
      <div className="space-y-2 finance-glass-card rounded-2xl border p-2.5 sm:flex sm:items-center sm:justify-between sm:space-y-0 sm:gap-2">
        <div className="flex items-center gap-1 rounded-xl bg-background-secondary-default p-1">
          {([
            { id: 'all', label: `All (${rows.length})` },
            { id: 'active', label: `Active (${totals.activeCount})` },
            { id: 'custom', label: 'Custom' },
          ] as const).map((tab) => {
            const active = filterMode === tab.id;
            return (
              <button
                key={tab.id}
                type="button"
                onClick={() => setFilterMode(tab.id)}
                className={cx(
                  'flex-1 sm:flex-none h-7 rounded-lg px-2.5 text-caption-1-semibold transition-all cursor-pointer whitespace-nowrap',
                  active
                    ? 'bg-background-primary-default text-text-primary shadow-xs border border-black/8 dark:border-white/10'
                    : 'text-text-secondary hover:text-text-primary'
                )}
              >
                {tab.label}
              </button>
            );
          })}
        </div>

        <div className="flex items-center gap-2 flex-1 sm:flex-none justify-end">
          <SearchField
            aria-label="Search categories"
            placeholder="Find category..."
            value={searchTerm}
            onChange={setSearchTerm}
            shape="rounded"
            size="small"
            className="flex-1 sm:w-44"
          />

          <button
            type="button"
            onClick={openCreate}
            className="td-pressable inline-flex h-8 shrink-0 items-center gap-1 rounded-xl bg-button-primary hover:bg-button-primary-hover px-3 text-caption-1-semibold text-text-white shadow-xs cursor-pointer"
          >
            <Plus className="size-3.5 stroke-[2.5]" aria-hidden />
            <span>Add</span>
          </button>
        </div>
      </div>

      {/* ── Categories Grid ── */}
      {isLoading && transactions.length === 0 ? (
        <div className="rounded-3xl border border-separator-border bg-background-primary-default p-10 text-center shadow-card">
          <p className="text-body-2-regular text-text-secondary">Loading category ledger...</p>
        </div>
      ) : filteredRows.length === 0 ? (
        <div className="rounded-3xl border border-separator-border bg-background-primary-default p-10 text-center shadow-card space-y-2.5">
          <div className="mx-auto flex size-11 items-center justify-center rounded-2xl border border-separator-border bg-background-secondary-default text-accent-500">
            <Layers className="size-5" aria-hidden />
          </div>
          <div className="text-body-semibold text-text-primary">No matching categories</div>
          <p className="text-caption-1-regular text-text-secondary">
            Create a custom category to organize your expenses and income.
          </p>
          <Button variant="secondary" size="small" onClick={openCreate}>
            + Create Category
          </Button>
        </div>
      ) : (
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
          {filteredRows.map((row) => {
            const style = getCategoryStyle(row.item.name);
            const Icon = style.icon;
            const sharePercent =
              row.volume > 0 ? Math.max(4, Math.round((row.volume / totals.maxVolume) * 100)) : 0;

            return (
              <article
                key={row.item.name}
                className="td-card-interactive finance-glass-card rounded-2xl border p-4 hover:border-border-button-hover flex flex-col justify-between gap-3"
              >
                <div className="flex items-start justify-between gap-2">
                  <div className="flex items-center gap-2.5 min-w-0">
                    <div
                      className={cx(
                        'flex size-9 shrink-0 items-center justify-center rounded-full border',
                        style.lightBg,
                        style.darkBg
                      )}
                    >
                      <Icon className="size-4" aria-hidden />
                    </div>
                    <div className="min-w-0">
                      <div className="flex items-center gap-1.5">
                        <h3 className="truncate text-body-semibold text-text-primary">
                          {row.item.name}
                        </h3>
                        {row.item.isCustom && (
                          <span className="shrink-0 rounded-full border border-sky-500/25 bg-sky-500/10 px-1.5 py-0.5 text-[10px] font-semibold text-sky-700 dark:text-sky-300">
                            Custom
                          </span>
                        )}
                      </div>
                      <div className="text-[11px] font-mono text-text-tertiary tabular-nums">
                        {row.count} {row.count === 1 ? 'transaction' : 'transactions'}
                      </div>
                    </div>
                  </div>

                  <div className="flex items-center gap-1 shrink-0">
                    <button
                      type="button"
                      onClick={() => openEdit(row.item)}
                      title={`Edit ${row.item.name}`}
                      aria-label={`Edit ${row.item.name}`}
                      className="flex size-7 items-center justify-center rounded-lg text-text-tertiary hover:bg-background-secondary-default hover:text-text-primary transition-colors cursor-pointer"
                    >
                      <Pencil className="size-3.5" aria-hidden />
                    </button>
                    <button
                      type="button"
                      onClick={() => handleDelete(row)}
                      title={`Delete ${row.item.name}`}
                      aria-label={`Delete ${row.item.name}`}
                      className="flex size-7 items-center justify-center rounded-lg text-text-tertiary hover:bg-rose-500/10 hover:text-rose-600 dark:hover:text-rose-400 transition-colors cursor-pointer"
                    >
                      <Trash2 className="size-3.5" aria-hidden />
                    </button>
                  </div>
                </div>

                {/* Net Transaction Amount & Breakdown */}
                <div className="space-y-2 pt-2 border-t border-separator-border">
                  <div className="flex items-baseline justify-between gap-2">
                    <span className="text-[11px] font-medium text-text-secondary">
                      Net Transaction
                    </span>
                    <span
                      className={cx(
                        'font-mono text-body-semibold tabular-nums',
                        row.net > 0
                          ? 'text-emerald-600 dark:text-emerald-400'
                          : row.net < 0
                            ? 'text-rose-600 dark:text-rose-400'
                            : 'text-text-tertiary'
                      )}
                    >
                      {row.net > 0 ? '+' : row.net < 0 ? '-' : ''}
                      {formatCurrency(Math.abs(row.net), currency)}
                    </span>
                  </div>

                  <div className="flex items-center justify-between text-[11px] font-mono text-text-tertiary tabular-nums">
                    <span className="text-emerald-600 dark:text-emerald-400">
                      In +{formatCurrency(row.income, currency)}
                    </span>
                    <span className="text-rose-600 dark:text-rose-400">
                      Out -{formatCurrency(row.expense, currency)}
                    </span>
                  </div>

                  <div className="h-1.5 w-full overflow-hidden rounded-full bg-background-tertiary-default">
                    <div
                      className="h-full rounded-full transition-[width] duration-300"
                      style={{
                        width: `${sharePercent}%`,
                        background: `linear-gradient(90deg, ${style.color}, color-mix(in srgb, ${style.color} 72%, #6366f1))`,
                      }}
                    />
                  </div>
                </div>
              </article>
            );
          })}
        </div>
      )}

      {/* ── Create / Edit Category Modal ── */}
      <Modal
        isOpen={isModalOpen}
        onOpenChange={(open) => {
          if (!open) setModalClosed();
        }}
        size="sm"
        isDismissable={!renameMutation.isPending}
      >
        <ModalHeader
          title={editingCategory ? 'Edit Category' : 'Create Category'}
          titleClassName="text-text-secondary/75"
        />

        <ModalBody>
          <form id={formId} onSubmit={handleSave} className="space-y-3 py-0.5">
            {/* Live Preview */}
            <div className="flex items-center gap-3 rounded-2xl border border-separator-border bg-background-secondary-default p-2.5">
              <span
                className="flex size-9 shrink-0 items-center justify-center rounded-full border"
                style={{
                  color: catColor,
                  backgroundColor: `${catColor}1a`,
                  borderColor: `${catColor}33`,
                }}
              >
                <PreviewIcon className="size-4.5" aria-hidden />
              </span>
              <div className="min-w-0">
                <div className="truncate text-body-semibold text-text-primary">
                  {catName.trim() || 'Category Name'}
                </div>
                <div className="text-[11px] text-text-tertiary">
                  Expense &amp; Analytics category
                </div>
              </div>
            </div>

            <Input
              label={<span className="text-caption-1-medium text-text-tertiary/75 font-medium">Category name</span>}
              placeholder="e.g. Tuition, Gym, Groceries"
              value={catName}
              onChange={setCatName}
              isRequired
            />

            {/* Color Picker */}
            <div className="space-y-1.5">
              <div className="text-caption-1-medium text-text-tertiary/75 font-medium">Accent color</div>
              <div className="flex flex-wrap gap-2">
                {CATEGORY_COLOR_PRESETS.map((preset) => {
                  const selected = catColor.toLowerCase() === preset.hex.toLowerCase();
                  return (
                    <button
                      key={preset.hex}
                      type="button"
                      onClick={() => setCatColor(preset.hex)}
                      title={preset.name}
                      aria-label={preset.name}
                      className={cx(
                        'flex size-7 items-center justify-center rounded-full transition-transform cursor-pointer',
                        selected ? 'scale-110 ring-2 ring-offset-2 ring-border-focus-ring' : 'opacity-85 hover:opacity-100'
                      )}
                      style={{ backgroundColor: preset.hex }}
                    >
                      {selected && <RiCheckLine className="size-3.5 text-white" aria-hidden />}
                    </button>
                  );
                })}
              </div>
            </div>

            {/* Icon Picker */}
            <div className="space-y-1.5">
              <div className="text-caption-1-medium text-text-tertiary/75 font-medium">Icon</div>
              <div className="grid grid-cols-5 gap-1.5">
                {CATEGORY_ICON_KEYS.map((key) => {
                  const IconComp = CATEGORY_ICON_MAP[key];
                  const selected = catIconKey === key;
                  return (
                    <button
                      key={key}
                      type="button"
                      onClick={() => setCatIconKey(key)}
                      aria-label={key}
                      className={cx(
                        'flex h-9 items-center justify-center rounded-xl border transition-colors cursor-pointer',
                        selected
                          ? 'border-border-focus-ring bg-button-primary text-text-white shadow-xs'
                          : 'border-separator-border bg-background-secondary-default text-text-secondary hover:text-text-primary'
                      )}
                    >
                      <IconComp className="size-4" aria-hidden />
                    </button>
                  );
                })}
              </div>
            </div>
          </form>
        </ModalBody>

        <ModalFooter>
          <Button variant="secondary" onClick={setModalClosed} disabled={renameMutation.isPending}>
            Cancel
          </Button>
          <Button
            type="submit"
            form={formId}
            variant="primary"
            disabled={renameMutation.isPending}
            className="text-text-white"
          >
            {renameMutation.isPending
              ? 'Saving...'
              : editingCategory
                ? 'Update Category'
                : 'Create Category'}
          </Button>
        </ModalFooter>
      </Modal>
    </div>
  );
};
