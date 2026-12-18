import React, { useMemo, useState } from 'react';
import {
  ChevronLeft,
  ChevronRight,
  Clock,
  Flame,
  Plus,
  Share2,
  ShieldAlert,
  Timer,
  Trash2,
  Trophy,
} from 'lucide-react';
import {
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  Pie,
  PieChart,
  ReferenceLine,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { cx } from '@/utils/cx';
import { StatCards, type Stat } from '@/components/application/dashboard/stat-cards';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { RollableCalendarStrip } from '@/components/libraries/bencho/RollableCalendarStrip';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { Button } from '@/components/base/buttons/button';
import { toast } from '@/components/base/toast/toast';
import { focusSfx } from '../audio/focusSfx';
import { useFocusMutations, useFocusSessions, useFocusStats } from '../hooks/useFocusQueries';
import {
  formatDurationHuman,
  type StatsRange,
  type TrendsRange,
} from '../types';
import { FocusTimerAvatar } from '../components/FocusPrimitives';

interface FocusStatisticsViewProps {
  mode: 'statistics' | 'records';
  onOpenAddRecord: () => void;
}

export const FocusStatisticsView: React.FC<FocusStatisticsViewProps> = ({
  mode,
  onOpenAddRecord,
}) => {
  const [detailsRange, setDetailsRange] = useState<StatsRange>('week');
  const [trendsRange, setTrendsRange] = useState<TrendsRange>('week');
  const [groupBy, setGroupBy] = useState<'timer' | 'task' | 'mode'>('timer');
  const [anchorDate, setAnchorDate] = useState<string>(() => new Date().toISOString().slice(0, 10));
  const [customFrom, setCustomFrom] = useState<string>(() => {
    const d = new Date();
    d.setDate(d.getDate() - 14);
    return d.toISOString().slice(0, 10);
  });
  const [customTo, setCustomTo] = useState<string>(() => new Date().toISOString().slice(0, 10));

  const { data: stats, isLoading } = useFocusStats({
    range: detailsRange,
    trendsRange,
    groupBy,
    anchor: anchorDate,
    ...(detailsRange === 'custom' ? { from: customFrom, to: customTo } : {}),
  });

  const { data: sessions = [] } = useFocusSessions({ limit: 80 });
  const { deleteSession } = useFocusMutations();

  const shiftAnchor = (days: number) => {
    const d = new Date(`${anchorDate}T00:00:00Z`);
    d.setUTCDate(d.getUTCDate() + days);
    focusSfx.playTick(1100, 0.03);
    setAnchorDate(d.toISOString().slice(0, 10));
  };

  // Shareable PNG Focus Report Generator
  const exportFocusCardPng = () => {
    if (!stats) return;
    const canvas = document.createElement('canvas');
    canvas.width = 960;
    canvas.height = 540;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    const grad = ctx.createLinearGradient(0, 0, 960, 540);
    grad.addColorStop(0, '#09090b');
    grad.addColorStop(1, '#1e1b4b');
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, 960, 540);

    ctx.strokeStyle = 'rgba(139, 92, 246, 0.45)';
    ctx.lineWidth = 3;
    ctx.strokeRect(24, 24, 912, 492);

    ctx.fillStyle = '#a78bfa';
    ctx.font = '600 18px sans-serif';
    ctx.fillText('LIFESOLVER FOCUS OS — TELEMETRY REPORT', 56, 76);

    ctx.fillStyle = '#f8fafc';
    ctx.font = '700 44px sans-serif';
    ctx.fillText(`${formatDurationHuman(stats.kpis.totalFocusMinutes)} Total Deep Work`, 56, 138);

    ctx.fillStyle = '#94a3b8';
    ctx.font = '500 22px sans-serif';
    ctx.fillText(
      `Today: ${formatDurationHuman(stats.kpis.todayFocusMinutes)}  •  ${stats.kpis.todayPomoCount} Pomos  •  ${stats.kpis.currentStreakDays}d Streak`,
      56,
      186
    );

    const bars = stats.trends.bars.slice(-14);
    const maxMin = Math.max(30, ...bars.map((b) => b.minutes));
    const startX = 56;
    const baseY = 445;
    const barWidth = Math.floor(840 / Math.max(1, bars.length)) - 10;

    bars.forEach((b, i) => {
      const h = Math.max(6, Math.round((b.minutes / maxMin) * 180));
      const x = startX + i * (barWidth + 10);
      ctx.fillStyle = '#8b5cf6';
      ctx.fillRect(x, baseY - h, barWidth, h);
      ctx.fillStyle = '#71717a';
      ctx.font = '500 14px sans-serif';
      ctx.fillText(b.label, x, baseY + 24);
    });

    const link = document.createElement('a');
    link.download = `lifesolver-focus-${anchorDate}.png`;
    link.href = canvas.toDataURL('image/png');
    link.click();
    focusSfx.playCompleteChime();
    toast.success('Focus Report PNG downloaded');
  };

  const statItems: Stat[] = useMemo(() => {
    const k = stats?.kpis;
    const pomoDelta = (k?.todayPomoCount ?? 0) - (k?.yesterdayPomoCount ?? 0);
    const minsDelta = (k?.todayFocusMinutes ?? 0) - (k?.yesterdayFocusMinutes ?? 0);
    return [
      {
        id: 'today-pomo',
        icon: Timer,
        label: "Today's Pomo",
        value: String(k?.todayPomoCount ?? 0),
        delta: `${pomoDelta >= 0 ? '+' : ''}${pomoDelta} vs yesterday`,
        deltaColor: pomoDelta > 0 ? 'lime' : pomoDelta < 0 ? 'rose' : 'neutral',
        tone: 'purple',
      },
      {
        id: 'today-focus',
        icon: Clock,
        label: "Today's Focus",
        value: formatDurationHuman(k?.todayFocusMinutes ?? 0),
        delta: `${minsDelta >= 0 ? '+' : ''}${formatDurationHuman(Math.abs(minsDelta))} vs yday`,
        deltaColor: minsDelta > 0 ? 'lime' : minsDelta < 0 ? 'rose' : 'neutral',
        tone: 'blue',
      },
      {
        id: 'total-pomo',
        icon: Flame,
        label: 'Total Pomo & Streak',
        value: `${k?.totalPomoCount ?? 0}`,
        delta: `${k?.currentStreakDays ?? 0}d active streak`,
        deltaColor: (k?.currentStreakDays ?? 0) > 0 ? 'lime' : 'neutral',
        tone: 'orange',
      },
      {
        id: 'total-duration',
        icon: Trophy,
        label: 'Total Focus Duration',
        value: formatDurationHuman(k?.totalFocusMinutes ?? 0),
        delta: `Best ${k?.bestStreakDays ?? 0}d streak`,
        deltaColor: 'neutral',
        tone: 'emerald',
      },
    ];
  }, [stats]);

  const filteredDaySessions = useMemo(() => {
    return sessions.filter((s) => (s.startedAt || s.createdAt || '').slice(0, 10) === anchorDate);
  }, [sessions, anchorDate]);

  const markedSessionDates = useMemo(() => {
    const set = new Set<string>();
    sessions.forEach((s) => {
      const d = (s.startedAt || s.createdAt || '').slice(0, 10);
      if (d) set.add(d);
    });
    return set;
  }, [sessions]);

  const shiftMonth = (delta: number) => {
    const [y, m] = anchorDate.slice(0, 7).split('-').map(Number);
    const dt = new Date(Date.UTC(y, m - 1 + delta, 1));
    focusSfx.playTick(1050, 0.03);
    setAnchorDate(dt.toISOString().slice(0, 10));
  };

  // ── Records Feed Only Mode ─────────────────────────────────
  if (mode === 'records') {
    const dayTotalMinutes = filteredDaySessions.reduce(
      (acc, s) => acc + (s.effectiveMinutes || s.durationMinutes),
      0
    );
    return (
      <div className="flex flex-col gap-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h1 className="text-lg font-bold text-text-primary">Focus Records</h1>
            <p className="text-xs text-text-secondary">
              Inspect every session chronologically or backfill missed offline blocks.
            </p>
          </div>
          <Button onClick={onOpenAddRecord}>
            <Plus className="size-4 mr-1" />
            Add Record
          </Button>
        </div>

        <AstryxSurface variant="elevated" className="p-4">
          <RollableCalendarStrip
            monthKey={anchorDate.slice(0, 7)}
            todayIso={new Date().toISOString().slice(0, 10)}
            selectedDate={anchorDate}
            markedDates={markedSessionDates}
            expenseLabel={`${filteredDaySessions.length} sessions`}
            incomeLabel={formatDurationHuman(dayTotalMinutes)}
            onPrevMonth={() => shiftMonth(-1)}
            onNextMonth={() => shiftMonth(1)}
            onSelectDate={(iso) => {
              focusSfx.playTick(1150, 0.03);
              setAnchorDate(iso);
            }}
          />
        </AstryxSurface>

        <AstryxSurface variant="elevated" className="p-4">
          <div className="flex items-center justify-between mb-3">
            <span className="text-xs font-semibold text-text-secondary">
              Sessions on {anchorDate} ({filteredDaySessions.length})
            </span>
            <span className="text-xs font-mono text-violet-400 tabular-nums">
              {formatDurationHuman(
                filteredDaySessions.reduce((acc, s) => acc + (s.effectiveMinutes || s.durationMinutes), 0)
              )}
            </span>
          </div>

          {filteredDaySessions.length === 0 ? (
            <div className="py-10 text-center text-xs text-text-tertiary">
              No focus sessions recorded on {anchorDate}.
            </div>
          ) : (
            <div className="flex flex-col gap-2">
              {filteredDaySessions.map((s) => (
                <div
                  key={s.id}
                  className="td-row-settle flex items-center justify-between gap-3 rounded-2xl border border-separator-border bg-background-secondary-default/65 p-3"
                >
                  <div className="flex items-center gap-3 min-w-0">
                    <FocusTimerAvatar icon={s.timerIcon} color={s.timerColor} size="sm" />
                    <div className="min-w-0">
                      <div className="truncate text-xs font-semibold text-text-primary">
                        {s.label || s.timerName || 'Focus'}
                      </div>
                      <div className="text-[11px] text-text-tertiary tabular-nums">
                        {s.startedAt ? new Date(s.startedAt).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }) : '--:--'}
                        {' – '}
                        {s.endedAt ? new Date(s.endedAt).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }) : '--:--'}
                        {' • '}
                        <span className="capitalize">{s.status}</span>
                      </div>
                      {s.note && (
                        <div className="mt-1 text-[11px] text-text-secondary line-clamp-1">
                          {s.note}
                        </div>
                      )}
                    </div>
                  </div>

                  <div className="flex items-center gap-2 shrink-0">
                    <span className="font-mono text-xs font-bold text-violet-400 tabular-nums">
                      {formatDurationHuman(s.effectiveMinutes || s.durationMinutes)}
                    </span>
                    <button
                      type="button"
                      onClick={() => void deleteSession.mutateAsync(s.id)}
                      className="p-1.5 rounded-lg text-text-tertiary hover:text-rose-400 hover:bg-rose-500/10 cursor-pointer"
                    >
                      <Trash2 className="size-3.5" />
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </AstryxSurface>

        {/* Recent All-Time Feed */}
        <AstryxSurface variant="inset" className="p-4">
          <div className="text-xs font-semibold text-text-secondary mb-3">Recent Sessions</div>
          <div className="flex flex-col gap-2">
            {sessions.slice(0, 12).map((s) => (
              <div
                key={s.id}
                className="flex items-center justify-between text-xs py-1.5 border-b border-separator-border last:border-none"
              >
                <div className="flex items-center gap-2 min-w-0">
                  <span
                    className="size-2 rounded-full shrink-0"
                    style={{ backgroundColor: s.timerColor || '#8b5cf6' }}
                  />
                  <span className="truncate font-medium text-text-primary">{s.label || 'Focus'}</span>
                  <span className="text-[11px] text-text-tertiary shrink-0">
                    {(s.startedAt || s.createdAt || '').slice(0, 10)}
                  </span>
                </div>
                <span className="font-mono font-semibold text-text-secondary tabular-nums">
                  {formatDurationHuman(s.effectiveMinutes || s.durationMinutes)}
                </span>
              </div>
            ))}
          </div>
        </AstryxSurface>
      </div>
    );
  }

  // ── Full Focus Statistics Dashboard ────────────────────────
  const heatmapWeeks = useMemo(() => {
    const days = stats?.heatmap365 ?? [];
    const cols: Array<typeof days> = [];
    for (let i = 0; i < days.length; i += 7) {
      cols.push(days.slice(i, i + 7));
    }
    return cols;
  }, [stats?.heatmap365]);

  return (
    <div className="flex flex-col gap-5">
      {/* Header */}
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-lg font-bold text-text-primary">Focus Statistics</h1>
          <p className="text-xs text-text-secondary">
            Real-time telemetry across Pomodoro, Stopwatch, Flowtime, and Chrome Extension Shield.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="secondary" size="small" onClick={exportFocusCardPng}>
            <Share2 className="size-3.5 mr-1.5" />
            Export PNG
          </Button>
          <Button size="small" onClick={onOpenAddRecord}>
            <Plus className="size-3.5 mr-1" />
            Add Record
          </Button>
        </div>
      </div>

      {/* 4 Top BoardUI StatCards */}
      <StatCards stats={statItems} />

      {/* Focus Record Quick Preview + Date Shift */}
      <AstryxSurface variant="elevated" className="p-4">
        <div className="flex items-center justify-between mb-3">
          <span className="text-xs font-semibold text-text-primary">Focus Record</span>
          <div className="flex items-center gap-1.5">
            <button
              type="button"
              onClick={() => shiftAnchor(-1)}
              className="td-pressable flex size-7 items-center justify-center rounded-lg border border-border-button-default bg-background-secondary-default cursor-pointer"
            >
              <ChevronLeft className="size-3.5" />
            </button>
            <span className="text-xs font-mono text-text-secondary px-2">{anchorDate}</span>
            <button
              type="button"
              onClick={() => shiftAnchor(1)}
              className="td-pressable flex size-7 items-center justify-center rounded-lg border border-border-button-default bg-background-secondary-default cursor-pointer"
            >
              <ChevronRight className="size-3.5" />
            </button>
          </div>
        </div>
        {sessions.length === 0 ? (
          <div className="py-4 text-center text-xs text-text-tertiary">
            No focus records yet. Complete a session or click "+ Add Record".
          </div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 gap-2.5">
            {sessions.slice(0, 4).map((s) => (
              <div
                key={s.id}
                className="flex items-center justify-between rounded-xl border border-separator-border bg-background-secondary-default/60 px-3 py-2 text-xs"
              >
                <div className="flex items-center gap-2.5 min-w-0">
                  <span
                    className="size-2.5 rounded-full shrink-0"
                    style={{ backgroundColor: s.timerColor || '#8b5cf6' }}
                  />
                  <div className="min-w-0">
                    <div className="truncate font-semibold text-text-primary">{s.label || 'Focus'}</div>
                    <div className="text-[11px] text-text-tertiary">
                      {(s.startedAt || s.createdAt || '').slice(0, 10)}
                    </div>
                  </div>
                </div>
                <span className="font-mono font-semibold text-violet-400 tabular-nums">
                  {formatDurationHuman(s.effectiveMinutes || s.durationMinutes)}
                </span>
              </div>
            ))}
          </div>
        )}
      </AstryxSurface>

      {/* Details Donut + Trends Row */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        {/* Details Donut + Focus Ranking */}
        <AstryxSurface variant="elevated" className="p-5 flex flex-col gap-4">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <span className="text-sm font-bold text-text-primary">Details</span>
            <select
              value={groupBy}
              onChange={(e) => {
                focusSfx.playTick(1200, 0.03);
                setGroupBy(e.target.value as 'timer' | 'task' | 'mode');
              }}
              className="rounded-lg border border-border-button-default bg-background-secondary-default px-2.5 py-1 text-xs text-text-primary"
            >
              <option value="timer">By Timer</option>
              <option value="task">By Task</option>
              <option value="mode">By Mode</option>
            </select>
          </div>

          <SegmentedControl
            selectedKeys={[detailsRange]}
            onSelectionChange={(keys) => {
              const first = Array.from(keys)[0];
              if (!first) return;
              focusSfx.playTick(1300, 0.03);
              setDetailsRange(String(first) as StatsRange);
            }}
          >
            <SegmentedControlItem id="day">Day</SegmentedControlItem>
            <SegmentedControlItem id="week">Week</SegmentedControlItem>
            <SegmentedControlItem id="month">Month</SegmentedControlItem>
            <SegmentedControlItem id="custom">Custom</SegmentedControlItem>
          </SegmentedControl>

          {detailsRange === 'custom' && (
            <div className="grid grid-cols-2 gap-2">
              <input
                type="date"
                value={customFrom}
                onChange={(e) => setCustomFrom(e.target.value)}
                className="rounded-xl border border-border-button-default bg-background-secondary-default px-2.5 py-1.5 text-xs text-text-primary"
              />
              <input
                type="date"
                value={customTo}
                onChange={(e) => setCustomTo(e.target.value)}
                className="rounded-xl border border-border-button-default bg-background-secondary-default px-2.5 py-1.5 text-xs text-text-primary"
              />
            </div>
          )}

          <div className="h-48 w-full flex items-center justify-center relative">
            {isLoading || !stats?.breakdown.items.length ? (
              <div className="flex flex-col items-center justify-center size-36 rounded-full border-8 border-separator-border text-xs text-text-tertiary">
                No Data
              </div>
            ) : (
              <ResponsiveContainer width="100%" height="100%">
                <PieChart>
                  <Pie
                    data={stats.breakdown.items}
                    dataKey="minutes"
                    nameKey="name"
                    innerRadius={52}
                    outerRadius={78}
                    paddingAngle={3}
                  >
                    {stats.breakdown.items.map((item) => (
                      <Cell key={item.id} fill={item.color} />
                    ))}
                  </Pie>
                  <Tooltip
                    contentStyle={{
                      backgroundColor: '#18181b',
                      border: '1px solid rgba(139,92,246,0.35)',
                      borderRadius: '12px',
                      fontSize: '12px',
                      color: '#f8fafc',
                    }}
                    formatter={(val: number) => [formatDurationHuman(val), 'Duration']}
                  />
                </PieChart>
              </ResponsiveContainer>
            )}
          </div>

          <div>
            <div className="text-xs font-semibold text-text-secondary mb-2">Focus Ranking</div>
            {!stats?.breakdown.items.length ? (
              <div className="text-xs text-text-tertiary">None</div>
            ) : (
              <div className="flex flex-col gap-2">
                {stats.breakdown.items.slice(0, 5).map((item) => (
                  <div key={item.id} className="flex flex-col gap-1">
                    <div className="flex items-center justify-between text-xs">
                      <span className="truncate font-medium text-text-primary">{item.name}</span>
                      <span className="font-mono text-text-secondary tabular-nums">
                        {formatDurationHuman(item.minutes)} ({item.percentage}%)
                      </span>
                    </div>
                    <div className="h-1.5 w-full rounded-full bg-background-secondary-default overflow-hidden">
                      <div
                        className="h-full rounded-full transition-all duration-500"
                        style={{ width: `${item.percentage}%`, backgroundColor: item.color }}
                      />
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        </AstryxSurface>

        {/* Trends Bar Chart + Red Daily Average Reference Line */}
        <AstryxSurface variant="elevated" className="p-5 flex flex-col gap-4">
          <div className="flex items-center justify-between">
            <span className="text-sm font-bold text-text-primary">Trends</span>
            <span className="font-mono text-xs text-text-secondary tabular-nums">
              Daily Avg: <strong className="text-rose-400">{formatDurationHuman(stats?.trends.dailyAverageMinutes ?? 0)}</strong>
            </span>
          </div>

          <SegmentedControl
            selectedKeys={[trendsRange]}
            onSelectionChange={(keys) => {
              const first = Array.from(keys)[0];
              if (!first) return;
              focusSfx.playTick(1300, 0.03);
              setTrendsRange(String(first) as TrendsRange);
            }}
          >
            <SegmentedControlItem id="week">Week</SegmentedControlItem>
            <SegmentedControlItem id="month">Month</SegmentedControlItem>
            <SegmentedControlItem id="year">Year</SegmentedControlItem>
          </SegmentedControl>

          <div className="h-64 w-full">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={stats?.trends.bars ?? []} margin={{ top: 12, right: 8, left: -16, bottom: 0 }}>
                <CartesianGrid strokeDasharray="3 3" stroke="rgba(148,163,184,0.12)" vertical={false} />
                <XAxis dataKey="label" tick={{ fill: '#94a3b8', fontSize: 11 }} axisLine={false} tickLine={false} />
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
                <Bar dataKey="minutes" fill="#6366f1" radius={[6, 6, 0, 0]} maxBarSize={26} />
                {(stats?.trends.dailyAverageMinutes ?? 0) > 0 && (
                  <ReferenceLine
                    y={stats?.trends.dailyAverageMinutes}
                    stroke="#ef4444"
                    strokeWidth={2}
                    strokeDasharray="4 3"
                  />
                )}
              </BarChart>
            </ResponsiveContainer>
          </div>
        </AstryxSurface>
      </div>

      {/* Weekly 24h Timeline Block Matrix + Most Focused Time */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        {/* Weekly 24h Timeline Matrix */}
        <AstryxSurface variant="elevated" className="p-5 flex flex-col gap-3">
          <div className="flex items-center justify-between">
            <span className="text-sm font-bold text-text-primary">Weekly 24h Timeline</span>
            <span className="text-[11px] text-text-tertiary">
              {stats?.timeline.weekStart} → {stats?.timeline.weekEnd}
            </span>
          </div>

          <div className="grid grid-cols-[44px_1fr] gap-2">
            <div className="flex flex-col justify-between text-[10px] font-mono text-text-tertiary h-56 py-1">
              <span>00:00</span>
              <span>06:00</span>
              <span>12:00</span>
              <span>18:00</span>
              <span>24:00</span>
            </div>
            <div className="grid grid-cols-7 gap-1.5 h-56 rounded-xl border border-separator-border bg-background-secondary-default/45 p-1.5">
              {['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'].map((dayLabel, dayIdx) => {
                const dayBlocks = (stats?.timeline.blocks ?? []).filter((b) => b.dayIndex === dayIdx);
                return (
                  <div key={dayLabel} className="relative flex flex-col h-full">
                    <div className="relative flex-1 rounded-md bg-background-primary-default/40 overflow-hidden">
                      {dayBlocks.map((b) => {
                        const topPct = (b.startMinute / 1440) * 100;
                        const heightPct = Math.max(3, ((b.endMinute - b.startMinute) / 1440) * 100);
                        return (
                          <div
                            key={b.id}
                            title={`${b.label} (${formatDurationHuman(b.durationMinutes)})`}
                            className="absolute inset-x-0.5 rounded-sm opacity-90"
                            style={{
                              top: `${topPct}%`,
                              height: `${heightPct}%`,
                              backgroundColor: b.color,
                            }}
                          />
                        );
                      })}
                    </div>
                    <span className="mt-1 text-center text-[10px] text-text-tertiary">{dayLabel}</span>
                  </div>
                );
              })}
            </div>
          </div>
        </AstryxSurface>

        {/* Most Focused Time (24-hour distribution) */}
        <AstryxSurface variant="elevated" className="p-5 flex flex-col gap-3">
          <div className="flex items-center justify-between">
            <span className="text-sm font-bold text-text-primary">Most Focused Time</span>
            <span className="rounded-full bg-violet-500/14 border border-violet-500/30 px-2.5 py-0.5 text-[11px] font-semibold text-violet-300">
              Peak: {stats?.mostFocusedTime.peakWindowLabel || '--'}
            </span>
          </div>

          <div className="h-56 w-full">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={stats?.mostFocusedTime.hours ?? []} margin={{ top: 10, right: 6, left: -18, bottom: 0 }}>
                <CartesianGrid strokeDasharray="3 3" stroke="rgba(148,163,184,0.1)" vertical={false} />
                <XAxis
                  dataKey="label"
                  interval={3}
                  tick={{ fill: '#94a3b8', fontSize: 10 }}
                  axisLine={false}
                  tickLine={false}
                />
                <YAxis tick={{ fill: '#94a3b8', fontSize: 10 }} axisLine={false} tickLine={false} />
                <Tooltip
                  contentStyle={{
                    backgroundColor: '#18181b',
                    border: '1px solid rgba(139,92,246,0.35)',
                    borderRadius: '12px',
                    fontSize: '12px',
                    color: '#f8fafc',
                  }}
                  formatter={(val: number) => [formatDurationHuman(val), 'Focus Total']}
                />
                <Bar dataKey="totalMinutes" fill="#8b5cf6" radius={[4, 4, 0, 0]} />
              </BarChart>
            </ResponsiveContainer>
          </div>
        </AstryxSurface>
      </div>

      {/* 365-Day Consistency Heatmap + Extension Shield Ratio */}
      <div className="grid grid-cols-1 xl:grid-cols-12 gap-5">
        <AstryxSurface variant="elevated" className="xl:col-span-8 p-5">
          <div className="flex items-center justify-between mb-3">
            <span className="text-sm font-bold text-text-primary">365-Day Focus Consistency</span>
            <span className="text-[11px] text-text-tertiary">Less → More Deep Work</span>
          </div>
          <div className="overflow-x-auto pb-1">
            <div className="inline-flex gap-1">
              {heatmapWeeks.map((week, wIdx) => (
                <div key={wIdx} className="flex flex-col gap-1">
                  {week.map((day) => {
                    const bg =
                      day.level === 0
                        ? 'bg-background-secondary-default'
                        : day.level === 1
                          ? 'bg-violet-500/25'
                          : day.level === 2
                            ? 'bg-violet-500/50'
                            : day.level === 3
                              ? 'bg-violet-500/75'
                              : 'bg-violet-500';
                    return (
                      <div
                        key={day.date}
                        title={`${day.date}: ${formatDurationHuman(day.minutes)}`}
                        className={cx('size-2.5 rounded-[3px]', bg)}
                      />
                    );
                  })}
                </div>
              ))}
            </div>
          </div>
        </AstryxSurface>

        <AstryxSurface variant="elevated" className="xl:col-span-4 p-5 flex flex-col justify-between gap-3">
          <div className="flex items-center gap-2">
            <ShieldAlert className="size-4 text-emerald-400" />
            <span className="text-sm font-bold text-text-primary">Extension Shield Ratio</span>
          </div>
          <div className="grid grid-cols-3 gap-2 text-center">
            <div className="rounded-xl bg-background-secondary-default/70 p-2.5">
              <div className="font-mono text-base font-bold text-violet-400 tabular-nums">
                {formatDurationHuman(stats?.shieldTelemetry.focusMinutes ?? 0)}
              </div>
              <div className="text-[10px] text-text-tertiary">Focused</div>
            </div>
            <div className="rounded-xl bg-background-secondary-default/70 p-2.5">
              <div className="font-mono text-base font-bold text-amber-400 tabular-nums">
                {formatDurationHuman(stats?.shieldTelemetry.distractionMinutes ?? 0)}
              </div>
              <div className="text-[10px] text-text-tertiary">Screen Distract</div>
            </div>
            <div className="rounded-xl bg-background-secondary-default/70 p-2.5">
              <div className="font-mono text-base font-bold text-emerald-400 tabular-nums">
                {stats?.shieldTelemetry.blockedAttempts ?? 0}
              </div>
              <div className="text-[10px] text-text-tertiary">Blocked</div>
            </div>
          </div>
          {stats?.shieldTelemetry.topDomains.length ? (
            <div className="flex flex-col gap-1 text-[11px] text-text-secondary">
              {stats.shieldTelemetry.topDomains.slice(0, 3).map((d) => (
                <div key={d.domain} className="flex items-center justify-between">
                  <span className="truncate">{d.domain}</span>
                  <span className="font-mono tabular-nums">{d.minutes}m</span>
                </div>
              ))}
            </div>
          ) : (
            <div className="text-[11px] text-text-tertiary">
              Connect LifeSolver Chrome Extension to track distracting site telemetry.
            </div>
          )}
        </AstryxSurface>
      </div>
    </div>
  );
};
