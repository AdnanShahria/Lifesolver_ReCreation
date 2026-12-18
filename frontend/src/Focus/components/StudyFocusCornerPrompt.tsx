import React, { useEffect, useState } from 'react';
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
import { FlipCounter, MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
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
}

const QUICK_DURATIONS: Array<{ label: string; minutes: number; mode: FocusMode }> = [
  { label: '25m', minutes: 25, mode: 'pomodoro' },
  { label: '40m', minutes: 40, mode: 'pomodoro' },
  { label: '60m', minutes: 60, mode: 'pomodoro' },
  { label: 'Stopwatch', minutes: 25, mode: 'stopwatch' },
];

export const StudyFocusCornerPrompt: React.FC<StudyFocusCornerPromptProps> = ({
  studyContext,
}) => {
  const {
    phase,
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

  const contextKey = studyContext ? `${studyContext.kind}:${studyContext.id ?? studyContext.title}` : null;

  // Reset dismissal when opening a different note / study deck
  useEffect(() => {
    if (!studyContext) {
      setShowAudioMixer(false);
    }
  }, [contextKey, studyContext]);

  const isRunning = phase !== 'idle';
  const showIdlePrompt = !isRunning && Boolean(studyContext) && dismissedKey !== contextKey;
  const showActiveCapsule = isRunning;
  const visible = showIdlePrompt || showActiveCapsule;

  const chosenDuration = QUICK_DURATIONS[selectedDurationIdx] ?? QUICK_DURATIONS[0];
  const circ = 2 * Math.PI * 14;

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
  };

  return (
    <AnimatePresence>
      {visible && (
        <motion.div
          key={showActiveCapsule ? 'active-study-focus' : 'idle-study-prompt'}
          initial={{ opacity: 0, y: 24, scale: 0.94, filter: 'blur(4px)' }}
          animate={{ opacity: 1, y: 0, scale: 1, filter: 'blur(0px)' }}
          exit={{ opacity: 0, y: 20, scale: 0.94, filter: 'blur(4px)' }}
          transition={{ type: 'spring', stiffness: 380, damping: 28 }}
          className="fixed bottom-4 right-4 sm:bottom-5 sm:right-5 z-[115] max-w-[340px] w-[calc(100vw-2rem)] sm:w-auto select-none"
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
                  className="rounded-xl bg-gradient-to-r from-violet-600 to-indigo-600 px-4 py-2 text-xs font-semibold text-white shadow-lg shadow-violet-600/30"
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
                    className="w-[310px] rounded-2xl border border-violet-500/35 bg-zinc-950/95 text-zinc-100 p-3.5 shadow-2xl backdrop-blur-xl"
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
                  <div className="max-w-[115px] truncate text-[10px] font-semibold uppercase tracking-wider text-zinc-400">
                    {activeLabel}
                  </div>
                  <div className="font-mono text-sm font-bold tabular-nums leading-tight">
                    <FlipCounter value={formatClock(remainingSeconds)} />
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
              </div>
            </div>
          )}
        </motion.div>
      )}
    </AnimatePresence>
  );
};
