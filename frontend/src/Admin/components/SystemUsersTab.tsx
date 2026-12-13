import React, { useEffect, useState } from 'react';
import {
  Database,
  Activity,
  ShieldCheck,
  Search,
  Zap,
  Wallet,
  Users,
  CheckCircle2,
  Clock,
  Loader2
} from 'lucide-react';
import { Chip, type ChipColor } from '@/components/base/badges/chip';
import { toast } from '@/components/base/toast/toast';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { cx } from '@/utils/cx';
import {
  useAdminFinancials,
  useAdminMetrics,
  useAdminPing,
  useAdminUsers
} from '../hooks/useAdmin';

const PLAN_CHIP_COLOR: Record<string, ChipColor> = {
  elite: 'purple',
  pro: 'blue',
  free: 'neutral'
};

function getServiceStatusColor(status?: string): ChipColor {
  const s = (status || '').toLowerCase();
  if (s.includes('ok') || s.includes('online') || s.includes('active') || s.includes('connected') || s.includes('ready')) {
    return 'lime';
  }
  if (s.includes('degraded') || s.includes('fallback') || s.includes('warn')) {
    return 'yellow';
  }
  if (s.includes('down') || s.includes('error') || s.includes('offline')) {
    return 'rose';
  }
  return 'neutral';
}

function formatCurrency(amount: number): string {
  return new Intl.NumberFormat('en-US', {
    style: 'currency',
    currency: 'USD',
    maximumFractionDigits: 2
  }).format(amount);
}

function formatDate(value: string | null): string {
  if (!value) return '—';
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return value;
  return date.toLocaleDateString('en-US', {
    month: 'short',
    day: 'numeric',
    year: 'numeric'
  });
}

