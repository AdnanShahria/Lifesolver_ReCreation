import React, { useCallback, useEffect, useRef, useState } from 'react';
import { AnimatePresence, motion } from 'motion/react';
import {
  Headphones,
  Pause,
  Play,
  SlidersHorizontal,
  Sparkles,
  Square,
  Timer,
  Volume2,
  VolumeX,
  X,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
import { focusSfx } from '../audio/focusSfx';
import { SOUND_LAYERS, STUDY_SOUND_PRESETS } from '../audio/soundscapeEngine';
import { useFocusEngine } from '../context/FocusContext';
import { formatClock, type FocusMode } from '../types';
import { BenchoWakeSlider } from './FocusPrimitives';

export interface StudyFocusContextInfo {
  id: string | null;
  title: string;
  kind: 'note' | 'canvas' | 'flashcards' | 'mcq';
}

interface StudyFocusCornerPromptProps {
  studyContext: StudyFocusContextInfo | null;
  reopenTrigger?: number;
}

type DockEdge = 'top' | 'bottom' | 'left' | 'right';

const INACTIVITY_DOCK_MS = 7000;
const EDGE_MARGIN = 16;

const QUICK_DURATIONS: Array<{ label: string; minutes: number; mode: FocusMode }> = [
  { label: '25m', minutes: 25, mode: 'pomodoro' },
  { label: '40m', minutes: 40, mode: 'pomodoro' },
  { label: '60m', minutes: 60, mode: 'pomodoro' },
  { label: 'Stopwatch', minutes: 25, mode: 'stopwatch' },
];

export const StudyFocusCornerPrompt: React.FC<StudyFocusCornerPromptProps> = ({
  studyContext,
  reopenTrigger,
}) => {
  const {
    phase,
    mode,
    remainingSeconds,
    progressFraction,
    activeLabel,
    activeColor,
    soundMix,
    setSoundVolume,
    applySoundPreset,
    isSoundMuted,
    toggleSoundMute,
    activeSoundCount,
    startStudyFocus,
    pauseSession,
    resumeSession,
    stopSession,
  } = useFocusEngine();

  const [dismissedKey, setDismissedKey] = useState<string | null>(null);
  const [selectedDurationIdx, setSelectedDurationIdx] = useState<number>(0);
  const [selectedPresetId, setSelectedPresetId] = useState<string>('deep_sanctuary');
  const [showAudioMixer, setShowAudioMixer] = useState<boolean>(false);

  // Magnetic 4-edge docking & dragging state
  const [dockedEdge, setDockedEdge] = useState<DockEdge | null>(null);
  const [position, setPosition] = useState<{ x: number; y: number } | null>(null);
  const positionRef = useRef<{ x: number; y: number } | null>(null);
  useEffect(() => {
    positionRef.current = position;
  }, [position]);
  const [isDragging, setIsDragging] = useState(false);
  const [stopwatchPing, setStopwatchPing] = useState(false);
  const [manualFloatLocked, setManualFloatLocked] = useState(false);

  const cardRef = useRef<HTMLDivElement | null>(null);
  const inactivityTimerRef = useRef<number | null>(null);
  const isHoveringRef = useRef(false);
  const lastReopenTriggerRef = useRef<number | undefined>(reopenTrigger);
  const dragStateRef = useRef<{
    pointerId: number;
    startX: number;
    startY: number;
    origX: number;
    origY: number;
    moved: boolean;
  } | null>(null);
  const dockPullRef = useRef<{
    pointerId: number;
    startX: number;
    startY: number;
    pulled: boolean;
  } | null>(null);

  const contextKey = studyContext ? `${studyContext.kind}:${studyContext.id ?? studyContext.title}` : null;

  const isRunning = phase !== 'idle';
  const showIdlePrompt = !isRunning && Boolean(studyContext) && dismissedKey !== contextKey;
  const showActiveCapsule = isRunning;
  const visible = showIdlePrompt || showActiveCapsule;

  const clampPosition = useCallback((x: number, y: number) => {
    const rect = cardRef.current?.getBoundingClientRect();
    const w = rect?.width ?? 320;
    const h = rect?.height ?? (showActiveCapsule ? 60 : 250);
    const maxX = Math.max(EDGE_MARGIN, window.innerWidth - w - EDGE_MARGIN);
    const maxY = Math.max(EDGE_MARGIN, window.innerHeight - h - EDGE_MARGIN);
    return {
      x: Math.min(maxX, Math.max(EDGE_MARGIN, x)),
      y: Math.min(maxY, Math.max(EDGE_MARGIN, y)),
    };
  }, [showActiveCapsule]);

  const clearInactivityTimer = useCallback(() => {
    if (inactivityTimerRef.current !== null) {
      window.clearTimeout(inactivityTimerRef.current);
      inactivityTimerRef.current = null;
    }
  }, []);

  const dockToNearestEdge = useCallback(() => {
    const rect = cardRef.current?.getBoundingClientRect();
    if (!rect) {
      setDockedEdge('right');
      return;
    }
    const cxPt = rect.left + rect.width / 2;
    const cyPt = rect.top + rect.height / 2;
    const dists: Array<{ edge: DockEdge; d: number }> = [
      { edge: 'top', d: cyPt },
      { edge: 'bottom', d: Math.max(0, window.innerHeight - cyPt) },
      { edge: 'left', d: cxPt },
      { edge: 'right', d: Math.max(0, window.innerWidth - cxPt) },
    ];
    dists.sort((a, b) => a.d - b.d);
    setShowAudioMixer(false);
    setDockedEdge(dists[0].edge);
  }, []);

  const resetInactivityTimer = useCallback(() => {
    clearInactivityTimer();
    if (!visible || dockedEdge !== null || showAudioMixer || isDragging || manualFloatLocked) return;
    inactivityTimerRef.current = window.setTimeout(() => {
      inactivityTimerRef.current = null;
      if (isHoveringRef.current || dragStateRef.current || manualFloatLocked) return;
      dockToNearestEdge();
    }, INACTIVITY_DOCK_MS);
  }, [clearInactivityTimer, visible, dockedEdge, showAudioMixer, isDragging, manualFloatLocked, dockToNearestEdge]);

  // Reset dismissal when opening a different note / study deck
  useEffect(() => {
    if (!studyContext) {
      setShowAudioMixer(false);
    }
  }, [contextKey, studyContext]);

  // Handle external reopenTrigger (e.g., toolbar Timer button)
  useEffect(() => {
    if (reopenTrigger === undefined) return;
    if (lastReopenTriggerRef.current === reopenTrigger) return;
    lastReopenTriggerRef.current = reopenTrigger;
    setDismissedKey(null);
    setDockedEdge(null);
    focusSfx.playPop(true);
    resetInactivityTimer();
  }, [reopenTrigger, resetInactivityTimer]);

  // Keep position inside viewport on resize
  useEffect(() => {
    const onResize = () => {
      setPosition((prev) => (prev ? clampPosition(prev.x, prev.y) : prev));
    };
    window.addEventListener('resize', onResize);
    return () => window.removeEventListener('resize', onResize);
  }, [clampPosition]);

  // Start/reset 7-second inactivity auto-dock timer when visible
  useEffect(() => {
    if (visible && dockedEdge === null && !showAudioMixer && !isDragging) {
      resetInactivityTimer();
    } else {
      clearInactivityTimer();
    }
    return () => clearInactivityTimer();
  }, [visible, dockedEdge, showAudioMixer, isDragging, resetInactivityTimer, clearInactivityTimer]);

  // Subtle white dot ping every 7 seconds when docked in Stopwatch mode
  useEffect(() => {
    if (!dockedEdge || mode !== 'stopwatch' || !visible) {
      setStopwatchPing(false);
      return;
    }
    const triggerPing = () => {
      setStopwatchPing(true);
      window.setTimeout(() => setStopwatchPing(false), 1200);
    };
    triggerPing();
    const id = window.setInterval(triggerPing, INACTIVITY_DOCK_MS);
    return () => window.clearInterval(id);
  }, [dockedEdge, mode, visible]);

  const handleCardPointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    const target = e.target as HTMLElement | null;
    if (target?.closest('button, input, textarea, select, [role="slider"]')) {
      resetInactivityTimer();
      return;
    }
    const rect = cardRef.current?.getBoundingClientRect();
    const origX = position?.x ?? rect?.left ?? Math.max(EDGE_MARGIN, window.innerWidth - 340);
    const origY = position?.y ?? rect?.top ?? Math.max(EDGE_MARGIN, window.innerHeight - 120);
    e.currentTarget.setPointerCapture(e.pointerId);
    dragStateRef.current = {
      pointerId: e.pointerId,
      startX: e.clientX,
      startY: e.clientY,
      origX,
      origY,
      moved: false,
    };
    clearInactivityTimer();
    setIsDragging(true);
  };

  const handleCardPointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    const ds = dragStateRef.current;
    if (!ds || ds.pointerId !== e.pointerId) return;
    const dx = e.clientX - ds.startX;
    const dy = e.clientY - ds.startY;
    if (Math.abs(dx) > 5 || Math.abs(dy) > 5) {
      ds.moved = true;
    }
    if (ds.moved) {
      setPosition(clampPosition(ds.origX + dx, ds.origY + dy));
    }
  };

  const handleCardPointerUp = (e: React.PointerEvent<HTMLDivElement>) => {
    const ds = dragStateRef.current;
    if (!ds || ds.pointerId !== e.pointerId) return;
    const wasMoved = ds.moved;
    dragStateRef.current = null;
    setIsDragging(false);
    try {
      e.currentTarget.releasePointerCapture(e.pointerId);
    } catch {
      // ignore
    }
    if (wasMoved) {
      setManualFloatLocked(true);
    }
    resetInactivityTimer();
  };

  const handleDockTabPointerDown = (e: React.PointerEvent<HTMLButtonElement>) => {
    e.currentTarget.setPointerCapture(e.pointerId);
    dockPullRef.current = {
      pointerId: e.pointerId,
      startX: e.clientX,
      startY: e.clientY,
      pulled: false,
    };
  };

  const handleDockTabPointerMove = (e: React.PointerEvent<HTMLButtonElement>) => {
    const dp = dockPullRef.current;
    if (!dp || dp.pointerId !== e.pointerId || !dockedEdge) return;
    const dx = e.clientX - dp.startX;
    const dy = e.clientY - dp.startY;
    const threshold = 14;
    const pulledOutward =
      (dockedEdge === 'left' && dx > threshold) ||
      (dockedEdge === 'right' && dx < -threshold) ||
      (dockedEdge === 'top' && dy > threshold) ||
      (dockedEdge === 'bottom' && dy < -threshold);
    if (pulledOutward && !dp.pulled) {
      dp.pulled = true;
      setDockedEdge(null);
      setManualFloatLocked(true);
      setPosition(clampPosition(e.clientX - 120, e.clientY - 28));
      focusSfx.playPop(true);
      return;
    }
    // Allow sliding along the edge before pulling outward
    if (!dp.pulled && (Math.abs(dx) > 6 || Math.abs(dy) > 6)) {
      const next = clampPosition(
        (positionRef.current?.x ?? e.clientX) + (dockedEdge === 'top' || dockedEdge === 'bottom' ? dx : 0),
        (positionRef.current?.y ?? e.clientY) + (dockedEdge === 'left' || dockedEdge === 'right' ? dy : 0),
      );
      positionRef.current = next;
      setPosition(next);
      dp.startX = e.clientX;
      dp.startY = e.clientY;
    }
  };

  const handleDockTabPointerUp = (e: React.PointerEvent<HTMLButtonElement>) => {
    const dp = dockPullRef.current;
    if (!dp || dp.pointerId !== e.pointerId) return;
    const wasPulled = dp.pulled;
    dockPullRef.current = null;
    try {
      e.currentTarget.releasePointerCapture(e.pointerId);
    } catch {
      // ignore
    }
    if (!wasPulled) {
      // Tap to expand smoothly into freely floating mode
      setDockedEdge(null);
      setPosition((prev) => (prev ? clampPosition(prev.x, prev.y) : prev));
      focusSfx.playPop(true);
      resetInactivityTimer();
    }
  };

  const chosenDuration = QUICK_DURATIONS[selectedDurationIdx] ?? QUICK_DURATIONS[0];
  const circ = 2 * Math.PI * 14;
  const clampedProgress = Math.max(0, Math.min(1, progressFraction || 0));
  const isStopwatchMode = mode === 'stopwatch';

  const handleStart = () => {
    if (!studyContext) return;
    startStudyFocus({
      mindNoteId: studyContext.id,
      title: studyContext.title || 'Study Session',
      minutes: chosenDuration.minutes,
      mode: chosenDuration.mode,
      presetId: selectedPresetId,
    });
    setShowAudioMixer(false);
    resetInactivityTimer();
  };

  const dockHandleStyle: React.CSSProperties = (() => {
    if (!dockedEdge) return {};
    if (dockedEdge === 'left') {
      const top = position ? Math.min(window.innerHeight - 120, Math.max(24, position.y)) : undefined;
      return {
        left: 0,
        top: top !== undefined ? top : '50%',
        transform: top !== undefined ? undefined : 'translateY(-50%)',
      };
    }
    if (dockedEdge === 'right') {
      const top = position ? Math.min(window.innerHeight - 120, Math.max(24, position.y)) : undefined;
      return {
        right: 0,
        top: top !== undefined ? top : '50%',
        transform: top !== undefined ? undefined : 'translateY(-50%)',
      };
    }
    if (dockedEdge === 'top') {
      const left = position ? Math.min(window.innerWidth - 140, Math.max(24, position.x)) : undefined;
      return {
        top: 0,
        left: left !== undefined ? left : '50%',
        transform: left !== undefined ? undefined : 'translateX(-50%)',
      };
    }
    const left = position ? Math.min(window.innerWidth - 140, Math.max(24, position.x)) : undefined;
    return {
      bottom: 0,
      left: left !== undefined ? left : '50%',
      transform: left !== undefined ? undefined : 'translateX(-50%)',
    };
  })();

  const isVerticalEdge = dockedEdge === 'left' || dockedEdge === 'right';

  return (
    <AnimatePresence>
      {visible && dockedEdge !== null && (
        <motion.button
          key={`docked-focus-${dockedEdge}`}
          type="button"
          aria-label="Expand focus timer"
          title="Tap or pull outward to expand focus timer"
          onPointerDown={handleDockTabPointerDown}
          onPointerMove={handleDockTabPointerMove}
          onPointerUp={handleDockTabPointerUp}
          onPointerCancel={handleDockTabPointerUp}
          initial={{ opacity: 0, scale: 0.7 }}
          animate={{ opacity: 1, scale: 1 }}
          exit={{ opacity: 0, scale: 0.7 }}
          transition={{ type: 'spring', stiffness: 420, damping: 30 }}
          style={dockHandleStyle}
          className={cx(
            'fixed z-115 flex items-center justify-center bg-zinc-950/88 border-white/20 backdrop-blur-xl shadow-2xl cursor-pointer select-none transition-colors hover:bg-zinc-900',
            dockedEdge === 'left' && 'w-3 h-28 rounded-r-full border-y border-r',
            dockedEdge === 'right' && 'w-3 h-28 rounded-l-full border-y border-l',
            dockedEdge === 'top' && 'h-3 w-28 rounded-b-full border-x border-b',
            dockedEdge === 'bottom' && 'h-3 w-28 rounded-t-full border-x border-t',
          )}
        >
          {isStopwatchMode ? (
            <span className="relative flex size-2 items-center justify-center">
              {stopwatchPing && (
                <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-white opacity-80" />
              )}
              <span
                className={cx(
                  'relative inline-flex size-1.5 rounded-full bg-white transition-transform duration-500',
                  stopwatchPing ? 'scale-125 opacity-100' : 'opacity-70',
                )}
              />
            </span>
          ) : isVerticalEdge ? (
            <div className="relative h-20 w-0.5 overflow-hidden rounded-full bg-white/20">
              <div
                style={{ height: `${Math.round(clampedProgress * 100)}%` }}
                className="absolute bottom-0 inset-x-0 rounded-full bg-white shadow-[0_0_8px_rgba(255,255,255,0.8)] transition-all duration-500"
              />
            </div>
          ) : (
            <div className="relative w-20 h-0.5 overflow-hidden rounded-full bg-white/20">
              <div
                style={{ width: `${Math.round(clampedProgress * 100)}%` }}
                className="absolute left-0 inset-y-0 rounded-full bg-white shadow-[0_0_8px_rgba(255,255,255,0.8)] transition-all duration-500"
              />
            </div>
          )}
        </motion.button>
      )}

      {visible && dockedEdge === null && (
        <motion.div
          ref={cardRef}
          key={showActiveCapsule ? 'active-study-focus' : 'idle-study-prompt'}
          initial={{ opacity: 0, y: 24, scale: 0.94, filter: 'blur(4px)' }}
          animate={{ opacity: 1, y: 0, scale: 1, filter: 'blur(0px)' }}
          exit={{ opacity: 0, y: 20, scale: 0.94, filter: 'blur(4px)' }}
          transition={{ type: 'spring', stiffness: 380, damping: 28 }}
          onPointerEnter={() => {
            isHoveringRef.current = true;
            clearInactivityTimer();
          }}
          onPointerLeave={() => {
            isHoveringRef.current = false;
            resetInactivityTimer();
          }}
          onPointerDown={handleCardPointerDown}
          onPointerMove={handleCardPointerMove}
          onPointerUp={handleCardPointerUp}
          onPointerCancel={handleCardPointerUp}
          style={
            position
              ? { left: position.x, top: position.y, right: 'auto', bottom: 'auto' }
              : undefined
          }
          className={cx(
            'fixed z-115 max-w-85 w-[calc(100vw-2rem)] sm:w-auto select-none touch-none',
            !position && 'bottom-4 right-4 sm:bottom-5 sm:right-5',
            isDragging ? 'cursor-grabbing' : 'cursor-grab',
          )}
        >
          {showIdlePrompt && studyContext ? (
            <div className="rounded-2xl border border-violet-500/35 bg-zinc-950/92 text-zinc-100 p-4 shadow-2xl backdrop-blur-xl">
              <div className="flex items-start justify-between gap-2">
                <div className="flex items-center gap-2 min-w-0">
                  <div className="flex size-8 shrink-0 items-center justify-center rounded-xl bg-violet-500/20 text-violet-300 border border-violet-500/30">
                    <Timer className="size-4" />
                  </div>
                  <div className="min-w-0">
                    <div className="text-xs font-bold text-white leading-tight">
                      Do you want to open a focus session?
                    </div>
                    <div className="truncate text-[11px] text-zinc-400 mt-0.5">
                      Studying: {studyContext.title}
                    </div>
                  </div>
                </div>
                <button
                  type="button"
                  aria-label="Dismiss focus prompt"
                  onClick={() => {
                    focusSfx.playTick(900, 0.03);
                    setDismissedKey(contextKey);
                  }}
                  className="p-1 rounded-lg text-zinc-400 hover:text-white hover:bg-white/10 cursor-pointer"
                >
                  <X className="size-3.5" />
                </button>
              </div>

              {/* Duration Pills */}
              <div className="mt-3 grid grid-cols-4 gap-1.5">
                {QUICK_DURATIONS.map((opt, idx) => (
                  <button
                    key={opt.label}
                    type="button"
                    onClick={() => {
                      focusSfx.playTick(1280, 0.03);
                      setSelectedDurationIdx(idx);
                      resetInactivityTimer();
                    }}
                    className={cx(
                      'td-pressable rounded-lg border py-1.5 text-[11px] font-semibold cursor-pointer',
                      selectedDurationIdx === idx
                        ? 'border-violet-500/70 bg-violet-500/22 text-violet-200'
                        : 'border-white/10 bg-white/5 text-zinc-300 hover:bg-white/10'
                    )}
                  >
                    {opt.label}
                  </button>
                ))}
              </div>

              {/* Relaxing Official Study Audio Selector */}
              <div className="mt-3">
                <div className="flex items-center justify-between text-[10px] font-semibold uppercase tracking-wider text-zinc-400 mb-1.5">
                  <span className="inline-flex items-center gap-1">
                    <Headphones className="size-3 text-emerald-400" />
                    Relaxing Study Audio
                  </span>
                </div>
                <div className="flex flex-wrap gap-1.5">
                  {STUDY_SOUND_PRESETS.map((preset) => (
                    <button
                      key={preset.id}
                      type="button"
                      title={preset.subtitle}
                      onClick={() => {
                        focusSfx.playPop(true);
                        setSelectedPresetId(preset.id);
                        resetInactivityTimer();
                      }}
                      className={cx(
                        'td-pressable rounded-full border px-2.5 py-1 text-[10px] font-medium cursor-pointer',
                        selectedPresetId === preset.id
                          ? 'border-emerald-500/60 bg-emerald-500/18 text-emerald-200'
                          : 'border-white/10 bg-white/5 text-zinc-300 hover:bg-white/10'
                      )}
                    >
                      {preset.name}
                    </button>
                  ))}
                </div>
              </div>

              {/* Action Row */}
              <div className="mt-3.5 flex items-center justify-between gap-2">
                <button
                  type="button"
                  onClick={() => {
                    focusSfx.playTick(900, 0.03);
                    setDismissedKey(contextKey);
                  }}
                  className="text-[11px] font-medium text-zinc-400 hover:text-zinc-200 px-2 py-1 cursor-pointer"
                >
                  Not now
                </button>
                <MagneticButton
                  onClick={handleStart}
                  className="rounded-xl bg-linear-to-r from-violet-600 to-indigo-600 px-4 py-2 text-xs font-semibold text-white shadow-lg shadow-violet-600/30"
                >
                  <span className="flex items-center gap-1.5">
                    <Play className="size-3.5 fill-current" />
                    Start Focus
                  </span>
                </MagneticButton>
              </div>
            </div>
          ) : (
            /* Active Study Focus Corner Capsule + Expandable Relaxing Sound Mixer */
            <div className="flex flex-col items-end gap-2">
              <AnimatePresence>
                {showAudioMixer && (
                  <motion.div
                    initial={{ opacity: 0, y: 10, scale: 0.96 }}
                    animate={{ opacity: 1, y: 0, scale: 1 }}
                    exit={{ opacity: 0, y: 10, scale: 0.96 }}
                    transition={{ duration: 0.18 }}
                    className="w-77.5 rounded-2xl border border-violet-500/35 bg-zinc-950/95 text-zinc-100 p-3.5 shadow-2xl backdrop-blur-xl"
                  >
                    <div className="flex items-center justify-between mb-2.5">
                      <span className="inline-flex items-center gap-1.5 text-xs font-bold text-white">
                        <Sparkles className="size-3.5 text-emerald-400" />
                        Mind-Relaxing Study Audio
                      </span>
                      <button
                        type="button"
                        onClick={toggleSoundMute}
                        className="flex items-center gap-1 rounded-lg bg-white/8 px-2 py-1 text-[10px] font-semibold text-zinc-200 hover:bg-white/15 cursor-pointer"
                      >
                        {isSoundMuted ? <VolumeX className="size-3" /> : <Volume2 className="size-3" />}
                        {isSoundMuted ? 'Unmute' : 'Mute'}
                      </button>
                    </div>

                    <div className="flex flex-wrap gap-1.5 mb-3">
                      {STUDY_SOUND_PRESETS.map((preset) => (
                        <button
                          key={preset.id}
                          type="button"
                          onClick={() => applySoundPreset(preset.id)}
                          className="td-pressable rounded-full border border-white/12 bg-white/6 px-2.5 py-1 text-[10px] font-medium text-zinc-200 hover:border-emerald-400/50 cursor-pointer"
                        >
                          {preset.name}
                        </button>
                      ))}
                    </div>

                    <div className="max-h-44 overflow-y-auto flex flex-col gap-2 pr-1">
                      {SOUND_LAYERS.slice(0, 6).map((layer) => {
                        const val = soundMix[layer.id] ?? 0;
                        return (
                          <div key={layer.id} className="rounded-xl border border-white/10 bg-white/4 p-2">
                            <div className="flex items-center justify-between text-[11px] mb-1">
                              <span className="font-medium text-zinc-200">{layer.name}</span>
                              <span className="font-mono text-[10px] text-emerald-300 tabular-nums">
                                {Math.round(val * 100)}%
                              </span>
                            </div>
                            <BenchoWakeSlider
                              value={val}
                              onChange={(next) => setSoundVolume(layer.id, next)}
                              color="#10b981"
                              barCount={18}
                              label={layer.name}
                            />
                          </div>
                        );
                      })}
                    </div>
                  </motion.div>
                )}
              </AnimatePresence>

              <div className="flex items-center gap-2.5 rounded-full border border-violet-500/35 bg-zinc-950/94 text-zinc-100 px-3.5 py-2 shadow-2xl backdrop-blur-xl">
                <svg width="34" height="34" viewBox="0 0 34 34" className="shrink-0">
                  <circle cx="17" cy="17" r="14" fill="none" stroke="rgba(255,255,255,0.12)" strokeWidth="3" />
                  <circle
                    cx="17"
                    cy="17"
                    r="14"
                    fill="none"
                    stroke={activeColor}
                    strokeWidth="3"
                    strokeLinecap="round"
                    strokeDasharray={circ}
                    strokeDashoffset={circ * (1 - progressFraction)}
                    transform="rotate(-90 17 17)"
                  />
                </svg>

                <div className="min-w-0 pr-1">
                  <div className="max-w-28.75 truncate text-[10px] font-semibold uppercase tracking-wider text-zinc-400">
                    {activeLabel}
                  </div>
                  <div className="font-mono text-sm font-bold tabular-nums leading-tight">
                    <span className="font-mono font-bold tabular-nums">{formatClock(remainingSeconds)}</span>
                  </div>
                </div>

                <button
                  type="button"
                  onClick={() => {
                    focusSfx.playPop(true);
                    setShowAudioMixer((v) => !v);
                  }}
                  title="Relaxing Study Audio Mixer"
                  className={cx(
                    'td-pressable relative flex size-8 items-center justify-center rounded-full border cursor-pointer',
                    activeSoundCount > 0 && !isSoundMuted
                      ? 'border-emerald-500/50 bg-emerald-500/20 text-emerald-300'
                      : 'border-white/15 bg-white/8 text-zinc-300 hover:bg-white/15'
                  )}
                >
                  <SlidersHorizontal className="size-3.5" />
                </button>

                {phase === 'paused' ? (
                  <button
                    type="button"
                    onClick={resumeSession}
                    title="Resume Study Focus"
                    className="td-pressable flex size-8 items-center justify-center rounded-full bg-violet-600 text-white hover:bg-violet-500 cursor-pointer"
                  >
                    <Play className="size-3.5 fill-current ml-0.5" />
                  </button>
                ) : (
                  <button
                    type="button"
                    onClick={pauseSession}
                    title="Pause Study Focus"
                    className="td-pressable flex size-8 items-center justify-center rounded-full bg-violet-600 text-white hover:bg-violet-500 cursor-pointer"
                  >
                    <Pause className="size-3.5 fill-current" />
                  </button>
                )}

                <button
                  type="button"
                  onClick={() => void stopSession(false)}
                  title="Finish & Save Study Session"
                  className="td-pressable flex size-8 items-center justify-center rounded-full bg-white/10 text-zinc-200 hover:bg-emerald-500/25 hover:text-emerald-300 cursor-pointer"
                >
                  <Square className="size-3 fill-current" />
                </button>

                <button
                  type="button"
                  onClick={() => {
                    focusSfx.playTick(1100, 0.03);
                    setManualFloatLocked(false);
                    dockToNearestEdge();
                  }}
                  title="Dock / Minimize Timer to Edge"
                  className="td-pressable flex size-7 items-center justify-center rounded-full bg-white/6 text-zinc-400 hover:bg-white/15 hover:text-white cursor-pointer"
                >
                  <X className="size-3" />
                </button>
              </div>
            </div>
          )}
        </motion.div>
      )}
    </AnimatePresence>
  );
};
