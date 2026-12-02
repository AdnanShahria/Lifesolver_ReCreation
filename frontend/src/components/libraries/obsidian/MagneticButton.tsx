import React, { useRef } from "react";
import { AnimatePresence, motion, useMotionValue, useSpring, type HTMLMotionProps } from "motion/react";
import { cx } from "@/utils/cx";

export interface FlipCounterProps {
  value: string | number;
  className?: string;
}

/**
 * ObsidianUI-inspired crisp vertical slide/flip transition for live numeric counters.
 */
export const FlipCounter: React.FC<FlipCounterProps> = ({ value, className }) => {
  return (
    <span className={cx("relative inline-flex overflow-hidden tabular-nums", className)}>
      <AnimatePresence mode="popLayout" initial={false}>
        <motion.span
          key={String(value)}
          initial={{ y: 8, opacity: 0, filter: "blur(2px)" }}
          animate={{ y: 0, opacity: 1, filter: "blur(0px)" }}
          exit={{ y: -8, opacity: 0, filter: "blur(2px)" }}
          transition={{ duration: 0.2, ease: [0.16, 1, 0.3, 1] }}
          className="inline-block"
        >
          {value}
        </motion.span>
      </AnimatePresence>
    </span>
  );
};

export interface MagneticButtonProps extends Omit<HTMLMotionProps<"button">, "children"> {
  strength?: number;
  children: React.ReactNode;
}

/**
 * ObsidianUI-inspired magnetic attraction button with damped spring return.
 */
export const MagneticButton: React.FC<MagneticButtonProps> = ({
  strength = 0.22,
  className,
  children,
  onMouseMove,
  onMouseLeave,
  ...props
}) => {
  const ref = useRef<HTMLButtonElement>(null);
  const x = useMotionValue(0);
  const y = useMotionValue(0);
  const springX = useSpring(x, { stiffness: 360, damping: 24, mass: 0.4 });
  const springY = useSpring(y, { stiffness: 360, damping: 24, mass: 0.4 });

  const handleMove = (e: React.MouseEvent<HTMLButtonElement>) => {
    const el = ref.current;
    if (el) {
      const rect = el.getBoundingClientRect();
      const dx = (e.clientX - (rect.left + rect.width / 2)) * strength;
      const dy = (e.clientY - (rect.top + rect.height / 2)) * strength;
      x.set(dx);
      y.set(dy);
    }
    onMouseMove?.(e);
  };

  const handleLeave = (e: React.MouseEvent<HTMLButtonElement>) => {
    x.set(0);
    y.set(0);
    onMouseLeave?.(e);
  };

  return (
    <motion.button
      ref={ref}
      style={{ x: springX, y: springY }}
      whileTap={{ scale: 0.96 }}
      onMouseMove={handleMove}
      onMouseLeave={handleLeave}
      className={cx("cursor-pointer", className)}
      {...props}
    >
      {children}
    </motion.button>
  );
};
