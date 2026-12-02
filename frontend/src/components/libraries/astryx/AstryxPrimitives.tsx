import React from "react";
import { cx } from "@/utils/cx";

export interface AstryxSurfaceProps extends React.HTMLAttributes<HTMLDivElement> {
  variant?: "glass" | "elevated" | "inset";
  children: React.ReactNode;
}

/**
 * Meta Astryx-inspired deterministic surface primitive bridging BoardUI semantic
 * tokens and LifeSolver glass elevations.
 */
export const AstryxSurface: React.FC<AstryxSurfaceProps> = ({
  variant = "elevated",
  className,
  children,
  ...props
}) => {
  return (
    <div
      className={cx(
        "rounded-2xl border transition-colors duration-200",
        variant === "glass" &&
          "border-border-button-default bg-background-primary-default/80 backdrop-blur-xl shadow-dropdown",
        variant === "elevated" &&
          "border-border-button-default bg-background-primary-default shadow-card",
        variant === "inset" &&
          "border-separator-border bg-background-secondary-default",
        className,
      )}
      {...props}
    >
      {children}
    </div>
  );
};
