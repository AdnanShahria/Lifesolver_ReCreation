import React, { useEffect, useId, useMemo, useState } from 'react';
import { parseDate } from '@internationalized/date';
import { RiAddLine, RiArrowDownSLine, RiArrowUpSLine, RiCheckLine } from '@remixicon/react';
import { Button } from '@/components/base/buttons/button';
import { DatePicker } from '@/components/base/date-picker/date-picker';
import { Input } from '@/components/base/input/input';
import { Label } from '@/components/base/input/label';
import {
  Modal,
  ModalBody,
  ModalFooter,
  ModalHeader,
} from '@/components/base/modal/modal';
import {
  SegmentedControl,
  SegmentedControlItem,
} from '@/components/base/segmented-control/segmented-control';
import { Select, SelectItem } from '@/components/base/select/select';
import { Switch } from '@/components/base/switch/switch';
import { toast } from '@/components/base/toast/toast';
import type { Budget } from '../../types';
import { useCreateBudget, useUpdateBudget } from '../../hooks/useFinance';
import { getCategoryStyle } from '../LedgerTable';
import { getBudgetExtendedMeta, saveBudgetExtendedMeta } from '../../utils/financeCustomMeta';
import { useFinanceCategories } from '../../utils/categories';

interface BudgetModalProps {
  isOpen: boolean;
  onClose: () => void;
  budgetToEdit?: Budget | null;
}

const BUDGET_CATEGORIES = [
  'Food & Dining',
  'Shopping',
  'Snacks & Coffee',
  'Travel & Transport',
  'Utilities & Bills',
  'Subscriptions & Software',
  'Entertainment',
  'Beauty & Health',
  'Home & Rent',
  'Pets',
  'Miscellaneous',
];

const CATEGORY_LIMIT_PRESETS = [1000, 3000, 5000, 10000];
const OVERALL_LIMIT_PRESETS = [3000, 5000, 10000, 20000, 50000];
const OVERALL_CATEGORIES = new Set(['__overall__', '__monthly_overall__']);
const DURATION_PRESETS = [
  { days: '7', label: '7 days' },
  { days: '14', label: '14 days' },
  { days: '30', label: '30 days' },
  { days: '90', label: '90 days' },
];

const SOFT_FIELD_LABEL = 'text-caption-1-medium text-text-tertiary/75 font-medium';
const SOFT_OPTIONAL_LABEL = 'text-[11px] text-text-tertiary/60 font-medium';

function addDaysIso(startIso: string, days: number): string {
  try {
    const [y, m, d] = startIso.split('-').map(Number);
    const dt = new Date(y, (m || 1) - 1, d || 1);
    dt.setDate(dt.getDate() + Math.max(1, days));
    return `${dt.getFullYear()}-${String(dt.getMonth() + 1).padStart(2, '0')}-${String(dt.getDate()).padStart(2, '0')}`;
  } catch {
    return startIso;
  }
}

