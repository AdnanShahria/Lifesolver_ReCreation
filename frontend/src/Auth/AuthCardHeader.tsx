import React from "react";
import logoImg from "../assets/logo-192.png";
import { cx } from "@/utils/cx";

export interface AuthCardHeaderProps {
  title: string;
  subtitle: string;
  icon?: React.ReactNode;
  useOfficialLogo?: boolean;
  className?: string;
}

/**
 * Horizontal BoardUI Auth header row:
 * [44px cyan-rimmed logo/icon badge]  [Title (Line 1) / Subtitle (Line 2)]
 */
export const AuthCardHeader: React.FC<AuthCardHeaderProps> = ({
  title,
  subtitle,
  icon,
  useOfficialLogo = false,
  className,
}) => {
  return (
    <div className={cx("flex items-center gap-3.5", className)}>
      {useOfficialLogo ? (
        <div
          className={cx(
            "size-11 shrink-0 rounded-2xl overflow-hidden",
            "border border-accent-500/35 bg-[#030712]",
            "shadow-[0_0_20px_-4px_rgba(6,182,212,0.45),inset_0_1px_0_rgba(255,255,255,0.2)]",
          )}
        >
          <img
            src={logoImg}
            alt="LifeSolver"
            className="size-full object-cover"
          />
        </div>
      ) : (
        <div
          className={cx(
            "size-11 shrink-0 rounded-2xl flex items-center justify-center",
            "bg-accent-500/12 border border-accent-500/30 text-accent-600 dark:text-accent-400",
            "shadow-[0_0_18px_-6px_rgba(6,182,212,0.4),inset_0_1px_0_rgba(255,255,255,0.18)]",
          )}
        >
          {icon}
        </div>
      )}

      <div className="min-w-0 flex-1">
        <h1 className="text-title-2-semibold font-apple-display tracking-tight text-text-primary leading-tight truncate">
          {title}
        </h1>
        <p className="text-body-2-regular text-text-secondary leading-snug mt-0.5">
          {subtitle}
        </p>
      </div>
    </div>
  );
};
