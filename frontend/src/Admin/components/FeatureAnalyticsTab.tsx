import React, { useState } from 'react';
import { Activity, BarChart3, Clock, Layers, Users } from 'lucide-react';
import { Chip } from '@/components/base/badges/chip';
import {
  SegmentedControl,
  SegmentedControlItem
} from '@/components/base/segmented-control/segmented-control';
import { useAdminUsageAnalytics } from '../hooks/useAdmin';

export const FeatureAnalyticsTab: React.FC = () => {
  const [days, setDays] = useState<number>(30);
  const [userFilter, setUserFilter] = useState<string>('');
  const { data, isLoading } = useAdminUsageAnalytics(days, userFilter, true);

  if (isLoading) {
    return (
      <div className="space-y-4">
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
          {Array.from({ length: 3 }).map((_, idx) => (
            <div
              key={idx}
              className="h-24 animate-pulse rounded-2xl border border-separator-border bg-background-primary-default"
            />
          ))}
        </div>
        <div className="h-64 animate-pulse rounded-2xl border border-separator-border bg-background-primary-default" />
      </div>
    );
  }

  const summary = data?.summary ?? { totalEvents: 0, activeUsers: 0, uniqueFeatures: 0 };
  const dailyRows = data?.dailyUsagePerUser ?? [];
  const features = data?.featureBreakdown ?? [];
  const logs = data?.historicalLogs ?? [];
  const maxFeatureCount = Math.max(1, ...features.map((f) => f.count));

  return (
    <div className="space-y-6">
      {/* Filter Bar */}
      <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-separator-border bg-background-primary-default p-4 shadow-card">
        <div className="flex items-center gap-2">
          <Activity className="size-4 text-accent-500" />
          <span className="text-body-medium text-text-primary">
            Micro-Level Feature Telemetry
          </span>
          <Chip variant="caption" color="neutral">
            Last {days} days
          </Chip>
        </div>

        <div className="flex flex-wrap items-center gap-3">
          <input
            type="text"
            value={userFilter}
            onChange={(e) => setUserFilter(e.target.value)}
            placeholder="Filter by User ID..."
            className="h-9 rounded-xl border border-border-button-default bg-background-secondary-default px-3 text-body-2-regular text-text-primary placeholder:text-text-tertiary focus:outline-none"
          />
          <SegmentedControl
            aria-label="Analytics date range"
            selectedKeys={[String(days)]}
            onSelectionChange={(keys) => {
              const next = Number(Array.from(keys)[0]);
              if (Number.isFinite(next) && next > 0) setDays(next);
            }}
          >
            <SegmentedControlItem id="7">7d</SegmentedControlItem>
            <SegmentedControlItem id="30">30d</SegmentedControlItem>
            <SegmentedControlItem id="90">90d</SegmentedControlItem>
          </SegmentedControl>
        </div>
      </div>

      {/* KPI Row */}
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <div className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
          <div className="flex items-center justify-between text-text-tertiary">
            <span className="text-caption-1-medium">Total Feature Events</span>
            <BarChart3 className="size-4 text-accent-500" />
          </div>
          <p className="mt-2 text-title-1-semibold text-text-primary tabular-nums">
            {summary.totalEvents.toLocaleString()}
          </p>
        </div>

        <div className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
          <div className="flex items-center justify-between text-text-tertiary">
            <span className="text-caption-1-medium">Active Users</span>
            <Users className="size-4 text-emerald-500" />
          </div>
          <p className="mt-2 text-title-1-semibold text-text-primary tabular-nums">
            {summary.activeUsers.toLocaleString()}
          </p>
        </div>

        <div className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
          <div className="flex items-center justify-between text-text-tertiary">
            <span className="text-caption-1-medium">Unique Micro-Features</span>
            <Layers className="size-4 text-violet-500" />
          </div>
          <p className="mt-2 text-title-1-semibold text-text-primary tabular-nums">
            {summary.uniqueFeatures.toLocaleString()}
          </p>
        </div>
      </div>

      {/* Top Micro-Features + Daily Usage Per User */}
      <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
        <section className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
          <h2 className="text-title-3-semibold text-text-primary">Top Micro-Features</h2>
          <p className="mt-0.5 text-body-2-regular text-text-secondary">
            Event frequency grouped by `featureKey`
          </p>

          {features.length === 0 ? (
            <p className="mt-6 text-body-2-regular text-text-tertiary">
              No feature usage events recorded in this range yet.
            </p>
          ) : (
            <div className="mt-4 space-y-3">
              {features.slice(0, 15).map((feat) => {
                const widthPct = Math.max(4, Math.round((feat.count / maxFeatureCount) * 100));
                return (
                  <div key={feat.featureKey} className="space-y-1">
                    <div className="flex items-center justify-between gap-2 text-body-2-medium">
                      <span className="truncate font-mono text-xs text-text-primary">
                        {feat.featureKey}
                      </span>
                      <div className="flex shrink-0 items-center gap-2">
                        <Chip variant="caption" color="neutral">
                          {feat.category}
                        </Chip>
                        <span className="tabular-nums text-text-secondary">
                          {feat.count} ({feat.uniqueUsers}u)
                        </span>
                      </div>
                    </div>
                    <div className="h-1.5 w-full overflow-hidden rounded-full bg-background-secondary-default">
                      <div
                        className="h-full rounded-full bg-accent-500 transition-all"
                        style={{ width: `${widthPct}%` }}
                      />
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </section>

        <section className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
          <h2 className="text-title-3-semibold text-text-primary">Daily Usage per User</h2>
          <p className="mt-0.5 text-body-2-regular text-text-secondary">
            Overall features used per day per account
          </p>

          {dailyRows.length === 0 ? (
            <p className="mt-6 text-body-2-regular text-text-tertiary">
              No daily usage summaries available yet.
            </p>
          ) : (
            <div className="mt-4 max-h-80 overflow-y-auto">
              <table className="w-full text-left text-body-2-regular">
                <thead className="sticky top-0 bg-background-primary-default text-caption-1-medium text-text-tertiary">
                  <tr className="border-b border-separator-border">
                    <th className="py-2 pr-3">Date</th>
                    <th className="py-2 pr-3">User</th>
                    <th className="py-2 pr-3 text-right">Events</th>
                    <th className="py-2 text-right">Features</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-separator-border">
                  {dailyRows.slice(0, 50).map((row) => (
                    <tr key={`${row.eventDate}-${row.userId}`}>
                      <td className="py-2 pr-3 font-mono text-xs text-text-secondary">
                        {row.eventDate}
                      </td>
                      <td className="py-2 pr-3">
                        <div className="truncate font-medium text-text-primary">{row.userName}</div>
                        <div className="truncate text-[11px] text-text-tertiary">
                          {row.userEmail || row.userId}
                        </div>
                      </td>
                      <td className="py-2 pr-3 text-right tabular-nums text-text-primary">
                        {row.totalEvents}
                      </td>
                      <td className="py-2 text-right tabular-nums text-text-secondary">
                        {row.uniqueFeatures}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>
      </div>

      {/* Historical Logs Table */}
      <section className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
        <div className="flex items-center gap-2">
          <Clock className="size-4 text-text-tertiary" />
          <h2 className="text-title-3-semibold text-text-primary">Historical Daily Logs</h2>
        </div>

        {logs.length === 0 ? (
          <p className="mt-4 text-body-2-regular text-text-tertiary">No log entries found.</p>
        ) : (
          <div className="mt-4 max-h-96 overflow-x-auto overflow-y-auto">
            <table className="w-full text-left text-body-2-regular">
              <thead className="sticky top-0 bg-background-primary-default text-caption-1-medium text-text-tertiary">
                <tr className="border-b border-separator-border">
                  <th className="py-2 pr-3">Date</th>
                  <th className="py-2 pr-3">User</th>
                  <th className="py-2 pr-3">Feature Key</th>
                  <th className="py-2 pr-3">Category</th>
                  <th className="py-2 pr-3">Platform</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-separator-border">
                {logs.map((entry) => (
                  <tr key={entry.id}>
                    <td className="whitespace-nowrap py-2 pr-3 font-mono text-xs text-text-secondary">
                      {entry.eventDate}
                    </td>
                    <td className="py-2 pr-3 text-text-primary">
                      {entry.userName}
                      {entry.userEmail && (
                        <span className="ml-1.5 text-[11px] text-text-tertiary">
                          ({entry.userEmail})
                        </span>
                      )}
                    </td>
                    <td className="py-2 pr-3 font-mono text-xs text-text-primary">
                      {entry.featureKey}
                    </td>
                    <td className="py-2 pr-3">
                      <Chip variant="caption" color="neutral">
                        {entry.category}
                      </Chip>
                    </td>
                    <td className="py-2 pr-3 text-xs uppercase text-text-secondary">
                      {entry.platform}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  );
};
