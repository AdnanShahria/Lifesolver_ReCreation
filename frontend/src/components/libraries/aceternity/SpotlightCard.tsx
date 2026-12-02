import React, { useRef, useState } from "react";
import { cx } from "@/utils/cx";

export interface SpotlightCardProps extends React.HTMLAttributes<HTMLDivElement> {
  spotlightColor?: string;
  children: React.ReactNode;
}

/**
 * Aceternity UI-inspired pointer-tracking radial spotlight surface.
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
  const [coords, setCoords] = useState<{ x: number; y: number } | null>(null);

  const handleMove = (e: React.MouseEvent<HTMLDivElement>) => {
    const rect = cardRef.current?.getBoundingClientRect();
    if (rect) {
      setCoords({ x: e.clientX - rect.left, y: e.clientY - rect.top });
    }
    onMouseMove?.(e);
  };

  const handleLeave = (e: React.MouseEvent<HTMLDivElement>) => {
    setCoords(null);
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
        aria-hidden
        className="pointer-events-none absolute -inset-px rounded-[inherit] transition-opacity duration-300"
        style={{
          opacity: coords ? 1 : 0,
          background: coords
            ? `radial-gradient(280px circle at ${coords.x}px ${coords.y}px, ${spotlightColor}, transparent 75%)`
            : undefined,
        }}
      />
      <div className="relative z-10 h-full">{children}</div>
    </div>
  );
};
