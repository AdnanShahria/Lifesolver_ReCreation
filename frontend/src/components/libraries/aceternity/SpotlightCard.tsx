import React, { useEffect, useRef } from "react";
import { cx } from "@/utils/cx";

export interface SpotlightCardProps extends React.HTMLAttributes<HTMLDivElement> {
  spotlightColor?: string;
  children: React.ReactNode;
}

/**
 * Aceternity UI-inspired pointer-tracking radial spotlight surface.
 * Updates CSS custom properties (--sx, --sy) via RAF without React state re-renders.
 */
export const SpotlightCard: React.FC<SpotlightCardProps> = ({
  spotlightColor = "rgba(139, 92, 246, 0.16)",
  className,
  children,
  onMouseMove,
  onMouseLeave,
  ...props
}) => {
  const cardRef = useRef<HTMLDivElement>(null);
  const overlayRef = useRef<HTMLDivElement>(null);
  const rafRef = useRef<number | null>(null);

  useEffect(() => {
    return () => {
      if (rafRef.current !== null) {
        cancelAnimationFrame(rafRef.current);
      }
    };
  }, []);

  const handleMove = (e: React.MouseEvent<HTMLDivElement>) => {
    const clientX = e.clientX;
    const clientY = e.clientY;
    if (rafRef.current === null) {
      rafRef.current = requestAnimationFrame(() => {
        rafRef.current = null;
        const card = cardRef.current;
        const overlay = overlayRef.current;
        if (!card || !overlay) return;
        const rect = card.getBoundingClientRect();
        card.style.setProperty("--sx", `${clientX - rect.left}px`);
        card.style.setProperty("--sy", `${clientY - rect.top}px`);
        overlay.style.opacity = "1";
      });
    }
    onMouseMove?.(e);
  };

  const handleLeave = (e: React.MouseEvent<HTMLDivElement>) => {
    if (rafRef.current !== null) {
      cancelAnimationFrame(rafRef.current);
      rafRef.current = null;
    }
    if (overlayRef.current) {
      overlayRef.current.style.opacity = "0";
    }
    onMouseLeave?.(e);
  };

  return (
    <div
      ref={cardRef}
      onMouseMove={handleMove}
      onMouseLeave={handleLeave}
      className={cx("relative overflow-hidden", className)}
      {...props}
    >
      <div
        ref={overlayRef}
        aria-hidden
        className="pointer-events-none absolute -inset-px rounded-[inherit] transition-opacity duration-300"
        style={{
          opacity: 0,
          background: `radial-gradient(280px circle at var(--sx, 50%) var(--sy, 50%), ${spotlightColor}, transparent 75%)`,
        }}
      />
      <div className="relative z-10 h-full">{children}</div>
    </div>
  );
};