export const SystemUsersTab: React.FC = () => {
  const [searchInput, setSearchInput] = useState('');
  const [debouncedSearch, setDebouncedSearch] = useState('');
  const [lastPing, setLastPing] = useState<{
    roundTripMs: number;
    timestamp: string;
    cloudflareEdge: boolean;
  } | null>(null);

  useEffect(() => {
    const timer = window.setTimeout(() => {
      setDebouncedSearch(searchInput);
    }, 250);
    return () => window.clearTimeout(timer);
  }, [searchInput]);

  const { data: metrics, isLoading: metricsLoading } = useAdminMetrics(true);
  const { data: financials, isLoading: financialsLoading } = useAdminFinancials(true);
  const { data: usersData, isLoading: usersLoading } = useAdminUsers(debouncedSearch, true);
  const pingMutation = useAdminPing();

  const handleRunPing = () => {
    pingMutation.mutate(undefined, {
      onSuccess: (res) => {
        setLastPing({
          roundTripMs: res.roundTripMs,
          timestamp: res.timestamp,
          cloudflareEdge: res.cloudflareEdge
        });
        toast.success(`Live D1 edge ping: ${res.roundTripMs}ms`);
      },
      onError: (err) => {
        toast.error(err instanceof Error ? err.message : 'D1 ping failed');
      }
    });
  };

  return (
    <div className="space-y-6">
      {/* ── Top Row: System Health & D1 Probe + Financial Ledger Integrity ── */}
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
        {/* System Health & D1 Probe Card */}
        <section className="flex flex-col justify-between rounded-2xl border border-separator-border bg-background-primary-default p-6 shadow-card">
          <div>
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div className="flex items-start gap-3">
                <div className="flex size-10 shrink-0 items-center justify-center rounded-xl border border-separator-border bg-background-secondary-default text-accent-500">
                  <Activity className="size-5" />
                </div>
                <div>
                  <div className="flex items-center gap-2">
                    <h2 className="text-headline-semibold text-text-primary">
                      System Health &amp; D1 Probe
                    </h2>
                    {metrics && (
                      <Chip
                        color={getServiceStatusColor(metrics.system.status)}
                        variant="caption"
                        className="capitalize"
                      >
                        {metrics.system.status}
                      </Chip>
                    )}
                  </div>
                  <p className="text-caption-1-regular text-text-secondary">
                    {metrics
                      ? `${metrics.system.edgeRuntime} · v${metrics.system.version} (${metrics.system.environment})`
                      : 'Inspecting edge worker runtime and bindings...'}
                  </p>
                </div>
              </div>

              <button
                type="button"
                disabled={pingMutation.isPending}
                onClick={handleRunPing}
                className={cx(
                  'inline-flex h-9 cursor-pointer items-center gap-1.5 rounded-xl bg-accent-600 px-3.5 text-body-2-medium text-text-white shadow-xs transition-colors',
                  'hover:bg-accent-700 disabled:cursor-not-allowed disabled:opacity-50'
                )}
              >
                {pingMutation.isPending ? (
                  <Loader2 className="size-3.5 animate-spin" />
                ) : (
                  <Zap className="size-3.5" />
                )}
                <span>Run Live D1 Ping</span>
              </button>
            </div>

            {metricsLoading || !metrics ? (
              <div className="mt-5 grid grid-cols-2 gap-3">
                <div className="h-20 animate-pulse motion-reduce:animate-none rounded-xl bg-background-secondary-default" />
                <div className="h-20 animate-pulse motion-reduce:animate-none rounded-xl bg-background-secondary-default" />
              </div>
            ) : (
              <>
                <div className="mt-5 grid grid-cols-2 gap-3 sm:grid-cols-4">
                  <div className="rounded-xl border border-separator-border bg-background-secondary-default/60 p-3">
                    <div className="text-caption-2-medium text-text-tertiary">DB Latency</div>
                    <div className="mt-1 flex items-baseline gap-1">
                      <FlipCounter
                        value={metrics.health.dbLatencyMs}
                        className="text-title-3-semibold text-text-primary tabular-nums"
                      />
                      <span className="text-caption-1-regular text-text-secondary">ms</span>
                    </div>
                  </div>
                  <div className="rounded-xl border border-separator-border bg-background-secondary-default/60 p-3">
                    <div className="text-caption-2-medium text-text-tertiary">KV Cache</div>
                    <div className="mt-1.5">
                      <Chip color={getServiceStatusColor(metrics.health.kvStatus)} variant="caption">
                        {metrics.health.kvStatus}
                      </Chip>
                    </div>
                  </div>
                  <div className="rounded-xl border border-separator-border bg-background-secondary-default/60 p-3">
                    <div className="text-caption-2-medium text-text-tertiary">R2 Storage</div>
                    <div className="mt-1.5">
                      <Chip color={getServiceStatusColor(metrics.health.r2Status)} variant="caption">
                        {metrics.health.r2Status}
                      </Chip>
                    </div>
                  </div>
                  <div className="rounded-xl border border-separator-border bg-background-secondary-default/60 p-3">
                    <div className="text-caption-2-medium text-text-tertiary">Orbit AI</div>
                    <div className="mt-1.5">
                      <Chip color={getServiceStatusColor(metrics.health.aiStatus)} variant="caption">
                        {metrics.health.aiStatus}
                      </Chip>
                    </div>
                  </div>
                </div>

                <div className="mt-4 flex flex-wrap items-center justify-between gap-2 border-t border-separator-border pt-3 text-caption-1-regular text-text-secondary">
                  <span className="inline-flex items-center gap-1.5 tabular-nums">
                    <Database className="size-3.5 text-text-tertiary" />
                    {metrics.kpis.totalIndexedRows.toLocaleString()} indexed rows ·{' '}
                    {metrics.kpis.cacheHitRate} cache hit
                  </span>
                  <span className="inline-flex items-center gap-1.5 tabular-nums">
                    <Clock className="size-3.5 text-text-tertiary" />
                    Uptime: {metrics.system.uptimeFormatted}
                  </span>
                </div>
              </>
            )}
          </div>

          {lastPing && (
            <div className="mt-4 flex flex-wrap items-center justify-between gap-2 rounded-xl border border-separator-border bg-background-secondary-default px-3.5 py-2.5 text-caption-1-medium">
              <div className="flex items-center gap-2 text-text-primary">
                <CheckCircle2 className="size-4 text-state-success-text" />
                <span className="tabular-nums">
                  Live probe: {lastPing.roundTripMs}ms round-trip
                </span>
              </div>
              <div className="flex items-center gap-2 text-text-secondary tabular-nums">
                <Chip color={lastPing.cloudflareEdge ? 'blue' : 'neutral'} variant="caption">
                  {lastPing.cloudflareEdge ? 'Cloudflare Edge' : 'Local Runtime'}
                </Chip>
                <span>{new Date(lastPing.timestamp).toLocaleTimeString()}</span>
              </div>
            </div>
          )}
        </section>

        {/* Financial Ledger Integrity Summary */}
        <section className="flex flex-col justify-between rounded-2xl border border-separator-border bg-background-primary-default p-6 shadow-card">
          <div>
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div className="flex items-start gap-3">
                <div className="flex size-10 shrink-0 items-center justify-center rounded-xl border border-separator-border bg-background-secondary-default text-accent-500">
                  <Wallet className="size-5" />
                </div>
                <div>
                  <div className="flex items-center gap-2">
                    <h2 className="text-headline-semibold text-text-primary">
                      Financial Ledger Integrity
                    </h2>
                    {financials && (
                      <Chip
                        color={
                          financials.ledgerIntegrity.solvencyStatus === 'SOLVENT' ? 'lime' : 'rose'
                        }
                        variant="caption"
                      >
                        {financials.ledgerIntegrity.solvencyStatus}
                      </Chip>
                    )}
                  </div>
                  <p className="text-caption-1-regular text-text-secondary">
                    Global Finance OS solvency &amp; transaction ledger audit
                  </p>
                </div>
              </div>
            </div>

            {financialsLoading || !financials ? (
              <div className="mt-5 grid grid-cols-2 gap-3">
                <div className="h-20 animate-pulse motion-reduce:animate-none rounded-xl bg-background-secondary-default" />
                <div className="h-20 animate-pulse motion-reduce:animate-none rounded-xl bg-background-secondary-default" />
              </div>
            ) : (
              <>
                <div className="mt-5 grid grid-cols-2 gap-3">
                  <div className="rounded-xl border border-separator-border bg-background-secondary-default/60 p-3.5">
                    <div className="text-caption-1-medium text-text-secondary">Total Transactions</div>
                    <div className="mt-1">
                      <FlipCounter
                        value={financials.ledgerIntegrity.totalTransactionsCount.toLocaleString()}
                        className="text-title-2-semibold text-text-primary tabular-nums"
                      />
                    </div>
                  </div>

                  <div className="rounded-xl border border-separator-border bg-background-secondary-default/60 p-3.5">
                    <div className="text-caption-1-medium text-text-secondary">Net Solvency Balance</div>
                    <div className="mt-1 text-title-2-semibold text-text-primary tabular-nums">
                      {formatCurrency(financials.ledgerIntegrity.netSolvencyBalance)}
                    </div>
                  </div>

                  <div className="rounded-xl border border-separator-border bg-background-secondary-default/60 p-3.5">
                    <div className="text-caption-1-medium text-text-secondary">Total Inflow</div>
                    <div className="mt-1 text-headline-semibold text-state-success-text tabular-nums">
                      {formatCurrency(financials.ledgerIntegrity.totalInflow)}
                    </div>
                  </div>

                  <div className="rounded-xl border border-separator-border bg-background-secondary-default/60 p-3.5">
                    <div className="text-caption-1-medium text-text-secondary">Total Outflow</div>
                    <div className="mt-1 text-headline-semibold text-text-primary tabular-nums">
                      {formatCurrency(financials.ledgerIntegrity.totalOutflow)}
                    </div>
                  </div>
                </div>

                <div className="mt-4 flex flex-wrap items-center justify-between gap-2 border-t border-separator-border pt-3 text-caption-1-regular text-text-secondary">
                  <span className="inline-flex items-center gap-1.5">
                    <ShieldCheck className="size-3.5 text-state-success-text" />
                    Audit: {financials.ledgerIntegrity.zeroEntropyAudit}
                  </span>
                  <span className="tabular-nums">
                    Special Capital: {formatCurrency(financials.ledgerIntegrity.specialCapitalVolume)}
                  </span>
                </div>
              </>
            )}
          </div>
        </section>
      </div>

      {/* ── Users Roster Table ── */}
      <section className="rounded-2xl border border-separator-border bg-background-primary-default shadow-card overflow-hidden">
        <div className="flex flex-col gap-3 border-b border-separator-border p-5 sm:flex-row sm:items-center sm:justify-between">
          <div>
            <div className="flex items-center gap-2">
              <Users className="size-4 text-accent-500" />
              <h2 className="text-headline-semibold text-text-primary">Users Roster</h2>
              {usersData && (
                <Chip color="neutral" variant="caption" className="tabular-nums">
                  {usersData.totalCount.toLocaleString()} accounts
                </Chip>
              )}
            </div>
            <p className="text-caption-1-regular text-text-secondary">
              Registered LifeSolver OS accounts, verification state, and subscription tier
            </p>
          </div>

          <div className="relative w-full sm:w-72">
            <Search className="pointer-events-none absolute top-1/2 left-3 size-3.5 -translate-y-1/2 text-text-tertiary" />
            <input
              type="text"
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              placeholder="Search users by name or email..."
              aria-label="Search users roster"
              className="h-9 w-full rounded-xl border border-border-button-default bg-background-secondary-default pr-3 pl-8 text-body-2-regular text-text-primary placeholder:text-text-placeholder focus:border-border-focus-ring focus:outline-none"
            />
          </div>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full border-collapse text-left">
            <thead>
              <tr className="border-b border-separator-border bg-background-secondary-default/60 text-caption-1-semibold text-text-secondary">
                <th className="px-5 py-3">Name</th>
                <th className="px-4 py-3">Email</th>
                <th className="px-4 py-3">Verified</th>
                <th className="px-4 py-3">Plan</th>
                <th className="px-5 py-3 text-right">Joined</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-separator-border">
              {usersLoading ? (
                Array.from({ length: 4 }).map((_, idx) => (
                  <tr key={idx}>
                    <td colSpan={5} className="px-5 py-4">
                      <div className="h-5 w-full animate-pulse motion-reduce:animate-none rounded bg-background-secondary-default" />
                    </td>
                  </tr>
                ))
              ) : !usersData?.users || usersData.users.length === 0 ? (
                <tr>
                  <td colSpan={5} className="px-5 py-10 text-center text-body-regular text-text-secondary">
                    No users found matching your query.
                  </td>
                </tr>
              ) : (
                usersData.users.map((u) => {
                  const initials = (u.name || u.email || 'U').slice(0, 2).toUpperCase();
                  return (
                    <tr key={u.id} className="transition-colors hover:bg-background-secondary-default/50">
                      <td className="px-5 py-3.5">
                        <div className="flex items-center gap-3">
                          <div className="flex size-8 shrink-0 items-center justify-center overflow-hidden rounded-full bg-avatar-neutral-background text-caption-1-semibold text-text-primary">
                            {u.avatarUrl ? (
                              <img
                                src={u.avatarUrl}
                                alt={u.name}
                                referrerPolicy="no-referrer"
                                className="size-full object-cover"
                              />
                            ) : (
                              <span>{initials}</span>
                            )}
                          </div>
                          <span className="text-body-medium text-text-primary truncate max-w-52">
                            {u.name || 'Unnamed User'}
                          </span>
                        </div>
                      </td>
                      <td className="px-4 py-3.5 text-body-2-regular text-text-secondary">
                        {u.email}
                      </td>
                      <td className="px-4 py-3.5">
                        <Chip color={u.isVerified ? 'lime' : 'yellow'} variant="caption">
                          {u.isVerified ? 'Verified' : 'Pending'}
                        </Chip>
                      </td>
                      <td className="px-4 py-3.5">
                        <Chip
                          color={PLAN_CHIP_COLOR[u.plan.toLowerCase()] || 'neutral'}
                          variant="caption"
                          className="capitalize"
                        >
                          {u.plan || 'free'}
                        </Chip>
                      </td>
                      <td className="px-5 py-3.5 text-right text-body-2-regular text-text-secondary tabular-nums">
                        {formatDate(u.createdAt)}
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  );
};
