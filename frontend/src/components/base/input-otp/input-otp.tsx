"use client";

import React, { useRef } from "react";
import { cx } from "@/utils/cx";

export interface InputOtpProps {
  value: string;
  onChange: (value: string) => void;
  length?: number;
  disabled?: boolean;
  autoFocus?: boolean;
  id?: string;
  "aria-label"?: string;
  className?: string;
}

/**
 * BoardUI-styled 6-slot numeric OTP input with paste, backspace navigation,
 * and semantic cyan focus rings.
 */
export const InputOtp: React.FC<InputOtpProps> = ({
  value,
  onChange,
  length = 6,
  disabled = false,
  autoFocus = false,
  id,
  "aria-label": ariaLabel = "One-time verification code",
  className,
}) => {
  const inputRefs = useRef<Array<HTMLInputElement | null>>([]);
  const digits = Array.from({ length }, (_, idx) => value[idx] ?? "");

  const updateAt = (index: number, char: string) => {
    const clean = char.replace(/\D/g, "");
    if (!clean) {
      const next = digits.map((d, i) => (i === index ? "" : d)).join("");
      onChange(next);
      return;
    }

    if (clean.length > 1) {
      const pasted = clean.slice(0, length);
      onChange(pasted);
      const focusIdx = Math.min(pasted.length, length - 1);
      inputRefs.current[focusIdx]?.focus();
      return;
    }

    const nextChars = [...digits];
    nextChars[index] = clean;
    onChange(nextChars.join(""));
    if (index < length - 1) {
      inputRefs.current[index + 1]?.focus();
    }
  };

  const handleKeyDown = (index: number, e: React.KeyboardEvent<HTMLInputElement>) => {
    if (e.key === "Backspace") {
      if (digits[index]) {
        e.preventDefault();
        const nextChars = [...digits];
        nextChars[index] = "";
        onChange(nextChars.join(""));
      } else if (index > 0) {
        e.preventDefault();
        const prevIdx = index - 1;
        const nextChars = [...digits];
        nextChars[prevIdx] = "";
        onChange(nextChars.join(""));
        inputRefs.current[prevIdx]?.focus();
      }
    } else if (e.key === "ArrowLeft" && index > 0) {
      e.preventDefault();
      inputRefs.current[index - 1]?.focus();
    } else if (e.key === "ArrowRight" && index < length - 1) {
      e.preventDefault();
      inputRefs.current[index + 1]?.focus();
    }
  };

  const handlePaste = (e: React.ClipboardEvent<HTMLInputElement>) => {
    e.preventDefault();
    const pasted = e.clipboardData.getData("text").replace(/\D/g, "").slice(0, length);
    if (!pasted) return;
    onChange(pasted);
    const focusIdx = Math.min(pasted.length, length - 1);
    inputRefs.current[focusIdx]?.focus();
  };

  return (
    <div
      id={id}
      role="group"
      aria-label={ariaLabel}
      className={cx("grid grid-cols-6 gap-2 sm:gap-2.5 w-full", className)}
    >
      {digits.map((digit, index) => (
        <input
          key={index}
          ref={(el) => {
            inputRefs.current[index] = el;
          }}
          type="text"
          inputMode="numeric"
          autoComplete={index === 0 ? "one-time-code" : "off"}
          pattern="[0-9]*"
          maxLength={length}
          autoFocus={autoFocus && index === 0}
          disabled={disabled}
          value={digit}
          aria-label={`Digit ${index + 1} of ${length}`}
          onChange={(e) => updateAt(index, e.target.value)}
          onKeyDown={(e) => handleKeyDown(index, e)}
          onPaste={handlePaste}
          onFocus={(e) => e.currentTarget.select()}
          className={cx(
            "h-12 w-full rounded-2lg text-center font-mono text-title-3-semibold tabular-nums",
            "bg-background-tertiary-default text-text-primary",
            "border border-border-button-default/60",
            "ring-2 ring-inset ring-transparent",
            "transition-[background-color,box-shadow,border-color,color] duration-150 ease",
            "focus:outline-none focus:ring-border-focus-ring focus:border-accent-500/40 focus:bg-background-primary-default",
            "disabled:bg-input-disabled-background disabled:text-input-disabled-text disabled:cursor-not-allowed",
            digit && "border-accent-500/40",
          )}
        />
      ))}
    </div>
  );
};