export const BudgetModal: React.FC<BudgetModalProps> = ({
  isOpen,
  onClose,
  budgetToEdit,
}) => {
  const formId = useId();
  const isEditing = Boolean(budgetToEdit);
  const financeCategories = useFinanceCategories();
  const categoryOptions = useMemo(() => {
    const set = new Set<string>([...BUDGET_CATEGORIES, ...financeCategories.map((c) => c.name)]);
    return Array.from(set);
  }, [financeCategories]);

  const [budgetType, setBudgetType] = useState<'overall' | 'category'>('overall');
  const [name, setName] = useState('');
  const [targetAmount, setTargetAmount] = useState('');
  const [categoryMode, setCategoryMode] = useState<string>('Food & Dining');
  const [customCategory, setCustomCategory] = useState('');
  const [period, setPeriod] = useState<'weekly' | 'monthly' | 'yearly'>('monthly');
  const [durationDays, setDurationDays] = useState('30');
  const [startDate, setStartDate] = useState(() => new Date().toISOString().slice(0, 10));
  const [warningThreshold, setWarningThreshold] = useState('80');
  const [rollover, setRollover] = useState(false);
  const [isSpecial, setIsSpecial] = useState<'0' | '1'>('0');
  const [notes, setNotes] = useState('');
  const [showAdvanced, setShowAdvanced] = useState(false);

  const createMutation = useCreateBudget();
  const updateMutation = useUpdateBudget();
  const isSaving = createMutation.isPending || updateMutation.isPending;

  useEffect(() => {
    if (!isOpen) return;
    if (budgetToEdit) {
      setName(budgetToEdit.name || '');
      setTargetAmount(String(budgetToEdit.targetAmount ?? ''));
      const rawCat = (budgetToEdit.category || '').trim();
      const isOverall = OVERALL_CATEGORIES.has(rawCat.toLowerCase());
      setBudgetType(isOverall ? 'overall' : 'category');
      const cat = isOverall ? 'Food & Dining' : rawCat || 'Food & Dining';
      if (categoryOptions.includes(cat)) {
        setCategoryMode(cat);
        setCustomCategory('');
      } else {
        setCategoryMode('__custom__');
        setCustomCategory(cat);
      }
      setPeriod(budgetToEdit.period || 'monthly');
      setIsSpecial(budgetToEdit.isSpecial === 1 ? '1' : '0');
      const meta = getBudgetExtendedMeta(budgetToEdit.id).durationDays
        ? getBudgetExtendedMeta(budgetToEdit.id)
        : getBudgetExtendedMeta(budgetToEdit.name);
      setDurationDays(String(meta.durationDays ?? (budgetToEdit.period === 'weekly' ? 7 : budgetToEdit.period === 'yearly' ? 365 : 30)));
      setStartDate(meta.startDate || budgetToEdit.startDate || new Date().toISOString().slice(0, 10));
      setWarningThreshold(String(meta.warningThreshold ?? 80));
      setRollover(Boolean(meta.rollover));
      setNotes(meta.notes || '');
      setShowAdvanced(Boolean(meta.notes || meta.rollover));
    } else {
      setBudgetType('overall');
      setName('');
      setTargetAmount('');
      setCategoryMode('Food & Dining');
      setCustomCategory('');
      setPeriod('monthly');
      setDurationDays('30');
      setStartDate(new Date().toISOString().slice(0, 10));
      setWarningThreshold('80');
      setRollover(false);
      setIsSpecial('0');
      setNotes('');
      setShowAdvanced(false);
    }
  }, [isOpen, budgetToEdit, categoryOptions]);

  const effectiveCategory =
    budgetType === 'overall'
      ? '__overall__'
      : categoryMode === '__custom__'
        ? customCategory.trim() || name.trim() || 'General'
        : categoryMode;
  const limitPresets =
    budgetType === 'overall' ? OVERALL_LIMIT_PRESETS : CATEGORY_LIMIT_PRESETS;

  const endDate = useMemo(
    () => addDaysIso(startDate, parseInt(durationDays, 10) || 30),
    [startDate, durationDays]
  );

  const handlePeriodChange = (nextPeriod: 'weekly' | 'monthly' | 'yearly') => {
    setPeriod(nextPeriod);
    if (nextPeriod === 'weekly') setDurationDays('7');
    else if (nextPeriod === 'monthly') setDurationDays('30');
    else setDurationDays('365');
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const numAmount = parseFloat(targetAmount);
    if (!name.trim()) {
      toast.error('Enter a budget label');
      return;
    }
    if (isNaN(numAmount) || numAmount <= 0) {
      toast.error('Enter a valid target limit');
      return;
    }

    try {
      const meta = {
        durationDays: parseInt(durationDays, 10) || 30,
        startDate,
        endDate,
        warningThreshold: parseInt(warningThreshold, 10) || 80,
        rollover,
        notes: notes.trim() || undefined,
      };

      if (isEditing && budgetToEdit) {
        await updateMutation.mutateAsync({
          id: budgetToEdit.id,
          name: name.trim(),
          targetAmount: numAmount,
          category: effectiveCategory,
          period,
          startDate,
          endDate,
          durationDays: meta.durationDays,
          warningThreshold: meta.warningThreshold,
          rollover: meta.rollover,
          notes: meta.notes || null,
          isSpecial: parseInt(isSpecial, 10),
        });
        saveBudgetExtendedMeta(budgetToEdit.id, meta);
        saveBudgetExtendedMeta(name.trim(), meta);
        toast.success('Budget updated', {
          description: `${name.trim()} · ${durationDays} days (${effectiveCategory})`,
        });
      } else {
        const res = await createMutation.mutateAsync({
          name: name.trim(),
          targetAmount: numAmount,
          category: effectiveCategory,
          period,
          startDate,
          endDate,
          durationDays: meta.durationDays,
          warningThreshold: meta.warningThreshold,
          rollover: meta.rollover,
          notes: meta.notes || null,
          isSpecial: parseInt(isSpecial, 10),
        });
        if (res?.budget?.id) saveBudgetExtendedMeta(res.budget.id, meta);
        saveBudgetExtendedMeta(name.trim(), meta);
        toast.success('Budget created', {
          description: `${name.trim()} · ${durationDays} days (${effectiveCategory})`,
        });
      }

      setName('');
      setTargetAmount('');
      setNotes('');
      onClose();
    } catch (err) {
      toast.error(isEditing ? 'Could not update budget' : 'Could not save budget', {
        description: err instanceof Error ? err.message : 'Please try again.',
      });
    }
  };

  return (
    <Modal
      isOpen={isOpen}
      onOpenChange={(open) => {
        if (!open) onClose();
      }}
      size="md"
      isDismissable={!isSaving}
    >
      <ModalHeader
        title={isEditing ? 'Edit Budget' : 'New Budget'}
        titleClassName="text-text-secondary/75"
      />

      <ModalBody>
        <form id={formId} onSubmit={handleSubmit} className="space-y-3 py-0.5">
          <div className="space-y-1">
            <Label className={SOFT_FIELD_LABEL}>Budget type</Label>
            <SegmentedControl
              aria-label="Budget type"
              selectedKeys={[budgetType]}
              onSelectionChange={(keys) => {
                const next = Array.from(keys)[0];
                if (next === 'overall' || next === 'category') {
                  setBudgetType(next);
                }
              }}
              className="grid w-full grid-cols-2"
            >
              <SegmentedControlItem id="overall" className="justify-center">
                Monthly Budget
              </SegmentedControlItem>
              <SegmentedControlItem id="category" className="justify-center">
                Category Budget
              </SegmentedControlItem>
            </SegmentedControl>
            <p className="text-[11px] text-text-tertiary">
              {budgetType === 'overall'
                ? 'Overall spending budget for a month, week, or custom period (e.g. August Budget, This Week\'s Budget).'
                : 'Spending limit for a specific category like Food & Dining or Shopping.'}
            </p>
          </div>

          {budgetType === 'overall' ? (
            <Input
              label={<span className={SOFT_FIELD_LABEL}>Budget label</span>}
              placeholder={
                period === 'weekly'
                  ? "e.g. This Week's Budget"
                  : period === 'yearly'
                    ? 'e.g. 2026 Annual Budget'
                    : 'e.g. August Budget'
              }
              value={name}
              onChange={setName}
              isRequired
            />
          ) : (
            <>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                <Input
                  label={<span className={SOFT_FIELD_LABEL}>Budget label</span>}
                  placeholder="e.g. Dining Out & Takeaway"
                  value={name}
                  onChange={setName}
                  isRequired
                />

                <Select
                  label={<span className={SOFT_FIELD_LABEL}>Matched category</span>}
                  selectedKey={categoryMode}
                  onSelectionChange={(key) => {
                    if (key != null) setCategoryMode(String(key));
                  }}
                  className="w-full"
                  triggerClassName="w-full h-9"
                  popoverClassName="w-(--trigger-width)"
                >
                  {categoryOptions.map((cat) => {
                    const style = getCategoryStyle(cat);
                    const Icon = style.icon;
                    return (
                      <SelectItem key={cat} id={cat} textValue={cat}>
                        <span
                          className="flex size-5 shrink-0 items-center justify-center rounded-full"
                          style={{
                            color: style.color,
                            backgroundColor: `${style.color}1a`,
                          }}
                        >
                          <Icon className="size-3" />
                        </span>
                        <span className="truncate">{cat}</span>
                      </SelectItem>
                    );
                  })}
                  <SelectItem id="__custom__" textValue="Custom category">
                    + Custom category
                  </SelectItem>
                </Select>
              </div>

              {categoryMode === '__custom__' && (
                <Input
                  label={<span className={SOFT_FIELD_LABEL}>Custom category name</span>}
                  placeholder="e.g. Freelance Gear"
                  value={customCategory}
                  onChange={setCustomCategory}
                  isRequired
                />
              )}
            </>
          )}

          <div className="space-y-1.5">
            <Input
              label={<span className={SOFT_FIELD_LABEL}>Spending limit</span>}
              type="number"
              inputMode="decimal"
              placeholder="5000.00"
              value={targetAmount}
              onChange={setTargetAmount}
              inputClassName="font-mono font-semibold tabular-nums"
              isRequired
            />
            <div className="flex flex-wrap items-center gap-1.5">
              {limitPresets.map((preset) => (
                <button
                  key={preset}
                  type="button"
                  onClick={() => setTargetAmount(String(preset))}
                  className="td-pressable h-6 shrink-0 rounded-full border border-separator-border bg-background-secondary-default px-2.5 font-mono text-[11px] font-semibold text-text-secondary hover:text-text-primary cursor-pointer"
                >
                  {preset.toLocaleString()}
                </button>
              ))}
            </div>
          </div>

          {/* Budget Timeline & Duration */}
          <div className="rounded-2xl border border-separator-border bg-background-secondary-default p-3 space-y-2.5">
            <div className="flex items-center justify-between">
              <span className={SOFT_FIELD_LABEL}>
                Budget Timeline
              </span>
              <span className="font-mono text-[11px] text-text-tertiary tabular-nums">
                Ends {endDate}
              </span>
            </div>

            <div className="grid grid-cols-2 gap-2.5">
              <Select
                label={<span className={SOFT_FIELD_LABEL}>Cycle</span>}
                selectedKey={period}
                onSelectionChange={(key) => {
                  if (key) {
                    handlePeriodChange(String(key) as 'weekly' | 'monthly' | 'yearly');
                  }
                }}
                triggerClassName="w-full h-9"
                popoverClassName="w-(--trigger-width)"
              >
                <SelectItem id="weekly" textValue="Weekly">
                  Weekly
                </SelectItem>
                <SelectItem id="monthly" textValue="Monthly">
                  Monthly
                </SelectItem>
                <SelectItem id="yearly" textValue="Yearly">
                  Yearly
                </SelectItem>
              </Select>

              <Input
                label={<span className={SOFT_FIELD_LABEL}>Duration (days)</span>}
                type="number"
                inputMode="numeric"
                value={durationDays}
                onChange={setDurationDays}
                inputClassName="font-mono tabular-nums"
              />
            </div>

            <div className="grid grid-cols-4 gap-1.5">
              {DURATION_PRESETS.map((p) => (
                <button
                  key={p.days}
                  type="button"
                  onClick={() => setDurationDays(p.days)}
                  className={`td-pressable h-6.5 rounded-full px-2 text-[11px] font-semibold cursor-pointer transition-colors ${
                    durationDays === p.days
                      ? 'bg-amber-500 text-zinc-950'
                      : 'border border-separator-border bg-background-primary-default text-text-secondary hover:text-text-primary'
                  }`}
                >
                  {p.label}
                </button>
              ))}
            </div>

            <div className="flex flex-col gap-1">
              <Label className={SOFT_FIELD_LABEL}>Start date</Label>
              <DatePicker
                aria-label="Budget start date"
                value={startDate ? parseDate(startDate) : null}
                onChange={(d) => {
                  if (d) setStartDate(d.toString());
                }}
                className="w-full justify-start"
              />
            </div>
          </div>

          <button
            type="button"
            onClick={() => setShowAdvanced((prev) => !prev)}
            className="inline-flex items-center gap-1.5 text-caption-1-medium text-accent-600/85 dark:text-accent-400/85 hover:underline cursor-pointer"
          >
            {showAdvanced ? (
              <RiArrowUpSLine className="size-4" aria-hidden />
            ) : (
              <RiArrowDownSLine className="size-4" aria-hidden />
            )}
            <span>{showAdvanced ? 'Hide advanced options' : 'Alert threshold, rollover & notes'}</span>
          </button>

          {showAdvanced && (
            <div className="td-section-collapse space-y-2.5 rounded-2xl border border-separator-border bg-background-secondary-default p-3">
              <div className="space-y-1">
                <Label className={SOFT_OPTIONAL_LABEL}>Warning alert threshold</Label>
                <SegmentedControl
                  aria-label="Warning alert threshold"
                  selectedKeys={[warningThreshold]}
                  onSelectionChange={(keys) => {
                    const next = Array.from(keys)[0];
                    if (next) setWarningThreshold(String(next));
                  }}
                  className="grid w-full grid-cols-3"
                >
                  <SegmentedControlItem id="75" className="justify-center">75%</SegmentedControlItem>
                  <SegmentedControlItem id="80" className="justify-center">80%</SegmentedControlItem>
                  <SegmentedControlItem id="90" className="justify-center">90%</SegmentedControlItem>
                </SegmentedControl>
              </div>

              <div className="space-y-1">
                <Label className={SOFT_OPTIONAL_LABEL}>Budget scope</Label>
                <SegmentedControl
                  aria-label="Budget scope"
                  selectedKeys={[isSpecial]}
                  onSelectionChange={(keys) => {
                    const next = Array.from(keys)[0] as '0' | '1' | undefined;
                    if (next) setIsSpecial(next);
                  }}
                  className="grid w-full grid-cols-2"
                >
                  <SegmentedControlItem id="0" className="justify-center">Regular Cashflow</SegmentedControlItem>
                  <SegmentedControlItem id="1" className="justify-center">Capital</SegmentedControlItem>
                </SegmentedControl>
              </div>

              <div className="flex items-center justify-between rounded-xl border border-separator-border bg-background-primary-default px-3 py-2">
                <span className="text-body-2-medium text-text-secondary">
                  Rollover unused balance
                </span>
                <Switch
                  aria-label="Rollover unused balance"
                  isSelected={rollover}
                  onChange={setRollover}
                />
              </div>

              <Input
                label={<span className={SOFT_OPTIONAL_LABEL}>Notes (optional)</span>}
                placeholder="e.g. Weekend dining cap only"
                value={notes}
                onChange={setNotes}
              />
            </div>
          )}
        </form>
      </ModalBody>

      <ModalFooter>
        <Button variant="secondary" onClick={onClose} disabled={isSaving}>
          Cancel
        </Button>
        <Button
          type="submit"
          form={formId}
          variant="primary"
          leadingIcon={isEditing ? RiCheckLine : RiAddLine}
          disabled={isSaving}
          className="text-text-white"
        >
          {isSaving ? 'Saving...' : isEditing ? 'Update Budget' : 'Save Budget'}
        </Button>
      </ModalFooter>
    </Modal>
  );
};
