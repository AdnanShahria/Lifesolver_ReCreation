import React, { useState, useEffect, useMemo, useRef } from 'react';
import {
  Play,
  Pause,
  RotateCcw,
  SlidersHorizontal,
  Mail,
  Send,
  Timer,
  Activity,
  Grid2X2,
  BarChart3,
  Check,
  X
} from 'lucide-react';
import type { PlannerStats, SmartView, Task } from '../types';
import {
  useOrbitMailStatus,
  useSendOrbitMailDigest,
  usePlannerStats,
  useTasks,
  getIsoDate
} from '../hooks/usePlanner';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { toast } from '@/components/base/toast/toast';
import { cx } from '@/utils/cx';
import {
  PLANNER_WIDGET_REGISTRY,
  type PlannerWidgetId
} from './widgetRegistry';

const DEFAULT_FOCUS_SECONDS = 25 * 60;

interface PlannerWidgetsTrayProps {
  isOpen: boolean;
  enabledWidgetIds: PlannerWidgetId[];
  onToggleWidget: (id: PlannerWidgetId) => void;
  onCloseTray?: () => void;
  tasks: Task[];
  stats?: PlannerStats;
  onSelectSmartView: (view: SmartView) => void;
  onJumpToMatrix: () => void;
  onSelectDate: (date: string | null) => void;
  onToggleOrbitMailFilter?: () => void;
  // Optional Focus Timer sync with PlannerPage
  focusTask?: Task | null;
  focusSecondsRemaining?: number;
  isFocusRunning?: boolean;
  onStartFocusTask?: (task: Task) => void;
  onToggleFocusRunning?: () => void;
  onResetFocus?: () => void;
}

