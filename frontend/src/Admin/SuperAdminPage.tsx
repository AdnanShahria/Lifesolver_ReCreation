import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { useIsFetching, useQueryClient } from '@tanstack/react-query';
import {
  ShieldCheck,
  ShieldAlert,
  RefreshCw,
  ArrowLeft,
  CalendarClock,
  Mail,
  Server,
  LayoutGrid,
  Activity
} from 'lucide-react';
import { Sidebar } from '../_core/Sidebar';
import { useTheme } from '../_core/ThemeContext';
import { useAuth } from '../_core/AuthContext';
import {
  SegmentedControl,
  SegmentedControlItem
} from '@/components/base/segmented-control/segmented-control';
import { Chip } from '@/components/base/badges/chip';
import { cx } from '@/utils/cx';
import { useAdminMe, useAdminPlannerOverview } from './hooks/useAdmin';
import { PlannerTelemetryTab } from './components/PlannerTelemetryTab';
import { OrbitMailControlTab } from './components/OrbitMailControlTab';
import { SystemUsersTab } from './components/SystemUsersTab';
import { FeatureAnalyticsTab } from './components/FeatureAnalyticsTab';

type AdminTab = 'planner' | 'orbitmail' | 'analytics' | 'system';

export const SuperAdminPage: React.FC = () => {
  const navigate = useNavigate();
  const queryClient = useQueryClient();
  const { theme, toggleTheme } = useTheme();
  const { user } = useAuth();
  const [activeTab, setActiveTab] = useState<AdminTab>('planner');

  const {
    data: adminMe,
    isLoading: meLoading,
    isError: meError,
    refetch: refetchAdminMe
  } = useAdminMe();

  const isAuthorized = Boolean(!meLoading && !meError && adminMe?.isAdmin);
  const { data: overview, isLoading: overviewLoading } = useAdminPlannerOverview(isAuthorized);
  const activeAdminFetches = useIsFetching({ queryKey: ['admin'] });

  const handleRefreshAll = () => {
    queryClient.invalidateQueries({ queryKey: ['admin'] });
  };

  return (
    <div className="min-h-screen flex bg-background-full text-text-primary">
      <Sidebar currentVertical="admin" theme={theme} onToggleTheme={toggleTheme} />

      <main className="flex-1 min-w-0 overflow-y-auto px-4 py-6 pb-24 sm:px-8 sm:py-8 md:pb-8">
        <div className="mx-auto max-w-7xl space-y-6">
          {/* ── Loading State ── */}
          {meLoading ? (
            <div className="space-y-6" aria-busy="true" aria-label="Loading Super Admin Cockpit">
              <div className="h-24 animate-pulse motion-reduce:animate-none rounded-2xl border border-separator-border bg-background-primary-default" />
              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-3">
                {Array.from({ length: 6 }).map((_, idx) => (
                  <div
                    key={idx}
                    className="h-32 animate-pulse motion-reduce:animate-none rounded-2xl border border-separator-border bg-background-primary-default"
                  />
                ))}
              </div>
              <div className="h-72 animate-pulse motion-reduce:animate-none rounded-2xl border border-separator-border bg-background-primary-default" />
            </div>
          ) : !isAuthorized ? (
            /* ── Unauthorized / 401 / 403 Diagnostic State ── */
            <section className="mx-auto mt-10 max-w-xl rounded-2xl border border-separator-border bg-background-primary-default p-8 shadow-card">
              <div className="flex items-start gap-4">
                <div className="flex size-12 shrink-0 items-center justify-center rounded-2xl bg-status-rose-background text-status-rose-text">
                  <ShieldAlert className="size-6" />
                </div>
                <div className="space-y-1.5">
                  <div className="flex flex-wrap items-center gap-2">
                    <h1 className="text-title-2-semibold text-text-primary">
                      Super Admin Access Required
                    </h1>
                    <Chip color="rose" variant="caption">
                      403 Restricted
                    </Chip>
                  </div>
                  <p className="text-body-2-regular text-text-secondary">
                    This cockpit is restricted to authorized workspace operators with a verified
                    administrator session or allowlisted operator account.
                  </p>
                </div>
              </div>

              <div className="mt-6 rounded-xl border border-separator-border bg-background-secondary-default/70 p-4">
                <div className="text-caption-1-medium text-text-tertiary">
                  Current Signed-In Account
                </div>
                <div className="mt-1 text-body-medium text-text-primary">
                  {user?.email || 'No authenticated user email detected'}
                </div>
              </div>

              <div className="mt-6 flex flex-wrap items-center gap-3">
                <button
                  type="button"
                  onClick={() => navigate('/dashboard')}
                  className="inline-flex h-10 cursor-pointer items-center gap-2 rounded-xl bg-accent-600 px-4 text-body-medium text-text-white shadow-xs transition-colors hover:bg-accent-700"
                >
                  <LayoutGrid className="size-4" />
                  <span>Return to Dashboard</span>
                </button>
                <button
                  type="button"
                  onClick={() => navigate('/planner')}
                  className="inline-flex h-10 cursor-pointer items-center gap-2 rounded-xl border border-border-button-default bg-background-secondary-default px-4 text-body-medium text-text-primary transition-colors hover:bg-background-primary-hover hover:border-border-button-hover"
                >
                  <ArrowLeft className="size-4" />
                  <span>Open Planner</span>
                </button>
                <button
                  type="button"
                  onClick={() => refetchAdminMe()}
                  className="inline-flex h-10 cursor-pointer items-center gap-2 rounded-xl px-3 text-body-2-medium text-text-secondary transition-colors hover:bg-background-secondary-default hover:text-text-primary"
                >
                  <RefreshCw className="size-3.5" />
                  <span>Re-check</span>
                </button>
              </div>
            </section>
          ) : (
            /* ── Authorized Super Admin Cockpit ── */
            <>
              <header className="rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card">
                <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
                  <div className="flex items-start gap-3.5">
                    <div className="flex size-11 shrink-0 items-center justify-center rounded-xl border border-separator-border bg-background-secondary-default text-accent-500">
                      <ShieldCheck className="size-5" />
                    </div>
                    <div>
                      <div className="flex flex-wrap items-center gap-2.5">
                        <h1 className="text-title-2-semibold text-text-primary">
                          Super Admin Cockpit
                        </h1>
                        <Chip color="blue" variant="caption">
                          {adminMe?.adminEmail || user?.email || 'Admin Session'}
                        </Chip>
                      </div>
                      <p className="mt-0.5 text-body-2-regular text-text-secondary">
                        Global Planner telemetry, OrbitMail digest dispatch, and edge infrastructure
                        diagnostics
                      </p>
                    </div>
                  </div>

                  <div className="flex flex-wrap items-center gap-3">
                    <SegmentedControl
                      aria-label="Super Admin cockpit sections"
                      selectedKeys={[activeTab]}
                      onSelectionChange={(keys) => {
                        const next = Array.from(keys)[0] as AdminTab | undefined;
                        if (next) setActiveTab(next);
                      }}
                    >
                      <SegmentedControlItem id="planner">
                        <CalendarClock className="size-3.5" />
                        <span>Planner &amp; Tasks</span>
                      </SegmentedControlItem>
                      <SegmentedControlItem id="orbitmail">
                        <Mail className="size-3.5" />
                        <span>OrbitMail Dispatch</span>
                      </SegmentedControlItem>
                      <SegmentedControlItem id="analytics">
                        <Activity className="size-3.5" />
                        <span>Feature Analytics</span>
                      </SegmentedControlItem>
                      <SegmentedControlItem id="system">
                        <Server className="size-3.5" />
                        <span>System &amp; Users</span>
                      </SegmentedControlItem>
                    </SegmentedControl>

                    <button
                      type="button"
                      onClick={handleRefreshAll}
                      title="Refresh all admin telemetry"
                      className={cx(
                        'inline-flex h-9 cursor-pointer items-center gap-1.5 rounded-xl border border-border-button-default bg-background-secondary-default px-3 text-body-2-medium text-text-primary transition-colors',
                        'hover:bg-background-primary-hover hover:border-border-button-hover'
                      )}
                    >
                      <RefreshCw
                        className={cx(
                          'size-3.5 text-text-secondary',
                          activeAdminFetches > 0 && 'animate-spin motion-reduce:animate-none'
                        )}
                      />
                      <span>Refresh</span>
                    </button>
                  </div>
                </div>
              </header>

              {activeTab === 'planner' && (
                <PlannerTelemetryTab overview={overview} isLoading={overviewLoading} />
              )}

              {activeTab === 'orbitmail' && (
                <OrbitMailControlTab overview={overview} isLoading={overviewLoading} />
              )}

              {activeTab === 'analytics' && <FeatureAnalyticsTab />}

              {activeTab === 'system' && <SystemUsersTab />}
            </>
          )}
        </div>
      </main>
    </div>
  );
};
