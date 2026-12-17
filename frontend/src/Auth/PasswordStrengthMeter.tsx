import React from "react";
import { Meter, type MeterTone } from "@/components/base/meter/meter";
import { cx } from "@/utils/cx";

export interface PasswordStrengthMeterProps {
  password: string;
  className?: string;
}

export function evaluatePasswordStrength(password: string): {
  score: number;
  label: string;
  tone: MeterTone;
  hasMinLength: boolean;
} {
  if (!password) {
    return { score: 0, label: "Enter 8+ characters", tone: "error", hasMinLength: false };
  }

  let points = 0;
  const hasMinLength = password.length >= 8;
  if (hasMinLength) points += 1;
  if (password.length >= 12) points += 1;
  if (/[a-z]/.test(password) && /[A-Z]/.test(password)) points += 1;
  if (/\d/.test(password)) points += 1;
  if (/[^A-Za-z0-9]/.test(password)) points += 1;

  if (!hasMinLength || points <= 1) {
    return { score: 1, label: "Weak", tone: "error", hasMinLength };
  }
  if (points === 2) {
    return { score: 2, label: "Fair", tone: "warning", hasMinLength };
  }
  if (points === 3 || points === 4) {
    return { score: 3, label: "Good", tone: "accent", hasMinLength };
  }
  return { score: 4, label: "Strong", tone: "success", hasMinLength };
}

/**
 * Live 4-segment Password Strength meter built on BoardUI Meter.
 */
export const PasswordStrengthMeter: React.FC<PasswordStrengthMeterProps> = ({
  password,
  className,
}) => {
  if (!password) return null;

  const { score, label, tone, hasMinLength } = evaluatePasswordStrength(password);
  const percentage = (score / 4) * 100;

  return (
    <div className={cx("space-y-1.5 pt-1", className)}>
      <Meter
        aria-label="Password strength"
        value={percentage}
        minValue={0}
        maxValue={100}
        valueLabel={label}
        showValueLabel={false}
        tone={tone}
        size="sm"
      />
      <div className="flex items-center justify-between text-caption-1-medium">
        <span
          className={cx(
            tone === "error" && "text-text-error-primary",
            tone === "warning" && "text-amber-600 dark:text-amber-400",
            tone === "accent" && "text-accent-600 dark:text-accent-400",
            tone === "success" && "text-emerald-600 dark:text-emerald-400",
          )}
        >
          Strength: {label}
        </span>
        <span
          className={cx(
            hasMinLength
              ? "text-emerald-600 dark:text-emerald-400"
              : "text-text-tertiary",
          )}
        >
          {hasMinLength ? "8+ chars ok" : `${password.length}/8 chars`}
        </span>
      </div>
    </div>
  );
};
