import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  CalendarDays,
  ChevronRight,
  CheckCircle2,
  Clock,
  AlertCircle,
  Plus,
  Inbox,
  Grid2X2,
  Mail,
  Send,
  ArrowRight,
  ListChecks
} from 'lucide-react';
import {
  useTasks,
  usePlannerStats,
  useCreateTask,
  useSendOrbitMailDigest
} from '../Planner/hooks/usePlanner';
import { toast } from '@/components/base/toast/toast';
import { cx } from '@/utils/cx';

interface ExecutivePlannerWidgetProps {
  theme?: 'dark' | 'light';
}

export const ExecutivePlannerWidget: React.FC<ExecutivePlannerWidgetProps> = () => {
  const navigate = useNavigate();
  const { data: stats } = usePlannerStats();
  const { data: tasks = [] } = useTasks({ smartView: 'today' });
  const createTaskMutation = useCreateTask();
  const sendDigestMutation = useSendOrbitMailDigest();

  const [quickTitle, setQuickTitle] = useState('');

  const pendingCount = stats?.pendingCount ?? stats?.allCount ?? tasks.length;
  const overdueCount = stats?.overdueCount ?? 0;
  const todayCount = stats?.todayCount ?? tasks.length;
  const next7DaysCount = stats?.next7DaysCount ?? 0;
  const completedCount = stats?.completedCount ?? 0;

  const handleQuickAdd = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!quickTitle.trim() || createTaskMutation.isPending) return;
    try {
      await createTaskMutation.mutateAsync({
        title: quickTitle.trim(),
        priority: 'medium'
      });
      toast.success('Added to Planner Inbox', { description: quickTitle.trim() });
      setQuickTitle('');
    } catch {
      toast.error('Could not create task');
    }
  };

  const handleSendDigest = () => {
    sendDigestMutation.mutate(undefined, {
      onSuccess: (res) =>
        toast.success('OrbitMail digest dispatched', {
          description: `Sent via ${res.dispatch.provider}`
        }),
      onError: () => toast.error('Failed to send OrbitMail digest')
    });
  };

  return (
    <div className="rounded-2xl p-5 sm:p-6 border border-border-button-default bg-background-primary-default shadow-card relative overflow-hidden transition-colors space-y-5 font-sans">
      {/* Header Row */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div className="flex items-center space-x-3">
          <div className="size-10 rounded-xl bg-accent-500/12 border border-accent-500/25 flex items-center justify-center text-accent-500 shrink-0">
            <CalendarDays className="size-5" />
          </div>
          <div>
            <div className="flex items-center flex-wrap gap-2">
              <span className="text-sm font-bold text-text-primary">
                Planner &amp; Task OS
              </span>
              <span className="text-[10px] font-mono px-2 py-0.5 rounded-full bg-accent-500/12 text-accent-500 border border-accent-500/25">
                TickTick Engine
              </span>
            </div>
            <p className="text-xs text-text-secondary mt-0.5">
              Sectioned Kanban, Eisenhower Matrix, OrbitMail alerts &amp; modular focus tools.
            </p>
          </div>
        </div>

        <div className="flex items-center gap-2 shrink-0">
          <button
            type="button"
            disabled={sendDigestMutation.isPending}
            onClick={handleSendDigest}
            className="td-pressable min-h-10 px-3 py-2 rounded-xl border border-border-button-default bg-background-secondary-default text-xs font-medium text-text-primary flex items-center gap-1.5 hover:border-border-button-hover disabled:opacity-50"
          >
            <Mail className="size-3.5 text-accent-500" />
            <span>{sendDigestMutation.isPending ? 'Sending...' : 'OrbitMail Digest'}</span>
            <Send className="size-3 text-text-tertiary" />
          </button>

          <button
            type="button"
            onClick={() => navigate('/planner')}
            className="td-pressable min-h-10 px-4 py-2 rounded-xl bg-accent-600 hover:bg-accent-700 text-text-white text-xs font-semibold flex items-center gap-1.5 shadow-xs"
          >
            <span>Open Planner OS</span>
            <ChevronRight className="size-4" />
          </button>
        </div>
      </div>

      {/* Ultra-Minimal 1-line Inline Task Capture */}
      <form
        onSubmit={handleQuickAdd}
        className="flex items-center gap-2 px-3 py-2 rounded-xl border border-border-button-default bg-background-secondary-default/70 focus-within:border-accent-500 focus-within:ring-2 focus-within:ring-accent-500/15 transition-all"
      >
        <Plus className="size-4 text-accent-500 shrink-0" />
        <input
          type="text"
          value={quickTitle}
          onChange={(e) => setQuickTitle(e.target.value)}
          placeholder="Add quick task to Inbox... (Press Enter)"
          className="flex-1 min-w-0 bg-transparent text-xs font-medium text-text-primary placeholder:text-text-placeholder focus:outline-none"
        />
        <button
          type="submit"
          disabled={!quickTitle.trim() || createTaskMutation.isPending}
          className="td-pressable size-7 rounded-lg bg-accent-600 text-text-white flex items-center justify-center disabled:opacity-30 hover:bg-accent-700"
          title="Add to Inbox"
        >
          <ArrowRight className="size-3.5" />
        </button>
      </form>

      {/* Live Metrics Row */}
      <div className="grid grid-cols-2 sm:grid-cols-5 gap-3 pt-4 border-t border-separator-border">
        {[
          {
            label: 'Pending',
            value: pendingCount,
            icon: ListChecks,
            tone: 'text-text-primary',
            iconTone: 'text-accent-500'
          },
          {
            label: 'Overdue',
            value: overdueCount,
            icon: AlertCircle,
            tone: overdueCount > 0 ? 'text-status-rose-text' : 'text-text-primary',
            iconTone: 'text-rose-500'
          },
          {
            label: "Today's Queue",
            value: todayCount,
            icon: Clock,
            tone: 'text-accent-500',
            iconTone: 'text-accent-500'
          },
          {
            label: 'Next 7 Days',
            value: next7DaysCount,
            icon: CalendarDays,
            tone: 'text-text-primary',
            iconTone: 'text-cyan-500'
          },
          {
            label: 'Completed',
            value: completedCount,
            icon: CheckCircle2,
            tone: 'text-emerald-500',
            iconTone: 'text-emerald-500'
          }
        ].map((metric) => {
          const Icon = metric.icon;
          return (
            <div
              key={metric.label}
              className="rounded-xl border border-separator-border bg-background-secondary-default/55 p-3"
            >
              <div className="text-[11px] font-mono uppercase tracking-wider text-text-secondary flex items-center gap-1.5">
                <Icon className={cx('size-3', metric.iconTone)} />
                <span className="truncate">{metric.label}</span>
              </div>
              <div className={cx('text-xl font-bold font-mono tabular-nums mt-1', metric.tone)}>
                {metric.value}
              </div>
            </div>
          );
        })}
      </div>

      {/* Quick Navigation Pills */}
      <div className="flex flex-wrap items-center gap-2 pt-1">
        <button
          type="button"
          onClick={() => navigate('/planner')}
          className="td-pressable inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-border-button-default bg-background-secondary-default text-xs font-medium text-text-primary hover:border-accent-500/40"
        >
          <Inbox className="size-3.5 text-accent-500" />
          <span>Inbox</span>
          <span className="font-mono tabular-nums text-[11px] text-text-tertiary">
            {stats?.inboxCount ?? 0}
          </span>
        </button>

        <button
          type="button"
          onClick={() => navigate('/planner')}
          className="td-pressable inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-border-button-default bg-background-secondary-default text-xs font-medium text-text-primary hover:border-accent-500/40"
        >
          <CalendarDays className="size-3.5 text-accent-500" />
          <span>Today</span>
          <span className="font-mono tabular-nums text-[11px] text-text-tertiary">
            {todayCount}
          </span>
        </button>

        <button
          type="button"
          onClick={() => navigate('/planner')}
          className="td-pressable inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-border-button-default bg-background-secondary-default text-xs font-medium text-text-primary hover:border-accent-500/40"
        >
          <Grid2X2 className="size-3.5 text-emerald-500" />
          <span>Eisenhower Matrix</span>
          <span className="font-mono tabular-nums text-[11px] text-text-tertiary">
            {(stats?.eisenhower?.q1 ?? 0) + (stats?.eisenhower?.q2 ?? 0)}
          </span>
        </button>
      </div>
    </div>
  );
};
