import React, { useRef, useState } from 'react';
import { AnimatePresence, motion, useMotionValue, useSpring, useTransform } from 'motion/react';
import { ChevronsRight } from 'lucide-react';
import { cx } from '@/utils/cx';
import { focusSfx } from '../audio/focusSfx';
import { resolveTimerIcon } from '../types';

/**
 * Transitions.dev + Motion directional horizontal view switcher.
 * Slides left <-> right based on tab order with crisp de-blur entrance.
 */
export const FocusViewTransition: React.FC<{
  viewKey: string;
  direction: 1 | -1;
  children: React.ReactNode;
  className?: string;
}> = ({ viewKey, direction, children, className }) => {
  return (
    <AnimatePresence mode="wait" initial={false} custom={direction}>
      <motion.div
        key={viewKey}
        custom={direction}
        variants={{
          enter: (dir: number) => ({
            opacity: 0,
            x: dir * 28,
            filter: 'blur(3px)',
          }),
          center: {
            opacity: 1,
            x: 0,
            filter: 'blur(0px)',
          },
          exit: (dir: number) => ({
            opacity: 0,
            x: dir * -24,
            filter: 'blur(2px)',
          }),
        }}
        initial="enter"
        animate="center"
        exit="exit"
        transition={{ duration: 0.24, ease: [0.16, 1, 0.3, 1] }}
        className={cx('w-full', className)}
      >
        {children}
      </motion.div>
    </AnimatePresence>
  );
};

/**
 * Aceternity UI-inspired soft breathing radial aura behind the Hero Focus Dial.
 */
export const FocusAmbientAura: React.FC<{
  color: string;
  active: boolean;
  className?: string;
}> = ({ color, active, className }) => {
  return (
    <motion.div
      aria-hidden
      animate={
        active
          ? {
              scale: [0.96, 1.07, 0.96],
              opacity: [0.22, 0.42, 0.22],
            }
          : { scale: 0.94, opacity: 0.1 }
      }
      transition={
        active
          ? { duration: 4.6, repeat: Infinity, ease: 'easeInOut' }
          : { duration: 0.4 }
      }
      className={cx('pointer-events-none absolute rounded-full blur-3xl', className)}
      style={{
        background: `radial-gradient(circle, ${color}55 0%, ${color}18 45%, transparent 72%)`,
      }}
    />
  );
};

/**
 * Bencho-inspired Wake Slider: thumbless thin-bar array where swept bars spring up
 * with tactile audio ticks as you drag across levels.
 */
export const BenchoWakeSlider: React.FC<{
  value: number; // 0..1
  onChange: (next: number) => void;
  color?: string;
  barCount?: number;
  label?: string;
}> = ({ value, onChange, color = '#8b5cf6', barCount = 24, label }) => {
  const trackRef = useRef<HTMLDivElement>(null);
  const [dragging, setDragging] = useState(false);
  const lastStepRef = useRef<number>(Math.round(value * barCount));

  const updateFromClientX = (clientX: number) => {
    const el = trackRef.current;
    if (!el) return;
    const rect = el.getBoundingClientRect();
    const ratio = Math.min(1, Math.max(0, (clientX - rect.left) / rect.width));
    const step = Math.round(ratio * barCount);
    if (step !== lastStepRef.current) {
      lastStepRef.current = step;
      focusSfx.playTick(920 + step * 30, 0.032);
    }
    onChange(Number((step / barCount).toFixed(2)));
  };

  return (
    <div
      ref={trackRef}
      role="slider"
      tabIndex={0}
      aria-label={label || 'Sound level'}
      aria-valuemin={0}
      aria-valuemax={100}
      aria-valuenow={Math.round(value * 100)}
      onPointerDown={(e) => {
        e.currentTarget.setPointerCapture(e.pointerId);
        setDragging(true);
        updateFromClientX(e.clientX);
      }}
      onPointerMove={(e) => {
        if (dragging) updateFromClientX(e.clientX);
      }}
      onPointerUp={() => setDragging(false)}
      onPointerCancel={() => setDragging(false)}
      onKeyDown={(e) => {
        if (e.key === 'ArrowRight' || e.key === 'ArrowUp') {
          e.preventDefault();
          const next = Math.min(1, value + 0.05);
          focusSfx.playTick(1200, 0.03);
          onChange(next);
        } else if (e.key === 'ArrowLeft' || e.key === 'ArrowDown') {
          e.preventDefault();
          const next = Math.max(0, value - 0.05);
          focusSfx.playTick(950, 0.03);
          onChange(next);
        }
      }}
      className="relative flex h-8 w-full cursor-pointer items-center justify-between gap-[3px] select-none touch-none outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring rounded-lg px-1"
    >
      {Array.from({ length: barCount }, (_, idx) => {
        const threshold = (idx + 0.5) / barCount;
        const active = value >= threshold;
        const distFromEdge = Math.abs(value - threshold);
        const wakeLift = dragging && distFromEdge < 0.14 ? 1.45 : active ? 1.05 : 0.65;

        return (
          <motion.span
            key={idx}
            animate={{
              scaleY: wakeLift,
              opacity: active ? 1 : 0.3,
            }}
            transition={{ type: 'spring', stiffness: 460, damping: 26 }}
            className="h-4 flex-1 rounded-full origin-center"
            style={{
              backgroundColor: active ? color : 'var(--color-border-button-default, #52525b)',
            }}
          />
        );
      })}
    </div>
  );
};

