import React from "react";
import { motion, AnimatePresence } from "motion/react";
import { Ban } from "lucide-react";
import { cx } from "@/utils/cx";

export interface BenchoTaskCheckboxProps {
  checked: boolean;
  wontDo?: boolean;
  ringClassName?: string;
  completedBgClassName?: string;
  title?: string;
  onClick: (e: React.MouseEvent<HTMLButtonElement>) => void;
}

/**
 * Bencho-inspired tactile spring checkbox with animated SVG checkmark stroke
 * and subtle completion burst ring.
 */
export const BenchoTaskCheckbox: React.FC<BenchoTaskCheckboxProps> = ({
  checked,
  wontDo = false,
  ringClassName = "border-neutral-300 dark:border-zinc-600",
  completedBgClassName = "bg-blue-600",
  title,
  onClick,
}) => {
  return (
    <motion.button
      type="button"
      title={title}
      onClick={onClick}
      whileHover={{ scale: 1.08 }}
      whileTap={{ scale: 0.88 }}
      transition={{ type: "spring", stiffness: 520, damping: 28 }}
      className="relative mt-0.5 flex size-5 shrink-0 cursor-pointer items-center justify-center rounded-full outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring"
    >
      <AnimatePresence>
        {checked && !wontDo && (
          <motion.span
            key="burst"
            aria-hidden
            initial={{ scale: 0.6, opacity: 0.55 }}
            animate={{ scale: 1.75, opacity: 0 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.38, ease: "easeOut" }}
            className={cx("pointer-events-none absolute inset-0 rounded-full", completedBgClassName)}
          />
        )}
      </AnimatePresence>

      {wontDo ? (
        <span className="flex size-4 items-center justify-center rounded-full bg-slate-200 text-slate-500 dark:bg-zinc-700 dark:text-zinc-300">
          <Ban className="size-2.5" />
        </span>
      ) : checked ? (
        <motion.span
          key="checked"
          initial={{ scale: 0.72 }}
          animate={{ scale: 1 }}
          transition={{ type: "spring", stiffness: 600, damping: 24 }}
          className={cx(
            "flex size-4 items-center justify-center rounded-full text-text-white shadow-xs",
            completedBgClassName,
          )}
        >
          <svg viewBox="0 0 14 14" className="size-3 fill-none" aria-hidden>
            <motion.path
              d="M3 7.2L5.7 10L11 4.2"
              stroke="currentColor"
              strokeWidth={2.2}
              strokeLinecap="round"
              strokeLinejoin="round"
              initial={{ pathLength: 0 }}
              animate={{ pathLength: 1 }}
              transition={{ duration: 0.22, ease: "easeOut" }}
            />
          </svg>
        </motion.span>
      ) : (
        <span
          className={cx(
            "size-4 rounded-full border-2 transition-colors duration-150",
            ringClassName,
          )}
        />
      )}
    </motion.button>
  );
};
