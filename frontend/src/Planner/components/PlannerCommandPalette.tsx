import React from "react";
import {
  RiAddCircleLine,
  RiCalendar2Line,
  RiCalendarCheckLine,
  RiCheckDoubleLine,
  RiCloseCircleLine,
  RiContrast2Line,
  RiGridLine,
  RiInboxLine,
  RiLayoutColumnLine,
  RiListCheck2,
  RiMoonLine,
  RiPlayCircleLine,
  RiSunLine,
} from "@remixicon/react";
import {
  CommandPalette,
  CommandPaletteItem,
  CommandPaletteSection,
} from "@/components/base/command-palette/command-palette";
import type { SmartView, Task, TaskList, ViewMode } from "../types";

interface PlannerCommandPaletteProps {
  isOpen: boolean;
  onOpenChange: (open: boolean) => void;
  tasks: Task[];
  lists: TaskList[];
  isDark: boolean;
  onToggleTheme: () => void;
  onSelectSmartView: (view: SmartView) => void;
  onSelectList: (listId: string) => void;
  onSelectViewMode: (mode: ViewMode) => void;
  onOpenCreateTask: () => void;
  onToggleMultiSelect: () => void;
  onSelectTask: (taskId: string) => void;
  onStartFocus: (task: Task) => void;
}

/**
 * ⌘K / Ctrl+K Planner Command Palette powered by BoardUI CommandPalette.
 */
export const PlannerCommandPalette: React.FC<PlannerCommandPaletteProps> = ({
  isOpen,
  onOpenChange,
  tasks,
  lists,
  isDark,
  onToggleTheme,
  onSelectSmartView,
  onSelectList,
  onSelectViewMode,
  onOpenCreateTask,
  onToggleMultiSelect,
  onSelectTask,
  onStartFocus,
}) => {
  const activeTasks = tasks.filter((t) => !t.completed && !t.wontDo && t.status !== "wont_do").slice(0, 12);

  const handleAction = (rawKey: React.Key) => {
    const key = String(rawKey);

    if (key === "action:new-task") {
      onOpenCreateTask();
      return;
    }
    if (key === "action:multi-select") {
      onToggleMultiSelect();
      return;
    }
    if (key === "action:toggle-theme") {
      onToggleTheme();
      return;
    }
    if (key === "action:focus-first" && activeTasks[0]) {
      onStartFocus(activeTasks[0]);
      return;
    }

    if (key.startsWith("view:")) {
      onSelectViewMode(key.replace("view:", "") as ViewMode);
      return;
    }

    if (key.startsWith("smart:")) {
      onSelectSmartView(key.replace("smart:", "") as SmartView);
      return;
    }

    if (key.startsWith("list:")) {
      onSelectList(key.replace("list:", ""));
      return;
    }

    if (key.startsWith("task:")) {
      onSelectTask(key.replace("task:", ""));
    }
  };

  return (
    <CommandPalette
      isOpen={isOpen}
      onOpenChange={onOpenChange}
      shortcut="k"
      aria-label="Planner Command Palette"
      placeholder="Jump to a task, smart view, list, or command…"
      onAction={handleAction}
    >
      <CommandPaletteSection title="Quick Actions">
        <CommandPaletteItem id="action:new-task" icon={RiAddCircleLine} shortcut="N">
          Create new task
        </CommandPaletteItem>
        <CommandPaletteItem id="action:multi-select" icon={RiCheckDoubleLine} description="Batch actions">
          Toggle multi-select mode
        </CommandPaletteItem>
        {activeTasks[0] && (
          <CommandPaletteItem
            id="action:focus-first"
            icon={RiPlayCircleLine}
            description={activeTasks[0].title}
          >
            Start Focus on top active task
          </CommandPaletteItem>
        )}
        <CommandPaletteItem
          id="action:toggle-theme"
          icon={isDark ? RiSunLine : RiMoonLine}
          description={isDark ? "Switch to Light" : "Switch to Dark"}
        >
          Toggle appearance theme
        </CommandPaletteItem>
      </CommandPaletteSection>

      <CommandPaletteSection title="Layout Modes">
        <CommandPaletteItem id="view:list" icon={RiListCheck2} description="View mode">
          List View
        </CommandPaletteItem>
        <CommandPaletteItem id="view:kanban" icon={RiLayoutColumnLine} description="View mode">
          Kanban Board View
        </CommandPaletteItem>
        <CommandPaletteItem id="view:matrix" icon={RiGridLine} description="View mode">
          Eisenhower Matrix View
        </CommandPaletteItem>
      </CommandPaletteSection>

      <CommandPaletteSection title="Smart Views">
        <CommandPaletteItem id="smart:today" icon={RiCalendarCheckLine} description="Smart View">
          Today
        </CommandPaletteItem>
        <CommandPaletteItem id="smart:tomorrow" icon={RiCalendar2Line} description="Smart View">
          Tomorrow
        </CommandPaletteItem>
        <CommandPaletteItem id="smart:inbox" icon={RiInboxLine} description="Smart View">
          Inbox
        </CommandPaletteItem>
        <CommandPaletteItem id="smart:all" icon={RiContrast2Line} description="Smart View">
          All Tasks
        </CommandPaletteItem>
        <CommandPaletteItem id="smart:wont_do" icon={RiCloseCircleLine} description="Smart View">
          Won&apos;t Do
        </CommandPaletteItem>
      </CommandPaletteSection>

      {lists.length > 0 && (
        <CommandPaletteSection title="Project Lists">
          {lists.map((list) => (
            <CommandPaletteItem
              key={list.id}
              id={`list:${list.id}`}
              description={`${list.taskCount ?? 0} tasks`}
            >
              <span className="inline-flex items-center gap-2">
                <span
                  className="size-2.5 rounded-full shrink-0"
                  style={{ backgroundColor: list.color }}
                />
                <span>{list.name}</span>
              </span>
            </CommandPaletteItem>
          ))}
        </CommandPaletteSection>
      )}

      {activeTasks.length > 0 && (
        <CommandPaletteSection title="Open Active Task">
          {activeTasks.map((task) => (
            <CommandPaletteItem
              key={task.id}
              id={`task:${task.id}`}
              description={task.priority}
            >
              {task.title}
            </CommandPaletteItem>
          ))}
        </CommandPaletteSection>
      )}
    </CommandPalette>
  );
};
