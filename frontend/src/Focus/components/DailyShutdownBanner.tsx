import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { MoonStar, X, Clock } from 'lucide-react';
import { cx } from '@/utils/cx';

export const DAILY_SHUTDOWN_STORAGE_KEY = 'ls_daily_shutdown';
const DISMISS_STORAGE_KEY = 'ls_daily_shutdown_dismissed';
const SYNC_EVENT = 'ls-daily-shutdown-change';

export interface DailyShutdownSettings {
  enabled: boolean;
  cutoffTime: string; // HH:MM (24-hour format, e.g. "23:00")
}

export const DEFAULT_DAILY_SHUTDOWN: DailyShutdownSettings = {
  enabled: false,
  cutoffTime: '23:00',
};

function isValidCutoffTime(value: unknown): value is string {
  return typeof value === 'string' && /^([01]\d|2[0-3]):([0-5]\d)$/.test(value);
}

export function loadDailyShutdownSettings(): DailyShutdownSettings {
  try {
    const raw = localStorage.getItem(DAILY_SHUTDOWN_STORAGE_KEY);
    if (!raw) return DEFAULT_DAILY_SHUTDOWN;
    const parsed = JSON.parse(raw) as Partial<DailyShutdownSettings>;
    return {
      enabled: Boolean(parsed.enabled),
      cutoffTime: isValidCutoffTime(parsed.cutoffTime)
        ? parsed.cutoffTime
        : DEFAULT_DAILY_SHUTDOWN.cutoffTime,
    };
  } catch {
    return DEFAULT_DAILY_SHUTDOWN;
  }
}

export function saveDailyShutdownSettings(next: DailyShutdownSettings): void {
  try {
    const normalized: DailyShutdownSettings = {
      enabled: Boolean(next.enabled),
      cutoffTime: isValidCutoffTime(next.cutoffTime)
        ? next.cutoffTime
        : DEFAULT_DAILY_SHUTDOWN.cutoffTime,
    };
    localStorage.setItem(DAILY_SHUTDOWN_STORAGE_KEY, JSON.stringify(normalized));
    window.dispatchEvent(new CustomEvent(SYNC_EVENT, { detail: normalized }));
  } catch {
    // ignore storage errors
  }
}

