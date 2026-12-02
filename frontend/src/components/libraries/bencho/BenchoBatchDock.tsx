import React from "react";
import { motion, AnimatePresence } from "motion/react";
import { CheckCircle2, Calendar, Flag, Trash2, X } from "lucide-react";
import type { PriorityLevel } from "@/Planner/types";

export interface BenchoBatchDockProps {
  selectedCount: number;
  isPending?: boolean;
  onCompleteAll: () => void;
  onRescheduleToday: () => void;
  onRescheduleTomorrow: () => void;
  onSetPriority: (priority: PriorityLevel) => void;
  onDeleteSelected: () => void;
  onClearSelection: () => void;
}

/**
 * Bencho-style spring-animated floating action dock for multi-task batch operations.
 */
export const BenchoBatchDock: React.FC<BenchoBatchDockProps> = ({
  selectedCount,
  isPending = false,
  onCompleteAll,
  onRescheduleToday,
  onRescheduleTomorrow,
  onSetPriority,
  onDeleteSelected,
  onClearSelection,
}) => {
  return (
    <AnimatePresence>
      {selectedCount > 0 && (
        <motion.div
          initial={{ opacity: 0, y: 28, scale: 0.94, filter: "blur(4px)" }}
          animate={{ opacity: 1, y: 0, scale: 1, filter: "blur(0px)" }}
          exit={{ opacity: 0, y: 24, scale: 0.95, filter: "blur(3px)" }}
          transition={{ type: "spring", stiffness: 460, damping: 32 }}
          className="fixed bottom-20 left-1/2 z-40 flex w-[calc(100vw-24px)] max-w-2xl -translate-x-1/2 flex-wrap items-center justify-center gap-1.5 rounded-2xl border border-border-button-default bg-background-primary-default/95 px-3 py-2.5 shadow-sidebar backdrop-blur-xl md:bottom-5 sm:w-auto sm:justify-start sm:gap-2"
        >
          <div className="flex items-center gap-2 pe-2 border-e border-separator-border">
            <span className="inline-flex size-6 items-center justify-center rounded-full bg-accent-600 text-caption-1-semibold text-text-white tabular-nums">
              {selectedCount}
            </span>
            <span className="text-body-2-medium text-text-primary whitespace-nowrap">
              selected
            </span>
          </div>

          <button
            type="button"
            disabled={isPending}
            onClick={onCompleteAll}
            className="inline-flex items-center gap-1.5 rounded-xl bg-emerald-500/12 px-2.5 py-1.5 text-caption-1-semibold text-emerald-600 transition-colors hover:bg-emerald-500/20 disabled:opacity-50 dark:text-emerald-400"
          >
            <CheckCircle2 className="size-3.5" />
            <span>Complete</span>
          </button>

          <button
            type="button"
            disabled={isPending}
            onClick={onRescheduleToday}
            className="inline-flex items-center gap-1.5 rounded-xl bg-background-secondary-default px-2.5 py-1.5 text-caption-1-semibold text-text-primary transition-colors hover:bg-background-secondary-hover disabled:opacity-50"
          >
            <Calendar className="size-3.5 text-accent-500" />
            <span>Today</span>
          </button>

          <button
            type="button"
            disabled={isPending}
            onClick={onRescheduleTomorrow}
            className="inline-flex items-center gap-1.5 rounded-xl bg-background-secondary-default px-2.5 py-1.5 text-caption-1-semibold text-text-primary transition-colors hover:bg-background-secondary-hover disabled:opacity-50"
          >
            <Calendar className="size-3.5 text-sky-500" />
            <span>Tomorrow</span>
          </button>

          <div className="flex items-center gap-1 rounded-xl bg-background-secondary-default p-1">
            <Flag className="ms-1 size-3 text-text-tertiary" />
            {(["urgent", "high", "medium", "low"] as PriorityLevel[]).map((prio) => (
              <button
                key={prio}
                type="button"
                disabled={isPending}
                onClick={() => onSetPriority(prio)}
                title={`Set priority: ${prio}`}
                className="rounded-lg px-2 py-0.5 text-[11px] font-medium capitalize text-text-secondary transition-colors hover:bg-background-primary-default hover:text-text-primary"
              >
                {prio}
              </button>
            ))}
          </div>

          <button
            type="button"
            disabled={isPending}
            onClick={onDeleteSelected}
            className="inline-flex items-center gap-1.5 rounded-xl bg-rose-500/12 px-2.5 py-1.5 text-caption-1-semibold text-rose-600 transition-colors hover:bg-rose-500/20 disabled:opacity-50 dark:text-rose-400"
          >
            <Trash2 className="size-3.5" />
            <span>Delete</span>
          </button>

          <button
            type="button"
            onClick={onClearSelection}
            title="Clear selection"
            className="ms-1 rounded-full p-1 text-text-tertiary transition-colors hover:bg-background-secondary-default hover:text-text-primary"
          >
            <X className="size-3.5" />
          </button>
        </motion.div>
      )}
    </AnimatePresence>
  );
};
