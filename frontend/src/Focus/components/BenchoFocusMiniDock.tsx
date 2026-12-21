import React, { useCallback, useEffect, useRef, useState } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import { AnimatePresence, motion } from 'motion/react';
import { GripVertical, Maximize2, Pause, PictureInPicture2, Play, Square } from 'lucide-react';
import { cx } from '@/utils/cx';
import { useFocusEngine } from '../context/FocusContext';
import { formatClock } from '../types';

const MINI_DOCK_POS_KEY = 'ls_focus_mini_dock_pos_v1';
const EDGE_MARGIN = 12;

/**
 * Bencho-inspired persistent floating mini-player dock.
 * Appears across every LifeSolver vertical whenever a Focus session is active/paused
 * outside the main Timer Stage, keeping live countdown & one-tap controls within reach.
 * Freely draggable to any position (left, right, top, bottom) with smooth tabular digits (no flashing).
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

  const dockRef = useRef<HTMLDivElement | null>(null);
  const dragRef = useRef<{
    pointerId: number;
    startX: number;
    startY: number;
    origX: number;
    origY: number;
    moved: boolean;
  } | null>(null);

  const [position, setPosition] = useState<{ x: number; y: number } | null>(() => {
    try {
      const raw = localStorage.getItem(MINI_DOCK_POS_KEY);
      if (!raw) return null;
      const parsed = JSON.parse(raw);
      if (typeof parsed?.x === 'number' && typeof parsed?.y === 'number') {
        return { x: parsed.x, y: parsed.y };
      }
    } catch {
      // ignore
    }
    return null;
  });
  const positionRef = useRef<{ x: number; y: number } | null>(position);
  useEffect(() => {
    positionRef.current = position;
  }, [position]);
  const [isDragging, setIsDragging] = useState(false);

  const clampPosition = useCallback((x: number, y: number) => {
    const rect = dockRef.current?.getBoundingClientRect();
    const w = rect?.width ?? 280;
    const h = rect?.height ?? 56;
    const maxX = Math.max(EDGE_MARGIN, window.innerWidth - w - EDGE_MARGIN);
    const maxY = Math.max(EDGE_MARGIN, window.innerHeight - h - EDGE_MARGIN);
    return {
      x: Math.min(maxX, Math.max(EDGE_MARGIN, x)),
      y: Math.min(maxY, Math.max(EDGE_MARGIN, y)),
    };
  }, []);

  useEffect(() => {
    const onResize = () => {
      setPosition((prev) => (prev ? clampPosition(prev.x, prev.y) : null));
    };
    window.addEventListener('resize', onResize);
    return () => window.removeEventListener('resize', onResize);
  }, [clampPosition]);

  const handlePointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    if ((e.target as HTMLElement).closest('button')) return;
    const rect = dockRef.current?.getBoundingClientRect();
    if (!rect) return;
    dragRef.current = {
      pointerId: e.pointerId,
      startX: e.clientX,
      startY: e.clientY,
      origX: rect.left,
      origY: rect.top,
      moved: false,
    };
    e.currentTarget.setPointerCapture(e.pointerId);
    setIsDragging(true);
  };

  const handlePointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    const d = dragRef.current;
    if (!d || d.pointerId !== e.pointerId) return;
    const dx = e.clientX - d.startX;
    const dy = e.clientY - d.startY;
    if (Math.abs(dx) > 3 || Math.abs(dy) > 3) d.moved = true;
    const nextPos = clampPosition(d.origX + dx, d.origY + dy);
    positionRef.current = nextPos;
    setPosition(nextPos);
  };

  const handlePointerUp = (e: React.PointerEvent<HTMLDivElement>) => {
    const d = dragRef.current;
    if (!d || d.pointerId !== e.pointerId) return;
    dragRef.current = null;
    setIsDragging(false);
    try {
      e.currentTarget.releasePointerCapture(e.pointerId);
    } catch {
      // ignore
    }
    if (d.moved && positionRef.current) {
      try {
        localStorage.setItem(MINI_DOCK_POS_KEY, JSON.stringify(positionRef.current));
      } catch {
        // ignore
      }
    }
  };

  const isOnFocusStage =
    (location.pathname.startsWith('/focus') && (!activeFocusView || activeFocusView === 'stage')) ||
    location.pathname.startsWith('/mind');
  const visible = phase !== 'idle' && !isOnFocusStage;

  const circ = 2 * Math.PI * 14;

  const stylePos: React.CSSProperties = position
    ? { left: position.x, top: position.y, transform: 'none' }
    : { bottom: 20, left: '50%', transform: 'translateX(-50%)' };

  return (
    <AnimatePresence>
      {visible && (
        <motion.div
          ref={dockRef}
          initial={{ opacity: 0, scale: 0.94 }}
          animate={{ opacity: 1, scale: 1 }}
          exit={{ opacity: 0, scale: 0.94 }}
          transition={{ duration: 0.16, ease: [0.22, 1, 0.36, 1] }}
          onPointerDown={handlePointerDown}
          onPointerMove={handlePointerMove}
          onPointerUp={handlePointerUp}
          onPointerCancel={handlePointerUp}
          style={stylePos}
          className={cx(
            'fixed z-50 flex items-center gap-2.5 rounded-full px-3 py-2 select-none touch-none',
            'border border-white/15 bg-zinc-950/85 text-zinc-100 backdrop-blur-2xl shadow-[0_14px_40px_rgba(0,0,0,0.45),inset_0_1px_0_rgba(255,255,255,0.12)]',
            isDragging ? 'cursor-grabbing' : 'cursor-grab'
          )}
        >
          <GripVertical className="size-3.5 text-zinc-500 shrink-0" />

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
              <span className="max-w-30 truncate text-[10px] font-semibold uppercase tracking-wider text-zinc-400">
                {activeLabel}
              </span>
              <span className="font-mono text-base font-bold leading-tight tabular-nums text-white">
                {formatClock(remainingSeconds)}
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
