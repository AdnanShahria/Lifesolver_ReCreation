import React, { useEffect, useState } from 'react';
import { AnimatePresence, motion } from 'motion/react';
import {
  Brain,
  Check,
  CheckCircle2,
  Flame,
  Maximize2,
  Minimize2,
  Pause,
  Play,
  Search,
  Sparkles,
  Square,
  Volume2,
  VolumeX,
  Wind,
  X,
} from 'lucide-react';
import { useQuery } from '@tanstack/react-query';
import { cx } from '@/utils/cx';
import { api } from '../../../_core/api';
import { Modal, ModalBody, ModalFooter, ModalHeader } from '@/components/base/modal/modal';
import { Drawer, DrawerBody, DrawerFooter, DrawerHeader } from '@/components/base/drawer/drawer';
import { Input } from '@/components/base/input/input';
import { NumberField } from '@/components/base/number-field/number-field';
import { Button } from '@/components/base/buttons/button';
import { Switch } from '@/components/base/switch/switch';
import { FlipCounter, MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
import { BenchoTaskCheckbox } from '@/components/libraries/bencho/BenchoTaskCheckbox';
import { toast } from '@/components/base/toast/toast';
import { focusSfx } from '../../audio/focusSfx';
import { SOUND_LAYERS, STUDY_SOUND_PRESETS } from '../../audio/soundscapeEngine';
import { useFocusEngine } from '../../context/FocusContext';
import { useFocusMutations } from '../../hooks/useFocusQueries';
import {
  FOCUS_TIMER_COLORS,
  FOCUS_TIMER_ICONS,
  formatClock,
  type FocusMode,
  type FocusTimer,
} from '../../types';
import { BenchoSlideToConfirm, BenchoWakeSlider, FocusAmbientAura, FocusTimerAvatar } from '../FocusPrimitives';

export const ZenFullscreenOverlay: React.FC = () => {
  const {
    isZenFullscreen,
    setZenFullscreen,
    phase,
    remainingSeconds,
    activeLabel,
    activeColor,
    settings,
    pauseSession,
    resumeSession,
    stopSession,
    startSession,
    skipBreak,
  } = useFocusEngine();

  const [burnOffset, setBurnOffset] = useState({ x: 0, y: 0 });
  const [breathPhase, setBreathPhase] = useState<'Inhale' | 'Hold' | 'Exhale'>('Inhale');

  // OLED Anti Burn-in subtle shift every 60s
  useEffect(() => {
    if (!isZenFullscreen || !settings.antiBurnIn) {
      setBurnOffset({ x: 0, y: 0 });
      return;
    }
    const id = window.setInterval(() => {
      setBurnOffset({
        x: Math.round((Math.random() - 0.5) * 10),
        y: Math.round((Math.random() - 0.5) * 10),
      });
    }, 60_000);
    return () => window.clearInterval(id);
  }, [isZenFullscreen, settings.antiBurnIn]);

  // 4-4-4 Box Breathing cycle during break
  useEffect(() => {
    if (!isZenFullscreen || phase !== 'break') return;
    const states: Array<'Inhale' | 'Hold' | 'Exhale'> = ['Inhale', 'Hold', 'Exhale', 'Hold'];
    let idx = 0;
    const id = window.setInterval(() => {
      idx = (idx + 1) % states.length;
      setBreathPhase(states[idx]);
    }, 4000);
    return () => window.clearInterval(id);
  }, [isZenFullscreen, phase]);

  useEffect(() => {
    if (!isZenFullscreen) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setZenFullscreen(false);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [isZenFullscreen, setZenFullscreen]);

  return (
    <AnimatePresence>
      {isZenFullscreen && (
        <motion.div
          initial={{ opacity: 0, scale: 0.98 }}
          animate={{ opacity: 1, scale: 1 }}
          exit={{ opacity: 0, scale: 0.98 }}
          transition={{ duration: 0.28, ease: [0.16, 1, 0.3, 1] }}
          className="fixed inset-0 z-120 flex flex-col items-center justify-center bg-[#060609] text-zinc-100 select-none overflow-hidden"
        >
          <FocusAmbientAura color={activeColor} active={phase === 'running' || phase === 'break'} className="size-105" />

          <button
            type="button"
            onClick={() => {
              focusSfx.playSwoosh('left');
              setZenFullscreen(false);
            }}
            className="td-pressable absolute top-6 right-6 flex items-center gap-2 rounded-full border border-white/15 bg-white/5 px-4 py-2 text-xs font-medium text-zinc-300 hover:bg-white/12 cursor-pointer"
          >
            <Minimize2 className="size-3.5" />
            Exit Zen (Esc)
          </button>

          <motion.div
            animate={{ x: burnOffset.x, y: burnOffset.y }}
            transition={{ duration: 1.2, ease: 'easeInOut' }}
            className="relative z-10 flex flex-col items-center gap-6"
          >
            <div className="flex items-center gap-2 rounded-full border border-white/10 bg-white/5 px-3.5 py-1 text-xs font-semibold uppercase tracking-widest text-zinc-300">
              <span className="size-2 rounded-full" style={{ backgroundColor: activeColor }} />
              {activeLabel}
            </div>

            <div className="font-mono text-7xl sm:text-8xl font-bold tracking-tight tabular-nums">
              <FlipCounter value={formatClock(remainingSeconds)} />
            </div>

            {phase === 'break' && (
              <motion.div
                animate={{ scale: breathPhase === 'Inhale' ? 1.15 : breathPhase === 'Exhale' ? 0.92 : 1.05 }}
                transition={{ duration: 3.6, ease: 'easeInOut' }}
                className="flex items-center gap-2 rounded-full border border-emerald-500/30 bg-emerald-500/12 px-5 py-2 text-sm font-medium text-emerald-300"
              >
                <Wind className="size-4" />
                Guided Breathing: {breathPhase}
              </motion.div>
            )}

            <div className="flex items-center gap-4 mt-2">
              {phase === 'idle' ? (
                <MagneticButton
                  onClick={() => startSession()}
                  className="rounded-full bg-violet-600 px-8 py-3.5 text-sm font-semibold text-white shadow-lg shadow-violet-600/30"
                >
                  <span className="flex items-center gap-2">
                    <Play className="size-4 fill-current" /> Start Focus
                  </span>
                </MagneticButton>
              ) : phase === 'paused' ? (
                <MagneticButton
                  onClick={resumeSession}
                  className="rounded-full bg-violet-600 px-8 py-3.5 text-sm font-semibold text-white shadow-lg shadow-violet-600/30"
                >
                  <span className="flex items-center gap-2">
                    <Play className="size-4 fill-current" /> Resume
                  </span>
                </MagneticButton>
              ) : phase === 'break' ? (
                <Button variant="secondary" onClick={skipBreak}>
                  Skip Break
                </Button>
              ) : (
                <MagneticButton
                  onClick={pauseSession}
                  className="rounded-full bg-violet-600 px-8 py-3.5 text-sm font-semibold text-white shadow-lg shadow-violet-600/30"
                >
                  <span className="flex items-center gap-2">
                    <Pause className="size-4 fill-current" /> Pause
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
                    className="td-pressable flex size-12 items-center justify-center rounded-full border border-white/15 bg-white/8 text-zinc-200 hover:bg-rose-500/20 hover:text-rose-300 cursor-pointer"
                    title="Stop & Save"
                  >
                    <Square className="size-4 fill-current" />
                  </button>
                )
              )}
            </div>
          </motion.div>
        </motion.div>
      )}
    </AnimatePresence>
  );
};

