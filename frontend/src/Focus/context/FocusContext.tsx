import React, {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useRef,
  useState,
} from 'react';
import { useQueryClient } from '@tanstack/react-query';
import { useAuth } from '../../_core/AuthContext';
import { api } from '../../_core/api';
import { toast } from '@/components/base/toast/toast';
import { focusSfx } from '../audio/focusSfx';
import {
  SOUND_LAYERS,
  STUDY_SOUND_PRESETS,
  soundscapeEngine,
  type SoundLayerId,
} from '../audio/soundscapeEngine';
import { FOCUS_KEYS, useFocusMutations, useFocusSettings, useFocusTimers } from '../hooks/useFocusQueries';
import {
  formatClock,
  type ActiveFocusState,
  type FocusMode,
  type FocusSession,
  type FocusSettings,
  type FocusTimer,
} from '../types';

export type EnginePhase = 'idle' | 'running' | 'paused' | 'break';

export interface LinkedTarget {
  type: 'timer' | 'task' | 'mind';
  id: string;
  label: string;
  color?: string;
}

export interface CompletedSessionReceipt {
  session: FocusSession;
  recommendedBreakMinutes: number;
  linkedTaskId: string | null;
  linkedTaskTitle: string | null;
}

interface FocusContextValue {
  phase: EnginePhase;
  mode: FocusMode;
  setMode: (mode: FocusMode) => void;
  plannedMinutes: number;
  setPlannedMinutes: (minutes: number) => void;
  elapsedSeconds: number;
  remainingSeconds: number;
  progressFraction: number;
  completedCycles: number;
  activeTimer: FocusTimer | null;
  selectTimer: (timer: FocusTimer | null) => void;
  linkedTask: { id: string; title: string } | null;
  setLinkedTask: (task: { id: string; title: string } | null) => void;
  linkedMindNote: { id: string; title: string } | null;
  setLinkedMindNote: (note: { id: string; title: string } | null) => void;
  activeLabel: string;
  activeColor: string;
  focusNotes: string[];
  addFocusNote: (text: string) => void;
  removeFocusNote: (index: number) => void;
  clearFocusNotes: () => void;
  interruptions: number;
  isZenFullscreen: boolean;
  setZenFullscreen: (open: boolean) => void;
  isPipOpen: boolean;
  openPipWindow: () => Promise<void>;
  closePipWindow: () => void;
  settings: FocusSettings;
  updateSettings: (partial: Partial<FocusSettings>) => Promise<void>;
  timers: FocusTimer[];
  soundMix: Record<string, number>;
  setSoundVolume: (layerId: SoundLayerId, volume: number) => void;
  applySoundPreset: (presetId: string) => void;
  isSoundMuted: boolean;
  toggleSoundMute: () => void;
  activeSoundCount: number;
  startSession: (overrideTimer?: FocusTimer) => void;
  startStudyFocus: (opts: {
    mindNoteId: string | null;
    title: string;
    minutes: number;
    mode: FocusMode;
    presetId?: string;
  }) => void;
  pauseSession: () => void;
  resumeSession: () => void;
  stopSession: (markAbandoned?: boolean) => Promise<void>;
  startBreak: (minutes?: number) => void;
  skipBreak: () => void;
  completionReceipt: CompletedSessionReceipt | null;
  dismissCompletionReceipt: () => void;
  rateCompletedSession: (rating: 1 | 2 | 3, markTaskDone?: boolean) => Promise<void>;
}

const DEFAULT_SETTINGS: FocusSettings = {
  pomoMinutes: 25,
  shortBreakMinutes: 5,
  longBreakMinutes: 15,
  longBreakInterval: 4,
  autoStartBreak: false,
  autoStartNextPomo: false,
  quickPresets: [15, 25, 40, 60],
  dailyGoalMinutes: 120,
  strictMode: false,
  allowlist: [],
  blocklist: ['youtube.com', 'x.com', 'twitter.com', 'facebook.com', 'instagram.com', 'reddit.com'],
  antiBurnIn: false,
  syncAcrossDevices: true,
  autoFullscreen: false,
  floatingWindowStyle: 'standard',
  autoFloatingWindow: false,
  flipStartEnabled: false,
  uiSfxEnabled: true,
  chimeSound: 'zen_bell',
  soundscapeMix: {},
};

const FocusContext = createContext<FocusContextValue | null>(null);

const DEVICE_ID =
  typeof window !== 'undefined'
    ? (() => {
        const key = 'lifesolver_device_id';
        let id = window.localStorage.getItem(key);
        if (!id) {
          id = `web_${crypto.randomUUID().slice(0, 8)}`;
          window.localStorage.setItem(key, id);
        }
        return id;
      })()
    : 'web';

