import React, { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import { useAuth } from '../AuthContext';
import {
  TOUR_STEPS,
  resolveTourIdFromPath,
  type TourId,
  type TourStep,
} from './tourSteps';

interface StoredTourState {
  completed: Partial<Record<TourId, boolean>>;
  updatedAt?: string;
}

interface TourContextValue {
  activeTour: TourId | null;
  currentStep: TourStep | null;
  stepIndex: number;
  totalSteps: number;
  isTourOpen: boolean;
  startTour: (tourId?: TourId) => void;
  replayCurrentOrOverview: () => void;
  resetAllTours: () => void;
  nextStep: () => void;
  prevStep: () => void;
  skipTour: () => void;
  finishTour: () => void;
}

const TourContext = createContext<TourContextValue | undefined>(undefined);

function getStorageKey(userId: string): string {
  return `ls_tour_v1_${userId}`;
}

function readTourState(userId: string | null | undefined): StoredTourState {
  if (!userId || typeof window === 'undefined') return { completed: {} };
  try {
    const raw = window.localStorage.getItem(getStorageKey(userId));
    if (!raw) return { completed: {} };
    const parsed = JSON.parse(raw) as StoredTourState;
    return {
      completed: parsed?.completed && typeof parsed.completed === 'object' ? parsed.completed : {},
      updatedAt: parsed?.updatedAt,
    };
  } catch {
    return { completed: {} };
  }
}

function writeTourState(userId: string | null | undefined, state: StoredTourState): void {
  if (!userId || typeof window === 'undefined') return;
  try {
    window.localStorage.setItem(
      getStorageKey(userId),
      JSON.stringify({ ...state, updatedAt: new Date().toISOString() }),
    );
  } catch {
    // ignore storage errors
  }
}

export const TourProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const { user, isAuthenticated } = useAuth();
  const location = useLocation();
  const navigate = useNavigate();
  const userId = user?.id ?? null;

  const [completedMap, setCompletedMap] = useState<Partial<Record<TourId, boolean>>>(() =>
    readTourState(userId).completed,
  );
  const [activeTour, setActiveTour] = useState<TourId | null>(null);
  const [stepIndex, setStepIndex] = useState(0);

  // Sync per-user state when switching accounts
  useEffect(() => {
    setCompletedMap(readTourState(userId).completed);
    setActiveTour(null);
    setStepIndex(0);
  }, [userId]);

  const markTourComplete = useCallback(
    (tourId: TourId) => {
      setCompletedMap((prev) => {
        const next = { ...prev, [tourId]: true };
        writeTourState(userId, { completed: next });
        return next;
      });
    },
    [userId],
  );

  // Auto-start tour once on first visit to each module page
  useEffect(() => {
    if (!isAuthenticated || !userId) return;
    const routeTour = resolveTourIdFromPath(location.pathname);
    if (!routeTour) return;
    if (activeTour !== null) return;
    if (completedMap[routeTour]) return;

    const timer = window.setTimeout(() => {
      const latest = readTourState(userId).completed;
      if (!latest[routeTour]) {
        setActiveTour(routeTour);
        setStepIndex(0);
      }
    }, 520);

    return () => window.clearTimeout(timer);
  }, [isAuthenticated, userId, location.pathname, activeTour, completedMap]);

  const startTour = useCallback(
    (tourId?: TourId) => {
      const target = tourId ?? resolveTourIdFromPath(location.pathname) ?? 'overview';
      setActiveTour(target);
      setStepIndex(0);
    },
    [location.pathname],
  );

  const replayCurrentOrOverview = useCallback(() => {
    const target = resolveTourIdFromPath(location.pathname) ?? 'overview';
    setActiveTour(target);
    setStepIndex(0);
  }, [location.pathname]);

  const resetAllTours = useCallback(() => {
    setCompletedMap({});
    writeTourState(userId, { completed: {} });
    setActiveTour('overview');
    setStepIndex(0);
    if (resolveTourIdFromPath(location.pathname) !== 'overview') {
      navigate('/dashboard');
    }
  }, [userId, location.pathname, navigate]);

  const steps = activeTour ? TOUR_STEPS[activeTour] : [];
  const currentStep = activeTour ? (steps[stepIndex] ?? null) : null;

  // Auto-switch query tab (e.g. /assets?tab=inventory) when a tour step specifies tabQuery
  useEffect(() => {
    if (!activeTour || !currentStep?.tabQuery) return;
    const params = new URLSearchParams(location.search);
    if (params.get('tab') !== currentStep.tabQuery) {
      params.set('tab', currentStep.tabQuery);
      navigate(`${location.pathname}?${params.toString()}`, { replace: true });
    }
  }, [activeTour, currentStep?.id, currentStep?.tabQuery, location.pathname, location.search, navigate]);

  const finishTour = useCallback(() => {
    const finishedTour = activeTour;
    const navTarget = currentStep?.navigateTo;
    if (finishedTour) {
      markTourComplete(finishedTour);
    }
    setActiveTour(null);
    setStepIndex(0);
    if (navTarget) {
      navigate(navTarget);
    }
  }, [activeTour, currentStep, markTourComplete, navigate]);

  const skipTour = useCallback(() => {
    if (activeTour) {
      markTourComplete(activeTour);
    }
    setActiveTour(null);
    setStepIndex(0);
  }, [activeTour, markTourComplete]);

  const nextStep = useCallback(() => {
    if (!activeTour) return;
    const list = TOUR_STEPS[activeTour];
    if (stepIndex + 1 < list.length) {
      setStepIndex((i) => i + 1);
    } else {
      finishTour();
    }
  }, [activeTour, stepIndex, finishTour]);

  const prevStep = useCallback(() => {
    setStepIndex((i) => Math.max(0, i - 1));
  }, []);

  const value = useMemo<TourContextValue>(
    () => ({
      activeTour,
      currentStep,
      stepIndex,
      totalSteps: steps.length,
      isTourOpen: Boolean(activeTour && currentStep),
      startTour,
      replayCurrentOrOverview,
      resetAllTours,
      nextStep,
      prevStep,
      skipTour,
      finishTour,
    }),
    [
      activeTour,
      currentStep,
      stepIndex,
      steps.length,
      startTour,
      replayCurrentOrOverview,
      resetAllTours,
      nextStep,
      prevStep,
      skipTour,
      finishTour,
    ],
  );

  return <TourContext.Provider value={value}>{children}</TourContext.Provider>;
};

export function useTour() {
  const ctx = useContext(TourContext);
  if (!ctx) throw new Error('useTour must be used within a TourProvider');
  return ctx;
}