function getTodayDismissKey(cutoffTime: string): string {
  const now = new Date();
  const datePart = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(
    now.getDate(),
  ).padStart(2, '0')}`;
  return `${datePart}|${cutoffTime}`;
}

function computeCurfewStatus(cutoffTime: string, nowMs: number) {
  const [hStr, mStr] = cutoffTime.split(':');
  const cutoffHour = Number(hStr) || 23;
  const cutoffMin = Number(mStr) || 0;

  const now = new Date(nowMs);
  const cutoffDate = new Date(now);
  cutoffDate.setHours(cutoffHour, cutoffMin, 0, 0);

  const diffMs = cutoffDate.getTime() - nowMs;
  const isPastCutoff = diffMs <= 0;
  const remainingMs = Math.max(0, diffMs);

  const totalSec = Math.floor(remainingMs / 1000);
  const hrs = Math.floor(totalSec / 3600);
  const mins = Math.floor((totalSec % 3600) / 60);
  const secs = totalSec % 60;

  const countdownLabel = isPastCutoff
    ? 'Past cutoff'
    : hrs > 0
      ? `${hrs}h ${String(mins).padStart(2, '0')}m ${String(secs).padStart(2, '0')}s`
      : `${mins}m ${String(secs).padStart(2, '0')}s`;

  const displayCutoff = (() => {
    const d = new Date();
    d.setHours(cutoffHour, cutoffMin, 0, 0);
    return d.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
  })();

  return { isPastCutoff, remainingMs, countdownLabel, displayCutoff };
}

export function useDailyShutdown() {
  const [settings, setSettingsState] = useState<DailyShutdownSettings>(() =>
    loadDailyShutdownSettings(),
  );
  const [nowMs, setNowMs] = useState(() => Date.now());
  const [dismissKey, setDismissKey] = useState<string>(() => {
    try {
      return localStorage.getItem(DISMISS_STORAGE_KEY) || '';
    } catch {
      return '';
    }
  });

  const updateSettings = useCallback((patch: Partial<DailyShutdownSettings>) => {
    setSettingsState((prev) => {
      const next: DailyShutdownSettings = { ...prev, ...patch };
      saveDailyShutdownSettings(next);
      return next;
    });
  }, []);

  useEffect(() => {
    const handleSync = (e: Event) => {
      const custom = e as CustomEvent<DailyShutdownSettings>;
      if (custom.detail) {
        setSettingsState(custom.detail);
      } else {
        setSettingsState(loadDailyShutdownSettings());
      }
    };
    const handleStorage = (e: StorageEvent) => {
      if (e.key === DAILY_SHUTDOWN_STORAGE_KEY) {
        setSettingsState(loadDailyShutdownSettings());
      } else if (e.key === DISMISS_STORAGE_KEY) {
        setDismissKey(e.newValue || '');
      }
    };
    window.addEventListener(SYNC_EVENT, handleSync);
    window.addEventListener('storage', handleStorage);
    return () => {
      window.removeEventListener(SYNC_EVENT, handleSync);
      window.removeEventListener('storage', handleStorage);
    };
  }, []);

  useEffect(() => {
    if (!settings.enabled) return;
    setNowMs(Date.now());
    const id = window.setInterval(() => {
      setNowMs(Date.now());
    }, 1000);
    return () => window.clearInterval(id);
  }, [settings.enabled, settings.cutoffTime]);

  const status = useMemo(
    () => computeCurfewStatus(settings.cutoffTime, nowMs),
    [settings.cutoffTime, nowMs],
  );

  const todayKey = getTodayDismissKey(settings.cutoffTime);
  const isDismissed = dismissKey === todayKey;

  const dismissForTonight = useCallback(() => {
    const key = getTodayDismissKey(settings.cutoffTime);
    setDismissKey(key);
    try {
      localStorage.setItem(DISMISS_STORAGE_KEY, key);
    } catch {
      // ignore storage errors
    }
  }, [settings.cutoffTime]);

  const resetDismiss = useCallback(() => {
    setDismissKey('');
    try {
      localStorage.removeItem(DISMISS_STORAGE_KEY);
    } catch {
      // ignore storage errors
    }
  }, []);

  return {
    settings,
    updateSettings,
    ...status,
    isDismissed,
    shouldShowBanner: settings.enabled && status.isPastCutoff && !isDismissed,
    dismissForTonight,
    resetDismiss,
  };
}

interface DailyShutdownBannerProps {
  className?: string;
  compact?: boolean;
  showCountdownWhenActive?: boolean;
}

export const DailyShutdownBanner: React.FC<DailyShutdownBannerProps> = ({
  className,
  compact = false,
  showCountdownWhenActive = false,
}) => {
  const {
    settings,
    isPastCutoff,
    countdownLabel,
    displayCutoff,
    shouldShowBanner,
    dismissForTonight,
  } = useDailyShutdown();

  if (shouldShowBanner) {
    return (
      <div
        role="status"
        aria-live="polite"
        className={cx(
          'flex items-start justify-between gap-3 rounded-2xl border border-indigo-400/35 bg-gradient-to-r from-indigo-950/90 via-slate-900/90 to-violet-950/90 text-slate-100 shadow-2xl backdrop-blur-2xl',
          compact ? 'px-3.5 py-2.5' : 'px-4 py-3.5',
          className,
        )}
      >
        <div className="flex items-start gap-2.5 min-w-0">
          <div className="mt-0.5 flex size-8 shrink-0 items-center justify-center rounded-xl bg-indigo-500/25 text-indigo-300">
            <MoonStar className="size-4" aria-hidden />
          </div>
          <div className="min-w-0 space-y-0.5">
            <p className="text-sm font-semibold text-white">
              Wind-Down Curfew Active ({displayCutoff})
            </p>
            <p className="text-xs leading-relaxed text-indigo-200/85">
              It&apos;s past your daily shutdown time. Wrap up your current note, save your progress, and get some rest.
            </p>
          </div>
        </div>
        <button
          type="button"
          onClick={dismissForTonight}
          title="Dismiss for tonight"
          className="shrink-0 rounded-lg p-1 text-indigo-200/70 transition-colors hover:bg-white/10 hover:text-white"
        >
          <X className="size-4" aria-hidden />
        </button>
      </div>
    );
  }

  if (showCountdownWhenActive && settings.enabled && !isPastCutoff) {
    return (
      <div
        className={cx(
          'inline-flex items-center gap-2 rounded-xl border border-indigo-500/25 bg-indigo-500/10 px-3 py-1.5 text-xs font-medium text-indigo-600 dark:text-indigo-300',
          className,
        )}
      >
        <Clock className="size-3.5 shrink-0" aria-hidden />
        <span className="tabular-nums">
          Shutdown in {countdownLabel} ({displayCutoff})
        </span>
      </div>
    );
  }

  return null;
};

export default DailyShutdownBanner;
