import React from "react";
import {
  RiAlertFill,
  RiCalendarCheckFill,
  RiCheckboxCircleFill,
  RiFlashlightFill,
  RiPushpinFill,
} from "@remixicon/react";
import { ProgressBar, ProgressCircle } from "@/components/base/progress/progress";
import { Chip } from "@/components/base/badges/chip";
import { SpotlightCard } from "@/components/libraries/aceternity/SpotlightCard";
import { FlipCounter } from "@/components/libraries/obsidian/MagneticButton";
import { cx } from "@/utils/cx";
import type { Task } from "../types";
import { getIsoDate } from "../hooks/usePlanner";

export type QuickFocusFilter = "all" | "overdue" | "high_priority" | "pinned";

interface PlannerInsightsBarProps {
  tasks: Task[];
  activeQuickFilter: QuickFocusFilter;
  onChangeQuickFilter: (filter: QuickFocusFilter) => void;
  onJumpToMatrix: () => void;
}

/**
 * Interactive Planner KPI & Momentum Strip powered by BoardUI Progress/Chip,
 * Aceternity SpotlightCard, and Obsidian FlipCounter.
 */
export const PlannerInsightsBar: React.FC<PlannerInsightsBarProps> = ({
  tasks,
  activeQuickFilter,
  onChangeQuickFilter,
  onJumpToMatrix,
}) => {
  const todayStr = getIsoDate(0);

  const nonAbandoned = tasks.filter((t) => !t.wontDo && t.status !== "wont_do");
  const totalCount = nonAbandoned.length;
  const completedCount = nonAbandoned.filter((t) => t.completed).length;
  const activeTasks = nonAbandoned.filter((t) => !t.completed);
  const overdueCount = activeTasks.filter((t) => t.dueDate && t.dueDate < todayStr).length;
  const highPriorityCount = activeTasks.filter(
    (t) => t.priority === "urgent" || t.priority === "high",
  ).length;
  const pinnedCount = activeTasks.filter((t) => t.isPinned).length;
  const completionPct = totalCount > 0 ? Math.round((completedCount / totalCount) * 100) : 0;

  const cards = [
    {
      id: "all" as const,
      label: "Active Queue",
      value: activeTasks.length,
      badge: `${totalCount} total`,
      badgeColor: "purple" as const,
      icon: RiCalendarCheckFill,
      tone: "from-violet-500 to-indigo-600",
      spotlight: "rgba(139, 92, 246, 0.16)",
      caption: "Show all in current view",
    },
    {
      id: "overdue" as const,
      label: "Overdue Radar",
      value: overdueCount,
      badge: overdueCount > 0 ? "Needs attention" : "On track",
      badgeColor: overdueCount > 0 ? ("rose" as const) : ("lime" as const),
      icon: RiAlertFill,
      tone: overdueCount > 0 ? "from-rose-500 to-red-600" : "from-emerald-500 to-teal-600",
      spotlight: overdueCount > 0 ? "rgba(244, 63, 94, 0.16)" : "rgba(16, 185, 129, 0.14)",
      caption: overdueCount > 0 ? "Click to isolate overdue" : "Zero overdue backlog",
    },
    {
      id: "high_priority" as const,
      label: "Urgent & High",
      value: highPriorityCount,
      badge: "Priority focus",
      badgeColor: highPriorityCount > 0 ? ("orange" as const) : ("neutral" as const),
      icon: RiFlashlightFill,
      tone: "from-amber-400 to-orange-500",
      spotlight: "rgba(245, 158, 11, 0.15)",
      caption: "Filter critical tasks",
    },
    {
      id: "pinned" as const,
      label: "Pinned Focus",
      value: pinnedCount,
      badge: `${completionPct}% done`,
      badgeColor: "cyan" as const,
      icon: RiPushpinFill,
      tone: "from-sky-400 to-blue-600",
      spotlight: "rgba(56, 189, 248, 0.15)",
      caption: "Top pinned priorities",
    },
  ];

  return (
    <div className="space-y-3">
      {/* Interactive KPI Bento Row (Mobile 2-col -> Tablet 2/4-col -> Laptop 4-col) */}
      <div className="grid grid-cols-2 gap-2.5 sm:gap-3 md:grid-cols-4">
        {cards.map((card) => {
          const Icon = card.icon;
          const isSelected = activeQuickFilter === card.id;
          return (
            <SpotlightCard
              key={card.id}
              spotlightColor={card.spotlight}
              onClick={() =>
                onChangeQuickFilter(
                  isSelected && card.id !== "all" ? "all" : card.id,
                )
              }
              className={cx(
                "td-card-interactive cursor-pointer rounded-2xl border p-3.5 transition-all select-none",
                "bg-background-primary-default/85 backdrop-blur-xl",
                isSelected
                  ? "border-accent-500 ring-1 ring-accent-500/30 shadow-sm"
                  : "border-border-button-default shadow-card hover:border-border-button-hover",
              )}
            >
              <div className="flex items-start justify-between gap-2">
                <span
                  className={cx(
                    "flex size-8 shrink-0 items-center justify-center rounded-xl bg-linear-to-b text-text-white shadow-xs",
                    card.tone,
                  )}
                >
                  <Icon className="size-4" aria-hidden />
                </span>
                <Chip variant="caption" color={card.badgeColor}>
                  {card.badge}
                </Chip>
              </div>

              <div className="mt-2.5 flex items-baseline justify-between gap-2">
                <div>
                  <p className="text-caption-1-medium text-text-secondary">{card.label}</p>
                  <div className="text-title-1-semibold text-text-primary mt-0.5">
                    <FlipCounter value={card.value} />
                  </div>
                </div>
              </div>

              <p className="mt-1.5 text-[11px] text-text-tertiary truncate">{card.caption}</p>
            </SpotlightCard>
          );
        })}
      </div>

      {/* Momentum Progress Strip */}
      <div className="flex flex-col gap-3 rounded-2xl border border-border-button-default bg-background-primary-default/80 px-3.5 py-2.5 backdrop-blur-xl shadow-card sm:flex-row sm:items-center sm:justify-between sm:gap-4 sm:px-4">
        <div className="flex items-center gap-3 min-w-0 flex-1 sm:min-w-55">
          <ProgressCircle
            value={completionPct}
            size="lg"
            aria-label="Task completion progress"
            className="text-accent-500"
          />
          <div className="min-w-0 flex-1 max-w-md">
            <ProgressBar
              label={
                <span className="inline-flex items-center gap-1.5 text-body-2-medium text-text-primary">
                  <RiCheckboxCircleFill className="size-4 text-emerald-500" aria-hidden />
                  <span>Daily Execution Momentum</span>
                </span>
              }
              value={completionPct}
              size="sm"
            />
          </div>
        </div>

        <div className="flex items-center gap-2 text-caption-1-medium text-text-secondary">
          <span className="tabular-nums">
            {completedCount}/{totalCount} tasks completed
          </span>
          <span className="text-separator-border">|</span>
          <button
            type="button"
            onClick={onJumpToMatrix}
            className="cursor-pointer font-semibold text-accent-600 transition-colors hover:text-accent-500 dark:text-accent-400"
          >
            Prioritize in Matrix →
          </button>
        </div>
      </div>
    </div>
  );
};
