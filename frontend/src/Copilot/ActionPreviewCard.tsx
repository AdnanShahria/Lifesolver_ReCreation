import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  ArrowDownCircle,
  ArrowRight,
  ArrowUpCircle,
  Check,
  CheckSquare,
  FileText,
  Layers,
  Loader2,
  Timer,
  X,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { Chip, type ChipColor } from '@/components/base/badges/chip';
import type { CopilotAction, CopilotActionState } from './types';

interface ActionPreviewCardProps {
  item: CopilotActionState;
  onApprove: (updatedAction: CopilotAction) => void;
  onDismiss: () => void;
}

const ACTION_META: Record<
  CopilotAction['type'],
  { title: string; icon: React.FC<{ className?: string }>; color: ChipColor }
> = {
  create_task: { title: 'Planner Task', icon: CheckSquare, color: 'purple' },
  log_expense: { title: 'Log Expense', icon: ArrowDownCircle, color: 'rose' },
  log_income: { title: 'Log Income', icon: ArrowUpCircle, color: 'lime' },
  create_note: { title: 'Mind Note', icon: FileText, color: 'blue' },
  create_flashcard: { title: 'Study Flashcard', icon: Layers, color: 'cyan' },
  start_focus: { title: 'Focus Session', icon: Timer, color: 'orange' },
};

