import React, { useMemo, useState } from 'react';
import {
  ResponsiveContainer,
  BarChart,
  Bar,
  XAxis,
  YAxis,
  Tooltip,
  CartesianGrid,
  Cell
} from 'recharts';
import {
  ListTodo,
  AlertTriangle,
  CheckCircle2,
  CalendarClock,
  Inbox,
  Mail,
  Search,
  ArrowUpDown,
  Layers,
  FolderKanban,
  LayoutList,
  CheckSquare
} from 'lucide-react';
import { Chip, type ChipColor } from '@/components/base/badges/chip';
import { ProgressBar } from '@/components/base/progress/progress';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { cx } from '@/utils/cx';
import type { AdminPlannerOverview } from '../hooks/useAdmin';

interface PlannerTelemetryTabProps {
  overview?: AdminPlannerOverview;
  isLoading?: boolean;
}

type SortKey = 'overdue' | 'pending' | 'total' | 'completion';

const PLAN_CHIP_COLOR: Record<string, ChipColor> = {
  elite: 'purple',
  pro: 'blue',
  free: 'neutral'
};

function getPriorityChipColor(priority: string): ChipColor {
  const normalized = priority.toLowerCase();
  if (normalized === 'urgent' || normalized === 'p1' || normalized === 'high_urgent') return 'rose';
  if (normalized === 'high' || normalized === 'p2') return 'orange';
  if (normalized === 'medium' || normalized === 'p3') return 'yellow';
  return 'neutral';
}

function formatPriorityLabel(priority: string): string {
  const normalized = priority.toLowerCase();
  if (normalized === 'p1' || normalized === 'urgent') return 'Urgent';
  if (normalized === 'p2' || normalized === 'high') return 'High';
  if (normalized === 'p3' || normalized === 'medium') return 'Medium';
  if (normalized === 'p4' || normalized === 'low') return 'Low';
  return priority || 'None';
}

interface FunnelTooltipProps {
  active?: boolean;
  payload?: Array<{ value: number; payload: { stage: string; count: number } }>;
}

const FunnelTooltip: React.FC<FunnelTooltipProps> = ({ active, payload }) => {
  if (!active || !payload?.length) return null;
  const item = payload[0].payload;
  return (
    <div className="rounded-xl border border-border-button-default bg-background-primary-default px-3 py-2 shadow-dropdown">
      <div className="text-caption-1-medium text-text-secondary">{item.stage}</div>
      <div className="text-body-semibold text-text-primary tabular-nums">
        {item.count.toLocaleString()} tasks
      </div>
    </div>
  );
};

