import React, { useState } from 'react';
import {
  ArrowRight,
  ChevronRight,
  Flame,
  ListTodo,
  Maximize2,
  Music,
  Pause,
  PictureInPicture2,
  Play,
  Plus,
  Send,
  ShieldAlert,
  Sparkles,
  Square,
  Trash2,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { Chip } from '@/components/base/badges/chip';
import { Kbd } from '@/components/base/kbd/kbd';
import { Button } from '@/components/base/buttons/button';
import { toast } from '@/components/base/toast/toast';
import { focusSfx } from '../audio/focusSfx';
import { useFocusEngine } from '../context/FocusContext';
import { useFocusMutations } from '../hooks/useFocusQueries';
import { formatDurationHuman, type FocusMode, type FocusViewTab } from '../types';
import { FocusDial } from '../components/FocusDial';
import { BenchoSlideToConfirm, FocusTimerAvatar } from '../components/FocusPrimitives';

interface FocusTimerStageProps {
  todayMinutes: number;
  streakDays: number;
  onOpenLinker: () => void;
  onOpenSoundscape: () => void;
  onOpenNewTimer: () => void;
  onNavigateView: (view: FocusViewTab) => void;
}

export const FocusTimerStage: React.FC<FocusTimerStageProps> = ({
  todayMinutes,
  streakDays,
  onOpenLinker,
  onOpenSoundscape,
  onOpenNewTimer,
  onNavigateView,
}) => {
  const {
    phase,
    mode,
    setMode,
    plannedMinutes,
    setPlannedMinutes,
    elapsedSeconds,
    remainingSeconds,
    progressFraction,
    activeLabel,
    activeColor,
    activeTimer,
    timers,
    settings,
    updateSettings,
    focusNotes,
    addFocusNote,
    removeFocusNote,
    activeSoundCount,
    isSoundMuted,
    startSession,
    pauseSession,
    resumeSession,
    stopSession,
    skipBreak,
    openPipWindow,
    setZenFullscreen,
  } = useFocusEngine();

  const { parkToTask } = useFocusMutations();
  const [noteOpen, setNoteOpen] = useState(false);
  const [noteInput, setNoteInput] = useState('');

  const handleAddNote = (e: React.FormEvent) => {
    e.preventDefault();
    if (!noteInput.trim()) return;
    addFocusNote(noteInput);
    setNoteInput('');
  };

  const handleConvertNoteToTask = async (idx: number, text: string) => {
    try {
      await parkToTask.mutateAsync({ title: text });
      removeFocusNote(idx);
      focusSfx.playCompleteChime();
      toast.success('Converted to Planner Task', { description: text });
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to create task');
    }
  };

  return (
    <div className="grid grid-cols-1 xl:grid-cols-12 gap-5 items-start">
      {/* Left/Center: Hero Focus Stage */}
      <div className="xl:col-span-8">
        <SpotlightCard
          spotlightColor={`${activeColor}26`}
          className="rounded-3xl border border-border-button-default bg-background-primary-default/85 backdrop-blur-xl shadow-card"
        >
          <div className="p-5 sm:p-8 flex flex-col items-center">
            {/* Top Mode Switcher + Utility Actions */}
            <div className="w-full flex flex-wrap items-center justify-between gap-3 mb-6">
              <SegmentedControl
                selectedKeys={[mode]}
                onSelectionChange={(keys) => {
                  const first = Array.from(keys)[0];
                  if (first) setMode(String(first) as FocusMode);
                }}
                isDisabled={phase !== 'idle'}
              >
                <SegmentedControlItem id="pomodoro">Pomo</SegmentedControlItem>
                <SegmentedControlItem id="stopwatch">Stopwatch</SegmentedControlItem>
                <SegmentedControlItem id="flowtime">Flowtime</SegmentedControlItem>
              </SegmentedControl>

              <div className="flex items-center gap-2">
                {settings.strictMode && (
                  <Chip color="rose" variant="subtle">
                    <ShieldAlert className="size-3 mr-1" />
                    Strict Mode
                  </Chip>
                )}
                <button
                  type="button"
                  onClick={() => void openPipWindow()}
                  title="Floating Window (PiP)"
                  className="td-pressable flex items-center gap-1.5 rounded-full border border-border-button-default bg-background-secondary-default px-3 py-1.5 text-xs font-medium text-text-secondary hover:text-text-primary cursor-pointer"
                >
                  <PictureInPicture2 className="size-3.5" />
                  <span className="hidden sm:inline">Floating Window</span>
                </button>
                <button
                  type="button"
                  onClick={() => {
                    focusSfx.playSwoosh('right');
                    setZenFullscreen(true);
                  }}
                  title="Zen Full-Screen"
                  className="td-pressable flex size-8 items-center justify-center rounded-full border border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary cursor-pointer"
                >
                  <Maximize2 className="size-3.5" />
                </button>
              </div>
            </div>

            {/* Task / Timer / Mind Linker Pill ("Focus >") */}
            <button
              type="button"
              onClick={() => {
                focusSfx.playPop(true);
                onOpenLinker();
              }}
              className="td-pressable group mb-5 inline-flex items-center gap-2 rounded-full border border-border-button-default bg-background-secondary-default/80 px-4 py-1.5 text-xs font-medium text-text-primary hover:border-violet-500/45 cursor-pointer"
            >
              <span className="size-2 rounded-full" style={{ backgroundColor: activeColor }} />
              <span className="max-w-[220px] truncate">{activeLabel}</span>
              <ChevronRight className="size-3.5 text-text-tertiary group-hover:translate-x-0.5 transition-transform" />
            </button>

            {/* Precision Focus Dial */}
            <FocusDial
              phase={phase}
              mode={mode}
              displaySeconds={remainingSeconds}
              elapsedSeconds={elapsedSeconds}
              plannedMinutes={plannedMinutes}
              progressFraction={progressFraction}
              color={activeColor}
              quickPresets={settings.quickPresets}
              onSelectDuration={setPlannedMinutes}
              onUpdatePresets={(presets) => void updateSettings({ quickPresets: presets })}
            />

            {/* Primary Controls Row */}
            <div className="mt-7 flex flex-wrap items-center justify-center gap-3.5">
              <button
                type="button"
                onClick={() => {
                  focusSfx.playPop(true);
                  onOpenSoundscape();
                }}
                title="Ambient Soundscape Mixer (M)"
                className={cx(
                  'td-pressable relative flex size-11 items-center justify-center rounded-full border cursor-pointer',
                  activeSoundCount > 0 && !isSoundMuted
                    ? 'border-violet-500/50 bg-violet-500/18 text-violet-300'
                    : 'border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary'
                )}
              >
                <Music className="size-4" />
                {activeSoundCount > 0 && !isSoundMuted && (
                  <span className="absolute -top-0.5 -right-0.5 flex size-4 items-center justify-center rounded-full bg-violet-500 text-[9px] font-bold text-white">
                    {activeSoundCount}
                  </span>
                )}
              </button>

              {phase === 'idle' ? (
                <MagneticButton
                  onClick={() => startSession()}
                  className="rounded-full bg-gradient-to-r from-violet-600 to-indigo-600 px-10 py-3.5 text-sm font-semibold text-white shadow-lg shadow-violet-600/25 hover:brightness-110 transition-all"
                >
                  <span className="flex items-center gap-2">
                    <Play className="size-4 fill-current" />
                    Start Focus
                  </span>
                </MagneticButton>
              ) : phase === 'paused' ? (
                <MagneticButton
                  onClick={resumeSession}
                  className="rounded-full bg-gradient-to-r from-violet-600 to-indigo-600 px-10 py-3.5 text-sm font-semibold text-white shadow-lg shadow-violet-600/25"
                >
                  <span className="flex items-center gap-2">
                    <Play className="size-4 fill-current" />
                    Resume
                  </span>
                </MagneticButton>
              ) : phase === 'break' ? (
                <MagneticButton
                  onClick={skipBreak}
                  className="rounded-full bg-emerald-600 px-8 py-3.5 text-sm font-semibold text-white shadow-lg shadow-emerald-600/25"
                >
                  Skip Break & Continue
                </MagneticButton>
              ) : (
                <MagneticButton
                  onClick={pauseSession}
                  className="rounded-full bg-gradient-to-r from-violet-600 to-indigo-600 px-10 py-3.5 text-sm font-semibold text-white shadow-lg shadow-violet-600/25"
                >
                  <span className="flex items-center gap-2">
                    <Pause className="size-4 fill-current" />
                    Pause
                  </span>
                </MagneticButton>
              )}

              {phase !== 'idle' && phase !== 'break' && (
                settings.strictMode ? (
                  <BenchoSlideToConfirm onConfirm={() => void stopSession(true)} />
                ) : (
                  <button
                    type="button"
                    onClick={() => void stopSession(false)}
                    title="Stop & Save Session"
                    className="td-pressable flex size-11 items-center justify-center rounded-full border border-border-button-default bg-background-secondary-default text-text-secondary hover:border-rose-500/40 hover:bg-rose-500/15 hover:text-rose-400 cursor-pointer"
                  >
                    <Square className="size-4 fill-current" />
                  </button>
                )
              )}
            </div>

            {/* Keyboard Shortcuts Hint */}
            <div className="mt-6 hidden sm:flex items-center gap-4 text-[11px] text-text-tertiary">
              <span className="flex items-center gap-1.5">
                <Kbd>Space</Kbd> Start / Pause
              </span>
              <span className="flex items-center gap-1.5">
                <Kbd>F</Kbd> Zen Mode
              </span>
              <span className="flex items-center gap-1.5">
                <Kbd>N</Kbd> Focus Note
              </span>
            </div>

            {/* Distraction Parking Lot ("Add Focus Note") */}
            <div className="mt-6 w-full max-w-md border-t border-separator-border pt-4">
              {!noteOpen && focusNotes.length === 0 ? (
                <button
                  type="button"
                  onClick={() => {
                    focusSfx.playPop(true);
                    setNoteOpen(true);
                  }}
                  className="td-pressable w-full text-center text-xs font-medium text-text-tertiary hover:text-text-primary cursor-pointer py-1"
                >
                  + Add Focus Note (Distraction Parking Lot)
                </button>
              ) : (
                <div className="flex flex-col gap-2.5 td-section-collapse">
                  <div className="flex items-center justify-between">
                    <span className="text-xs font-semibold text-text-secondary">
                      Focus Notes & Parking Lot ({focusNotes.length})
                    </span>
                    <button
                      type="button"
                      onClick={() => setNoteOpen((v) => !v)}
                      className="text-[11px] text-text-tertiary hover:text-text-primary cursor-pointer"
                    >
                      {noteOpen ? 'Hide input' : 'Add'}
                    </button>
                  </div>

                  {noteOpen && (
                    <form onSubmit={handleAddNote} className="flex items-center gap-2">
                      <input
                        type="text"
                        value={noteInput}
                        onChange={(e) => setNoteInput(e.target.value)}
                        placeholder="Park a sudden thought without breaking flow..."
                        className="flex-1 rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-2 text-xs text-text-primary placeholder:text-text-tertiary outline-none focus:ring-2 focus:ring-violet-500/40"
                      />
                      <Button type="submit" size="small">
                        <Send className="size-3.5" />
                      </Button>
                    </form>
                  )}

                  {focusNotes.length > 0 && (
                    <div className="flex flex-col gap-1.5 max-h-36 overflow-y-auto">
                      {focusNotes.map((item, idx) => (
                        <div
                          key={`${idx}-${item}`}
                          className="td-row-settle flex items-center justify-between gap-2 rounded-xl border border-separator-border bg-background-secondary-default/70 px-3 py-2 text-xs"
                        >
                          <span className="truncate text-text-primary flex-1">{item}</span>
                          <div className="flex items-center gap-1 shrink-0">
                            <button
                              type="button"
                              title="Convert to Planner Task"
                              onClick={() => void handleConvertNoteToTask(idx, item)}
                              className="td-pressable flex items-center gap-1 rounded-lg bg-violet-500/15 px-2 py-1 text-[10px] font-semibold text-violet-300 hover:bg-violet-500/30 cursor-pointer"
                            >
                              <ListTodo className="size-3" />
                              Task
                            </button>
                            <button
                              type="button"
                              onClick={() => removeFocusNote(idx)}
                              className="p-1 text-text-tertiary hover:text-rose-400 cursor-pointer"
                            >
                              <Trash2 className="size-3" />
                            </button>
                          </div>
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              )}
            </div>
          </div>
        </SpotlightCard>
      </div>

      {/* Right Column: Snapshot + Quick Timers */}
      <div className="xl:col-span-4 flex flex-col gap-4">
        <AstryxSurface variant="elevated" className="p-4">
          <div className="flex items-center justify-between mb-3">
            <span className="text-xs font-semibold text-text-secondary">Today's Momentum</span>
            <button
              type="button"
              onClick={() => onNavigateView('statistics')}
              className="inline-flex items-center gap-1 text-xs font-medium text-violet-400 hover:underline cursor-pointer"
            >
              Statistics <ArrowRight className="size-3" />
            </button>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="rounded-xl border border-separator-border bg-background-secondary-default/70 p-3">
              <div className="text-[11px] text-text-tertiary">Focused Today</div>
              <div className="mt-1 font-mono text-xl font-bold text-text-primary tabular-nums">
                {formatDurationHuman(todayMinutes)}
              </div>
            </div>
            <div className="rounded-xl border border-separator-border bg-background-secondary-default/70 p-3">
              <div className="text-[11px] text-text-tertiary">Active Streak</div>
              <div className="mt-1 flex items-center gap-1.5 font-mono text-xl font-bold text-amber-400 tabular-nums">
                <Flame className="size-4" />
                {streakDays}d
              </div>
            </div>
          </div>
        </AstryxSurface>

        <AstryxSurface variant="elevated" className="p-4">
          <div className="flex items-center justify-between mb-3">
            <span className="text-xs font-semibold text-text-secondary">Custom Timers</span>
            <button
              type="button"
              onClick={onOpenNewTimer}
              className="td-pressable inline-flex items-center gap-1 rounded-lg bg-violet-500/14 px-2 py-1 text-[11px] font-semibold text-violet-300 hover:bg-violet-500/25 cursor-pointer"
            >
              <Plus className="size-3" /> Add
            </button>
          </div>

          <div className="flex flex-col gap-2">
            {timers.map((t) => {
              const selected = activeTimer?.id === t.id;
              return (
                <div
                  key={t.id}
                  className={cx(
                    'td-card-interactive flex items-center justify-between gap-3 rounded-2xl border p-2.5',
                    selected
                      ? 'border-violet-500/50 bg-violet-500/10'
                      : 'border-separator-border bg-background-secondary-default/55'
                  )}
                >
                  <button
                    type="button"
                    onClick={() => onNavigateView('timers')}
                    className="flex min-w-0 flex-1 items-center gap-2.5 text-left cursor-pointer"
                  >
                    <FocusTimerAvatar
                      icon={t.icon}
                      monogram={t.monogram}
                      color={t.color}
                      size="sm"
                    />
                    <div className="min-w-0 flex-1">
                      <div className="truncate text-xs font-semibold text-text-primary">
                        {t.name}
                      </div>
                      <div className="text-[11px] text-text-tertiary tabular-nums">
                        {t.mode === 'stopwatch' ? 'Stopwatch' : `${t.defaultMinutes}m ${t.mode}`} •{' '}
                        {formatDurationHuman(t.todayMinutes)} today
                      </div>
                    </div>
                  </button>
                  <button
                    type="button"
                    onClick={() => startSession(t)}
                    disabled={phase !== 'idle'}
                    title={`Start ${t.name}`}
                    className="td-pressable flex size-8 shrink-0 items-center justify-center rounded-full bg-violet-600/90 text-white hover:bg-violet-500 disabled:opacity-40 cursor-pointer"
                  >
                    <Play className="size-3.5 fill-current ml-0.5" />
                  </button>
                </div>
              );
            })}
          </div>
        </AstryxSurface>

        <AstryxSurface variant="inset" className="p-4 flex items-center justify-between gap-3">
          <div className="flex items-center gap-2.5">
            <div className="flex size-9 items-center justify-center rounded-xl bg-emerald-500/15 text-emerald-400">
              <Sparkles className="size-4" />
            </div>
            <div>
              <div className="text-xs font-semibold text-text-primary">Focus Shield & Detox</div>
              <div className="text-[11px] text-text-tertiary">
                {settings.strictMode ? 'Strict Mode armed' : 'Standard guard'} • Extension Bridge
              </div>
            </div>
          </div>
          <Button size="small" variant="secondary" onClick={() => onNavigateView('shield')}>
            Manage
          </Button>
        </AstryxSurface>
      </div>
    </div>
  );
};
