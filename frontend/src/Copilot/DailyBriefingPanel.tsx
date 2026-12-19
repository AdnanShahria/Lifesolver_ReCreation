import React from 'react';
import {
  CheckSquare,
  Layers,
  Receipt,
  RefreshCw,
  Sparkles,
  Timer,
  Wallet,
} from 'lucide-react';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { Chip } from '@/components/base/badges/chip';
import { cx } from '@/utils/cx';
import type { CopilotBriefing } from './types';

interface DailyBriefingPanelProps {
  briefing?: CopilotBriefing;
  isLoading: boolean;
  isFetching: boolean;
  onRefresh: () => void;
  compact?: boolean;
}

export const DailyBriefingPanel: React.FC<DailyBriefingPanelProps> = ({
  briefing,
  isLoading,
  isFetching,
  onRefresh,
  compact = false,
}) => {
  const m = briefing?.metrics;

  return (
    <SpotlightCard
      spotlightColor="rgba(99, 102, 241, 0.16)"
      className="rounded-2xl border border-indigo-500/25 bg-white/90 p-4 dark:bg-[#0e1220]/95 shadow-sm"
    >
      <div className="flex items-center justify-between gap-2 mb-3">
        <div className="flex items-center gap-2">
          <div className="flex size-7 items-center justify-center rounded-lg bg-indigo-500/15 text-indigo-500">
            <Sparkles className="size-4" />
          </div>
          <div>
            <h3 className="text-sm font-bold text-text-primary leading-tight">
              Daily Briefing
            </h3>
            {briefing && (
              <span className="text-[11px] text-text-tertiary">
                {briefing.generatedBy === 'ai' ? 'Orbit AI Synthesis' : 'Live Snapshot'}
              </span>
            )}
          </div>
        </div>
        <button
          type="button"
          onClick={onRefresh}
          disabled={isFetching}
          title="Refresh briefing"
          className="inline-flex size-7 items-center justify-center rounded-lg border border-border-button-default text-text-secondary hover:bg-background-secondary-default hover:text-text-primary cursor-pointer"
        >
          <RefreshCw className={cx('size-3.5', isFetching && 'animate-spin')} />
        </button>
      </div>

      {isLoading ? (
        <div className="space-y-2 animate-pulse">
          <div className="h-3 w-full rounded bg-background-secondary-default" />
          <div className="h-3 w-4/5 rounded bg-background-secondary-default" />
        </div>
      ) : (
        <>
          <p className="text-xs leading-relaxed text-text-secondary mb-3.5">
            {briefing?.summary || 'Connect to load your live daily synthesis.'}
          </p>

          {m && (
            <div className={cx('grid gap-2 mb-3', compact ? 'grid-cols-2' : 'grid-cols-2 sm:grid-cols-4')}>
              <div className="rounded-xl border border-separator-border bg-background-primary-default/70 p-2.5">
                <div className="flex items-center gap-1 text-[10.5px] text-text-tertiary mb-0.5">
                  <CheckSquare className="size-3 text-violet-500" />
                  <span>Open Tasks</span>
                </div>
                <div className="font-mono text-sm font-bold text-text-primary">
                  {m.openTasks}
                </div>
              </div>
              <div className="rounded-xl border border-separator-border bg-background-primary-default/70 p-2.5">
                <div className="flex items-center gap-1 text-[10.5px] text-text-tertiary mb-0.5">
                  <Wallet className="size-3 text-emerald-500" />
                  <span>Net Balance</span>
                </div>
                <div className="font-mono text-sm font-bold text-text-primary truncate">
                  {m.netBalance.toLocaleString()}
                </div>
              </div>
              <div className="rounded-xl border border-separator-border bg-background-primary-default/70 p-2.5">
                <div className="flex items-center gap-1 text-[10.5px] text-text-tertiary mb-0.5">
                  <Layers className="size-3 text-cyan-500" />
                  <span>Due Cards</span>
                </div>
                <div className="font-mono text-sm font-bold text-text-primary">
                  {m.dueFlashcards}
                </div>
              </div>
              <div className="rounded-xl border border-separator-border bg-background-primary-default/70 p-2.5">
                <div className="flex items-center gap-1 text-[10.5px] text-text-tertiary mb-0.5">
                  <Timer className="size-3 text-amber-500" />
                  <span>Focus Today</span>
                </div>
                <div className="font-mono text-sm font-bold text-text-primary">
                  {m.todayFocusMinutes}m
                </div>
              </div>
            </div>
          )}

          {briefing && briefing.topTasks.length > 0 && (
            <div className="space-y-1.5 mb-2.5">
              <div className="text-[10.5px] font-semibold uppercase tracking-wide text-text-tertiary">
                Top Priorities
              </div>
              {briefing.topTasks.slice(0, 3).map((t) => (
                <div
                  key={t.id}
                  className="flex items-center justify-between gap-2 text-xs rounded-lg bg-background-secondary-default/55 px-2.5 py-1.5"
                >
                  <span className="truncate font-medium text-text-primary">{t.title}</span>
                  {t.dueDate && (
                    <Chip variant="caption" color="neutral">
                      {t.dueDate}
                    </Chip>
                  )}
                </div>
              ))}
            </div>
          )}

          {briefing && briefing.upcomingBills.length > 0 && (
            <div className="space-y-1.5">
              <div className="flex items-center gap-1 text-[10.5px] font-semibold uppercase tracking-wide text-text-tertiary">
                <Receipt className="size-3" />
                <span>Upcoming Bills</span>
              </div>
              {briefing.upcomingBills.slice(0, 2).map((b) => (
                <div
                  key={b.id}
                  className="flex items-center justify-between gap-2 text-xs rounded-lg border border-rose-500/20 bg-rose-500/5 px-2.5 py-1.5"
                >
                  <span className="truncate font-medium text-text-primary">{b.name}</span>
                  <span className="font-mono font-semibold text-rose-500">
                    {b.amount.toLocaleString()}
                  </span>
                </div>
              ))}
            </div>
          )}
        </>
      )}
    </SpotlightCard>
  );
};