export const PlannerTelemetryTab: React.FC<PlannerTelemetryTabProps> = ({
  overview,
  isLoading
}) => {
  const [searchQuery, setSearchQuery] = useState('');
  const [sortBy, setSortBy] = useState<SortKey>('overdue');

  const funnelData = useMemo(() => {
    if (!overview) return [];
    const { summary } = overview;
    return [
      { stage: 'To Do', count: summary.todoTasks, accent: true },
      { stage: 'In Progress', count: summary.inProgressTasks, accent: true },
      { stage: 'Completed', count: summary.completedTasks, accent: true },
      { stage: "Won't Do", count: summary.wontDoTasks, accent: false },
      { stage: 'Trashed', count: summary.trashedTasks, accent: false }
    ];
  }, [overview]);

  const filteredUsers = useMemo(() => {
    if (!overview) return [];
    const q = searchQuery.trim().toLowerCase();
    const list = q
      ? overview.userBreakdown.filter(
          (u) =>
            u.name.toLowerCase().includes(q) ||
            u.email.toLowerCase().includes(q) ||
            u.plan.toLowerCase().includes(q)
        )
      : [...overview.userBreakdown];

    list.sort((a, b) => {
      switch (sortBy) {
        case 'overdue':
          return b.overdueTasks - a.overdueTasks || b.pendingTasks - a.pendingTasks;
        case 'pending':
          return b.pendingTasks - a.pendingTasks || b.overdueTasks - a.overdueTasks;
        case 'total':
          return b.totalTasks - a.totalTasks;
        case 'completion':
          return b.completionRatePct - a.completionRatePct;
        default:
          return 0;
      }
    });

    return list;
  }, [overview, searchQuery, sortBy]);

  if (isLoading || !overview) {
    return (
      <div className="space-y-6">
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-3">
          {Array.from({ length: 6 }).map((_, idx) => (
            <div
              key={idx}
              className="h-32 animate-pulse motion-reduce:animate-none rounded-2xl border border-separator-border bg-background-primary-default p-5"
            />
          ))}
        </div>
        <div className="grid grid-cols-1 gap-4 lg:grid-cols-3">
          <div className="h-80 animate-pulse motion-reduce:animate-none rounded-2xl border border-separator-border bg-background-primary-default lg:col-span-2" />
          <div className="h-80 animate-pulse motion-reduce:animate-none rounded-2xl border border-separator-border bg-background-primary-default" />
        </div>
      </div>
    );
  }

  const { summary, eisenhower, orbitmail, overdueRadar } = overview;
  const eisenhowerTotal =
    eisenhower.q1Urgent + eisenhower.q2High + eisenhower.q3Medium + eisenhower.q4LowNone;
  const subtaskPct =
    summary.totalSubtasks > 0
      ? Math.round((summary.completedSubtasks / summary.totalSubtasks) * 100)
      : 0;

  return (
    <div className="space-y-6">
      {/* ── Top KPI Grid (6 cards) ── */}
      <section aria-label="Planner Key Metrics" className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-3">
        {/* 1. Pending Tasks */}
        <div className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
          <div className="flex items-center justify-between gap-2">
            <span className="text-caption-1-medium text-text-secondary">Pending Tasks</span>
            <div className="flex size-8 items-center justify-center rounded-lg bg-background-secondary-default text-accent-500">
              <ListTodo className="size-4" />
            </div>
          </div>
          <div className="mt-3 flex items-baseline gap-2.5">
            <FlipCounter
              value={summary.pendingTasks.toLocaleString()}
              className="text-display-4-semibold text-text-primary tabular-nums"
            />
            <span className="text-caption-1-medium text-text-tertiary tabular-nums">
              of {summary.totalTasks.toLocaleString()} total
            </span>
          </div>
          <p className="mt-2 text-caption-1-regular text-text-secondary tabular-nums">
            {summary.todoTasks.toLocaleString()} todo · {summary.inProgressTasks.toLocaleString()} in progress
          </p>
        </div>

        {/* 2. Overdue Tasks */}
        <div className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
          <div className="flex items-center justify-between gap-2">
            <span className="text-caption-1-medium text-text-secondary">Overdue Tasks</span>
            <div className="flex items-center gap-2">
              {summary.overdueTasks > 0 ? (
                <Chip color="rose" variant="caption">
                  Action needed
                </Chip>
              ) : (
                <Chip color="lime" variant="caption">
                  Clear
                </Chip>
              )}
              <div className="flex size-8 items-center justify-center rounded-lg bg-background-secondary-default text-text-secondary">
                <AlertTriangle className="size-4" />
              </div>
            </div>
          </div>
          <div className="mt-3 flex items-baseline gap-2.5">
            <FlipCounter
              value={summary.overdueTasks.toLocaleString()}
              className={cx(
                'text-display-4-semibold tabular-nums',
                summary.overdueTasks > 0 ? 'text-status-rose-text' : 'text-text-primary'
              )}
            />
          </div>
          <p className="mt-2 text-caption-1-regular text-text-secondary tabular-nums">
            {orbitmail.overdueUsersCount.toLocaleString()} users with overdue commitments
          </p>
        </div>

        {/* 3. Completed Tasks */}
        <div className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
          <div className="flex items-center justify-between gap-2">
            <span className="text-caption-1-medium text-text-secondary">Completed Tasks</span>
            <div className="flex items-center gap-2">
              <Chip color="lime" variant="caption" className="tabular-nums">
                {summary.completionRatePct}% rate · {summary.completedTodayTasks} today
              </Chip>
            </div>
          </div>
          <div className="mt-3 flex items-baseline gap-2.5">
            <FlipCounter
              value={summary.completedTasks.toLocaleString()}
              className="text-display-4-semibold text-text-primary tabular-nums"
            />
            <CheckCircle2 className="size-4 text-state-success-text" />
          </div>
          <p className="mt-2 text-caption-1-regular text-text-secondary tabular-nums">
            {summary.completedTodayTasks.toLocaleString()} closed today across workspace
          </p>
        </div>

        {/* 4. Today & Next 7 Days */}
        <div className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
          <div className="flex items-center justify-between gap-2">
            <span className="text-caption-1-medium text-text-secondary">Today &amp; Next 7 Days</span>
            <div className="flex size-8 items-center justify-center rounded-lg bg-background-secondary-default text-accent-500">
              <CalendarClock className="size-4" />
            </div>
          </div>
          <div className="mt-3 flex items-baseline gap-2.5">
            <FlipCounter
              value={summary.dueTodayTasks.toLocaleString()}
              className="text-display-4-semibold text-text-primary tabular-nums"
            />
            <span className="text-caption-1-medium text-text-tertiary">due today</span>
          </div>
          <p className="mt-2 text-caption-1-regular text-text-secondary tabular-nums">
            {summary.dueTomorrowTasks.toLocaleString()} tomorrow · {summary.dueNext7DaysTasks.toLocaleString()} in 7 days
          </p>
        </div>

        {/* 5. Inbox Backlog */}
        <div className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
          <div className="flex items-center justify-between gap-2">
            <span className="text-caption-1-medium text-text-secondary">Inbox Backlog</span>
            <div className="flex size-8 items-center justify-center rounded-lg bg-background-secondary-default text-text-secondary">
              <Inbox className="size-4" />
            </div>
          </div>
          <div className="mt-3 flex items-baseline gap-2.5">
            <FlipCounter
              value={summary.inboxBacklog.toLocaleString()}
              className="text-display-4-semibold text-text-primary tabular-nums"
            />
            <span className="text-caption-1-medium text-text-tertiary">untriaged</span>
          </div>
          <p className="mt-2 text-caption-1-regular text-text-secondary tabular-nums">
            {summary.totalLists.toLocaleString()} lists · {summary.totalSections.toLocaleString()} sections
          </p>
        </div>

        {/* 6. OrbitMail Queue */}
        <div className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
          <div className="flex items-center justify-between gap-2">
            <span className="text-caption-1-medium text-text-secondary">OrbitMail Queue</span>
            <div className="flex items-center gap-2">
              <Chip color={orbitmail.configured ? 'blue' : 'neutral'} variant="caption">
                {orbitmail.provider}
              </Chip>
              <div className="flex size-8 items-center justify-center rounded-lg bg-background-secondary-default text-accent-500">
                <Mail className="size-4" />
              </div>
            </div>
          </div>
          <div className="mt-3 flex items-baseline gap-2.5">
            <FlipCounter
              value={orbitmail.alertTasksCount.toLocaleString()}
              className="text-display-4-semibold text-text-primary tabular-nums"
            />
            <span className="text-caption-1-medium text-text-tertiary">flagged alerts</span>
          </div>
          <p className="mt-2 text-caption-1-regular text-text-secondary tabular-nums">
            {orbitmail.totalDispatches.toLocaleString()} dispatches sent
          </p>
        </div>
      </section>

      {/* ── Middle Analytics Grid ── */}
      <section className="grid grid-cols-1 gap-4 lg:grid-cols-3">
        {/* Left (2/3): Task Status Funnel */}
        <div className="flex flex-col rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card lg:col-span-2">
          <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
            <div>
              <h2 className="text-headline-semibold text-text-primary">Task Status Funnel</h2>
              <p className="text-caption-1-regular text-text-secondary">
                Global task distribution across active and archival lifecycle states
              </p>
            </div>
            <Chip color="neutral" variant="caption" className="tabular-nums">
              {summary.totalTasks.toLocaleString()} total records
            </Chip>
          </div>

          <div className="h-68 w-full min-w-0">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={funnelData} margin={{ top: 8, right: 12, left: -12, bottom: 4 }}>
                <CartesianGrid
                  stroke="var(--color-separator-border)"
                  strokeDasharray="3 3"
                  vertical={false}
                />
                <XAxis
                  dataKey="stage"
                  axisLine={false}
                  tickLine={false}
                  tick={{ fill: 'var(--color-text-secondary)', fontSize: 12 }}
                />
                <YAxis
                  axisLine={false}
                  tickLine={false}
                  allowDecimals={false}
                  tick={{ fill: 'var(--color-text-tertiary)', fontSize: 11 }}
                />
                <Tooltip
                  cursor={{ fill: 'var(--color-background-secondary-default)', opacity: 0.6 }}
                  content={<FunnelTooltip />}
                />
                <Bar dataKey="count" radius={[8, 8, 0, 0]} maxBarSize={56}>
                  {funnelData.map((entry) => (
                    <Cell
                      key={entry.stage}
                      fill={
                        entry.accent
                          ? 'var(--color-accent-500)'
                          : 'var(--color-chart-neutral)'
                      }
                    />
                  ))}
                </Bar>
              </BarChart>
            </ResponsiveContainer>
          </div>
        </div>

        {/* Right (1/3): Eisenhower Quadrant Load & Architecture */}
        <div className="flex flex-col justify-between gap-5 rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
          <div>
            <div className="mb-4 flex items-center justify-between gap-2">
              <div>
                <h2 className="text-headline-semibold text-text-primary">Eisenhower Load</h2>
                <p className="text-caption-1-regular text-text-secondary">
                  Priority distribution across pending tasks
                </p>
              </div>
              <span className="text-caption-1-semibold text-text-tertiary tabular-nums">
                {eisenhowerTotal.toLocaleString()} active
              </span>
            </div>

            <div className="space-y-3.5">
              {[
                { label: 'Q1 Urgent', count: eisenhower.q1Urgent },
                { label: 'Q2 High', count: eisenhower.q2High },
                { label: 'Q3 Medium', count: eisenhower.q3Medium },
                { label: 'Q4 Low / None', count: eisenhower.q4LowNone }
              ].map((quadrant) => (
                <ProgressBar
                  key={quadrant.label}
                  label={quadrant.label}
                  value={quadrant.count}
                  maxValue={eisenhowerTotal > 0 ? eisenhowerTotal : 1}
                  valueLabel={`${quadrant.count.toLocaleString()}`}
                  showValueLabel
                  size="sm"
                />
              ))}
            </div>
          </div>

          <div className="space-y-4 border-t border-separator-border pt-4">
            <ProgressBar
              label={
                <span className="inline-flex items-center gap-1.5">
                  <CheckSquare className="size-3.5 text-accent-500" />
                  <span>Subtask Completion</span>
                </span>
              }
              value={summary.completedSubtasks}
              maxValue={summary.totalSubtasks > 0 ? summary.totalSubtasks : 1}
              valueLabel={`${summary.completedSubtasks.toLocaleString()} / ${summary.totalSubtasks.toLocaleString()} (${subtaskPct}%)`}
              showValueLabel
              size="sm"
            />

            <div className="grid grid-cols-3 gap-2">
              <div className="rounded-xl bg-background-secondary-default px-3 py-2">
                <div className="flex items-center gap-1 text-caption-2-medium text-text-tertiary">
                  <FolderKanban className="size-3" />
                  <span>Folders</span>
                </div>
                <div className="mt-0.5 text-body-semibold text-text-primary tabular-nums">
                  {summary.totalFolders.toLocaleString()}
                </div>
              </div>
              <div className="rounded-xl bg-background-secondary-default px-3 py-2">
                <div className="flex items-center gap-1 text-caption-2-medium text-text-tertiary">
                  <LayoutList className="size-3" />
                  <span>Lists</span>
                </div>
                <div className="mt-0.5 text-body-semibold text-text-primary tabular-nums">
                  {summary.totalLists.toLocaleString()}
                </div>
              </div>
              <div className="rounded-xl bg-background-secondary-default px-3 py-2">
                <div className="flex items-center gap-1 text-caption-2-medium text-text-tertiary">
                  <Layers className="size-3" />
                  <span>Sections</span>
                </div>
                <div className="mt-0.5 text-body-semibold text-text-primary tabular-nums">
                  {summary.totalSections.toLocaleString()}
                </div>
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* ── Per-User Planner Workload Table ── */}
      <section className="rounded-2xl border border-separator-border bg-background-primary-default shadow-card overflow-hidden">
        <div className="flex flex-col gap-3 border-b border-separator-border p-5 sm:flex-row sm:items-center sm:justify-between">
          <div>
            <div className="flex items-center gap-2">
              <h2 className="text-headline-semibold text-text-primary">Per-User Planner Workload</h2>
              <Chip color="neutral" variant="caption" className="tabular-nums">
                {filteredUsers.length}
              </Chip>
            </div>
            <p className="text-caption-1-regular text-text-secondary">
              Execution velocity, inbox backlog, and overdue posture by account
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-2.5">
            <div className="relative flex-1 sm:w-64 sm:flex-initial">
              <Search className="pointer-events-none absolute top-1/2 left-3 size-3.5 -translate-y-1/2 text-text-tertiary" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Filter users or plans..."
                aria-label="Filter user workload"
                className="h-9 w-full rounded-xl border border-border-button-default bg-background-secondary-default pr-3 pl-8 text-body-2-regular text-text-primary placeholder:text-text-placeholder focus:border-border-focus-ring focus:outline-none"
              />
            </div>

            <div className="flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-secondary-default px-2.5 h-9">
              <ArrowUpDown className="size-3.5 text-text-tertiary" />
              <select
                aria-label="Sort workload by"
                value={sortBy}
                onChange={(e) => setSortBy(e.target.value as SortKey)}
                className="bg-transparent text-body-2-medium text-text-primary focus:outline-none cursor-pointer"
              >
                <option value="overdue" className="bg-background-primary-default text-text-primary">
                  Sort: Overdue
                </option>
                <option value="pending" className="bg-background-primary-default text-text-primary">
                  Sort: Pending
                </option>
                <option value="total" className="bg-background-primary-default text-text-primary">
                  Sort: Total
                </option>
                <option value="completion" className="bg-background-primary-default text-text-primary">
                  Sort: Completion %
                </option>
              </select>
            </div>
          </div>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full border-collapse text-left">
            <thead>
              <tr className="border-b border-separator-border bg-background-secondary-default/60 text-caption-1-semibold text-text-secondary">
                <th className="px-5 py-3">User</th>
                <th className="px-4 py-3">Plan</th>
                <th className="px-4 py-3 text-right">Pending</th>
                <th className="px-4 py-3 text-right">Overdue</th>
                <th className="px-4 py-3 text-right">Inbox</th>
                <th className="px-4 py-3 text-right">Completed</th>
                <th className="px-5 py-3 w-48">Completion Rate</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-separator-border">
              {filteredUsers.length === 0 ? (
                <tr>
                  <td colSpan={7} className="px-5 py-10 text-center text-body-regular text-text-secondary">
                    No user workload records match your filter.
                  </td>
                </tr>
              ) : (
                filteredUsers.map((row) => (
                  <tr
                    key={row.userId}
                    className="transition-colors hover:bg-background-secondary-default/50"
                  >
                    <td className="px-5 py-3.5">
                      <div className="text-body-medium text-text-primary truncate max-w-56">
                        {row.name || 'Unnamed User'}
                      </div>
                      <div className="text-caption-1-regular text-text-secondary truncate max-w-56">
                        {row.email}
                      </div>
                    </td>
                    <td className="px-4 py-3.5">
                      <Chip
                        color={PLAN_CHIP_COLOR[row.plan.toLowerCase()] || 'neutral'}
                        variant="caption"
                        className="capitalize"
                      >
                        {row.plan || 'free'}
                      </Chip>
                    </td>
                    <td className="px-4 py-3.5 text-right text-body-medium text-text-primary tabular-nums">
                      {row.pendingTasks.toLocaleString()}
                    </td>
                    <td className="px-4 py-3.5 text-right tabular-nums">
                      {row.overdueTasks > 0 ? (
                        <Chip color="rose" variant="caption" className="tabular-nums">
                          {row.overdueTasks.toLocaleString()}
                        </Chip>
                      ) : (
                        <span className="text-body-regular text-text-tertiary tabular-nums">0</span>
                      )}
                    </td>
                    <td className="px-4 py-3.5 text-right text-body-regular text-text-secondary tabular-nums">
                      {row.inboxCount.toLocaleString()}
                    </td>
                    <td className="px-4 py-3.5 text-right text-body-regular text-text-secondary tabular-nums">
                      {row.completedTasks.toLocaleString()}
                    </td>
                    <td className="px-5 py-3.5">
                      <div className="flex items-center gap-2.5">
                        <ProgressBar
                          aria-label={`${row.name} completion rate`}
                          value={row.completionRatePct}
                          maxValue={100}
                          size="sm"
                          className="flex-1"
                        />
                        <span className="w-10 text-right text-caption-1-semibold text-text-primary tabular-nums">
                          {row.completionRatePct}%
                        </span>
                      </div>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </section>

      {/* ── Overdue & Urgent Radar ── */}
      <section className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
        <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
          <div>
            <div className="flex items-center gap-2">
              <h2 className="text-headline-semibold text-text-primary">Overdue &amp; Urgent Radar</h2>
              <Chip color={overdueRadar.length > 0 ? 'rose' : 'lime'} variant="caption" className="tabular-nums">
                {overdueRadar.length} flagged
              </Chip>
            </div>
            <p className="text-caption-1-regular text-text-secondary">
              Past-due and urgent tasks surfaced across active user accounts
            </p>
          </div>
        </div>

        {overdueRadar.length === 0 ? (
          <div className="rounded-xl border border-separator-border bg-background-secondary-default/50 px-4 py-8 text-center">
            <CheckCircle2 className="mx-auto size-6 text-state-success-text" />
            <p className="mt-2 text-body-medium text-text-primary">All caught up</p>
            <p className="text-caption-1-regular text-text-secondary">
              No overdue or urgent tasks currently require attention.
            </p>
          </div>
        ) : (
          <div className="divide-y divide-separator-border rounded-xl border border-separator-border">
            {overdueRadar.map((task) => (
              <div
                key={task.id}
                className="flex flex-col gap-3 px-4 py-3.5 transition-colors hover:bg-background-secondary-default/40 sm:flex-row sm:items-center sm:justify-between"
              >
                <div className="min-w-0 space-y-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="text-body-medium text-text-primary truncate">
                      {task.title}
                    </span>
                    <Chip color={getPriorityChipColor(task.priority)} variant="caption">
                      {formatPriorityLabel(task.priority)}
                    </Chip>
                    <Chip color="neutral" variant="caption" className="capitalize">
                      {task.status.replace(/_/g, ' ')}
                    </Chip>
                    {task.orbitmailNotify && (
                      <Chip color="blue" variant="caption" className="inline-flex items-center gap-1">
                        <Mail className="size-3" />
                        <span>OrbitMail</span>
                      </Chip>
                    )}
                  </div>
                  <div className="text-caption-1-regular text-text-secondary truncate">
                    {task.ownerName || 'User'} · {task.ownerEmail}
                  </div>
                </div>

                <div className="shrink-0 text-right">
                  <span className="inline-flex items-center rounded-lg bg-status-rose-background px-2.5 py-1 text-caption-1-semibold text-status-rose-text tabular-nums">
                    Due {task.dueDate}
                  </span>
                </div>
              </div>
            ))}
          </div>
        )}
      </section>
    </div>
  );
};
