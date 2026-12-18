import React, { useState } from 'react';
import {
  ArrowLeft,
  ChevronLeft,
  ChevronRight,
  Pencil,
  Play,
  Plus,
  Trash2,
} from 'lucide-react';
import {
  Bar,
  BarChart,
  CartesianGrid,
  ReferenceLine,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { cx } from '@/utils/cx';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { Button } from '@/components/base/buttons/button';
import { toast } from '@/components/base/toast/toast';
import { focusSfx } from '../audio/focusSfx';
import { useFocusEngine } from '../context/FocusContext';
import { useFocusMutations, useFocusTimerDetail } from '../hooks/useFocusQueries';
import { formatDurationHuman, type FocusTimer, type TrendsRange } from '../types';
import { FocusTimerAvatar } from '../components/FocusPrimitives';

interface CustomTimersViewProps {
  onNewTimer: () => void;
  onEditTimer: (timer: FocusTimer) => void;
  onOpenAddRecord: (timerId?: string) => void;
  onStartTimerOnStage: (timer: FocusTimer) => void;
}

function shiftAnchor(anchorIso: string, period: TrendsRange, dir: -1 | 1): string {
  const d = new Date(`${anchorIso}T00:00:00Z`);
  if (period === 'week') d.setUTCDate(d.getUTCDate() + dir * 7);
  else if (period === 'month') d.setUTCMonth(d.getUTCMonth() + dir);
  else d.setUTCFullYear(d.getUTCFullYear() + dir);
  return d.toISOString().slice(0, 10);
}

export const CustomTimersView: React.FC<CustomTimersViewProps> = ({
  onNewTimer,
  onEditTimer,
  onOpenAddRecord,
  onStartTimerOnStage,
}) => {
  const { timers } = useFocusEngine();
  const { deleteTimer } = useFocusMutations();

  const [selectedTimerId, setSelectedTimerId] = useState<string | null>(null);
  const [period, setPeriod] = useState<TrendsRange>('week');
  const [anchor, setAnchor] = useState<string>(() => new Date().toISOString().slice(0, 10));

  const { data: detail, isLoading } = useFocusTimerDetail(
    selectedTimerId,
    period,
    anchor,
    Boolean(selectedTimerId)
  );

  const handleDelete = async (timer: FocusTimer) => {
    try {
      await deleteTimer.mutateAsync(timer.id);
      if (selectedTimerId === timer.id) setSelectedTimerId(null);
      focusSfx.playStopThud();
      toast.success(`Deleted "${timer.name}"`);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to delete timer');
    }
  };

  if (selectedTimerId && detail) {
    const t = detail.timer;
    return (
      <div className="flex flex-col gap-5 td-row-settle">
        {/* Back Header */}
        <div className="flex items-center justify-between gap-3">
          <button
            type="button"
            onClick={() => {
              focusSfx.playSwoosh('left');
              setSelectedTimerId(null);
            }}
            className="td-pressable inline-flex items-center gap-2 rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-1.5 text-xs font-semibold text-text-primary cursor-pointer"
          >
            <ArrowLeft className="size-3.5" />
            All Timers
          </button>

          <div className="flex items-center gap-2">
            <Button variant="secondary" size="small" onClick={() => onEditTimer(t)}>
              <Pencil className="size-3.5 mr-1" />
              Edit
            </Button>
            <Button
              variant="secondary"
              size="small"
              onClick={() => void handleDelete(t)}
            >
              <Trash2 className="size-3.5 text-rose-400" />
            </Button>
          </div>
        </div>

        {/* Hero Timer Summary Card (Matches TickTick Study Detail Screenshot) */}
        <SpotlightCard
          spotlightColor={`${t.color}24`}
          className="rounded-3xl border border-border-button-default bg-background-primary-default/88 p-6"
        >
          <div className="flex flex-wrap items-center justify-between gap-4">
            <div className="flex items-center gap-3.5">
              <FocusTimerAvatar
                icon={t.icon}
                monogram={t.monogram}
                color={t.color}
                size="lg"
              />
              <div>
                <h2 className="text-xl font-bold text-text-primary">{t.name}</h2>
                <p className="text-xs text-text-secondary capitalize">
                  {t.mode === 'pomodoro'
                    ? `Pomo ${t.defaultMinutes}m`
                    : t.mode === 'flowtime'
                      ? `Flowtime ${t.defaultMinutes}m target`
                      : 'Stopwatch'}
                </p>
              </div>
            </div>

            <div className="flex items-center gap-2.5">
              <Button variant="secondary" onClick={() => onOpenAddRecord(t.id)}>
                <Plus className="size-4 mr-1" />
                Add Record
              </Button>
              <MagneticButton
                onClick={() => onStartTimerOnStage(t)}
                className="rounded-xl bg-gradient-to-r from-violet-600 to-indigo-600 px-5 py-2.5 text-xs font-semibold text-white shadow-md shadow-violet-600/25"
              >
                <span className="flex items-center gap-1.5">
                  <Play className="size-3.5 fill-current" />
                  Start Focus
                </span>
              </MagneticButton>
            </div>
          </div>

          <div className="mt-6 grid grid-cols-3 gap-4 border-t border-separator-border pt-5 text-center">
            <div>
              <div className="font-mono text-2xl font-bold text-text-primary tabular-nums">
                {detail.summary.focusedDays}
              </div>
              <div className="text-[11px] text-text-tertiary mt-0.5">Focused Days</div>
            </div>
            <div>
              <div className="font-mono text-2xl font-bold text-text-primary tabular-nums">
                {formatDurationHuman(detail.summary.todayMinutes)}
              </div>
              <div className="text-[11px] text-text-tertiary mt-0.5">Today's Focus</div>
            </div>
            <div>
              <div className="font-mono text-2xl font-bold text-text-primary tabular-nums">
                {formatDurationHuman(detail.summary.totalMinutes)}
              </div>
              <div className="text-[11px] text-text-tertiary mt-0.5">Total Focus</div>
            </div>
          </div>
        </SpotlightCard>

        {/* Week / Month / Year Bar Chart with Red Average Benchmark Line */}
        <AstryxSurface variant="elevated" className="p-5">
          <div className="flex flex-wrap items-center justify-between gap-3 mb-4">
            <SegmentedControl
              selectedKeys={[period]}
              onSelectionChange={(keys) => {
                const first = Array.from(keys)[0];
                if (!first) return;
                focusSfx.playTick(1250, 0.03);
                setPeriod(String(first) as TrendsRange);
              }}
            >
              <SegmentedControlItem id="week">Week</SegmentedControlItem>
              <SegmentedControlItem id="month">Month</SegmentedControlItem>
              <SegmentedControlItem id="year">Year</SegmentedControlItem>
            </SegmentedControl>

            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={() => {
                  focusSfx.playTick(1050, 0.03);
                  setAnchor((a) => shiftAnchor(a, period, -1));
                }}
                className="td-pressable flex size-7 items-center justify-center rounded-lg border border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary cursor-pointer"
              >
                <ChevronLeft className="size-4" />
              </button>
              <span className="text-xs font-medium text-text-secondary min-w-[110px] text-center">
                {detail.chart.rangeLabel}
              </span>
              <button
                type="button"
                onClick={() => {
                  focusSfx.playTick(1200, 0.03);
                  setAnchor((a) => shiftAnchor(a, period, 1));
                }}
                className="td-pressable flex size-7 items-center justify-center rounded-lg border border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary cursor-pointer"
              >
                <ChevronRight className="size-4" />
              </button>
            </div>
          </div>

          <div className="flex items-baseline justify-between mb-4">
            <div className="font-mono text-2xl font-bold text-text-primary tabular-nums">
              {formatDurationHuman(detail.chart.periodTotalMinutes)}
            </div>
            {detail.chart.averageMinutes > 0 && (
              <div className="text-xs font-mono font-semibold text-rose-400 tabular-nums">
                Avg {formatDurationHuman(detail.chart.averageMinutes)}
              </div>
            )}
          </div>

          <div className="h-64 w-full">
            {isLoading ? (
              <div className="h-full flex items-center justify-center text-xs text-text-tertiary">
                Loading chart...
              </div>
            ) : (
              <ResponsiveContainer width="100%" height="100%">
                <BarChart data={detail.chart.bars} margin={{ top: 12, right: 12, left: -12, bottom: 0 }}>
                  <CartesianGrid strokeDasharray="3 3" stroke="rgba(148,163,184,0.12)" vertical={false} />
                  <XAxis
                    dataKey="label"
                    tick={{ fill: '#94a3b8', fontSize: 11 }}
                    axisLine={false}
                    tickLine={false}
                  />
                  <YAxis
                    tick={{ fill: '#94a3b8', fontSize: 11 }}
                    axisLine={false}
                    tickLine={false}
                    tickFormatter={(v) => (v >= 60 ? `${Math.round(v / 60)}h` : `${v}m`)}
                  />
                  <Tooltip
                    cursor={{ fill: 'rgba(139, 92, 246, 0.08)' }}
                    contentStyle={{
                      backgroundColor: '#18181b',
                      border: '1px solid rgba(139,92,246,0.35)',
                      borderRadius: '12px',
                      fontSize: '12px',
                      color: '#f8fafc',
                    }}
                    formatter={(val: number) => [formatDurationHuman(val), 'Focused']}
                  />
                  <Bar
                    dataKey="minutes"
                    fill={t.color || '#6366f1'}
                    radius={[6, 6, 0, 0]}
                    maxBarSize={28}
                  />
                  {detail.chart.averageMinutes > 0 && (
                    <ReferenceLine
                      y={detail.chart.averageMinutes}
                      stroke="#ef4444"
                      strokeWidth={2}
                      ifOverflow="extendDomain"
                    />
                  )}
                </BarChart>
              </ResponsiveContainer>
            )}
          </div>
        </AstryxSurface>
      </div>
    );
  }

  return (
    <div className="flex flex-col gap-5">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-lg font-bold text-text-primary">My Focus Timers</h1>
          <p className="text-xs text-text-secondary">
            Click any timer to inspect Week/Month/Year insights, or start immediately.
          </p>
        </div>
        <Button onClick={onNewTimer}>
          <Plus className="size-4 mr-1" />
          Add Timer
        </Button>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
        {timers.map((timer, idx) => (
          <SpotlightCard
            key={timer.id}
            spotlightColor={`${timer.color}22`}
            style={{ animationDelay: `${idx * 35}ms` }}
            className={cx(
              'td-card-interactive td-row-settle rounded-2xl border border-border-button-default bg-background-primary-default/85 p-4'
            )}
          >
            <div className="flex items-start justify-between gap-3">
              <button
                type="button"
                onClick={() => {
                  focusSfx.playSwoosh('right');
                  setSelectedTimerId(timer.id);
                }}
                className="flex min-w-0 flex-1 items-center gap-3 text-left cursor-pointer"
              >
                <FocusTimerAvatar
                  icon={timer.icon}
                  monogram={timer.monogram}
                  color={timer.color}
                  size="md"
                />
                <div className="min-w-0">
                  <div className="truncate text-sm font-semibold text-text-primary">
                    {timer.name}
                  </div>
                  <div className="text-[11px] text-text-tertiary capitalize">
                    {timer.mode === 'stopwatch' ? 'Stopwatch' : `${timer.defaultMinutes}m ${timer.mode}`}
                  </div>
                </div>
              </button>

              <button
                type="button"
                onClick={() => onStartTimerOnStage(timer)}
                title={`Start ${timer.name}`}
                className="td-pressable flex size-9 shrink-0 items-center justify-center rounded-full bg-violet-600 text-white hover:bg-violet-500 shadow-sm cursor-pointer"
              >
                <Play className="size-4 fill-current ml-0.5" />
              </button>
            </div>

            <div className="mt-4 pt-3 border-t border-separator-border flex items-center justify-between text-xs">
              <div className="flex items-center gap-4 text-text-secondary tabular-nums">
                <span>Today: <strong className="text-text-primary">{formatDurationHuman(timer.todayMinutes)}</strong></span>
                <span>Total: <strong className="text-text-primary">{formatDurationHuman(timer.totalMinutes)}</strong></span>
              </div>
              <button
                type="button"
                onClick={() => {
                  focusSfx.playSwoosh('right');
                  setSelectedTimerId(timer.id);
                }}
                className="text-violet-400 font-medium hover:underline cursor-pointer"
              >
                Details
              </button>
            </div>
          </SpotlightCard>
        ))}
      </div>
    </div>
  );
};
