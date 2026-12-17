import React, { useState, useMemo, useEffect } from 'react';
import { motion, AnimatePresence, useReducedMotion } from 'motion/react';
import {
  SlidersHorizontal,
  LayoutGrid,
  MoreVertical,
  Plus,
  Search,
  X,
  ChevronDown,
  ChevronRight,
  Check,
  CheckSquare,
  StickyNote,
  Repeat,
  Ban,
  List,
  Columns3,
  Grid2X2,
  Timer,
  FolderOpen,
  Command,
  Settings2,
  RotateCcw,
  Trash2,
  CalendarDays
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { toast } from '@/components/base/toast/toast';
import type {
  Task,
  TaskList,
  SmartView,
  ViewMode,
  PriorityLevel,
  TaskStatus
} from '../../types';
import {
  useTasks,
  useToggleTaskComplete,
  useRestoreTask,
  useDeleteTask,
  useEmptyTrash,
  getIsoDate
} from '../../hooks/usePlanner';
import type { QuickFocusFilter } from '../PlannerInsightsBar';
import { TaskKanbanView } from '../TaskKanbanView';
import { EisenhowerMatrixView } from '../EisenhowerMatrixView';
import { MobileWeekStrip } from './MobileWeekStrip';
import {
  MobileQuickAddSheet,
  type MobileQuickAddDraft
} from './MobileQuickAddSheet';
import { getMonthTitle } from './quickAddOptions';

interface MobilePlannerViewProps {
  tasks: Task[];
  lists: TaskList[];
  viewMode: ViewMode;
  onChangeViewMode: (mode: ViewMode) => void;
  activeSmartView: SmartView | null;
  onSelectSmartView: (view: SmartView) => void;
  activeListId: string | null;
  onSelectListId: (listId: string | null) => void;
  activeTag: string | null;
  onSelectTag: (tag: string | null) => void;
  selectedDate: string | null;
  onSelectDate: (date: string | null) => void;
  quickFilter: QuickFocusFilter;
  onChangeQuickFilter: (filter: QuickFocusFilter) => void;
  orbitmailFilter: boolean;
  onToggleOrbitmailFilter: () => void;
  searchQuery: string;
  onChangeSearchQuery: (q: string) => void;
  selectedTaskId: string | null;
  onSelectTask: (taskId: string) => void;
  isMultiSelectMode: boolean;
  onToggleMultiSelectMode: () => void;
  selectedBatchIds: string[];
  onToggleBatchSelect: (taskId: string) => void;
  onOpenSidebarDrawer: () => void;
  onOpenCommandPalette: () => void;
  onStartFocusSession: (task: Task) => void;
  focusActiveTask: Task | null;
  onReopenFocusModal: () => void;
  onOpenCreateModalFromDraft: (draft: MobileQuickAddDraft) => void;
  onOpenCreateModalForStatus: (defaultStatus?: TaskStatus) => void;
  onOpenCreateModalForPriority: (defaultPriority?: PriorityLevel) => void;
}

type HeaderMenu = 'filter' | 'layout' | 'more' | null;

const SMART_VIEW_OPTIONS: Array<{ id: SmartView; label: string }> = [
  { id: 'today', label: 'Today' },
  { id: 'inbox', label: 'Inbox' },
  { id: 'tomorrow', label: 'Tomorrow' },
  { id: '7days', label: 'Next 7 Days' },
  { id: 'all', label: 'All Tasks' },
  { id: 'completed', label: 'Completed' },
  { id: 'wont_do', label: "Won't Do" },
  { id: 'trash', label: 'Trash' }
];

const QUICK_FILTER_OPTIONS: Array<{ id: QuickFocusFilter; label: string }> = [
  { id: 'all', label: 'All Active' },
  { id: 'overdue', label: 'Overdue' },
  { id: 'high_priority', label: 'High Priority' },
  { id: 'pinned', label: 'Pinned' }
];

function getPriorityBorderColor(priority: PriorityLevel): string {
  switch (priority) {
    case 'urgent':
      return '#E03131';
    case 'high':
      return '#FFB000';
    case 'medium':
    case 'low':
      return '#4D6BFE';
    case 'none':
    default:
      return '#71717A';
  }
}

function formatShortDate(iso: string): string {
  try {
    const parts = iso.split('-').map((n) => parseInt(n, 10));
    if (parts.length === 3 && !parts.some(Number.isNaN)) {
      const d = new Date(parts[0], parts[1] - 1, parts[2]);
      return d.toLocaleDateString('en-US', { month: 'short', day: 'numeric' });
    }
  } catch {
    // fallback
  }
  return iso;
}

function formatGroupDayHeading(iso: string): string {
  const todayIso = getIsoDate(0);
  const tomorrowIso = getIsoDate(1);
  if (iso === todayIso) return 'Today';
  if (iso === tomorrowIso) return 'Tomorrow';
  try {
    const parts = iso.split('-').map((n) => parseInt(n, 10));
    if (parts.length === 3 && !parts.some(Number.isNaN)) {
      const d = new Date(parts[0], parts[1] - 1, parts[2]);
      return d.toLocaleDateString('en-US', {
        weekday: 'short',
        month: 'short',
        day: 'numeric'
      });
    }
  } catch {
    // fallback
  }
  return iso;
}

export const MobilePlannerView: React.FC<MobilePlannerViewProps> = ({
  tasks,
  lists,
  viewMode,
  onChangeViewMode,
  activeSmartView,
  onSelectSmartView,
  activeListId,
  onSelectListId,
  activeTag,
  onSelectTag,
  selectedDate,
  onSelectDate,
  quickFilter,
  onChangeQuickFilter,
  orbitmailFilter,
  onToggleOrbitmailFilter,
  searchQuery,
  onChangeSearchQuery,
  selectedTaskId,
  onSelectTask,
  isMultiSelectMode,
  onToggleMultiSelectMode,
  selectedBatchIds,
  onToggleBatchSelect,
  onOpenSidebarDrawer,
  onOpenCommandPalette,
  onStartFocusSession,
  focusActiveTask,
  onReopenFocusModal,
  onOpenCreateModalFromDraft,
  onOpenCreateModalForStatus,
  onOpenCreateModalForPriority
}) => {
  const prefersReducedMotion = useReducedMotion();
  const todayIso = getIsoDate(0);
  const tomorrowIso = getIsoDate(1);

  // Use shared cached all-tasks query for week strip task dot indicators & tag suggestions
  const { data: allTasks = [] } = useTasks();

  const toggleCompleteMutation = useToggleTaskComplete();
  const restoreTaskMutation = useRestoreTask();
  const deleteTaskMutation = useDeleteTask();
  const emptyTrashMutation = useEmptyTrash();

  const [weekAnchorDate, setWeekAnchorDate] = useState<string>(
    () => selectedDate || todayIso
  );
  const [openMenu, setOpenMenu] = useState<HeaderMenu>(null);
  const [isSearchOpen, setIsSearchOpen] = useState(false);
  const [completedCollapsed, setCompletedCollapsed] = useState(true);
  const [confirmEmptyTrash, setConfirmEmptyTrash] = useState(false);

  // Quick Add Bottom Sheet state
  const [isQuickAddOpen, setIsQuickAddOpen] = useState(false);
  const [openQuickAddInSettings, setOpenQuickAddInSettings] = useState(false);

  useEffect(() => {
    if (selectedDate) {
      setWeekAnchorDate(selectedDate);
    }
  }, [selectedDate]);

  useEffect(() => {
    if (activeSmartView === 'completed') {
      setCompletedCollapsed(false);
    } else {
      setCompletedCollapsed(true);
    }
  }, [activeSmartView]);

  const isTrashView =
    activeSmartView === 'trash' &&
    !activeListId &&
    !activeTag &&
    !selectedDate &&
    !orbitmailFilter;

  const isInboxView =
    activeSmartView === 'inbox' &&
    !activeListId &&
    !activeTag &&
    !selectedDate &&
    !orbitmailFilter;

  const resolvedActiveList = useMemo(() => {
    if (activeListId) return lists.find((l) => l.id === activeListId) || null;
    if (isInboxView) return lists.find((l) => l.isInbox) || null;
    return null;
  }, [lists, activeListId, isInboxView]);

  // Task counts by date for MobileWeekStrip dots
  const taskCountByDate = useMemo(() => {
    const map = new Map<string, number>();
    for (const t of allTasks) {
      if (
        !t.dueDate ||
        t.completed ||
        t.wontDo ||
        t.status === 'wont_do' ||
        t.status === 'trashed' ||
        t.status === 'archived'
      ) {
        continue;
      }
      map.set(t.dueDate, (map.get(t.dueDate) || 0) + 1);
    }
    return map;
  }, [allTasks]);

  const availableTags = useMemo(() => {
    const set = new Set<string>();
    for (const t of allTasks) {
      for (const tg of t.tags || []) {
        set.add(tg.toLowerCase());
      }
    }
    return Array.from(set);
  }, [allTasks]);

  // Optional non-default view pill (only shown when user leaves default Today/Calendar view)
  const activeViewPillLabel = useMemo(() => {
    if (orbitmailFilter) return 'OrbitMail';
    if (activeTag) return `#${activeTag}`;
    if (activeListId) {
      const list = lists.find((l) => l.id === activeListId);
      return list ? list.name : 'List';
    }
    if (activeSmartView && activeSmartView !== 'today') {
      const match = SMART_VIEW_OPTIONS.find((o) => o.id === activeSmartView);
      return match?.label || null;
    }
    return null;
  }, [orbitmailFilter, activeTag, activeListId, activeSmartView, lists]);

  const monthTitle = useMemo(() => {
    return getMonthTitle(selectedDate || weekAnchorDate);
  }, [selectedDate, weekAnchorDate]);

  // Group tasks cleanly into Overdue, Primary, Upcoming, Completed, Trashed
  const {
    trashedTasks,
    overdueTasks,
    primaryTasks,
    upcomingTasks,
    completedTasks
  } = useMemo(() => {
    const trashed: Task[] = [];
    const overdue: Task[] = [];
    const primary: Task[] = [];
    const upcoming: Task[] = [];
    const completed: Task[] = [];

    for (const t of tasks) {
      if (isTrashView || t.status === 'trashed') {
        trashed.push(t);
        continue;
      }
      if (t.completed || t.status === 'done') {
        completed.push(t);
        continue;
      }
      if (t.wontDo || t.status === 'wont_do') {
        if (activeSmartView === 'wont_do') primary.push(t);
        continue;
      }
      if (selectedDate) {
        primary.push(t);
        continue;
      }
      if (t.dueDate && t.dueDate < todayIso && activeSmartView !== 'tomorrow') {
        overdue.push(t);
        continue;
      }
      if (
        (activeSmartView === '7days' ||
          activeSmartView === 'all' ||
          activeSmartView === 'inbox' ||
          Boolean(activeListId) ||
          Boolean(activeTag)) &&
        t.dueDate &&
        t.dueDate > todayIso
      ) {
        upcoming.push(t);
        continue;
      }
      primary.push(t);
    }

    return {
      trashedTasks: trashed,
      overdueTasks: overdue,
      primaryTasks: primary,
      upcomingTasks: upcoming,
      completedTasks: completed
    };
  }, [
    tasks,
    isTrashView,
    selectedDate,
    todayIso,
    activeSmartView,
    activeListId,
    activeTag
  ]);

  const primaryGroupHeading = useMemo(() => {
    if (selectedDate) return formatGroupDayHeading(selectedDate);
    if (activeListId) return resolvedActiveList?.name || 'Tasks';
    if (activeTag) return `#${activeTag}`;
    if (orbitmailFilter) return 'OrbitMail Alerts';
    switch (activeSmartView) {
      case 'inbox':
        return 'Inbox';
      case 'tomorrow':
        return 'Tomorrow';
      case '7days':
        return 'Today';
      case 'all':
        return 'Today & Unscheduled';
      case 'wont_do':
        return "Won't Do";
      case 'completed':
        return 'Completed';
      case 'today':
      default:
        return 'Today';
    }
  }, [
    selectedDate,
    activeListId,
    resolvedActiveList,
    activeTag,
    orbitmailFilter,
    activeSmartView
  ]);

  const handleJumpToday = () => {
    onSelectDate(null);
    onSelectListId(null);
    onSelectTag(null);
    onSelectSmartView('today');
    setWeekAnchorDate(todayIso);
  };

  const handleSelectWeekDay = (iso: string) => {
    setWeekAnchorDate(iso);
    if (iso === todayIso) {
      onSelectDate(null);
      onSelectListId(null);
      onSelectTag(null);
      onSelectSmartView('today');
    } else if (selectedDate === iso) {
      onSelectDate(null);
      onSelectSmartView('today');
    } else {
      onSelectDate(iso);
      onSelectListId(null);
      onSelectTag(null);
    }
  };

  const handleOpenQuickAddComposer = () => {
    setOpenQuickAddInSettings(false);
    setIsQuickAddOpen(true);
  };

  const handleOpenQuickAddSettings = () => {
    setOpenMenu(null);
    setOpenQuickAddInSettings(true);
    setIsQuickAddOpen(true);
  };

  const handleTriggerFocus = () => {
    setOpenMenu(null);
    if (focusActiveTask) {
      onReopenFocusModal();
      return;
    }
    const candidate =
      primaryTasks[0] || overdueTasks[0] || upcomingTasks[0] || null;
    if (candidate) {
      onStartFocusSession(candidate);
    } else {
      toast.info('Select or create a task to start a focus session');
    }
  };

  const showWeekStrip =
    viewMode === 'list' &&
    !isTrashView &&
    activeSmartView !== 'completed' &&
    activeSmartView !== 'wont_do';

  const effectiveSelectedWeekDate = selectedDate || todayIso;

  const renderDueTag = (task: Task) => {
    if (!task.dueDate && !task.dueTime) return null;
    if (task.dueDate === todayIso) {
      return (
        <span className="shrink-0 text-xs font-medium text-[#4D6BFE] tabular-nums">
          {task.dueTime || 'Today'}
        </span>
      );
    }
    if (task.dueDate === tomorrowIso) {
      return (
        <span className="shrink-0 text-xs font-medium text-text-tertiary tabular-nums">
          {task.dueTime || 'Tomorrow'}
        </span>
      );
    }
    if (task.dueDate && task.dueDate < todayIso && !task.completed) {
      return (
        <span className="shrink-0 text-xs font-medium text-[#F43F5E] tabular-nums">
          {formatShortDate(task.dueDate)}
        </span>
      );
    }
    return (
      <span className="shrink-0 text-xs font-medium text-text-tertiary tabular-nums">
        {task.dueDate ? formatShortDate(task.dueDate) : task.dueTime}
      </span>
    );
  };

  const renderTaskRow = (task: Task) => {
    const isSelectedBatch = selectedBatchIds.includes(task.id);
    const borderColor = getPriorityBorderColor(task.priority);
    const totalSubtasks = task.subtasks?.length || 0;
    const doneSubtasks = task.subtasks?.filter((s) => s.completed).length || 0;
    const hasSubtleMeta =
      totalSubtasks > 0 ||
      task.kind === 'NOTE' ||
      (task.recurrence && task.recurrence !== 'none');

    return (
      <div
        key={task.id}
        role="button"
        tabIndex={0}
        onClick={() => {
          if (isMultiSelectMode) {
            onToggleBatchSelect(task.id);
          } else {
            onSelectTask(task.id);
          }
        }}
        onKeyDown={(e) => {
          if (e.key === 'Enter' || e.key === ' ') {
            e.preventDefault();
            if (isMultiSelectMode) {
              onToggleBatchSelect(task.id);
            } else {
              onSelectTask(task.id);
            }
          }
        }}
        className={cx(
          'td-row-settle flex min-h-12 w-full items-center gap-3 px-4 py-3 text-left transition-colors active:bg-background-secondary-default/70 dark:active:bg-white/5 cursor-pointer',
          selectedTaskId === task.id && 'bg-background-secondary-default/50 dark:bg-white/4'
        )}
      >
        {/* Left: 44x44 tap target wrapping priority-colored rounded-square checkbox */}
        {isMultiSelectMode ? (
          <button
            type="button"
            aria-label={isSelectedBatch ? 'Deselect task' : 'Select task'}
            onClick={(e) => {
              e.stopPropagation();
              onToggleBatchSelect(task.id);
            }}
            className="-m-2.5 flex size-11 shrink-0 items-center justify-center rounded-full p-2.5"
          >
            <span
              className={cx(
                'flex size-[18px] items-center justify-center rounded-[5px] border-[1.75px] transition-colors',
                isSelectedBatch
                  ? 'border-[#4D6BFE] bg-[#4D6BFE] text-white'
                  : 'border-zinc-500'
              )}
            >
              {isSelectedBatch && <Check className="size-3 stroke-[2.75]" />}
            </span>
          </button>
        ) : (
          <motion.button
            type="button"
            aria-label={
              task.completed
                ? `Mark "${task.title}" incomplete`
                : `Mark "${task.title}" complete`
            }
            onClick={(e) => {
              e.stopPropagation();
              toggleCompleteMutation.mutate(task.id);
            }}
            whileTap={prefersReducedMotion ? undefined : { scale: 0.85 }}
            transition={{ type: 'spring', stiffness: 520, damping: 28 }}
            className="-m-2.5 flex size-11 shrink-0 items-center justify-center rounded-full p-2.5 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#4D6BFE]"
          >
            {task.wontDo || task.status === 'wont_do' ? (
              <span className="flex size-[18px] items-center justify-center rounded-[5px] bg-zinc-500/20 text-zinc-400">
                <Ban className="size-3" />
              </span>
            ) : task.completed ? (
              <motion.span
                initial={prefersReducedMotion ? false : { scale: 0.78 }}
                animate={{ scale: 1 }}
                transition={{ type: 'spring', stiffness: 560, damping: 24 }}
                className="flex size-[18px] items-center justify-center rounded-[5px] bg-[#4D6BFE] text-white"
              >
                <svg viewBox="0 0 14 14" className="size-3 fill-none" aria-hidden>
                  <motion.path
                    d="M3 7.2L5.7 10L11 4.2"
                    stroke="currentColor"
                    strokeWidth={2.2}
                    strokeLinecap="round"
                    strokeLinejoin="round"
                    initial={prefersReducedMotion ? { pathLength: 1 } : { pathLength: 0 }}
                    animate={{ pathLength: 1 }}
                    transition={{ duration: 0.2, ease: 'easeOut' }}
                  />
                </svg>
              </motion.span>
            ) : (
              <span
                className="size-[18px] rounded-[5px] border-[1.75px] transition-colors"
                style={{ borderColor }}
              />
            )}
          </motion.button>
        )}

        {/* Center: Clean Task Title (+ minimal indicators only when present) */}
        <div className="min-w-0 flex-1">
          <div
            className={cx(
              'truncate text-[15px] font-medium leading-snug',
              task.completed
                ? 'line-through text-text-tertiary'
                : 'text-text-primary'
            )}
          >
            {task.title}
          </div>

          {hasSubtleMeta && (
            <div className="mt-0.5 flex items-center gap-2.5 text-[11px] text-text-tertiary">
              {totalSubtasks > 0 && (
                <span className="inline-flex items-center gap-1 tabular-nums">
                  <CheckSquare className="size-3" />
                  <span>
                    {doneSubtasks}/{totalSubtasks}
                  </span>
                </span>
              )}
              {task.kind === 'NOTE' && (
                <span className="inline-flex items-center gap-1">
                  <StickyNote className="size-3" />
                  <span>Note</span>
                </span>
              )}
              {task.recurrence && task.recurrence !== 'none' && (
                <Repeat className="size-3" />
              )}
            </div>
          )}
        </div>

        {/* Right: Due Tag or Trash Actions */}
        {isTrashView ? (
          <div
            className="flex items-center gap-1 shrink-0"
            onClick={(e) => e.stopPropagation()}
          >
            <button
              type="button"
              aria-label={`Restore ${task.title}`}
              onClick={() =>
                restoreTaskMutation.mutate(task.id, {
                  onSuccess: () => toast.success('Task restored')
                })
              }
              className="flex size-11 items-center justify-center rounded-xl text-[#4D6BFE] active:bg-[#4D6BFE]/10"
            >
              <RotateCcw className="size-4" />
            </button>
            <button
              type="button"
              aria-label={`Permanently delete ${task.title}`}
              onClick={() =>
                deleteTaskMutation.mutate(
                  { taskId: task.id, permanent: true },
                  { onSuccess: () => toast.success('Deleted permanently') }
                )
              }
              className="flex size-11 items-center justify-center rounded-xl text-rose-500 active:bg-rose-500/10"
            >
              <Trash2 className="size-4" />
            </button>
          </div>
        ) : (
          renderDueTag(task)
        )}
      </div>
    );
  };

  const renderGroupCard = (
    heading: string,
    items: Task[],
    options?: {
      headingClassName?: string;
      collapsible?: boolean;
      collapsed?: boolean;
      onToggleCollapse?: () => void;
    }
  ) => {
    if (items.length === 0) return null;
    const isCollapsible = Boolean(options?.collapsible);
    const isCollapsed = Boolean(options?.collapsed);

    return (
      <section className="overflow-hidden rounded-2xl border border-separator-border/60 bg-background-primary-default dark:bg-[#141416]">
        {isCollapsible ? (
          <button
            type="button"
            onClick={options?.onToggleCollapse}
            aria-expanded={!isCollapsed}
            className="flex min-h-11 w-full items-center justify-between px-4 py-2.5 text-left active:bg-background-secondary-default/50"
          >
            <span
              className={cx(
                'flex items-center gap-2 text-xs font-semibold tracking-wide',
                options?.headingClassName || 'text-text-tertiary'
              )}
            >
              {isCollapsed ? (
                <ChevronRight className="size-3.5" />
              ) : (
                <ChevronDown className="size-3.5" />
              )}
              <span>{heading}</span>
            </span>
            <span className="text-xs font-medium tabular-nums text-text-tertiary">
              {items.length}
            </span>
          </button>
        ) : (
          <div className="flex items-center justify-between px-4 pt-3 pb-1">
            <h2
              className={cx(
                'text-xs font-semibold tracking-wide',
                options?.headingClassName || 'text-text-tertiary'
              )}
            >
              {heading}
            </h2>
            <span className="text-xs font-medium tabular-nums text-text-tertiary">
              {items.length}
            </span>
          </div>
        )}

        {!isCollapsed && (
          <div className="divide-y divide-separator-border/50">
            {items.map((task) => renderTaskRow(task))}
          </div>
        )}
      </section>
    );
  };

  const hasAnyListItems =
    trashedTasks.length > 0 ||
    overdueTasks.length > 0 ||
    primaryTasks.length > 0 ||
    upcomingTasks.length > 0 ||
    completedTasks.length > 0;

  return (
    <div
      onClick={() => {
        if (openMenu) setOpenMenu(null);
      }}
      className="relative flex flex-1 flex-col min-h-0 bg-background-full dark:bg-black text-text-primary"
    >
      {/* ── Minimal TickTick-Style Top Header ── */}
      <header className="relative z-20 flex items-center justify-between gap-2 px-4 pt-3 pb-1.5 shrink-0">
        <div className="flex items-center gap-2 min-w-0">
          <button
            type="button"
            onClick={() => {
              if (selectedDate && selectedDate !== todayIso) {
                handleJumpToday();
              } else {
                setOpenMenu((prev) => (prev === 'filter' ? null : 'filter'));
              }
            }}
            className="td-pressable flex min-h-11 items-center gap-1.5 rounded-xl px-1 text-left"
          >
            <h1 className="text-xl font-bold tracking-tight text-text-primary truncate">
              {monthTitle}
            </h1>
          </button>

          {activeViewPillLabel && (
            <button
              type="button"
              onClick={onOpenSidebarDrawer}
              className="td-pressable inline-flex min-h-8 max-w-32 items-center gap-1 rounded-full border border-separator-border bg-background-primary-default dark:bg-[#141416] px-2.5 py-0.5 text-xs font-semibold text-text-secondary truncate"
            >
              <span className="truncate">{activeViewPillLabel}</span>
            </button>
          )}
        </div>

        {/* Exact 3 Minimal Action Buttons (44x44px) */}
        <div
          onClick={(e) => e.stopPropagation()}
          className="relative flex items-center shrink-0"
        >
          <button
            type="button"
            aria-label="Filter and smart views"
            onClick={() =>
              setOpenMenu((prev) => (prev === 'filter' ? null : 'filter'))
            }
            className={cx(
              'td-pressable flex size-11 items-center justify-center rounded-full transition-colors',
              openMenu === 'filter' ||
                quickFilter !== 'all' ||
                orbitmailFilter ||
                Boolean(searchQuery)
                ? 'text-[#4D6BFE]'
                : 'text-text-secondary hover:text-text-primary'
            )}
          >
            <SlidersHorizontal className="size-5" />
          </button>

          <button
            type="button"
            aria-label="Layout and focus"
            onClick={() =>
              setOpenMenu((prev) => (prev === 'layout' ? null : 'layout'))
            }
            className={cx(
              'td-pressable flex size-11 items-center justify-center rounded-full transition-colors',
              openMenu === 'layout' || viewMode !== 'list'
                ? 'text-[#4D6BFE]'
                : 'text-text-secondary hover:text-text-primary'
            )}
          >
            <LayoutGrid className="size-5" />
          </button>

          <button
            type="button"
            aria-label="More planner options"
            onClick={() =>
              setOpenMenu((prev) => (prev === 'more' ? null : 'more'))
            }
            className={cx(
              'td-pressable flex size-11 -mr-1 items-center justify-center rounded-full transition-colors',
              openMenu === 'more'
                ? 'text-[#4D6BFE]'
                : 'text-text-secondary hover:text-text-primary'
            )}
          >
            <MoreVertical className="size-5" />
          </button>

          {/* Popover 1: Filter & Smart Views */}
          {openMenu === 'filter' && (
            <div className="td-popover-enter absolute top-full right-0 mt-1.5 z-50 w-64 rounded-2xl border border-separator-border bg-background-primary-default/95 dark:bg-[#1E1E22]/95 backdrop-blur-xl p-2 shadow-xl space-y-2">
              <button
                type="button"
                onClick={() => {
                  setIsSearchOpen((v) => !v);
                  setOpenMenu(null);
                }}
                className="flex min-h-11 w-full items-center gap-2.5 rounded-xl px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <Search className="size-4 text-text-secondary" />
                <span>{isSearchOpen ? 'Hide Search' : 'Search Tasks'}</span>
              </button>

              <div className="h-px bg-separator-border/60" />

              <div className="px-2 pt-0.5 text-[11px] font-semibold uppercase tracking-wider text-text-tertiary">
                Smart Views
              </div>
              <div className="max-h-56 overflow-y-auto space-y-0.5">
                {SMART_VIEW_OPTIONS.map((opt) => {
                  const selected =
                    !activeListId &&
                    !activeTag &&
                    !selectedDate &&
                    activeSmartView === opt.id;
                  return (
                    <button
                      key={opt.id}
                      type="button"
                      onClick={() => {
                        onSelectListId(null);
                        onSelectTag(null);
                        onSelectDate(null);
                        onSelectSmartView(opt.id);
                        setOpenMenu(null);
                      }}
                      className="flex min-h-11 w-full items-center justify-between rounded-xl px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
                    >
                      <span>{opt.label}</span>
                      {selected && <Check className="size-4 text-[#4D6BFE]" />}
                    </button>
                  );
                })}
              </div>

              <div className="h-px bg-separator-border/60" />

              <div className="px-2 pt-0.5 text-[11px] font-semibold uppercase tracking-wider text-text-tertiary">
                Quick Filters
              </div>
              <div className="space-y-0.5">
                {QUICK_FILTER_OPTIONS.map((f) => (
                  <button
                    key={f.id}
                    type="button"
                    onClick={() => {
                      onChangeQuickFilter(f.id);
                      setOpenMenu(null);
                    }}
                    className="flex min-h-11 w-full items-center justify-between rounded-xl px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
                  >
                    <span>{f.label}</span>
                    {quickFilter === f.id && (
                      <Check className="size-4 text-[#4D6BFE]" />
                    )}
                  </button>
                ))}
                <button
                  type="button"
                  onClick={() => {
                    onToggleOrbitmailFilter();
                    setOpenMenu(null);
                  }}
                  className="flex min-h-11 w-full items-center justify-between rounded-xl px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
                >
                  <span>OrbitMail Alerts</span>
                  {orbitmailFilter && <Check className="size-4 text-[#4D6BFE]" />}
                </button>
              </div>
            </div>
          )}

          {/* Popover 2: Layout & Focus Mode */}
          {openMenu === 'layout' && (
            <div className="td-popover-enter absolute top-full right-0 mt-1.5 z-50 w-52 rounded-2xl border border-separator-border bg-background-primary-default/95 dark:bg-[#1E1E22]/95 backdrop-blur-xl p-1.5 shadow-xl space-y-0.5">
              {(
                [
                  { id: 'list', label: 'List View', icon: List },
                  { id: 'kanban', label: 'Board View', icon: Columns3 },
                  { id: 'matrix', label: 'Matrix View', icon: Grid2X2 }
                ] as const
              ).map((item) => {
                const Icon = item.icon;
                const selected = viewMode === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => {
                      onChangeViewMode(item.id);
                      setOpenMenu(null);
                    }}
                    className="flex min-h-11 w-full items-center justify-between rounded-xl px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
                  >
                    <span className="flex items-center gap-2.5">
                      <Icon className="size-4 text-text-secondary" />
                      <span>{item.label}</span>
                    </span>
                    {selected && <Check className="size-4 text-[#4D6BFE]" />}
                  </button>
                );
              })}

              <div className="my-1 h-px bg-separator-border/60" />

              <button
                type="button"
                onClick={handleTriggerFocus}
                className="flex min-h-11 w-full items-center gap-2.5 rounded-xl px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <Timer className="size-4 text-[#4D6BFE]" />
                <span>{focusActiveTask ? 'Open Focus Timer' : 'Focus Timer'}</span>
              </button>
            </div>
          )}

          {/* Popover 3: More (⋮) */}
          {openMenu === 'more' && (
            <div className="td-popover-enter absolute top-full right-0 mt-1.5 z-50 w-56 rounded-2xl border border-separator-border bg-background-primary-default/95 dark:bg-[#1E1E22]/95 backdrop-blur-xl p-1.5 shadow-xl space-y-0.5">
              <button
                type="button"
                onClick={() => {
                  setOpenMenu(null);
                  onOpenSidebarDrawer();
                }}
                className="flex min-h-11 w-full items-center gap-2.5 rounded-xl px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <FolderOpen className="size-4 text-text-secondary" />
                <span>Lists & Folders</span>
              </button>

              <button
                type="button"
                onClick={() => {
                  setIsSearchOpen((v) => !v);
                  setOpenMenu(null);
                }}
                className="flex min-h-11 w-full items-center gap-2.5 rounded-xl px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <Search className="size-4 text-text-secondary" />
                <span>Search Tasks</span>
              </button>

              {viewMode === 'list' && !isTrashView && (
                <button
                  type="button"
                  onClick={() => {
                    onToggleMultiSelectMode();
                    setOpenMenu(null);
                  }}
                  className="flex min-h-11 w-full items-center justify-between rounded-xl px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
                >
                  <span className="flex items-center gap-2.5">
                    <CheckSquare className="size-4 text-text-secondary" />
                    <span>Multi-Select</span>
                  </span>
                  {isMultiSelectMode && <Check className="size-4 text-[#4D6BFE]" />}
                </button>
              )}

              <button
                type="button"
                onClick={() => {
                  setOpenMenu(null);
                  onOpenCommandPalette();
                }}
                className="flex min-h-11 w-full items-center gap-2.5 rounded-xl px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <Command className="size-4 text-text-secondary" />
                <span>Command Palette</span>
              </button>

              <div className="my-1 h-px bg-separator-border/60" />

              <button
                type="button"
                onClick={handleOpenQuickAddSettings}
                className="flex min-h-11 w-full items-center gap-2.5 rounded-xl px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <Settings2 className="size-4 text-text-secondary" />
                <span>Quick Add Settings</span>
              </button>
            </div>
          )}
        </div>
      </header>

      {/* Optional Inline Mobile Search Bar */}
      {(isSearchOpen || Boolean(searchQuery)) && (
        <div className="px-4 pb-2 shrink-0">
          <div className="flex min-h-11 items-center gap-2 rounded-xl border border-separator-border bg-background-primary-default dark:bg-[#141416] px-3">
            <Search className="size-4 text-text-tertiary shrink-0" />
            <input
              type="text"
              autoFocus={isSearchOpen}
              value={searchQuery}
              onChange={(e) => onChangeSearchQuery(e.target.value)}
              placeholder="Search tasks..."
              className="flex-1 min-w-0 bg-transparent text-sm text-text-primary placeholder:text-text-placeholder focus:outline-none"
            />
            <button
              type="button"
              aria-label="Clear and close search"
              onClick={() => {
                onChangeSearchQuery('');
                setIsSearchOpen(false);
              }}
              className="flex size-8 items-center justify-center rounded-lg text-text-tertiary hover:text-text-primary"
            >
              <X className="size-4" />
            </button>
          </div>
        </div>
      )}

      {/* 7-Day Horizontal Week Strip */}
      {showWeekStrip && (
        <MobileWeekStrip
          anchorDate={weekAnchorDate}
          selectedDate={effectiveSelectedWeekDate}
          taskCountByDate={taskCountByDate}
          onSelectDate={handleSelectWeekDay}
          onChangeWeek={(newAnchor) => setWeekAnchorDate(newAnchor)}
          onJumpToday={handleJumpToday}
        />
      )}

      {/* Multi-Select Indicator Strip */}
      {isMultiSelectMode && (
        <div className="mx-4 mb-2 flex min-h-11 items-center justify-between rounded-xl border border-[#4D6BFE]/30 bg-[#4D6BFE]/10 px-3.5 text-xs font-semibold text-[#4D6BFE] shrink-0">
          <span className="tabular-nums">
            {selectedBatchIds.length} selected
          </span>
          <button
            type="button"
            onClick={onToggleMultiSelectMode}
            className="min-h-9 px-2 font-semibold"
          >
            Done
          </button>
        </div>
      )}

      {/* ── Scrollable Body (List, Board, or Matrix) ── */}
      <div className="flex-1 overflow-y-auto px-4 pt-1 pb-32 space-y-3 custom-scrollbar">
        {viewMode === 'list' && (
          <>
            {isTrashView && trashedTasks.length > 0 && (
              <div className="flex items-center justify-between px-1 pb-1">
                <span className="text-xs font-medium text-text-tertiary">
                  Deleted tasks
                </span>
                {confirmEmptyTrash ? (
                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={() => setConfirmEmptyTrash(false)}
                      className="min-h-9 px-2.5 text-xs font-medium text-text-secondary"
                    >
                      Cancel
                    </button>
                    <button
                      type="button"
                      disabled={emptyTrashMutation.isPending}
                      onClick={() =>
                        emptyTrashMutation.mutate(undefined, {
                          onSuccess: () => {
                            setConfirmEmptyTrash(false);
                            toast.success('Trash emptied');
                          }
                        })
                      }
                      className="min-h-9 rounded-lg bg-rose-500 px-3 text-xs font-semibold text-white"
                    >
                      Confirm Empty
                    </button>
                  </div>
                ) : (
                  <button
                    type="button"
                    onClick={() => setConfirmEmptyTrash(true)}
                    className="min-h-9 px-2 text-xs font-semibold text-rose-500"
                  >
                    Empty Trash
                  </button>
                )}
              </div>
            )}

            {!hasAnyListItems ? (
              <div className="flex flex-col items-center justify-center py-16 text-center px-6">
                <div className="mb-3 flex size-12 items-center justify-center rounded-2xl bg-background-primary-default dark:bg-[#141416] border border-separator-border/60 text-[#4D6BFE]">
                  <CalendarDays className="size-6" />
                </div>
                <p className="text-base font-semibold text-text-primary">
                  {isTrashView ? 'Trash is empty' : 'Clear for now'}
                </p>
                <p className="mt-1 text-sm text-text-tertiary">
                  {isTrashView
                    ? 'Deleted tasks will appear here.'
                    : 'Tap + to capture a task for this day.'}
                </p>
                {!isTrashView && (
                  <button
                    type="button"
                    onClick={handleOpenQuickAddComposer}
                    className="td-pressable mt-4 inline-flex min-h-11 items-center gap-1.5 rounded-full bg-[#4D6BFE] px-5 text-sm font-semibold text-white shadow-sm"
                  >
                    <Plus className="size-4" />
                    <span>Add Task</span>
                  </button>
                )}
              </div>
            ) : isTrashView ? (
              renderGroupCard('Trash', trashedTasks)
            ) : (
              <>
                {renderGroupCard('Overdue', overdueTasks, {
                  headingClassName: 'text-[#F43F5E]'
                })}

                {renderGroupCard(primaryGroupHeading, primaryTasks)}

                {renderGroupCard('Upcoming', upcomingTasks)}

                <AnimatePresence initial={false}>
                  {completedTasks.length > 0 &&
                    renderGroupCard('Completed', completedTasks, {
                      collapsible: true,
                      collapsed: completedCollapsed,
                      onToggleCollapse: () => setCompletedCollapsed((v) => !v)
                    })}
                </AnimatePresence>
              </>
            )}
          </>
        )}

        {viewMode === 'kanban' && (
          <TaskKanbanView
            tasks={tasks}
            selectedTaskId={selectedTaskId}
            onSelectTask={onSelectTask}
            onStartFocus={onStartFocusSession}
            onOpenCreateTask={onOpenCreateModalForStatus}
            activeList={resolvedActiveList}
            isInboxView={isInboxView}
            defaultListId={activeListId || (isInboxView ? resolvedActiveList?.id : null)}
            defaultDueDate={
              selectedDate || (activeSmartView === 'tomorrow' ? 'tomorrow' : undefined)
            }
          />
        )}

        {viewMode === 'matrix' && (
          <EisenhowerMatrixView
            tasks={tasks}
            selectedTaskId={selectedTaskId}
            onSelectTask={onSelectTask}
            onStartFocus={onStartFocusSession}
            onOpenCreateTask={onOpenCreateModalForPriority}
          />
        )}
      </div>

      {/* ── Floating Circular + FAB (above Sidebar bottom dock) ── */}
      {!isTrashView && !(isMultiSelectMode && selectedBatchIds.length > 0) && (
        <button
          type="button"
          aria-label="Quick add task"
          onClick={handleOpenQuickAddComposer}
          className="fixed bottom-20 right-4 z-30 flex size-14 items-center justify-center rounded-full bg-[#4D6BFE] text-white shadow-lg transition-transform active:scale-95 md:hidden focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#4D6BFE] focus-visible:ring-offset-2"
        >
          <Plus className="size-6 stroke-[2.25]" />
        </button>
      )}

      {/* ── Quick Add Bottom Sheet & Settings Screen ── */}
      <MobileQuickAddSheet
        isOpen={isQuickAddOpen}
        onClose={() => {
          setIsQuickAddOpen(false);
          setOpenQuickAddInSettings(false);
        }}
        lists={lists}
        availableTags={availableTags}
        defaultDate={
          selectedDate ||
          (activeSmartView === 'tomorrow' ? tomorrowIso : todayIso)
        }
        defaultListId={activeListId || (isInboxView ? resolvedActiveList?.id : null)}
        initialOpenSettings={openQuickAddInSettings}
        onExpandFullScreen={onOpenCreateModalFromDraft}
      />
    </div>
  );
};
