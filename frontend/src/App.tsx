import React, { Suspense, lazy, useEffect } from 'react';
import { BrowserRouter, Routes, Route, Navigate, useNavigate, useLocation } from 'react-router-dom';
import { useAuth } from './_core/AuthContext';
import { useTheme } from './_core/ThemeContext';
import { usePwa } from './_core/pwa/PwaContext';
import { applyDocumentChromeColors } from './_core/pwa/themeColorConfig';
import { OfflineSyncBanner } from './_core/pwa/OfflineSyncBanner';
import { AppLayout } from './_core/AppLayout';
import { FocusProvider } from './Focus/context/FocusContext';
import { BenchoFocusMiniDock } from './Focus/components/BenchoFocusMiniDock';
import { CopilotOmnibar } from './Copilot/CopilotOmnibar';
import { TourProvider } from './_core/tour/TourContext';
import { TourOverlay } from './_core/tour/TourOverlay';

const loadLandingPage = () =>
  import('./Landing/LandingPage').then((m) => ({ default: m.LandingPage }));
const loadQuickDashboardView = () =>
  import('./Dashboard/QuickDashboardView').then((m) => ({ default: m.QuickDashboardView }));
const loadAuthPage = () =>
  import('./Auth/AuthPage').then((m) => ({ default: m.AuthPage }));
const loadFinancePage = () =>
  import('./Finance').then((m) => ({ default: m.FinancePage }));
const loadPlannerPage = () =>
  import('./Planner/PlannerPage').then((m) => ({ default: m.PlannerPage }));
const loadMindPage = () =>
  import('./Mind/MindPage').then((m) => ({ default: m.MindPage }));
const loadFocusPage = () =>
  import('./Focus/FocusPage').then((m) => ({ default: m.FocusPage }));
const loadAssetsPage = () =>
  import('./AssetsVault/AssetsPage').then((m) => ({ default: m.AssetsPage }));
const loadSharedAssetsPage = () =>
  import('./AssetsVault/SharedAssetsPage').then((m) => ({ default: m.SharedAssetsPage }));
const loadCopilotPage = () =>
  import('./Copilot/CopilotPage').then((m) => ({ default: m.CopilotPage }));
const loadSuperAdminPage = () =>
  import('./Admin').then((m) => ({ default: m.SuperAdminPage }));
const loadSettingsPage = () =>
  import('./Settings/SettingsPage').then((m) => ({ default: m.SettingsPage }));
const loadVerticalPlaceholderPage = () =>
  import('./_core/VerticalPlaceholderPage').then((m) => ({ default: m.VerticalPlaceholderPage }));

const LandingPage = lazy(loadLandingPage);
const QuickDashboardView = lazy(loadQuickDashboardView);
const AuthPage = lazy(loadAuthPage);
const FinancePage = lazy(loadFinancePage);
const PlannerPage = lazy(loadPlannerPage);
const MindPage = lazy(loadMindPage);
const FocusPage = lazy(loadFocusPage);
const AssetsPage = lazy(loadAssetsPage);
const SharedAssetsPage = lazy(loadSharedAssetsPage);
const CopilotPage = lazy(loadCopilotPage);
const SuperAdminPage = lazy(loadSuperAdminPage);
const SettingsPage = lazy(loadSettingsPage);
const VerticalPlaceholderPage = lazy(loadVerticalPlaceholderPage);

const prefetchedPaths = new Set<string>();

export function prefetchRoute(path: string): void {
  const clean = path.toLowerCase();
  if (prefetchedPaths.has(clean)) return;
  prefetchedPaths.add(clean);

  if (clean.startsWith('/planner')) void loadPlannerPage();
  else if (clean.startsWith('/mind')) void loadMindPage();
  else if (clean.startsWith('/finance')) void loadFinancePage();
  else if (clean.startsWith('/focus')) void loadFocusPage();
  else if (clean.startsWith('/assets')) void loadAssetsPage();
  else if (clean.startsWith('/copilot')) void loadCopilotPage();
  else if (clean.startsWith('/dashboard')) void loadQuickDashboardView();
  else if (clean.startsWith('/settings')) void loadSettingsPage();
  else if (clean.startsWith('/admin') || clean.startsWith('/sysadmin')) void loadSuperAdminPage();
  else if (clean.startsWith('/auth')) void loadAuthPage();
  else if (clean === '/') void loadLandingPage();
  else void loadVerticalPlaceholderPage();
}

const RouteChromeSync: React.FC = () => {
  const location = useLocation();
  const { theme } = useTheme();

  useEffect(() => {
    applyDocumentChromeColors(location.pathname, theme);
  }, [location.pathname, theme]);

  return null;
};

const RouteSkeleton: React.FC = () => (
  <div className="fixed inset-x-0 top-0 z-200 pointer-events-none">
    <div className="h-0.5 w-full bg-cyan-500/15 overflow-hidden">
      <div className="h-full w-1/3 bg-linear-to-r from-transparent via-cyan-400 to-transparent animate-[ls-route-progress_900ms_ease-in-out_infinite]" />
    </div>
  </div>
);