export const ActionPreviewCard: React.FC<ActionPreviewCardProps> = ({
  item,
  onApprove,
  onDismiss,
}) => {
  const navigate = useNavigate();
  const [draft, setDraft] = useState<CopilotAction>(item.action);
  const meta = ACTION_META[draft.type];
  const Icon = meta.icon;
  const isDisabled = item.status === 'executing' || item.status === 'executed' || item.status === 'dismissed';

  const updatePayload = (patch: Record<string, unknown>) => {
    setDraft((prev) => ({
      ...prev,
      payload: { ...prev.payload, ...patch } as CopilotAction['payload'],
    }) as CopilotAction);
  };

  return (
    <div
      className={cx(
        'rounded-2xl border p-3.5 transition-all backdrop-blur-md',
        item.status === 'executed'
          ? 'border-emerald-500/35 bg-emerald-500/5'
          : item.status === 'dismissed'
            ? 'border-separator-border bg-background-secondary-default/40 opacity-60'
            : item.status === 'error'
              ? 'border-rose-500/40 bg-rose-500/5'
              : 'border-indigo-500/30 bg-white/90 dark:bg-[#111524]/95 shadow-sm',
      )}
    >
      <div className="flex items-center justify-between gap-2 mb-2.5">
        <div className="flex items-center gap-2 min-w-0">
          <Chip variant="caption" color={meta.color} className="gap-1">
            <Icon className="size-3" />
            <span>{meta.title}</span>
          </Chip>
          <span className="text-xs font-semibold text-text-primary truncate">
            {draft.label}
          </span>
        </div>

        {item.status === 'executed' && (
          <span className="inline-flex items-center gap-1 text-[11px] font-semibold text-emerald-600 dark:text-emerald-400">
            <Check className="size-3.5" />
            Done
          </span>
        )}
        {item.status === 'dismissed' && (
          <span className="text-[11px] font-medium text-text-tertiary">Dismissed</span>
        )}
      </div>

      {/* Inline editable parameters */}
      {draft.type === 'create_task' && (
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-2 text-xs">
          <input
            type="text"
            value={draft.payload.title}
            disabled={isDisabled}
            onChange={(e) => updatePayload({ title: e.target.value })}
            placeholder="Task title"
            className="sm:col-span-2 rounded-lg border border-border-button-default bg-background-primary-default px-2.5 py-1.5 text-text-primary outline-none focus:border-indigo-500"
          />
          <input
            type="date"
            value={draft.payload.dueDate ?? ''}
            disabled={isDisabled}
            onChange={(e) => updatePayload({ dueDate: e.target.value || null })}
            className="rounded-lg border border-border-button-default bg-background-primary-default px-2.5 py-1.5 text-text-primary outline-none focus:border-indigo-500"
          />
        </div>
      )}

      {(draft.type === 'log_expense' || draft.type === 'log_income') && (
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-2 text-xs">
          <input
            type="number"
            min="0.01"
            step="0.01"
            value={draft.payload.amount}
            disabled={isDisabled}
            onChange={(e) => updatePayload({ amount: Math.max(0, Number(e.target.value) || 0) })}
            placeholder="Amount"
            className="rounded-lg border border-border-button-default bg-background-primary-default px-2.5 py-1.5 font-mono text-text-primary outline-none focus:border-indigo-500"
          />
          <input
            type="text"
            value={draft.payload.category}
            disabled={isDisabled}
            onChange={(e) => updatePayload({ category: e.target.value })}
            placeholder="Category"
            className="rounded-lg border border-border-button-default bg-background-primary-default px-2.5 py-1.5 text-text-primary outline-none focus:border-indigo-500"
          />
          <input
            type="date"
            value={draft.payload.date ?? ''}
            disabled={isDisabled}
            onChange={(e) => updatePayload({ date: e.target.value || null })}
            className="rounded-lg border border-border-button-default bg-background-primary-default px-2.5 py-1.5 text-text-primary outline-none focus:border-indigo-500"
          />
        </div>
      )}

      {draft.type === 'create_note' && (
        <div className="space-y-1.5 text-xs">
          <div className="font-semibold text-text-primary">{draft.payload.title}</div>
          <div className="text-text-secondary line-clamp-2">{draft.payload.content}</div>
        </div>
      )}

      {draft.type === 'create_flashcard' && (
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 text-xs">
          <div className="rounded-lg border border-separator-border bg-background-primary-default/70 p-2">
            <div className="text-[10px] uppercase text-text-tertiary mb-0.5">Front</div>
            <div className="text-text-primary line-clamp-2">{draft.payload.front}</div>
          </div>
          <div className="rounded-lg border border-separator-border bg-background-primary-default/70 p-2">
            <div className="text-[10px] uppercase text-text-tertiary mb-0.5">Back</div>
            <div className="text-text-primary line-clamp-2">{draft.payload.back}</div>
          </div>
        </div>
      )}

      {draft.type === 'start_focus' && (
        <div className="text-xs text-text-secondary">
          Duration: <span className="font-mono font-semibold text-text-primary">{draft.payload.minutes} min</span>
          {draft.payload.label ? ` · ${draft.payload.label}` : ''}
        </div>
      )}

      {item.errorMessage && (
        <p className="mt-2 text-xs text-rose-500">{item.errorMessage}</p>
      )}

      {/* Action Buttons */}
      <div className="mt-3 flex items-center justify-end gap-2">
        {item.status === 'executed' && item.resultRoute && (
          <button
            type="button"
            onClick={() => navigate(item.resultRoute!)}
            className="inline-flex items-center gap-1 rounded-lg border border-emerald-500/35 bg-emerald-500/10 px-2.5 py-1 text-xs font-semibold text-emerald-600 dark:text-emerald-400 hover:bg-emerald-500/20 cursor-pointer"
          >
            <span>Open</span>
            <ArrowRight className="size-3.5" />
          </button>
        )}

        {(item.status === 'pending' || item.status === 'error') && (
          <>
            <button
              type="button"
              onClick={onDismiss}
              className="inline-flex items-center gap-1 rounded-lg border border-border-button-default px-2.5 py-1 text-xs font-medium text-text-secondary hover:bg-background-secondary-default cursor-pointer"
            >
              <X className="size-3.5" />
              <span>Dismiss</span>
            </button>
            <button
              type="button"
              onClick={() => onApprove(draft)}
              className="inline-flex items-center gap-1.5 rounded-lg bg-indigo-600 px-3 py-1 text-xs font-semibold text-white hover:bg-indigo-500 transition-colors cursor-pointer"
            >
              <Check className="size-3.5" />
              <span>Confirm &amp; Save</span>
            </button>
          </>
        )}

        {item.status === 'executing' && (
          <span className="inline-flex items-center gap-1.5 text-xs font-semibold text-indigo-500">
            <Loader2 className="size-3.5 animate-spin" />
            <span>Running...</span>
          </span>
        )}
      </div>
    </div>
  );
};
