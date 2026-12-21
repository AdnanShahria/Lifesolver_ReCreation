import React, { Suspense } from 'react';
import { Outlet, useLocation } from 'react-router-dom';
import { Sidebar } from './Sidebar';

function resolveVerticalFromPath(pathname: string): string {
  const clean = pathname.toLowerCase();
  if (clean.startsWith('/planner')) return 'planner';
  if (clean.startsWith('/mind')) return 'mind';
  if (clean.startsWith('/finance')) return 'finance';
  if (clean.startsWith('/health')) return 'health';
  if (clean.startsWith('/focus')) return 'focus';
  if (clean.startsWith('/assets')) return 'assets';
  if (clean.startsWith('/network')) return 'network';
  if (clean.startsWith('/copilot')) return 'copilot';
  if (clean.startsWith('/admin') || clean.startsWith('/sysadmin')) return 'admin';
  if (clean.startsWith('/settings')) return 'settings';
  if (clean.startsWith('/support')) return 'support';
  return 'dashboard';
}

const ContentRouteSkeleton: React.FC = () => (
  <div className="relative h-full w-full">
    <div className="absolute inset-x-0 top-0 z-30 pointer-events-none">
      <div className="h-0.5 w-full bg-cyan-500/15 overflow-hidden">
        <div className="h-full w-1/3 bg-gradient-to-r from-transparent via-cyan-400 to-transparent animate-[ls-route-progress_900ms_ease-in-out_infinite]" />
      </div>
    </div>
  </div>
);

export const AppLayout: React.FC = () => {
  const location = useLocation();
  const currentVertical = resolveVerticalFromPath(location.pathname);

  return (
    <div className="flex h-screen w-screen overflow-hidden bg-background-full text-text-primary">
      <Sidebar currentVertical={currentVertical} />
      <div className="relative flex-1 min-w-0 h-full overflow-hidden">
        <Suspense fallback={<ContentRouteSkeleton />}>
          <div
            key={currentVertical}
            className="h-full w-full overflow-y-auto overflow-x-hidden animate-[ls-content-enter_150ms_ease-out]"
          >
            <Outlet />
          </div>
        </Suspense>
      </div>
    </div>
  );
};