const ApiPathRecovery: React.FC = () => {
  useEffect(() => {
    const key = `ls_sw_recovery:${window.location.pathname}${window.location.search}`;
    if (sessionStorage.getItem(key)) {
      sessionStorage.removeItem(key);
      window.location.replace('/auth?mode=login&oauth_error=oauth_callback_failed');
      return;
    }
    sessionStorage.setItem(key, '1');
    const reload = () => window.location.reload();
    if ('serviceWorker' in navigator) {
      navigator.serviceWorker
        .getRegistrations()
        .then((regs) => Promise.all(regs.map((r) => r.unregister())))
        .catch(() => {})
        .finally(reload);
    } else {
      reload();
    }
  }, []);
  return <RouteSkeleton />;
};

function AppRoutes() {
  const { isAuthenticated } = useAuth();
  const { isStandalone } = usePwa();
  const navigate = useNavigate();

  return (
    <Suspense fallback={<RouteSkeleton />}>
      <Routes>
        <Route
          path="/"
          element={
            isStandalone && isAuthenticated ? (
              <Navigate to="/dashboard" replace />
            ) : (
              <LandingPage
                onEnterDashboard={() => navigate(isAuthenticated ? '/dashboard' : '/auth')}
              />
            )
          }
        />

        {/* ── Dedicated /auth Hub with All Linked Modes ── */}
        <Route path="/auth" element={<AuthPage />} />

        {/* ── Direct Convenience Aliases Linked to /auth ── */}
        <Route path="/login" element={<Navigate to="/auth?mode=login" replace />} />
        <Route path="/register" element={<Navigate to="/auth?mode=register" replace />} />
        <Route path="/verify-otp" element={<Navigate to="/auth?mode=verify-otp" replace />} />
        <Route path="/forgot-password" element={<Navigate to="/auth?mode=forgot-password" replace />} />
        <Route path="/reset-password" element={<Navigate to="/auth?mode=reset-password" replace />} />

        {/* ── Public Read-Only Shared Assets Link (No Auth Required) ── */}
        <Route path="/assets/shared/:token" element={<SharedAssetsPage />} />

        {/* ── Persistent Authenticated App Shell (Sidebar & Nav stay mounted!) ── */}
        <Route element={<AppLayout />}>
          <Route
            path="/dashboard"
            element={
              isAuthenticated ? (
                <QuickDashboardView onBackToLanding={() => navigate('/')} />
              ) : (
                <Navigate to="/auth?mode=login" replace />
              )
            }
          />

          <Route
            path="/planner"
            element={
              isAuthenticated ? <PlannerPage /> : <Navigate to="/auth?mode=login" replace />
            }
          />

          <Route
            path="/mind/*"
            element={
              isAuthenticated ? <MindPage /> : <Navigate to="/auth?mode=login" replace />
            }
          />

          <Route
            path="/finance"
            element={
              isAuthenticated ? <FinancePage /> : <Navigate to="/auth?mode=login" replace />
            }
          />

          <Route path="/health" element={<VerticalPlaceholderPage />} />

          <Route
            path="/focus"
            element={
              isAuthenticated ? <FocusPage /> : <Navigate to="/auth?mode=login" replace />
            }
          />

          <Route
            path="/assets"
            element={
              isAuthenticated ? <AssetsPage /> : <Navigate to="/auth?mode=login" replace />
            }
          />

          <Route path="/network" element={<VerticalPlaceholderPage />} />

          <Route
            path="/copilot"
            element={
              isAuthenticated ? <CopilotPage /> : <Navigate to="/auth?mode=login" replace />
            }
          />

          <Route
            path="/admin"
            element={
              isAuthenticated ? <SuperAdminPage /> : <Navigate to="/auth?mode=login" replace />
            }
          />
          <Route
            path="/sysadmin"
            element={
              isAuthenticated ? <SuperAdminPage /> : <Navigate to="/auth?mode=login" replace />
            }
          />
          <Route
            path="/settings"
            element={
              isAuthenticated ? <SettingsPage /> : <Navigate to="/auth?mode=login" replace />
            }
          />
          <Route path="/support" element={<VerticalPlaceholderPage />} />
        </Route>

        {/* ── Stale Service Worker Recovery for Intercepted API/OAuth Navigations ── */}
        <Route path="/api/*" element={<ApiPathRecovery />} />
        <Route path="/adm/api/*" element={<ApiPathRecovery />} />

        {/* Fallback */}
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </Suspense>
  );
}

export default function App() {
  return (
    <BrowserRouter>
      <FocusProvider>
        <TourProvider>
          <RouteChromeSync />
          <AppRoutes />
          <TourOverlay />
          <CopilotOmnibar />
          <BenchoFocusMiniDock />
          <OfflineSyncBanner />
        </TourProvider>
      </FocusProvider>
    </BrowserRouter>
  );
}