export const PlannerWidgetsTray: React.FC<PlannerWidgetsTrayProps> = ({
  isOpen,
  enabledWidgetIds,
  onToggleWidget,
  onCloseTray,
  tasks,
  stats: statsProp,
  onSelectSmartView,
  onJumpToMatrix,
  onSelectDate,
  onToggleOrbitMailFilter,
  focusTask: externalFocusTask,
  focusSecondsRemaining: externalSeconds,
  isFocusRunning: externalRunning,
  onStartFocusTask,
  onToggleFocusRunning,
  onResetFocus
}) => {
  const { data: fetchedStats } = usePlannerStats();
  const { data: allTasks = [] } = useTasks();
  const { data: orbitmailStatus } = useOrbitMailStatus();
  const sendDigestMutation = useSendOrbitMailDigest();

  const stats = statsProp || fetchedStats;

  const [showCustomize, setShowCustomize] = useState(false);
  const customizeRef = useRef<HTMLDivElement>(null);

  // Local fallback Focus Timer if external props aren't driving one yet
  const [localTaskId, setLocalTaskId] = useState<string>('');
  const [localSeconds, setLocalSeconds] = useState<number>(DEFAULT_FOCUS_SECONDS);
  const [localRunning, setLocalRunning] = useState<boolean>(false);

  const activeTasksList = useMemo(
    () =>
      (allTasks.length > 0 ? allTasks : tasks).filter(
        (t) => !t.completed && !t.wontDo && t.status !== 'wont_do' && t.status !== 'trashed'
      ),
    [allTasks, tasks]
  );

  useEffect(() => {
    if (!localTaskId && activeTasksList.length > 0) {
      setLocalTaskId(activeTasksList[0].id);
    }
  }, [activeTasksList, localTaskId]);

  useEffect(() => {
    if (externalFocusTask || !localRunning || localSeconds <= 0) return;
    const id = setInterval(() => {
      setLocalSeconds((s) => (s > 0 ? s - 1 : 0));
    }, 1000);
    return () => clearInterval(id);
  }, [externalFocusTask, localRunning, localSeconds]);

  useEffect(() => {
    function handleOutside(e: MouseEvent) {
      if (customizeRef.current && !customizeRef.current.contains(e.target as Node)) {
        setShowCustomize(false);
      }
    }
    document.addEventListener('mousedown', handleOutside);
    return () => document.removeEventListener('mousedown', handleOutside);
  }, []);

  const effectiveFocusSeconds =
    externalFocusTask && externalSeconds !== undefined ? externalSeconds : localSeconds;
  const effectiveFocusRunning =
    externalFocusTask && externalRunning !== undefined ? externalRunning : localRunning;
  const selectedLocalTask =
    activeTasksList.find((t) => t.id === localTaskId) || activeTasksList[0] || null;

  const focusPct = Math.round(
    ((DEFAULT_FOCUS_SECONDS - effectiveFocusSeconds) / DEFAULT_FOCUS_SECONDS) * 100
  );

  const formatMMSS = (sec: number) => {
    const m = Math.floor(sec / 60);
    const s = sec % 60;
    return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`;
  };

  // Next 7 Days Load calculation
  const sevenDayLoad = useMemo(() => {
    const source = allTasks.length > 0 ? allTasks : tasks;
    const active = source.filter(
      (t) => !t.completed && !t.wontDo && t.status !== 'wont_do' && t.status !== 'trashed'
    );
    const days = Array.from({ length: 7 }, (_, i) => {
      const iso = getIsoDate(i);
      const count = active.filter((t) => t.dueDate === iso).length;
      const d = new Date();
      d.setDate(d.getDate() + i);
      const shortDay =
        i === 0 ? 'Today' : d.toLocaleDateString('en-US', { weekday: 'short' });
      return { iso, count, shortDay };
    });
    const maxCount = Math.max(1, ...days.map((d) => d.count));
    return { days, maxCount };
  }, [allTasks, tasks]);

  if (!isOpen) return null;

  const isEnabled = (id: PlannerWidgetId) => enabledWidgetIds.includes(id);

  return (
    <section
      aria-label="Planner Widgets Tray"
      className="td-section-collapse rounded-2xl border border-border-button-default bg-background-secondary-default/75 p-3.5 sm:p-4 space-y-3"
    >
      {/* Tray Top Bar */}
      <div className="flex items-center justify-between gap-2">
        <div className="flex items-center gap-2">
          <span className="text-xs font-bold uppercase tracking-wider text-text-secondary">
            Modular Widgets
          </span>
          <span className="px-2 py-0.5 rounded-full bg-background-primary-default border border-separator-border text-[10px] font-mono tabular-nums text-text-secondary">
            {enabledWidgetIds.length}/{PLANNER_WIDGET_REGISTRY.length} active
          </span>
        </div>

        <div className="flex items-center gap-1.5 relative" ref={customizeRef}>
          <button
            type="button"
            onClick={() => setShowCustomize((v) => !v)}
            className="td-pressable inline-flex items-center gap-1.5 px-2.5 py-1 rounded-xl border border-border-button-default bg-background-primary-default text-xs font-medium text-text-primary hover:border-border-button-hover"
          >
            <SlidersHorizontal className="size-3.5 text-accent-500" />
            <span>Customize Widgets</span>
          </button>

          {onCloseTray && (
            <button
              type="button"
              onClick={onCloseTray}
              aria-label="Collapse widgets tray"
              className="p-1.5 rounded-xl text-text-tertiary hover:text-text-primary hover:bg-background-primary-default"
            >
              <X className="size-3.5" />
            </button>
          )}

          {showCustomize && (
            <div className="td-popover-enter absolute top-full right-0 mt-2 z-50 w-72 rounded-2xl border border-border-button-default bg-background-primary-default/95 backdrop-blur-2xl shadow-sidebar p-2 space-y-1 text-xs">
              <div className="px-2 py-1 text-[10px] font-semibold uppercase tracking-wider text-text-tertiary">
                Toggle Tray Widgets
              </div>
              {PLANNER_WIDGET_REGISTRY.map((w) => {
                const active = isEnabled(w.id);
                return (
                  <button
                    key={w.id}
                    type="button"
                    onClick={() => onToggleWidget(w.id)}
                    className="w-full flex items-start justify-between gap-2 px-2.5 py-2 rounded-xl text-left hover:bg-background-secondary-default"
                  >
                    <div className="min-w-0">
                      <div className="font-semibold text-text-primary">{w.title}</div>
                      <div className="text-[11px] text-text-tertiary leading-snug">
                        {w.description}
                      </div>
                    </div>
                    <span
                      className={cx(
                        'mt-0.5 size-4 rounded-md border flex items-center justify-center shrink-0',
                        active
                          ? 'bg-accent-600 border-accent-600 text-text-white'
                          : 'border-border-checkbox-default bg-background-secondary-default'
                      )}
                    >
                      {active && <Check className="size-3 stroke-3" />}
                    </span>
                  </button>
                );
              })}
            </div>
          )}
        </div>
      </div>

      {enabledWidgetIds.length === 0 ? (
        <div className="py-6 text-center text-xs text-text-tertiary">
          All widgets hidden. Click &ldquo;Customize Widgets&rdquo; to enable widgets.
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-3">
          {/* 1. Running Focus Timer Widget */}
          {isEnabled('running-focus') && (
            <div className="rounded-2xl border border-border-button-default bg-background-primary-default p-3.5 shadow-card flex flex-col justify-between gap-3">
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-2">
                  <Timer className="size-4 text-accent-500" />
                  <span className="text-xs font-bold text-text-primary">Running Focus</span>
                </div>
                <span className="text-lg font-mono font-bold text-text-primary tabular-nums">
                  <FlipCounter value={formatMMSS(effectiveFocusSeconds)} />
                </span>
              </div>

              <select
                value={externalFocusTask?.id || localTaskId}
                onChange={(e) => {
                  const chosen = activeTasksList.find((t) => t.id === e.target.value);
                  setLocalTaskId(e.target.value);
                  if (externalFocusTask && chosen && onStartFocusTask) {
                    onStartFocusTask(chosen);
                  }
                }}
                className="w-full px-2.5 py-1.5 rounded-xl bg-background-secondary-default border border-border-button-default text-xs text-text-primary truncate focus:outline-none focus:border-accent-500"
              >
                {activeTasksList.length === 0 ? (
                  <option value="">No active tasks</option>
                ) : (
                  activeTasksList.slice(0, 20).map((t) => (
                    <option key={t.id} value={t.id}>
                      {t.title}
                    </option>
                  ))
                )}
              </select>

              <div className="space-y-2">
                <div className="h-1.5 w-full rounded-full bg-background-secondary-default overflow-hidden">
                  <div
                    className="h-full bg-accent-600 transition-all duration-500 rounded-full"
                    style={{ width: `${Math.max(2, focusPct)}%` }}
                  />
                </div>

                <div className="flex items-center justify-between">
                  <span className="text-[11px] font-mono tabular-nums text-text-tertiary">
                    {effectiveFocusRunning ? 'Running' : 'Paused'} · {focusPct}%
                  </span>
                  <div className="flex items-center gap-1.5">
                    <button
                      type="button"
                      onClick={() => {
                        if (externalFocusTask && onToggleFocusRunning) {
                          onToggleFocusRunning();
                        } else if (!externalFocusTask && selectedLocalTask && onStartFocusTask && !localRunning) {
                          setLocalRunning(true);
                        } else {
                          setLocalRunning((v) => !v);
                        }
                      }}
                      className="td-pressable inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-accent-600 text-text-white text-[11px] font-semibold hover:bg-accent-700"
                    >
                      {effectiveFocusRunning ? (
                        <>
                          <Pause className="size-3" />
                          <span>Pause</span>
                        </>
                      ) : (
                        <>
                          <Play className="size-3" />
                          <span>Start</span>
                        </>
                      )}
                    </button>
                    <button
                      type="button"
                      title="Reset 25:00"
                      onClick={() => {
                        if (externalFocusTask && onResetFocus) {
                          onResetFocus();
                        } else {
                          setLocalRunning(false);
                          setLocalSeconds(DEFAULT_FOCUS_SECONDS);
                        }
                      }}
                      className="p-1.5 rounded-lg bg-background-secondary-default text-text-secondary hover:text-text-primary"
                    >
                      <RotateCcw className="size-3.5" />
                    </button>
                  </div>
                </div>
              </div>
            </div>
          )}

          {/* 2. Optimized Architecture Pulse Widget */}
          {isEnabled('task-pulse') && (
            <div className="rounded-2xl border border-border-button-default bg-background-primary-default p-3.5 shadow-card space-y-2.5">
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2">
                  <Activity className="size-4 text-accent-500" />
                  <span className="text-xs font-bold text-text-primary">Architecture Pulse</span>
                </div>
                <span className="text-[10px] font-mono tabular-nums text-text-tertiary">
                  {stats?.completedTodayCount ?? 0} done today
                </span>
              </div>

              <div className="grid grid-cols-4 gap-1.5 text-center">
                {[
                  {
                    label: 'Pending',
                    val: stats?.pendingCount ?? 0,
                    onClick: () => onSelectSmartView('all'),
                    tone: 'text-text-primary'
                  },
                  {
                    label: 'Overdue',
                    val: stats?.overdueCount ?? 0,
                    onClick: () => onSelectSmartView('today'),
                    tone: (stats?.overdueCount ?? 0) > 0 ? 'text-status-rose-text' : 'text-text-primary'
                  },
                  {
                    label: 'Today',
                    val: stats?.todayCount ?? 0,
                    onClick: () => onSelectSmartView('today'),
                    tone: 'text-accent-500'
                  },
                  {
                    label: 'Tomorrow',
                    val: stats?.tomorrowCount ?? 0,
                    onClick: () => onSelectSmartView('tomorrow'),
                    tone: 'text-amber-500'
                  },
                  {
                    label: 'Next 7D',
                    val: stats?.next7DaysCount ?? 0,
                    onClick: () => onSelectSmartView('7days'),
                    tone: 'text-text-primary'
                  },
                  {
                    label: 'Inbox',
                    val: stats?.inboxCount ?? 0,
                    onClick: () => onSelectSmartView('inbox'),
                    tone: 'text-text-primary'
                  },
                  {
                    label: 'Done',
                    val: stats?.completedTodayCount ?? 0,
                    onClick: () => onSelectSmartView('completed'),
                    tone: 'text-emerald-500'
                  },
                  {
                    label: 'Alerts',
                    val: stats?.orbitmailCount ?? 0,
                    onClick: () => onToggleOrbitMailFilter && onToggleOrbitMailFilter(),
                    tone: 'text-accent-500'
                  }
                ].map((cell) => (
                  <button
                    key={cell.label}
                    type="button"
                    onClick={cell.onClick}
                    className="td-pressable rounded-xl border border-separator-border bg-background-secondary-default/70 px-1.5 py-1.5 hover:border-accent-500/40 transition-colors"
                  >
                    <div className={cx('text-sm font-mono font-bold tabular-nums', cell.tone)}>
                      {cell.val}
                    </div>
                    <div className="text-[10px] text-text-tertiary truncate">{cell.label}</div>
                  </button>
                ))}
              </div>
            </div>
          )}

          {/* 3. Eisenhower Radar Widget */}
          {isEnabled('eisenhower-mini') && (
            <div className="rounded-2xl border border-border-button-default bg-background-primary-default p-3.5 shadow-card flex flex-col justify-between gap-2.5">
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2">
                  <Grid2X2 className="size-4 text-emerald-500" />
                  <span className="text-xs font-bold text-text-primary">Eisenhower Radar</span>
                </div>
                <button
                  type="button"
                  onClick={onJumpToMatrix}
                  className="text-[11px] font-semibold text-accent-500 hover:underline"
                >
                  Open Matrix →
                </button>
              </div>

              <div className="grid grid-cols-2 gap-1.5">
                {[
                  {
                    id: 'Q1',
                    label: 'Do First',
                    count: stats?.eisenhower?.q1 ?? 0,
                    tone: 'bg-status-rose-background text-status-rose-text'
                  },
                  {
                    id: 'Q2',
                    label: 'Schedule',
                    count: stats?.eisenhower?.q2 ?? 0,
                    tone: 'bg-status-orange-background text-status-orange-text'
                  },
                  {
                    id: 'Q3',
                    label: 'Delegate',
                    count: stats?.eisenhower?.q3 ?? 0,
                    tone: 'bg-status-purple-background text-status-purple-text'
                  },
                  {
                    id: 'Q4',
                    label: 'Eliminate',
                    count: stats?.eisenhower?.q4 ?? 0,
                    tone: 'bg-status-blue-background text-status-blue-text'
                  }
                ].map((q) => (
                  <button
                    key={q.id}
                    type="button"
                    onClick={onJumpToMatrix}
                    className="td-pressable flex items-center justify-between px-2.5 py-2 rounded-xl border border-separator-border bg-background-secondary-default/65 hover:border-accent-500/40"
                  >
                    <div className="text-left">
                      <span className={cx('px-1.5 py-0.5 rounded text-[10px] font-bold', q.tone)}>
                        {q.id}
                      </span>
                      <div className="text-[10px] text-text-secondary mt-0.5">{q.label}</div>
                    </div>
                    <span className="text-base font-mono font-bold tabular-nums text-text-primary">
                      {q.count}
                    </span>
                  </button>
                ))}
              </div>
            </div>
          )}

          {/* 4. Next 7 Days Load Strip Widget */}
          {isEnabled('seven-day-load') && (
            <div className="rounded-2xl border border-border-button-default bg-background-primary-default p-3.5 shadow-card flex flex-col justify-between gap-2.5">
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2">
                  <BarChart3 className="size-4 text-accent-500" />
                  <span className="text-xs font-bold text-text-primary">Next 7 Days Load</span>
                </div>
                <button
                  type="button"
                  onClick={() => onSelectSmartView('7days')}
                  className="text-[11px] font-semibold text-accent-500 hover:underline"
                >
                  View 7D →
                </button>
              </div>

              <div className="grid grid-cols-7 gap-1.5 items-end h-24 pt-2">
                {sevenDayLoad.days.map((day) => {
                  const pct = Math.max(10, Math.round((day.count / sevenDayLoad.maxCount) * 100));
                  return (
                    <button
                      key={day.iso}
                      type="button"
                      onClick={() => onSelectDate(day.iso)}
                      title={`${day.shortDay} (${day.iso}): ${day.count} tasks`}
                      className="td-pressable flex flex-col items-center justify-end gap-1 h-full group"
                    >
                      <span className="text-[10px] font-mono tabular-nums text-text-secondary group-hover:text-accent-500">
                        {day.count}
                      </span>
                      <div className="w-full flex-1 flex items-end justify-center">
                        <div
                          className={cx(
                            'w-full max-w-6 rounded-t-lg transition-all',
                            day.count > 0
                              ? 'bg-accent-600/80 group-hover:bg-accent-500'
                              : 'bg-background-tertiary-default'
                          )}
                          style={{ height: `${day.count > 0 ? pct : 12}%` }}
                        />
                      </div>
                      <span className="text-[10px] text-text-tertiary truncate w-full text-center">
                        {day.shortDay}
                      </span>
                    </button>
                  );
                })}
              </div>
            </div>
          )}

          {/* 5. OrbitMail Integration Widget */}
          {isEnabled('orbitmail-digest') && (
            <div className="rounded-2xl border border-border-button-default bg-background-primary-default p-3.5 shadow-card flex flex-col justify-between gap-2.5 md:col-span-2 xl:col-span-1">
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-2">
                  <Mail className="size-4 text-accent-500" />
                  <span className="text-xs font-bold text-text-primary">OrbitMail Digest</span>
                </div>
                <span className="px-2 py-0.5 rounded-full bg-background-secondary-default border border-separator-border text-[10px] font-mono uppercase text-text-secondary">
                  {orbitmailStatus?.provider || 'ready'}
                </span>
              </div>

              <div className="grid grid-cols-3 gap-2 text-center">
                <div className="rounded-xl bg-background-secondary-default/70 border border-separator-border py-1.5">
                  <div className="text-sm font-mono font-bold tabular-nums text-accent-500">
                    {orbitmailStatus?.alertTasksCount ?? stats?.orbitmailCount ?? 0}
                  </div>
                  <div className="text-[10px] text-text-tertiary">Alerts</div>
                </div>
                <div className="rounded-xl bg-background-secondary-default/70 border border-separator-border py-1.5">
                  <div className="text-sm font-mono font-bold tabular-nums text-status-rose-text">
                    {orbitmailStatus?.overdueCount ?? stats?.overdueCount ?? 0}
                  </div>
                  <div className="text-[10px] text-text-tertiary">Overdue</div>
                </div>
                <div className="rounded-xl bg-background-secondary-default/70 border border-separator-border py-1.5">
                  <div className="text-sm font-mono font-bold tabular-nums text-text-primary">
                    {orbitmailStatus?.todayCount ?? stats?.todayCount ?? 0}
                  </div>
                  <div className="text-[10px] text-text-tertiary">Today</div>
                </div>
              </div>

              <div className="flex items-center justify-between gap-2">
                <span className="text-[10px] text-text-tertiary truncate">
                  {orbitmailStatus?.recentDispatches?.[0]
                    ? `Last: ${new Date(
                        orbitmailStatus.recentDispatches[0].sentAt
                      ).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}`
                    : orbitmailStatus?.email || 'Ready to dispatch'}
                </span>
                <button
                  type="button"
                  disabled={sendDigestMutation.isPending}
                  onClick={() => {
                    sendDigestMutation.mutate(undefined, {
                      onSuccess: (res) =>
                        toast.success('OrbitMail digest sent', {
                          description: `Dispatched via ${res.dispatch.provider}`
                        }),
                      onError: () => toast.error('Failed to send OrbitMail digest')
                    });
                  }}
                  className="td-pressable inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl bg-accent-600 text-text-white text-[11px] font-semibold hover:bg-accent-700 disabled:opacity-50 shrink-0"
                >
                  <Send className="size-3" />
                  <span>
                    {sendDigestMutation.isPending ? 'Sending...' : 'Send Digest via OrbitMail'}
                  </span>
                </button>
              </div>
            </div>
          )}
        </div>
      )}
    </section>
  );
};