/**
 * Bencho-inspired physics Slide-to-Confirm control for Strict Mode termination
 * and emergency unlocks (prevents accidental single-tap aborts).
 */
export const BenchoSlideToConfirm: React.FC<{
  label?: string;
  onConfirm: () => void;
  className?: string;
}> = ({ label = 'Slide to End Strict Focus', onConfirm, className }) => {
  const containerRef = useRef<HTMLDivElement>(null);
  const x = useMotionValue(0);
  const springX = useSpring(x, { stiffness: 360, damping: 28 });
  const [confirmed, setConfirmed] = useState(false);

  const maxDrag = 196;
  const textOpacity = useTransform(springX, [0, maxDrag * 0.7], [1, 0]);
  const fillWidth = useTransform(springX, [0, maxDrag], ['18%', '100%']);

  return (
    <div
      ref={containerRef}
      className={cx(
        'relative flex h-11 w-[248px] items-center overflow-hidden rounded-full border border-rose-500/35 bg-rose-500/10 p-1 select-none',
        className
      )}
    >
      <motion.div
        aria-hidden
        style={{ width: fillWidth }}
        className="pointer-events-none absolute inset-y-0 left-0 rounded-full bg-rose-500/20"
      />
      <motion.span
        style={{ opacity: textOpacity }}
        className="pointer-events-none absolute inset-0 flex items-center justify-center pl-8 text-xs font-semibold text-rose-400"
      >
        {confirmed ? 'Ending session...' : label}
      </motion.span>
      <motion.div
        drag="x"
        dragConstraints={{ left: 0, right: maxDrag }}
        dragElastic={0.04}
        style={{ x: springX }}
        onDragEnd={(_, info) => {
          if (info.offset.x >= maxDrag * 0.72) {
            setConfirmed(true);
            focusSfx.playStopThud();
            onConfirm();
            window.setTimeout(() => {
              x.set(0);
              setConfirmed(false);
            }, 600);
          } else {
            x.set(0);
            focusSfx.playTick(760, 0.03);
          }
        }}
        whileTap={{ scale: 0.94 }}
        className="relative z-10 flex size-9 cursor-grab active:cursor-grabbing items-center justify-center rounded-full bg-rose-500 text-white shadow-md"
      >
        <ChevronsRight className="size-4" />
      </motion.div>
    </div>
  );
};

/**
 * Renders a Focus Timer's clean vector Lucide icon or Monogram badge (Zero Emojis).
 */
export const FocusTimerAvatar: React.FC<{
  icon?: string | null;
  monogram?: string | null;
  color?: string | null;
  size?: 'sm' | 'md' | 'lg';
}> = ({ icon, monogram, color = '#8b5cf6', size = 'md' }) => {
  const Icon = resolveTimerIcon(icon);
  const safeColor = color || '#8b5cf6';
  const dim =
    size === 'sm' ? 'size-8 rounded-xl' : size === 'lg' ? 'size-12 rounded-2xl' : 'size-10 rounded-xl';
  const iconDim = size === 'sm' ? 'size-4' : size === 'lg' ? 'size-6' : 'size-5';

  return (
    <div
      className={cx('flex shrink-0 items-center justify-center font-semibold tracking-tight', dim)}
      style={{
        backgroundColor: `${safeColor}22`,
        border: `1px solid ${safeColor}44`,
        color: safeColor,
      }}
    >
      {monogram ? (
        <span className={size === 'lg' ? 'text-lg' : size === 'sm' ? 'text-xs' : 'text-sm'}>
          {monogram.slice(0, 2).toUpperCase()}
        </span>
      ) : (
        <Icon className={iconDim} />
      )}
    </div>
  );
};
