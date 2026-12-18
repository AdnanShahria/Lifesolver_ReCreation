import React from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import { AnimatePresence, motion } from 'motion/react';
import { Maximize2, Pause, PictureInPicture2, Play, Square } from 'lucide-react';
import { cx } from '@/utils/cx';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { useFocusEngine } from '../context/FocusContext';
import { formatClock } from '../types';

/**
 * Bencho-inspired persistent floating mini-player dock.
 * Appears across every LifeSolver vertical whenever a Focus session is active/paused
 * outside the main Timer Stage, keeping live countdown & one-tap controls within reach.
 */
export const BenchoFocusMiniDock: React.FC<{ activeFocusView?: string }> = ({ activeFocusView }) => {
  const location = useLocation();
  const navigate = useNavigate();
  const {
    phase,
    remainingSeconds,
    progressFraction,
    activeLabel,
    activeColor,
    pauseSession,
    resumeSession,
    stopSession,
    openPipWindow,
    settings,
  } = useFocusEngine();

  const isOnFocusStage =
    (location.pathname.startsWith('/focus') && (!activeFocusView || activeFocusView === 'stage')) ||
    location.pathname.startsWith('/mind');
  const visible = phase !== 'idle' && !isOnFocusStage;

  const circ = 2 * Math.PI * 14;

  return (
    <AnimatePresence>
      {visible && (
        <motion.div
          initial={{ y: 36, opacity: 0, scale: 0.92, filter: 'blur(4px)' }}
          animate={{ y: 0, opacity: 1, scale: 1, filter: 'blur(0px)' }}
          exit={{ y: 32, opacity: 0, scale: 0.92, filter: 'blur(4px)' }}
          transition={{ type: 'spring', stiffness: 380, damping: 28 }}
          className={cx(
            'fixed bottom-5 left-1/2 -translate-x-1/2 z-50 flex items-center gap-3 rounded-full px-3.5 py-2',
            'border border-violet-500/30 bg-zinc-950/92 text-zinc-100 backdrop-blur-xl shadow-2xl'
          )}
        >
          {/* Compact SVG Progress Ring */}
          <button
            type="button"
            onClick={() => navigate('/focus')}
            title="Return to Focus Stage"
            className="flex items-center gap-2.5 cursor-pointer group"
          >
            <svg width="34" height="34" viewBox="0 0 34 34" className="shrink-0">
              <circle
                cx="17"
                cy="17"
                r="14"
                fill="none"
                stroke="rgba(255,255,255,0.12)"
                strokeWidth="3"
              />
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
            <div className="flex flex-col items-start pr-1">
              <span className="max-w-[120px] truncate text-[10px] font-semibold uppercase tracking-wider text-zinc-400">
                {activeLabel}
              </span>
              <span className="font-mono text-base font-bold leading-tight tabular-nums">
                <FlipCounter value={formatClock(remainingSeconds)} />
              </span>
            </div>
          </button>

          <div className="h-5 w-px bg-white/10" />

          <div className="flex items-center gap-1.5">
            {phase === 'paused' ? (
              <button
                type="button"
                onClick={resumeSession}
                title="Resume"
                className="td-pressable flex size-8 items-center justify-center rounded-full bg-violet-600 text-white hover:bg-violet-500 cursor-pointer"
              >
                <Play className="size-3.5 fill-current ml-0.5" />
              </button>
            ) : (
              <button
                type="button"
                onClick={pauseSession}
                title="Pause"
                className="td-pressable flex size-8 items-center justify-center rounded-full bg-violet-600 text-white hover:bg-violet-500 cursor-pointer"
              >
                <Pause className="size-3.5 fill-current" />
              </button>
            )}

            {!settings.strictMode && (
              <button
                type="button"
                onClick={() => void stopSession(false)}
                title="Stop & Save"
                className="td-pressable flex size-8 items-center justify-center rounded-full bg-white/10 text-zinc-200 hover:bg-rose-500/25 hover:text-rose-300 cursor-pointer"
              >
                <Square className="size-3 fill-current" />
              </button>
            )}

            <button
              type="button"
              onClick={() => void openPipWindow()}
              title="Pop out Floating Window (PiP)"
              className="td-pressable hidden sm:flex size-8 items-center justify-center rounded-full bg-white/10 text-zinc-300 hover:bg-white/20 cursor-pointer"
            >
              <PictureInPicture2 className="size-3.5" />
            </button>

            <button
              type="button"
              onClick={() => navigate('/focus')}
              title="Open Focus Stage"
              className="td-pressable flex size-8 items-center justify-center rounded-full bg-white/10 text-zinc-300 hover:bg-white/20 cursor-pointer"
            >
              <Maximize2 className="size-3.5" />
            </button>
          </div>
        </motion.div>
      )}
    </AnimatePresence>
  );
};