export const FocusProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const { isAuthenticated, user } = useAuth();
  const userId = user?.id ?? null;
  const qc = useQueryClient();
  const { data: serverSettings } = useFocusSettings(isAuthenticated);
  const { data: timers = [] } = useFocusTimers(isAuthenticated);
  const { createSession, updateSession, updateSettings: mutateSettings, syncActiveState } =
    useFocusMutations();

  const settings = serverSettings ?? DEFAULT_SETTINGS;

  // Engine state
  const [phase, setPhase] = useState<EnginePhase>('idle');
  const [mode, setModeState] = useState<FocusMode>('pomodoro');
  const [plannedMinutes, setPlannedMinutesState] = useState<number>(25);
  const [elapsedSeconds, setElapsedSeconds] = useState<number>(0);
  const [completedCycles, setCompletedCycles] = useState<number>(0);

  const [selectedTimerId, setSelectedTimerId] = useState<string | null>(null);
  const [linkedTask, setLinkedTask] = useState<{ id: string; title: string } | null>(null);
  const [linkedMindNote, setLinkedMindNote] = useState<{ id: string; title: string } | null>(null);
  const [focusNotes, setFocusNotes] = useState<string[]>([]);
  const [interruptions, setInterruptions] = useState<number>(0);

  const [isZenFullscreen, setZenFullscreen] = useState<boolean>(false);
  const [isPipOpen, setIsPipOpen] = useState<boolean>(false);
  const [soundMix, setSoundMix] = useState<Record<string, number>>({});
  const [isSoundMuted, setIsSoundMuted] = useState<boolean>(false);
  const [completionReceipt, setCompletionReceipt] = useState<CompletedSessionReceipt | null>(null);

  // Precise timing refs (immune to browser timer throttling)
  const startedAtMsRef = useRef<number | null>(null);
  const pausedAtMsRef = useRef<number | null>(null);
  const accumulatedPausedMsRef = useRef<number>(0);
  const breakTargetSecondsRef = useRef<number>(300);
  const sessionIdRef = useRef<string | null>(null);
  const finishingRef = useRef<boolean>(false);
  const pipWindowRef = useRef<Window | null>(null);
  const originalTitleRef = useRef<string>(typeof document !== 'undefined' ? document.title : 'LifeSolver');
  const prevUserIdRef = useRef<string | null>(null);
  const restoredForUserRef = useRef<string | null>(null);

  // Strict Multi-Tenant Reset & Per-User Session Restoration on Auth / Account Switch
  useEffect(() => {
    const prevUserId = prevUserIdRef.current;
    if (prevUserId && prevUserId !== userId) {
      // Previous account logged out or switched — immediately wipe all in-memory & audio state
      soundscapeEngine.stopAll();
      if (pipWindowRef.current && !pipWindowRef.current.closed) {
        pipWindowRef.current.close();
      }
      pipWindowRef.current = null;
      setIsPipOpen(false);
      setZenFullscreen(false);
      setPhase('idle');
      setElapsedSeconds(0);
      setCompletedCycles(0);
      setSelectedTimerId(null);
      setLinkedTask(null);
      setLinkedMindNote(null);
      setFocusNotes([]);
      setInterruptions(0);
      setSoundMix({});
      setIsSoundMuted(false);
      setCompletionReceipt(null);
      startedAtMsRef.current = null;
      pausedAtMsRef.current = null;
      accumulatedPausedMsRef.current = 0;
      sessionIdRef.current = null;
      restoredForUserRef.current = null;
      if (typeof document !== 'undefined') {
        document.title = originalTitleRef.current;
      }
      try {
        window.localStorage.removeItem(`ls_focus_session_${prevUserId}`);
        window.postMessage({ type: 'LIFESOLVER_LOGOUT' }, window.location.origin);
      } catch {
        // Ignore storage errors
      }
    }

    prevUserIdRef.current = userId;
    if (!userId) return;

    if (restoredForUserRef.current === userId) return;
    restoredForUserRef.current = userId;

    // 1. Restore user-scoped local snapshot (isolated strictly by userId)
    try {
      const raw = window.localStorage.getItem(`ls_focus_session_${userId}`);
      if (raw) {
        const snap = JSON.parse(raw) as {
          ownerId?: string;
          phase?: EnginePhase;
          mode?: FocusMode;
          plannedMinutes?: number;
          startedAtMs?: number | null;
          pausedAtMs?: number | null;
          accumulatedPausedMs?: number;
          selectedTimerId?: string | null;
          linkedTask?: { id: string; title: string } | null;
          linkedMindNote?: { id: string; title: string } | null;
          focusNotes?: string[];
          soundMix?: Record<string, number>;
          savedAt?: number;
        };
        if (
          snap.ownerId === userId &&
          snap.phase &&
          snap.phase !== 'idle' &&
          snap.startedAtMs &&
          Date.now() - (snap.savedAt || snap.startedAtMs) < 12 * 3600 * 1000
        ) {
          startedAtMsRef.current = snap.startedAtMs;
          pausedAtMsRef.current = snap.pausedAtMs ?? null;
          accumulatedPausedMsRef.current = snap.accumulatedPausedMs ?? 0;
          setModeState(snap.mode || 'pomodoro');
          setPlannedMinutesState(snap.plannedMinutes || 25);
          setSelectedTimerId(snap.selectedTimerId ?? null);
          setLinkedTask(snap.linkedTask ?? null);
          setLinkedMindNote(snap.linkedMindNote ?? null);
          setFocusNotes(Array.isArray(snap.focusNotes) ? snap.focusNotes : []);
          if (snap.soundMix) setSoundMix(snap.soundMix);
          setPhase(snap.phase);
          return;
        }
      }
    } catch {
      // Ignore corrupt snapshot
    }

    // 2. Reconcile from JWT-scoped server active_focus_state for account restoration
    void (async () => {
      try {
        const res = await api.get<{ activeState: ActiveFocusState }>('/api/focus/active-state');
        const remote = res.activeState;
        if (remote && (remote.status === 'running' || remote.status === 'paused') && remote.startedAt) {
          const remoteStartMs = new Date(remote.startedAt).getTime();
          if (!Number.isNaN(remoteStartMs) && Date.now() - remoteStartMs < 12 * 3600 * 1000) {
            startedAtMsRef.current = remoteStartMs;
            pausedAtMsRef.current = remote.pausedAt ? new Date(remote.pausedAt).getTime() : null;
            accumulatedPausedMsRef.current = (remote.accumulatedPausedSeconds || 0) * 1000;
            setModeState(remote.mode);
            setPlannedMinutesState(Math.max(1, Math.round((remote.plannedSeconds || 1500) / 60)));
            setSelectedTimerId(remote.timerId ?? null);
            if (remote.taskId) setLinkedTask({ id: remote.taskId, title: remote.label || 'Focus' });
            if (remote.mindNoteId) setLinkedMindNote({ id: remote.mindNoteId, title: remote.label || 'Study' });
            setPhase(remote.status);
          }
        }
      } catch {
        // Ignore transient sync error on boot
      }
    })();
  }, [userId]);

  // Persist active user-scoped snapshot on phase/link changes
  useEffect(() => {
    if (!userId || typeof window === 'undefined') return;
    const key = `ls_focus_session_${userId}`;
    if (phase === 'idle') {
      window.localStorage.removeItem(key);
      return;
    }
    try {
      window.localStorage.setItem(
        key,
        JSON.stringify({
          ownerId: userId,
          phase,
          mode,
          plannedMinutes,
          startedAtMs: startedAtMsRef.current,
          pausedAtMs: pausedAtMsRef.current,
          accumulatedPausedMs: accumulatedPausedMsRef.current,
          selectedTimerId,
          linkedTask,
          linkedMindNote,
          focusNotes,
          soundMix,
          savedAt: Date.now(),
        })
      );
    } catch {
      // Ignore storage quota errors
    }
  }, [
    userId,
    phase,
    mode,
    plannedMinutes,
    selectedTimerId,
    linkedTask,
    linkedMindNote,
    focusNotes,
    soundMix,
  ]);

  // Keep UI SFX synced with settings
  useEffect(() => {
    focusSfx.setEnabled(settings.uiSfxEnabled);
  }, [settings.uiSfxEnabled]);

  // Apply initial settings once loaded
  useEffect(() => {
    if (serverSettings && phase === 'idle' && !selectedTimerId) {
      setPlannedMinutesState(serverSettings.pomoMinutes);
    }
    if (serverSettings?.soundscapeMix && Object.keys(soundMix).length === 0) {
      setSoundMix(serverSettings.soundscapeMix);
    }
  }, [serverSettings]);

  const activeTimer = useMemo(
    () => timers.find((t) => t.id === selectedTimerId) ?? null,
    [timers, selectedTimerId]
  );

  const activeLabel = useMemo(() => {
    if (phase === 'break') return 'Recovery Break';
    if (linkedTask) return linkedTask.title;
    if (linkedMindNote) return linkedMindNote.title;
    if (activeTimer) return activeTimer.name;
    return 'Focus';
  }, [phase, linkedTask, linkedMindNote, activeTimer]);

  const activeColor = activeTimer?.color || (phase === 'break' ? '#10b981' : '#8b5cf6');

  const plannedSeconds =
    phase === 'break' ? breakTargetSecondsRef.current : Math.max(60, plannedMinutes * 60);

  const remainingSeconds =
    mode === 'pomodoro' || phase === 'break'
      ? Math.max(0, plannedSeconds - elapsedSeconds)
      : elapsedSeconds;

  const progressFraction = useMemo(() => {
    if (phase === 'break' || mode === 'pomodoro') {
      if (plannedSeconds <= 0) return 0;
      return Math.min(1, Math.max(0, elapsedSeconds / plannedSeconds));
    }
    // Stopwatch & Flowtime: 60-second minute ring sweep
    return (elapsedSeconds % 60) / 60;
  }, [phase, mode, plannedSeconds, elapsedSeconds]);

  // Broadcast state to Chrome Extension & sibling tabs
  const broadcastBridgeState = useCallback(
    (nextStatus: EnginePhase, remainingOrElapsed: number) => {
      if (typeof window === 'undefined') return;
      try {
        window.postMessage(
          {
            type: 'LIFESOLVER_FOCUS_SYNC',
            payload: {
              status: nextStatus,
              mode,
              label: activeLabel,
              seconds: remainingOrElapsed,
              strictMode: settings.strictMode,
              allowlist: settings.allowlist,
              blocklist: settings.blocklist,
            },
          },
          window.location.origin
        );
      } catch {
        // Ignore bridge post errors
      }
    },
    [mode, activeLabel, settings.strictMode, settings.allowlist, settings.blocklist]
  );

  const pushServerActiveState = useCallback(
    (nextPhase: EnginePhase, opts?: { startedAt?: string | null; pausedAt?: string | null }) => {
      if (!isAuthenticated || !settings.syncAcrossDevices) return;
      syncActiveState.mutate({
        sessionId: sessionIdRef.current,
        status: nextPhase,
        mode,
        timerId: activeTimer?.id ?? null,
        taskId: linkedTask?.id ?? null,
        mindNoteId: linkedMindNote?.id ?? null,
        label: activeLabel,
        startedAt: opts?.startedAt ?? (startedAtMsRef.current ? new Date(startedAtMsRef.current).toISOString() : null),
        pausedAt: opts?.pausedAt ?? (pausedAtMsRef.current ? new Date(pausedAtMsRef.current).toISOString() : null),
        accumulatedPausedSeconds: Math.round(accumulatedPausedMsRef.current / 1000),
        plannedSeconds,
        strictMode: settings.strictMode,
        deviceId: DEVICE_ID,
      });
    },
    [
      isAuthenticated,
      settings.syncAcrossDevices,
      settings.strictMode,
      syncActiveState,
      mode,
      activeTimer,
      linkedTask,
      linkedMindNote,
      activeLabel,
      plannedSeconds,
    ]
  );

  const closePipWindow = useCallback(() => {
    if (pipWindowRef.current && !pipWindowRef.current.closed) {
      pipWindowRef.current.close();
    }
    pipWindowRef.current = null;
    setIsPipOpen(false);
  }, []);

  const finishSession = useCallback(
    async (abandoned = false) => {
      if (finishingRef.current) return;
      finishingRef.current = true;

      try {
        const nowMs = Date.now();
        const rawElapsedMs =
          startedAtMsRef.current !== null
            ? (pausedAtMsRef.current ?? nowMs) - startedAtMsRef.current - accumulatedPausedMsRef.current
            : elapsedSeconds * 1000;

        const actualSeconds = Math.max(0, Math.round(rawElapsedMs / 1000));
        const wasBreak = phase === 'break';

        // Reset clock state immediately
        setPhase('idle');
        setElapsedSeconds(0);
        startedAtMsRef.current = null;
        pausedAtMsRef.current = null;
        accumulatedPausedMsRef.current = 0;
        setZenFullscreen(false);
        broadcastBridgeState('idle', 0);
        pushServerActiveState('idle', { startedAt: null, pausedAt: null });

        if (wasBreak) {
          focusSfx.playCompleteChime();
          toast.success('Break complete — ready to focus');
          return;
        }

        if (abandoned) {
          focusSfx.playStopThud();
        } else {
          focusSfx.playCompleteChime();
        }

        // Only save meaningful sessions (>= 10s, or >= 5s if manually stopped)
        if (actualSeconds >= 10 && isAuthenticated) {
          const durationMinutes = Math.max(1, Math.round(actualSeconds / 60));
          const activeLayers = Object.entries(soundMix)
            .filter(([, v]) => v > 0.05)
            .map(([k]) => k)
            .join(',');

          const res = await createSession.mutateAsync({
            type: mode,
            timerId: activeTimer?.id ?? null,
            taskId: linkedTask?.id ?? null,
            mindNoteId: linkedMindNote?.id ?? null,
            label: activeLabel,
            durationMinutes,
            durationSeconds: actualSeconds,
            plannedSeconds,
            startedAt: new Date(nowMs - actualSeconds * 1000).toISOString(),
            endedAt: new Date(nowMs).toISOString(),
            status: abandoned ? 'abandoned' : 'completed',
            note: focusNotes.length > 0 ? focusNotes.join('\n') : null,
            interruptions,
            ambientSound: activeLayers || null,
            strictMode: settings.strictMode,
            deviceType: 'web',
          });

          const nextCycles = completedCycles + (abandoned ? 0 : 1);
          setCompletedCycles(nextCycles);

          if (!abandoned) {
            const recommendedBreak =
              mode === 'flowtime'
                ? Math.max(3, Math.round(durationMinutes / 5))
                : nextCycles % settings.longBreakInterval === 0
                  ? settings.longBreakMinutes
                  : settings.shortBreakMinutes;

            setCompletionReceipt({
              session: res.session,
              recommendedBreakMinutes: recommendedBreak,
              linkedTaskId: linkedTask?.id ?? null,
              linkedTaskTitle: linkedTask?.title ?? null,
            });

            if (settings.autoStartBreak) {
              breakTargetSecondsRef.current = recommendedBreak * 60;
              startedAtMsRef.current = Date.now();
              accumulatedPausedMsRef.current = 0;
              setPhase('break');
            }
          }
        }
      } finally {
        finishingRef.current = false;
      }
    },
    [
      elapsedSeconds,
      phase,
      isAuthenticated,
      soundMix,
      createSession,
      mode,
      activeTimer,
      linkedTask,
      linkedMindNote,
      activeLabel,
      plannedSeconds,
      focusNotes,
      interruptions,
      settings.strictMode,
      settings.longBreakInterval,
      settings.longBreakMinutes,
      settings.shortBreakMinutes,
      settings.autoStartBreak,
      completedCycles,
      broadcastBridgeState,
      pushServerActiveState,
    ]
  );

  // Main 250ms tick loop for zero-drift display + auto-completion
  useEffect(() => {
    if (phase !== 'running' && phase !== 'break') {
      if (typeof document !== 'undefined') {
        document.title = originalTitleRef.current;
      }
      return;
    }

    const updateTick = () => {
      if (startedAtMsRef.current === null) return;
      const elapsed = Math.max(
        0,
        Math.floor((Date.now() - startedAtMsRef.current - accumulatedPausedMsRef.current) / 1000)
      );
      setElapsedSeconds(elapsed);

      const displaySec =
        mode === 'pomodoro' || phase === 'break'
          ? Math.max(0, plannedSeconds - elapsed)
          : elapsed;

      if (typeof document !== 'undefined') {
        document.title = `${formatClock(displaySec)} • ${activeLabel} — LifeSolver`;
      }

      broadcastBridgeState(phase, displaySec);

      // Update Document PiP window if open
      if (pipWindowRef.current && !pipWindowRef.current.closed) {
        const clockEl = pipWindowRef.current.document.getElementById('ls-pip-clock');
        const labelEl = pipWindowRef.current.document.getElementById('ls-pip-label');
        const ringEl = pipWindowRef.current.document.getElementById('ls-pip-ring-progress');
        if (clockEl) clockEl.textContent = formatClock(displaySec);
        if (labelEl) labelEl.textContent = activeLabel;
        if (ringEl) {
          const frac =
            mode === 'pomodoro' || phase === 'break'
              ? Math.min(1, elapsed / Math.max(1, plannedSeconds))
              : (elapsed % 60) / 60;
          const circ = 2 * Math.PI * 24;
          ringEl.setAttribute('stroke-dashoffset', String(circ * (1 - frac)));
        }
      }

      if ((mode === 'pomodoro' || phase === 'break') && elapsed >= plannedSeconds) {
        void finishSession(false);
      }
    };

    updateTick();
    const timer = window.setInterval(updateTick, 250);
    return () => window.clearInterval(timer);
  }, [phase, mode, plannedSeconds, activeLabel, finishSession, broadcastBridgeState]);

  // Auto Fullscreen after 5s when enabled
  useEffect(() => {
    if (phase !== 'running' || !settings.autoFullscreen) return;
    const t = window.setTimeout(() => {
      setZenFullscreen(true);
    }, 5000);
    return () => window.clearTimeout(t);
  }, [phase, settings.autoFullscreen]);

  // Strict Mode visibility / blur detector
  useEffect(() => {
    if (phase !== 'running' || !settings.strictMode) return;
    let awayTimer: number | null = null;

    const handleVisibility = () => {
      if (document.hidden) {
        setInterruptions((n) => n + 1);
        toast.info('Strict Mode Active', {
          description: 'Return within 4 seconds or this session will terminate.',
        });
        focusSfx.playStopThud();
        awayTimer = window.setTimeout(() => {
          if (document.hidden) {
            toast.error('Strict Mode Violation', {
              description: 'You left the focus session. Record was marked abandoned.',
            });
            void finishSession(true);
          }
        }, 4000);
      } else if (awayTimer !== null) {
        window.clearTimeout(awayTimer);
        awayTimer = null;
      }
    };

    document.addEventListener('visibilitychange', handleVisibility);
    return () => {
      if (awayTimer !== null) window.clearTimeout(awayTimer);
      document.removeEventListener('visibilitychange', handleVisibility);
    };
  }, [phase, settings.strictMode, finishSession]);

  // Cross-device active state poll (every 2m while authenticated & tab visible)
  useEffect(() => {
    if (!isAuthenticated || !settings.syncAcrossDevices) return;
    const interval = window.setInterval(async () => {
      if (phase !== 'idle') return;
      if (typeof document !== 'undefined' && document.visibilityState !== 'visible') return;
      if (typeof navigator !== 'undefined' && !navigator.onLine) return;
      try {
        const res = await api.get<{ activeState: ActiveFocusState }>('/api/focus/active-state');
        const remote = res.activeState;
        if (
          remote &&
          remote.status === 'running' &&
          remote.startedAt &&
          remote.deviceId !== DEVICE_ID
        ) {
          const remoteStartMs = new Date(remote.startedAt).getTime();
          if (!Number.isNaN(remoteStartMs) && Date.now() - remoteStartMs < 8 * 3600 * 1000) {
            startedAtMsRef.current = remoteStartMs;
            accumulatedPausedMsRef.current = (remote.accumulatedPausedSeconds || 0) * 1000;
            setModeState(remote.mode);
            setPlannedMinutesState(Math.max(1, Math.round(remote.plannedSeconds / 60)));
            setPhase('running');
            void qc.invalidateQueries({ queryKey: FOCUS_KEYS.all });
          }
        }
      } catch {
        // Ignore transient sync error
      }
    }, 120_000);
    return () => window.clearInterval(interval);
  }, [isAuthenticated, settings.syncAcrossDevices, phase, qc]);

  const openPipWindow = useCallback(async () => {
    const docPip = (window as unknown as {
      documentPictureInPicture?: {
        requestWindow: (opts: { width: number; height: number }) => Promise<Window>;
      };
    }).documentPictureInPicture;

    if (!docPip) {
      toast('Mini-Player Active', {
        description: 'Document PiP requires Chrome/Edge 116+. Using floating in-app dock instead.',
      });
      return;
    }

    try {
      const pipWin = await docPip.requestWindow({
        width: settings.floatingWindowStyle === 'compact' ? 230 : 300,
        height: settings.floatingWindowStyle === 'ring' ? 190 : 124,
      });
      pipWindowRef.current = pipWin;
      setIsPipOpen(true);

      const circ = 2 * Math.PI * 24;
      pipWin.document.head.innerHTML = `
        <title>LifeSolver Focus</title>
        <style>
          * { box-sizing: border-box; margin: 0; padding: 0; font-family: -apple-system, BlinkMacSystemFont, "Plus Jakarta Sans", system-ui, sans-serif; }
          body { background: #09090b; color: #f8fafc; height: 100vh; display: flex; align-items: center; justify-content: space-between; padding: 14px 18px; border: 1px solid rgba(139,92,246,0.28); overflow: hidden; }
          .left { display: flex; align-items: center; gap: 12px; min-width: 0; }
          .meta { display: flex; flex-direction: column; gap: 2px; min-width: 0; }
          .label { font-size: 11px; color: #a1a1aa; text-transform: uppercase; letter-spacing: 0.08em; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; max-width: 135px; }
          .clock { font-size: 28px; font-weight: 700; font-variant-numeric: tabular-nums; letter-spacing: -0.02em; }
          .controls { display: flex; gap: 8px; }
          button { cursor: pointer; border: 1px solid rgba(255,255,255,0.12); background: rgba(139,92,246,0.2); color: #fff; border-radius: 999px; width: 34px; height: 34px; font-size: 12px; font-weight: 600; transition: transform 120ms ease, background 150ms ease; }
          button:hover { background: rgba(139,92,246,0.4); }
          button:active { transform: scale(0.92); }
          .stop { background: rgba(244,63,94,0.18); border-color: rgba(244,63,94,0.3); }
        </style>
      `;

      pipWin.document.body.innerHTML = `
        <div class="left">
          <svg width="56" height="56" viewBox="0 0 56 56">
            <circle cx="28" cy="28" r="24" fill="none" stroke="rgba(255,255,255,0.1)" stroke-width="4" />
            <circle id="ls-pip-ring-progress" cx="28" cy="28" r="24" fill="none" stroke="${activeColor}" stroke-width="4" stroke-linecap="round" stroke-dasharray="${circ}" stroke-dashoffset="${circ * (1 - progressFraction)}" transform="rotate(-90 28 28)" />
          </svg>
          <div class="meta">
            <div id="ls-pip-label" class="label">${activeLabel}</div>
            <div id="ls-pip-clock" class="clock">${formatClock(remainingSeconds)}</div>
          </div>
        </div>
        <div class="controls">
          <button id="ls-pip-toggle" title="Pause / Resume">${phase === 'paused' ? '▶' : '❚❚'}</button>
          <button id="ls-pip-stop" class="stop" title="Stop">■</button>
        </div>
      `;

      pipWin.document.getElementById('ls-pip-toggle')?.addEventListener('click', () => {
        if (phase === 'running' || phase === 'break') {
          pauseSession();
        } else if (phase === 'paused') {
          resumeSession();
        }
      });
      pipWin.document.getElementById('ls-pip-stop')?.addEventListener('click', () => {
        void finishSession(false);
        pipWin.close();
      });
      pipWin.addEventListener('pagehide', () => {
        pipWindowRef.current = null;
        setIsPipOpen(false);
      });
    } catch {
      setIsPipOpen(false);
    }
  }, [settings.floatingWindowStyle, activeColor, progressFraction, activeLabel, remainingSeconds, phase, finishSession]);

  const startSession = useCallback(
    (overrideTimer?: FocusTimer) => {
      if (overrideTimer) {
        setSelectedTimerId(overrideTimer.id);
        setModeState(overrideTimer.mode);
        setPlannedMinutesState(overrideTimer.defaultMinutes);
      }

      sessionIdRef.current = `ses_${crypto.randomUUID().slice(0, 10)}`;
      startedAtMsRef.current = Date.now();
      pausedAtMsRef.current = null;
      accumulatedPausedMsRef.current = 0;
      setElapsedSeconds(0);
      setInterruptions(0);
      setCompletionReceipt(null);
      setPhase('running');
      focusSfx.playStartChime();

      // Re-apply active soundscape mix if any (inside user gesture so Web Audio API unlocks)
      soundscapeEngine.setMuted(isSoundMuted);
      if (Object.values(soundMix).some((v) => v > 0.01)) {
        soundscapeEngine.applyMix(soundMix);
      }

      pushServerActiveState('running', {
        startedAt: new Date(startedAtMsRef.current).toISOString(),
        pausedAt: null,
      });

      if (settings.autoFloatingWindow) {
        void openPipWindow();
      }
    },
    [soundMix, pushServerActiveState, settings.autoFloatingWindow, openPipWindow]
  );

  const startStudyFocus = useCallback(
    (opts: {
      mindNoteId: string | null;
      title: string;
      minutes: number;
      mode: FocusMode;
      presetId?: string;
    }) => {
      const studyTimer =
        timers.find((t) => t.name.toLowerCase().includes('study')) ??
        timers.find((t) => t.icon === 'book-open') ??
        null;

      setSelectedTimerId(studyTimer?.id ?? null);
      setLinkedTask(null);
      setLinkedMindNote({ id: opts.mindNoteId || `study_${Date.now()}`, title: opts.title });
      setModeState(opts.mode);
      setPlannedMinutesState(Math.max(1, Math.min(360, opts.minutes)));

      const preset = opts.presetId
        ? STUDY_SOUND_PRESETS.find((p) => p.id === opts.presetId)
        : undefined;
      const nextMix: Record<string, number> = {};
      if (preset) {
        soundscapeEngine.setMuted(false);
        setIsSoundMuted(false);
        SOUND_LAYERS.forEach((layer) => {
          const vol = preset.mix[layer.id] ?? 0;
          nextMix[layer.id] = vol;
          soundscapeEngine.setLayerVolume(layer.id, vol);
        });
        setSoundMix(nextMix);
      } else if (Object.values(soundMix).some((v) => v > 0.01)) {
        soundscapeEngine.setMuted(isSoundMuted);
        soundscapeEngine.applyMix(soundMix);
      }

      sessionIdRef.current = `ses_${crypto.randomUUID().slice(0, 10)}`;
      startedAtMsRef.current = Date.now();
      pausedAtMsRef.current = null;
      accumulatedPausedMsRef.current = 0;
      setElapsedSeconds(0);
      setInterruptions(0);
      setCompletionReceipt(null);
      setPhase('running');
      focusSfx.playStartChime();

      if (isAuthenticated && settings.syncAcrossDevices) {
        syncActiveState.mutate({
          sessionId: sessionIdRef.current,
          status: 'running',
          mode: opts.mode,
          timerId: studyTimer?.id ?? null,
          taskId: null,
          mindNoteId: opts.mindNoteId ?? null,
          label: opts.title || 'Study Focus',
          startedAt: new Date(startedAtMsRef.current).toISOString(),
          pausedAt: null,
          accumulatedPausedSeconds: 0,
          plannedSeconds: Math.max(60, opts.minutes * 60),
          strictMode: settings.strictMode,
          deviceId: DEVICE_ID,
        });
      }
    },
    [timers, isAuthenticated, settings.syncAcrossDevices, settings.strictMode, syncActiveState]
  );

  const pauseSession = useCallback(() => {
    if (phase !== 'running' && phase !== 'break') return;
    pausedAtMsRef.current = Date.now();
    setPhase('paused');
    focusSfx.playStopThud();
    pushServerActiveState('paused', {
      pausedAt: new Date(pausedAtMsRef.current).toISOString(),
    });
  }, [phase, pushServerActiveState]);

  const resumeSession = useCallback(() => {
    if (phase !== 'paused') return;
    if (pausedAtMsRef.current !== null) {
      accumulatedPausedMsRef.current += Date.now() - pausedAtMsRef.current;
      pausedAtMsRef.current = null;
    }
    setPhase('running');
    focusSfx.playPop(true);
    pushServerActiveState('running', { pausedAt: null });
  }, [phase, pushServerActiveState]);

  const stopSession = useCallback(
    async (markAbandoned = false) => {
      await finishSession(markAbandoned);
    },
    [finishSession]
  );

  const startBreak = useCallback(
    (minutes?: number) => {
      const mins = minutes ?? settings.shortBreakMinutes;
      breakTargetSecondsRef.current = mins * 60;
      startedAtMsRef.current = Date.now();
      pausedAtMsRef.current = null;
      accumulatedPausedMsRef.current = 0;
      setElapsedSeconds(0);
      setCompletionReceipt(null);
      setPhase('break');
      focusSfx.playStartChime();
    },
    [settings.shortBreakMinutes]
  );

  const skipBreak = useCallback(() => {
    setPhase('idle');
    setElapsedSeconds(0);
    startedAtMsRef.current = null;
    pausedAtMsRef.current = null;
    accumulatedPausedMsRef.current = 0;
    focusSfx.playPop(false);
  }, []);

  const setMode = useCallback(
    (nextMode: FocusMode) => {
      if (phase !== 'idle') return;
      focusSfx.playTick(1400);
      setModeState(nextMode);
    },
    [phase]
  );

  const setPlannedMinutes = useCallback(
    (mins: number) => {
      const clamped = Math.min(360, Math.max(1, Math.round(mins)));
      setPlannedMinutesState(clamped);
      focusSfx.playPop(true);
    },
    []
  );

  const selectTimer = useCallback(
    (timer: FocusTimer | null) => {
      setSelectedTimerId(timer?.id ?? null);
      if (timer && phase === 'idle') {
        setModeState(timer.mode);
        setPlannedMinutesState(timer.defaultMinutes);
      }
      focusSfx.playPop(true);
    },
    [phase]
  );

  const addFocusNote = useCallback((text: string) => {
    const clean = text.trim();
    if (!clean) return;
    setFocusNotes((prev) => [clean, ...prev]);
    focusSfx.playPop(true);
  }, []);

  const removeFocusNote = useCallback((index: number) => {
    setFocusNotes((prev) => prev.filter((_, i) => i !== index));
    focusSfx.playTick(900);
  }, []);

  const clearFocusNotes = useCallback(() => setFocusNotes([]), []);

  const updateSettings = useCallback(
    async (partial: Partial<FocusSettings>) => {
      await mutateSettings.mutateAsync(partial);
    },
    [mutateSettings]
  );

  const setSoundVolume = useCallback((layerId: SoundLayerId, volume: number) => {
    soundscapeEngine.setLayerVolume(layerId, volume);
    setSoundMix((prev) => ({ ...prev, [layerId]: volume }));
  }, []);

  const applySoundPreset = useCallback((presetId: string) => {
    const preset = STUDY_SOUND_PRESETS.find((p) => p.id === presetId);
    if (!preset) return;
    focusSfx.playPop(true);
    const nextMix: Record<string, number> = {};
    SOUND_LAYERS.forEach((layer) => {
      const vol = preset.mix[layer.id] ?? 0;
      nextMix[layer.id] = vol;
      soundscapeEngine.setLayerVolume(layer.id, vol);
    });
    setSoundMix(nextMix);
  }, []);

  const toggleSoundMute = useCallback(() => {
    const next = !isSoundMuted;
    soundscapeEngine.setMuted(next);
    setIsSoundMuted(next);
    focusSfx.playPop(!next);
  }, [isSoundMuted]);

  const activeSoundCount = useMemo(
    () => Object.values(soundMix).filter((v) => v > 0.01).length,
    [soundMix]
  );

  const dismissCompletionReceipt = useCallback(() => {
    setCompletionReceipt(null);
  }, []);

  const rateCompletedSession = useCallback(
    async (rating: 1 | 2 | 3, markTaskDone = false) => {
      if (!completionReceipt) return;
      await updateSession.mutateAsync({
        id: completionReceipt.session.id,
        flowRating: rating,
      });
      if (markTaskDone && completionReceipt.linkedTaskId) {
        await api.patch(`/api/planner/tasks/${encodeURIComponent(completionReceipt.linkedTaskId)}`, {
          status: 'done',
        });
        void qc.invalidateQueries({ queryKey: ['planner'] });
      }
      focusSfx.playPop(true);
      setCompletionReceipt(null);
      toast.success('Flow feedback saved');
    },
    [completionReceipt, updateSession, qc]
  );

  const value: FocusContextValue = {
    phase,
    mode,
    setMode,
    plannedMinutes,
    setPlannedMinutes,
    elapsedSeconds,
    remainingSeconds,
    progressFraction,
    completedCycles,
    activeTimer,
    selectTimer,
    linkedTask,
    setLinkedTask,
    linkedMindNote,
    setLinkedMindNote,
    activeLabel,
    activeColor,
    focusNotes,
    addFocusNote,
    removeFocusNote,
    clearFocusNotes,
    interruptions,
    isZenFullscreen,
    setZenFullscreen,
    isPipOpen,
    openPipWindow,
    closePipWindow,
    settings,
    updateSettings,
    timers,
    soundMix,
    setSoundVolume,
    applySoundPreset,
    isSoundMuted,
    toggleSoundMute,
    activeSoundCount,
    startSession,
    startStudyFocus,
    pauseSession,
    resumeSession,
    stopSession,
    startBreak,
    skipBreak,
    completionReceipt,
    dismissCompletionReceipt,
    rateCompletedSession,
  };

  return <FocusContext.Provider value={value}>{children}</FocusContext.Provider>;
};

export function useFocusEngine(): FocusContextValue {
  const ctx = useContext(FocusContext);
  if (!ctx) {
    throw new Error('useFocusEngine must be used inside <FocusProvider>');
  }
  return ctx;
}
