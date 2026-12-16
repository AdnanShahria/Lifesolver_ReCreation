import React from "react";
import {
  RiAlertFill,
  RiCalendarCheckFill,
  RiCheckboxCircleFill,
  RiFlashlightFill,
  RiMailSendLine,
} from "@remixicon/react";
import { ProgressBar, ProgressCircle } from "@/components/base/progress/progress";
import { Chip } from "@/components/base/badges/chip";
import { SpotlightCard } from "@/components/libraries/aceternity/SpotlightCard";
import { FlipCounter } from "@/components/libraries/obsidian/MagneticButton";
import { cx } from "@/utils/cx";
import type { Task } from "../types";
import { getIsoDate, usePlannerStats } from "../hooks/usePlanner";

export type QuickFocusFilter = "all" | "overdue" | "high_priority" | "pinned";

interface PlannerInsightsBarProps {
  tasks: Task[];
  activeQuickFilter: QuickFocusFilter;
  onChangeQuickFilter: (filter: QuickFocusFilter) => void;
  onJumpToMatrix: () => void;
}

/**
 * Interactive Planner KPI & Momentum Strip powered by BoardUI Progress/Chip,
 * Aceternity SpotlightCard, Obsidian FlipCounter, and live usePlannerStats().
 */
export const PlannerInsightsBar: React.FC<PlannerInsightsBarProps> = ({
  tasks,
  activeQuickFilter,
  onChangeQuickFilter,
  onJumpToMatrix,
}) => {
  const { data: stats } = usePlannerStats();
  const todayStr = getIsoDate(0);

  const nonAbandoned = tasks.filter(
    (t) => !t.wontDo && t.status !== "wont_do" && t.status !== "trashed",
  );
  const totalCount = nonAbandoned.length;
  const completedCount = nonAbandoned.filter((t) => t.completed).length;
  const activeTasks = nonAbandoned.filter((t) => !t.completed);
  const viewOverdueCount = activeTasks.filter((t) => t.dueDate && t.dueDate < todayStr).length;
  const highPriorityCount = activeTasks.filter(
    (t) => t.priority === "urgent" || t.priority === "high",
  ).length;
  const completionPct = totalCount > 0 ? Math.round((completedCount / totalCount) * 100) : 0;

  const pendingTotal = stats?.pendingCount ?? activeTasks.length;
  const overdueTotal = stats?.overdueCount ?? viewOverdueCount;
  const todayTotal = stats?.todayCount ?? activeTasks.filter((t) => t.dueDate && t.dueDate <= todayStr).length;
  const next7DaysTotal = stats?.next7DaysCount ?? 0;
  const orbitmailQueue = stats?.orbitmailCount ?? activeTasks.filter((t) => t.orbitmailNotify).length;

  const cards = [
    {
      id: "all" as const,
      label: "Pending Queue",
      value: pendingTotal,
      badge: `${todayTotal} today`,
      badgeColor: "purple" as const,
      icon: RiCalendarCheckFill,
      tone: "from-violet-500 to-indigo-600",
      spotlight: "rgba(139, 92, 246, 0.14)",
      caption: `${next7DaysTotal} scheduled next 7 days`,
    },
    {
      id: "overdue" as const,
      label: "Overdue Radar",
      value: overdueTotal,
      badge: overdueTotal > 0 ? "Needs attention" : "On track",
      badgeColor: overdueTotal > 0 ? ("rose" as const) : ("lime" as const),
      icon: RiAlertFill,
      tone: overdueTotal > 0 ? "from-rose-500 to-red-600" : "from-emerald-500 to-teal-600",
      spotlight: overdueTotal > 0 ? "rgba(244, 63, 94, 0.14)" : "rgba(16, 185, 129, 0.12)",
      caption: overdueTotal > 0 ? "Click to isolate overdue" : "Zero overdue backlog",
    },
    {
      id: "high_priority" as const,
      label: "Urgent & High",
      value: highPriorityCount,
      badge: "Priority focus",
      badgeColor: highPriorityCount > 0 ? ("orange" as const) : ("neutral" as const),
      icon: RiFlashlightFill,
      tone: "from-amber-400 to-orange-500",
      spotlight: "rgba(245, 158, 11, 0.14)",
      caption: "Filter critical tasks in view",
    },
    {
      id: "pinned" as const,
      label: "OrbitMail Queue",
      value: orbitmailQueue,
      badge: `${completionPct}% done`,
      badgeColor: "cyan" as const,
      icon: RiMailSendLine,
      tone: "from-sky-400 to-blue-600",
      spotlight: "rgba(56, 189, 248, 0.14)",
      caption: "Alert-enabled tasks",
    },
  ];

  return (
    <div className="space-y-3">
      {/* 4 Compact KPI Cards */}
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
                "td-card-interactive cursor-pointer rounded-2xl border p-3.5 transition-[border-color,box-shadow] duration-150 select-none",
                "bg-background-primary-default",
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
                  <span className="tabular-nums">{card.badge}</span>
                </Chip>
              </div>

              <div className="mt-2.5 flex items-baseline justify-between gap-2">
                <div>
                  <p className="text-caption-1-medium text-text-secondary">{card.label}</p>
                  <div className="text-title-1-semibold text-text-primary mt-0.5 tabular-nums">
                    <FlipCounter value={card.value} />
                  </div>
                </div>
              </div>

              <p className="mt-1.5 text-[11px] text-text-tertiary truncate">{card.caption}</p>
            </SpotlightCard>
          );
        })}
      </div>

      {/* Momentum Strip */}
      <div className="flex flex-col gap-3 rounded-2xl border border-border-button-default bg-background-primary-default px-3.5 py-2.5 shadow-card sm:flex-row sm:items-center sm:justify-between sm:gap-4 sm:px-4">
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

        <div className="flex flex-wrap items-center gap-2 text-caption-1-medium text-text-secondary">
          <span className="tabular-nums">
            {completedCount}/{totalCount} in view
          </span>
          <span className="text-separator-border">|</span>
          <span className="tabular-nums text-text-tertiary">
            Today {todayTotal} · 7D {next7DaysTotal}
          </span>
          <span className="text-separator-border">|</span>
          <button
            type="button"
            onClick={onJumpToMatrix}
            className="cursor-pointer font-semibold text-accent-500 transition-colors hover:underline"
          >
            Prioritize in Matrix →
          </button>
        </div>
      </div>
    </div>
  );
};
