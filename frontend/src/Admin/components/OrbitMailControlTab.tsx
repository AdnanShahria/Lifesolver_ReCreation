import React, { useState } from 'react';
import {
  Mail,
  Send,
  Eye,
  CheckCircle2,
  AlertCircle,
  Clock,
  Users,
  BellRing,
  Loader2
} from 'lucide-react';
import { Chip } from '@/components/base/badges/chip';
import { toast } from '@/components/base/toast/toast';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { cx } from '@/utils/cx';
import {
  useBroadcastOverdueOrbitMail,
  type AdminOrbitMailBroadcastResult,
  type AdminPlannerOverview
} from '../hooks/useAdmin';

interface OrbitMailControlTabProps {
  overview?: AdminPlannerOverview;
  isLoading?: boolean;
}

function formatDateTime(value: string | null): string {
  if (!value) return 'No dispatches recorded';
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return value;
  return date.toLocaleString('en-US', {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
    hour: 'numeric',
    minute: '2-digit'
  });
}

export const OrbitMailControlTab: React.FC<OrbitMailControlTabProps> = ({
  overview,
  isLoading
}) => {
  const broadcastMutation = useBroadcastOverdueOrbitMail();
  const [lastResult, setLastResult] = useState<AdminOrbitMailBroadcastResult | null>(null);

  const handleDryRun = () => {
    broadcastMutation.mutate(
      { dryRun: true },
      {
        onSuccess: (res) => {
          setLastResult(res);
          const count = res.recipientCount ?? res.recipients?.length ?? 0;
          toast.info(`Dry run complete: ${count} recipient${count === 1 ? '' : 's'} queued`);
        },
        onError: (err) => {
          toast.error(err instanceof Error ? err.message : 'Failed to preview OrbitMail recipients');
        }
      }
    );
  };

  const handleDispatch = () => {
    broadcastMutation.mutate(
      { dryRun: false },
      {
        onSuccess: (res) => {
          setLastResult(res);
          const sent = res.sentCount ?? res.results?.length ?? 0;
          toast.success(
            `Dispatched ${sent} overdue digest${sent === 1 ? '' : 's'} via OrbitMail`
          );
        },
        onError: (err) => {
          toast.error(err instanceof Error ? err.message : 'Failed to dispatch OrbitMail digests');
        }
      }
    );
  };

  if (isLoading || !overview) {
    return (
      <div className="space-y-6">
        <div className="h-44 animate-pulse motion-reduce:animate-none rounded-2xl border border-separator-border bg-background-primary-default" />
        <div className="h-64 animate-pulse motion-reduce:animate-none rounded-2xl border border-separator-border bg-background-primary-default" />
      </div>
    );
  }

  const { orbitmail } = overview;

  return (
    <div className="space-y-6">
      {/* ── OrbitMail Provider Status Card ── */}
      <section className="rounded-2xl border border-separator-border bg-background-primary-default p-6 shadow-card">
        <div className="flex flex-col gap-4 sm:flex-row sm:items-start sm:justify-between">
          <div className="flex items-start gap-3.5">
            <div className="flex size-11 shrink-0 items-center justify-center rounded-xl bg-background-secondary-default text-accent-500 border border-separator-border">
              <Mail className="size-5" />
            </div>
            <div>
              <div className="flex flex-wrap items-center gap-2">
                <h2 className="text-title-3-semibold text-text-primary">OrbitMail Transport</h2>
                <Chip color={orbitmail.configured ? 'lime' : 'yellow'} variant="caption">
                  {orbitmail.configured ? 'Configured' : 'Fallback Active'}
                </Chip>
                <Chip color="blue" variant="caption" className="uppercase">
                  {orbitmail.provider}
                </Chip>
              </div>
              <p className="mt-1 text-body-2-regular text-text-secondary">
                Automated reminder &amp; overdue digest relay routed through EmailRouter
              </p>
            </div>
          </div>

          <div className="flex items-center gap-2 text-caption-1-medium text-text-secondary tabular-nums">
            <Clock className="size-3.5 text-text-tertiary" />
            <span>Last dispatch: {formatDateTime(orbitmail.lastDispatchAt)}</span>
          </div>
        </div>

        <div className="mt-6 grid grid-cols-1 gap-4 sm:grid-cols-3">
          <div className="rounded-xl border border-separator-border bg-background-secondary-default/60 p-4">
            <div className="flex items-center justify-between text-caption-1-medium text-text-secondary">
              <span>Flagged Alert Tasks</span>
              <BellRing className="size-4 text-accent-500" />
            </div>
            <div className="mt-2">
              <FlipCounter
                value={orbitmail.alertTasksCount.toLocaleString()}
                className="text-title-1-semibold text-text-primary tabular-nums"
              />
            </div>
            <p className="mt-1 text-caption-1-regular text-text-tertiary">
              Tasks opted into OrbitMail notifications
            </p>
          </div>

          <div className="rounded-xl border border-separator-border bg-background-secondary-default/60 p-4">
            <div className="flex items-center justify-between text-caption-1-medium text-text-secondary">
              <span>Overdue Users</span>
              <Users className="size-4 text-text-secondary" />
            </div>
            <div className="mt-2">
              <FlipCounter
                value={orbitmail.overdueUsersCount.toLocaleString()}
                className="text-title-1-semibold text-text-primary tabular-nums"
              />
            </div>
            <p className="mt-1 text-caption-1-regular text-text-tertiary">
              Accounts eligible for overdue digest
            </p>
          </div>

          <div className="rounded-xl border border-separator-border bg-background-secondary-default/60 p-4">
            <div className="flex items-center justify-between text-caption-1-medium text-text-secondary">
              <span>Total Dispatches</span>
              <Send className="size-4 text-state-success-text" />
            </div>
            <div className="mt-2">
              <FlipCounter
                value={orbitmail.totalDispatches.toLocaleString()}
                className="text-title-1-semibold text-text-primary tabular-nums"
              />
            </div>
            <p className="mt-1 text-caption-1-regular text-text-tertiary">
              Cumulative emails sent via KV telemetry
            </p>
          </div>
        </div>
      </section>

      {/* ── Overdue Digest Broadcast Control ── */}
      <section className="rounded-2xl border border-separator-border bg-background-primary-default p-6 shadow-card">
        <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
          <div className="max-w-2xl">
            <h3 className="text-headline-semibold text-text-primary">
              Overdue Digest Broadcast Control
            </h3>
            <p className="mt-1 text-body-2-regular text-text-secondary">
              Run a non-destructive dry run first to verify which accounts have overdue tasks, then
              dispatch HTML-escaped summary digests directly via OrbitMail.
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-3">
            <button
              type="button"
              disabled={broadcastMutation.isPending}
              onClick={handleDryRun}
              className={cx(
                'inline-flex h-10 cursor-pointer items-center justify-center gap-2 rounded-xl border border-border-button-default bg-background-secondary-default px-4 text-body-medium text-text-primary transition-colors',
                'hover:bg-background-primary-hover hover:border-border-button-hover disabled:cursor-not-allowed disabled:opacity-50'
              )}
            >
              {broadcastMutation.isPending && broadcastMutation.variables?.dryRun ? (
                <Loader2 className="size-4 animate-spin" />
              ) : (
                <Eye className="size-4 text-text-secondary" />
              )}
              <span>Preview Recipients (Dry Run)</span>
            </button>

            <button
              type="button"
              disabled={broadcastMutation.isPending}
              onClick={handleDispatch}
              className={cx(
                'inline-flex h-10 cursor-pointer items-center justify-center gap-2 rounded-xl bg-accent-600 px-4 text-body-medium text-text-white shadow-xs transition-colors',
                'hover:bg-accent-700 disabled:cursor-not-allowed disabled:opacity-50'
              )}
            >
              {broadcastMutation.isPending && !broadcastMutation.variables?.dryRun ? (
                <Loader2 className="size-4 animate-spin" />
              ) : (
                <Send className="size-4" />
              )}
              <span>Dispatch Overdue Digests via OrbitMail</span>
            </button>
          </div>
        </div>

        {/* ── Result Readout Area ── */}
        {lastResult && (
          <div className="mt-6 border-t border-separator-border pt-5">
            {lastResult.dryRun ? (
              <div className="space-y-4">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div className="flex items-center gap-2">
                    <Chip color="blue" variant="caption">
                      Dry Run Preview
                    </Chip>
                    <span className="text-body-medium text-text-primary tabular-nums">
                      {(lastResult.recipientCount ?? lastResult.recipients?.length ?? 0).toLocaleString()} recipients ·{' '}
                      {lastResult.totalOverdueTasks.toLocaleString()} overdue tasks
                    </span>
                  </div>
                </div>

                {!lastResult.recipients || lastResult.recipients.length === 0 ? (
                  <div className="rounded-xl border border-separator-border bg-background-secondary-default/50 px-4 py-6 text-center text-body-2-regular text-text-secondary">
                    No users currently have overdue tasks requiring a digest.
                  </div>
                ) : (
                  <div className="divide-y divide-separator-border rounded-xl border border-separator-border">
                    {lastResult.recipients.map((recipient) => (
                      <div
                        key={recipient.userId}
                        className="flex flex-col gap-2.5 p-4 sm:flex-row sm:items-start sm:justify-between"
                      >
                        <div className="min-w-0 space-y-1.5">
                          <div className="flex flex-wrap items-center gap-2">
                            <span className="text-body-medium text-text-primary">
                              {recipient.name || 'Unnamed User'}
                            </span>
                            <span className="text-caption-1-regular text-text-secondary">
                              {recipient.email}
                            </span>
                          </div>
                          {recipient.sampleTitles.length > 0 && (
                            <div className="flex flex-wrap gap-1.5">
                              {recipient.sampleTitles.map((title, idx) => (
                                <span
                                  key={idx}
                                  className="rounded-md border border-separator-border bg-background-secondary-default px-2 py-0.5 text-caption-1-regular text-text-secondary"
                                >
                                  {title}
                                </span>
                              ))}
                            </div>
                          )}
                        </div>
                        <Chip color="rose" variant="caption" className="shrink-0 tabular-nums">
                          {recipient.overdueCount.toLocaleString()} overdue
                        </Chip>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            ) : (
              <div className="space-y-4">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div className="flex items-center gap-2">
                    <Chip color="lime" variant="caption">
                      Live Dispatch Complete
                    </Chip>
                    <span className="text-body-medium text-text-primary tabular-nums">
                      {(lastResult.sentCount ?? lastResult.results?.length ?? 0).toLocaleString()} sent ·{' '}
                      {lastResult.totalOverdueTasks.toLocaleString()} overdue tasks covered
                    </span>
                  </div>
                </div>

                {!lastResult.results || lastResult.results.length === 0 ? (
                  <div className="rounded-xl border border-separator-border bg-background-secondary-default/50 px-4 py-6 text-center text-body-2-regular text-text-secondary">
                    No overdue digests were sent because zero recipients matched.
                  </div>
                ) : (
                  <div className="overflow-x-auto rounded-xl border border-separator-border">
                    <table className="w-full border-collapse text-left">
                      <thead>
                        <tr className="border-b border-separator-border bg-background-secondary-default/60 text-caption-1-semibold text-text-secondary">
                          <th className="px-4 py-2.5">Recipient</th>
                          <th className="px-4 py-2.5 text-right">Overdue</th>
                          <th className="px-4 py-2.5">Provider</th>
                          <th className="px-4 py-2.5">Status</th>
                          <th className="px-4 py-2.5">Message ID</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-separator-border">
                        {lastResult.results.map((item) => {
                          const ok =
                            item.dispatch.status === 'sent' ||
                            item.dispatch.status === 'ok' ||
                            item.dispatch.status === 'queued' ||
                            item.dispatch.status === 'logged';
                          return (
                            <tr key={item.userId} className="hover:bg-background-secondary-default/40">
                              <td className="px-4 py-3 text-body-2-medium text-text-primary">
                                {item.email}
                              </td>
                              <td className="px-4 py-3 text-right text-body-2-regular text-text-secondary tabular-nums">
                                {item.overdueCount.toLocaleString()}
                              </td>
                              <td className="px-4 py-3">
                                <Chip color="blue" variant="caption" className="uppercase">
                                  {item.dispatch.provider}
                                </Chip>
                              </td>
                              <td className="px-4 py-3">
                                <Chip
                                  color={ok ? 'lime' : 'rose'}
                                  variant="caption"
                                  className="inline-flex items-center gap-1 capitalize"
                                >
                                  {ok ? (
                                    <CheckCircle2 className="size-3" />
                                  ) : (
                                    <AlertCircle className="size-3" />
                                  )}
                                  <span>{item.dispatch.status}</span>
                                </Chip>
                              </td>
                              <td className="px-4 py-3 font-mono text-caption-1-regular text-text-secondary">
                                {item.dispatch.messageId || '—'}
                              </td>
                            </tr>
                          );
                        })}
                      </tbody>
                    </table>
                  </div>
                )}
              </div>
            )}
          </div>
        )}
      </section>
    </div>
  );
};
