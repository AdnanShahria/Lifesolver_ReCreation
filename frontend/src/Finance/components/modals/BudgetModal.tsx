import React, { useId, useMemo, useState } from 'react';
import { parseDate } from '@internationalized/date';
import { RiAddLine, RiArrowDownSLine, RiArrowUpSLine } from '@remixicon/react';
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
import { useCreateBudget } from '../../hooks/useFinance';
import { getCategoryStyle } from '../LedgerTable';
import { saveBudgetExtendedMeta } from '../../utils/financeCustomMeta';

interface BudgetModalProps {
  isOpen: boolean;
  onClose: () => void;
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

const LIMIT_PRESETS = [1000, 3000, 5000, 10000];
const DURATION_PRESETS = [
  { days: '7', label: '7 days' },
  { days: '14', label: '14 days' },
  { days: '30', label: '30 days' },
  { days: '90', label: '90 days' },
];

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

export const BudgetModal: React.FC<BudgetModalProps> = ({ isOpen, onClose }) => {
  const formId = useId();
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

  const effectiveCategory =
    categoryMode === '__custom__'
      ? customCategory.trim() || name.trim() || 'General'
      : categoryMode;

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
      const res = await createMutation.mutateAsync({
        name: name.trim(),
        targetAmount: numAmount,
        category: effectiveCategory,
        period,
        isSpecial: parseInt(isSpecial, 10),
      });

      const meta = {
        durationDays: parseInt(durationDays, 10) || 30,
        startDate,
        endDate,
        warningThreshold: parseInt(warningThreshold, 10) || 80,
        rollover,
        notes: notes.trim() || undefined,
      };
      if (res?.budget?.id) saveBudgetExtendedMeta(res.budget.id, meta);
      saveBudgetExtendedMeta(name.trim(), meta);

      toast.success('Budget created', {
        description: `${name.trim()} · ${durationDays} days (${effectiveCategory})`,
      });

      setName('');
      setTargetAmount('');
      setNotes('');
      onClose();
    } catch (err) {
      toast.error('Could not save budget', {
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
      isDismissable={!createMutation.isPending}
    >
      <ModalHeader
        title="New Category Budget"
        description="Set cap, timeline duration, matched category, and alert rules."
      />

      <ModalBody>
        <form id={formId} onSubmit={handleSubmit} className="space-y-4 py-0.5">
          <Input
            label="Budget label"
            placeholder="e.g. Dining Out & Takeaway"
            value={name}
            onChange={setName}
            isRequired
          />

          <div className="space-y-1.5">
            <Input
              label="Spending limit"
              type="number"
              inputMode="decimal"
              placeholder="5000.00"
              value={targetAmount}
              onChange={setTargetAmount}
              inputClassName="font-mono font-semibold tabular-nums"
              isRequired
            />
            <div className="flex items-center gap-1.5 overflow-x-auto scrollbar-none">
              {LIMIT_PRESETS.map((preset) => (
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

          <Select
            label="Matched category"
            selectedKey={categoryMode}
            onSelectionChange={(key) => {
              if (key != null) setCategoryMode(String(key));
            }}
            className="w-full"
            triggerClassName="w-full"
            popoverClassName="w-(--trigger-width)"
          >
            {BUDGET_CATEGORIES.map((cat) => {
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

          {categoryMode === '__custom__' && (
            <Input
              label="Custom category name"
              placeholder="e.g. Freelance Gear"
              value={customCategory}
              onChange={setCustomCategory}
              isRequired
            />
          )}

          {/* Budget Timeline & Duration */}
          <div className="rounded-2xl border border-separator-border bg-background-secondary-default p-3.5 space-y-3">
            <div className="flex items-center justify-between">
              <span className="text-caption-1-semibold text-text-primary">
                Budget Timeline
              </span>
              <span className="font-mono text-[11px] text-text-secondary tabular-nums">
                Ends {endDate}
              </span>
            </div>

            <div className="grid grid-cols-2 gap-3">
              <Select
                label="Cycle"
                selectedKey={period}
                onSelectionChange={(key) => {
                  if (key) {
                    handlePeriodChange(String(key) as 'weekly' | 'monthly' | 'yearly');
                  }
                }}
                triggerClassName="w-full"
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
                label="Duration (days)"
                type="number"
                inputMode="numeric"
                value={durationDays}
                onChange={setDurationDays}
                inputClassName="font-mono tabular-nums"
              />
            </div>

            <div className="flex items-center gap-1.5 overflow-x-auto scrollbar-none">
              {DURATION_PRESETS.map((p) => (
                <button
                  key={p.days}
                  type="button"
                  onClick={() => setDurationDays(p.days)}
                  className={`td-pressable h-6 shrink-0 rounded-full px-2.5 text-[11px] font-semibold cursor-pointer transition-colors ${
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
              <Label>Start date</Label>
              <DatePicker
                aria-label="Budget start date"
                value={startDate ? parseDate(startDate) : null}
                onChange={(d) => {
                  if (d) setStartDate(d.toString());
                }}
              />
            </div>
          </div>

          <button
            type="button"
            onClick={() => setShowAdvanced((prev) => !prev)}
            className="inline-flex items-center gap-1.5 text-caption-1-semibold text-accent-600 dark:text-accent-400 hover:underline cursor-pointer"
          >
            {showAdvanced ? (
              <RiArrowUpSLine className="size-4" aria-hidden />
            ) : (
              <RiArrowDownSLine className="size-4" aria-hidden />
            )}
            <span>{showAdvanced ? 'Hide advanced rules' : 'Alert threshold, rollover & notes'}</span>
          </button>

          {showAdvanced && (
            <div className="td-section-collapse space-y-3 rounded-2xl border border-separator-border bg-background-secondary-default p-3.5">
              <div className="space-y-1.5">
                <Label>Warning alert threshold</Label>
                <SegmentedControl
                  aria-label="Warning alert threshold"
                  selectedKeys={[warningThreshold]}
                  onSelectionChange={(keys) => {
                    const next = Array.from(keys)[0];
                    if (next) setWarningThreshold(String(next));
                  }}
                >
                  <SegmentedControlItem id="75">75%</SegmentedControlItem>
                  <SegmentedControlItem id="80">80%</SegmentedControlItem>
                  <SegmentedControlItem id="90">90%</SegmentedControlItem>
                </SegmentedControl>
              </div>

              <div className="space-y-1.5">
                <Label>Budget scope</Label>
                <SegmentedControl
                  aria-label="Budget scope"
                  selectedKeys={[isSpecial]}
                  onSelectionChange={(keys) => {
                    const next = Array.from(keys)[0] as '0' | '1' | undefined;
                    if (next) setIsSpecial(next);
                  }}
                >
                  <SegmentedControlItem id="0">Regular Cashflow</SegmentedControlItem>
                  <SegmentedControlItem id="1">Capital</SegmentedControlItem>
                </SegmentedControl>
              </div>

              <div className="flex items-center justify-between rounded-xl border border-separator-border bg-background-primary-default px-3 py-2.5">
                <span className="text-body-2-medium text-text-primary">
                  Rollover unused balance to next cycle
                </span>
                <Switch
                  aria-label="Rollover unused balance"
                  isSelected={rollover}
                  onChange={setRollover}
                />
              </div>

              <Input
                label="Notes (optional)"
                placeholder="e.g. Weekend dining cap only"
                value={notes}
                onChange={setNotes}
              />
            </div>
          )}
        </form>
      </ModalBody>

      <ModalFooter>
        <Button variant="secondary" onClick={onClose} disabled={createMutation.isPending}>
          Cancel
        </Button>
        <Button
          type="submit"
          form={formId}
          variant="primary"
          leadingIcon={RiAddLine}
          disabled={createMutation.isPending}
          className="text-text-white"
        >
          {createMutation.isPending ? 'Saving...' : 'Save Budget'}
        </Button>
      </ModalFooter>
    </Modal>
  );
};
