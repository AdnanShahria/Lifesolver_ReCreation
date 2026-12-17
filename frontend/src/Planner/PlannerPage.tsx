import React, { useState, useMemo, useEffect } from 'react';
import { useTheme } from '../_core/ThemeContext';
import {
  List,
  Columns3,
  Grid2X2,
  Search,
  Plus,
  Menu,
  Sparkles,
  Inbox,
  CalendarDays,
  Calendar,
  CalendarRange,
  ListCheck,
  Tag,
  X,
  Filter,
  Play,
  Pause,
  RotateCcw,
  Ban,
  CheckCircle2,
  CheckSquare,
  Command,
  Trash2,
  LayoutGrid,
  Mail
} from 'lucide-react';
import { Sidebar } from '../_core/Sidebar';
import { PlannerSidebar } from './components/PlannerSidebar';
import { QuickAddTaskInput } from './components/QuickAddTaskInput';
import { TaskListView } from './components/TaskListView';
import { TaskKanbanView } from './components/TaskKanbanView';
import { EisenhowerMatrixView } from './components/EisenhowerMatrixView';
import { TaskDetailDrawer } from './components/TaskDetailDrawer';
import { CreateTaskModal } from './components/CreateTaskModal';
import { PlannerInsightsBar, type QuickFocusFilter } from './components/PlannerInsightsBar';
import { PlannerCommandPalette } from './components/PlannerCommandPalette';
import { PlannerWidgetsTray } from './widgets/PlannerWidgetsTray';
import {
  loadEnabledWidgetIds,
  saveEnabledWidgetIds,
  type PlannerWidgetId
} from './widgets/widgetRegistry';

import {
  SegmentedControl,
  SegmentedControlItem
} from '@/components/base/segmented-control/segmented-control';
import { Kbd } from '@/components/base/kbd/kbd';
import { toast } from '@/components/base/toast/toast';
import { BenchoBatchDock } from '@/components/libraries/bencho/BenchoBatchDock';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { FlipCounter, MagneticButton } from '@/components/libraries/obsidian/MagneticButton';

import type { SmartView, ViewMode, Task, PriorityLevel, TaskStatus } from './types';
import { MobilePlannerView } from './components/mobile/MobilePlannerView';
import type { MobileQuickAddDraft } from './components/mobile/MobileQuickAddSheet';
import {
  useTasks,
  useTaskLists,
  usePlannerStats,
  useBatchTasks,
  getIsoDate
} from './hooks/usePlanner';
import { cx } from '@/utils/cx';

const FOCUS_DURATION_SECONDS = 25 * 60;

export const PlannerPage: React.FC = () => {
  const { theme, isDark, toggleTheme } = useTheme();

  // View state
  const [viewMode, setViewMode] = useState<ViewMode>('list');
  const [activeSmartView, setActiveSmartView] = useState<SmartView | null>('today');
  const [activeListId, setActiveListId] = useState<string | null>(null);
  const [activeTag, setActiveTag] = useState<string | null>(null);
  const [selectedDate, setSelectedDate] = useState<string | null>(null);
  const [quickFilter, setQuickFilter] = useState<QuickFocusFilter>('all');
  const [orbitmailFilter, setOrbitmailFilter] = useState(false);

  // Modular Widgets Tray state
  const [isWidgetsOpen, setIsWidgetsOpen] = useState(false);
  const [enabledWidgetIds, setEnabledWidgetIds] = useState<PlannerWidgetId[]>(() =>
    loadEnabledWidgetIds()
  );

  // Search & Command Palette
  const [searchQuery, setSearchQuery] = useState('');
  const [debouncedSearchQuery, setDebouncedSearchQuery] = useState('');
  const [isMobileSearchOpen, setIsMobileSearchOpen] = useState(false);
  const [isCommandOpen, setIsCommandOpen] = useState(false);

  useEffect(() => {
    const timer = setTimeout(() => {
      setDebouncedSearchQuery(searchQuery);
    }, 250);
    return () => clearTimeout(timer);
  }, [searchQuery]);

  // Selected Task for Detail Drawer
  const [selectedTaskId, setSelectedTaskId] = useState<string | null>(null);

  // Multi-Select Batch Mode
  const [isMultiSelectMode, setIsMultiSelectMode] = useState(false);
  const [selectedBatchIds, setSelectedBatchIds] = useState<string[]>([]);

  // Mobile sidebar toggle
  const [isMobileSidebarOpen, setIsMobileSidebarOpen] = useState(false);

  // Desktop secondary sidebar collapse state
  const [isPlannerSidebarCollapsed, setIsPlannerSidebarCollapsed] = useState<boolean>(() => {
    try {
      return localStorage.getItem('lifesolver_planner_sidebar_collapsed') === 'true';
    } catch {
      return false;
    }
  });

  const handleTogglePlannerSidebar = () => {
    setIsPlannerSidebarCollapsed((prev) => {
      const next = !prev;
      try {
        localStorage.setItem('lifesolver_planner_sidebar_collapsed', String(next));
      } catch {
        // ignore storage errors
      }
      return next;
    });
  };

  // Dedicated Create Task Modal
  const [isCreateModalOpen, setIsCreateModalOpen] = useState(false);
  const [createModalDefaultPriority, setCreateModalDefaultPriority] =
    useState<PriorityLevel>('medium');
  const [createModalDefaultStatus, setCreateModalDefaultStatus] = useState<TaskStatus>('todo');
  const [createModalDraft, setCreateModalDraft] = useState<MobileQuickAddDraft | null>(null);

  const openFreshCreateModal = (opts?: {
    priority?: PriorityLevel;
    status?: TaskStatus;
  }) => {
    setCreateModalDraft(null);
    setCreateModalDefaultPriority(opts?.priority ?? 'medium');
    setCreateModalDefaultStatus(opts?.status ?? 'todo');
    setIsCreateModalOpen(true);
  };

  // Focus session state (synced with Focus modal & Running Focus widget)
  const [focusActiveTask, setFocusActiveTask] = useState<Task | null>(null);
  const [isFocusModalOpen, setIsFocusModalOpen] = useState(false);
  const [focusSecondsRemaining, setFocusSecondsRemaining] = useState(FOCUS_DURATION_SECONDS);
  const [isFocusRunning, setIsFocusRunning] = useState(true);

  const batchMutation = useBatchTasks();

  // Keyboard shortcut: Press 'N' to open Create Task Modal
  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      const target = e.target as HTMLElement;
      if (
        target &&
        (target.tagName === 'INPUT' ||
          target.tagName === 'TEXTAREA' ||
          target.isContentEditable)
      ) {
        return;
      }

      if (e.metaKey || e.ctrlKey || e.altKey) return;

      if (e.key === 'n' || e.key === 'N') {
        e.preventDefault();
        setIsCreateModalOpen(true);
      } else if (e.key === 'Escape' && selectedBatchIds.length > 0) {
        setSelectedBatchIds([]);
        setIsMultiSelectMode(false);
      }
    };

    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [selectedBatchIds.length]);

  // Pomodoro countdown timer
  useEffect(() => {
    let interval: ReturnType<typeof setInterval> | null = null;
    if (focusActiveTask && isFocusRunning && focusSecondsRemaining > 0) {
      interval = setInterval(() => {
        setFocusSecondsRemaining((prev) => (prev > 0 ? prev - 1 : 0));
      }, 1000);
    }
    return () => {
      if (interval) clearInterval(interval);
    };
  }, [focusActiveTask, isFocusRunning, focusSecondsRemaining]);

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

  // Fetch tasks with active filters
  const { data: tasks = [] } = useTasks({
    smartView:
      !activeListId && !activeTag && !selectedDate && !orbitmailFilter && activeSmartView
        ? activeSmartView
        : undefined,
    listId: activeListId || undefined,
    tag: activeTag || undefined,
    search: debouncedSearchQuery,
    orbitmail: orbitmailFilter || undefined
  });

  const { data: lists = [] } = useTaskLists();
  const { data: stats } = usePlannerStats();

  const resolvedActiveList = useMemo(() => {
    if (activeListId) {
      return lists.find((l) => l.id === activeListId) || null;
    }
    if (isInboxView) {
      return lists.find((l) => l.isInbox) || null;
    }
    return null;
  }, [lists, activeListId, isInboxView]);

  const dateFilteredTasks = useMemo(() => {
    if (selectedDate) {
      return tasks.filter((t) => t.dueDate === selectedDate && t.status !== 'trashed');
    }
    return tasks;
  }, [tasks, selectedDate]);

  // Apply quick KPI filter
  const filteredTasks = useMemo(() => {
    const todayStr = getIsoDate(0);
    if (quickFilter === 'overdue') {
      return dateFilteredTasks.filter(
        (t) =>
          !t.completed &&
          !t.wontDo &&
          t.status !== 'wont_do' &&
          t.status !== 'trashed' &&
          t.dueDate &&
          t.dueDate < todayStr
      );
    }
    if (quickFilter === 'high_priority') {
      return dateFilteredTasks.filter(
        (t) =>
          !t.completed &&
          !t.wontDo &&
          t.status !== 'wont_do' &&
          t.status !== 'trashed' &&
          (t.priority === 'urgent' || t.priority === 'high')
      );
    }
    if (quickFilter === 'pinned') {
      return dateFilteredTasks.filter((t) => t.isPinned && t.status !== 'trashed');
    }
    return dateFilteredTasks;
  }, [dateFilteredTasks, quickFilter]);

  const selectedTask = useMemo(() => {
    return tasks.find((t) => t.id === selectedTaskId) || null;
  }, [tasks, selectedTaskId]);

  const pageHeader = useMemo(() => {
    if (orbitmailFilter) {
      return {
        title: 'OrbitMail Alerts',
        icon: Mail,
        badge: 'Filter'
      };
    }
    if (selectedDate) {
      return {
        title: `Date: ${selectedDate}`,
        icon: Calendar,
        badge: 'Calendar Selection'
      };
    }
    if (activeTag) {
      return {
        title: `#${activeTag}`,
        icon: Tag,
        badge: 'Tag Filter'
      };
    }
    if (activeListId) {
      const list = lists.find((l) => l.id === activeListId);
      return {
        title: list ? list.name : 'Project List',
        icon: Filter,
        badge: 'Project'
      };
    }

    switch (activeSmartView) {
      case 'inbox':
        return { title: 'Inbox', icon: Inbox, badge: 'Smart View' };
      case 'tomorrow':
        return { title: 'Tomorrow', icon: Calendar, badge: 'Smart View' };
      case '7days':
        return { title: 'Next 7 Days', icon: CalendarRange, badge: 'Smart View' };
      case 'matrix':
        return { title: 'Eisenhower Matrix', icon: Grid2X2, badge: 'Priority Matrix' };
      case 'all':
        return { title: 'All Tasks', icon: ListCheck, badge: 'Master View' };
      case 'wont_do':
        return { title: "Won't Do", icon: Ban, badge: 'Archived' };
      case 'completed':
        return { title: 'Completed', icon: CheckCircle2, badge: 'Completed' };
      case 'trash':
        return { title: 'Trash', icon: Trash2, badge: 'Deleted Tasks' };
      case 'today':
      default:
        return { title: 'Today', icon: CalendarDays, badge: 'Smart View' };
    }
  }, [orbitmailFilter, selectedDate, activeTag, activeListId, activeSmartView, lists]);

  const HeaderIcon = pageHeader.icon;

  const completedCount = filteredTasks.filter((t) => t.completed).length;
  const activeCount = filteredTasks.filter((t) => !t.completed).length;

  const formatTimerDisplay = (seconds: number) => {
    const mins = Math.floor(seconds / 60);
    const secs = seconds % 60;
    return `${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
  };

  const handleStartFocusSession = (task: Task) => {
    setFocusActiveTask(task);
    setFocusSecondsRemaining(FOCUS_DURATION_SECONDS);
    setIsFocusRunning(true);
    setIsFocusModalOpen(true);
  };

  const handleToggleWidget = (id: PlannerWidgetId) => {
    setEnabledWidgetIds((prev) => {
      const next = prev.includes(id) ? prev.filter((w) => w !== id) : [...prev, id];
      saveEnabledWidgetIds(next);
      return next;
    });
  };

  const handleToggleBatchSelect = (taskId: string) => {
    setSelectedBatchIds((prev) =>
      prev.includes(taskId) ? prev.filter((id) => id !== taskId) : [...prev, taskId]
    );
  };

  const runBatchAction = (
    action: 'complete' | 'uncomplete' | 'delete' | 'reschedule' | 'set_priority' | 'move_list',
    label: string,
    data?: { dueDate?: string; listId?: string; priority?: string }
  ) => {
    if (selectedBatchIds.length === 0) return;
    const count = selectedBatchIds.length;
    batchMutation.mutate(
      { taskIds: selectedBatchIds, action, data },
      {
        onSuccess: () => {
          toast.success(`${label} (${count} tasks)`);
          setSelectedBatchIds([]);
          setIsMultiSelectMode(false);
        },
        onError: () => {
          toast.error('Batch update failed');
        }
      }
    );
  };

  const focusProgress = 1 - focusSecondsRemaining / FOCUS_DURATION_SECONDS;
  const ringRadius = 78;
  const ringCircumference = 2 * Math.PI * ringRadius;

  const contentWidthClass = isPlannerSidebarCollapsed ? 'max-w-7xl' : 'max-w-6xl';

  return (
    <div className="flex h-screen w-screen overflow-hidden font-sans bg-background-secondary-default text-text-primary selection:bg-accent-500/20">
      {/* ── Column 1: Global LifeSolver App Rail ── */}
      <Sidebar currentVertical="planner" theme={theme} onToggleTheme={toggleTheme} />

      {/* ── Column 2: Planner Secondary Sidebar ── */}
      <PlannerSidebar
        activeSmartView={activeSmartView}
        onSelectSmartView={(v) => {
          setActiveSmartView(v);
          setQuickFilter('all');
          setOrbitmailFilter(false);
          if (v === 'matrix') {
            setViewMode('matrix');
          } else if (viewMode === 'matrix') {
            setViewMode('list');
          }
        }}
        activeListId={activeListId}
        onSelectListId={(id) => {
          setActiveListId(id);
          setQuickFilter('all');
          setOrbitmailFilter(false);
        }}
        activeTag={activeTag}
        onSelectTag={(tg) => {
          setActiveTag(tg);
          setQuickFilter('all');
          setOrbitmailFilter(false);
        }}
        selectedDate={selectedDate}
        onSelectDate={(dt) => {
          setSelectedDate(dt);
          setQuickFilter('all');
          setOrbitmailFilter(false);
        }}
        activeQuickFilter={quickFilter}
        onSelectQuickFilter={(f) => {
          setQuickFilter(f);
          setOrbitmailFilter(false);
        }}
        orbitmailFilter={orbitmailFilter}
        onToggleOrbitMailFilter={() => {
          setOrbitmailFilter((v) => !v);
          setQuickFilter('all');
        }}
        isMobileOpen={isMobileSidebarOpen}
        onCloseMobile={() => setIsMobileSidebarOpen(false)}
        isCollapsed={isPlannerSidebarCollapsed}
        onToggleCollapse={handleTogglePlannerSidebar}
        onOpenCreateTask={() => {
          setCreateModalDefaultPriority('medium');
          setIsCreateModalOpen(true);
        }}
      />

      {/* ── Column 3: Center Workspace ── */}
      <main className="relative flex-1 flex flex-col min-w-0 overflow-hidden bg-background-primary-default">
        {/* ── Mobile Planner (< 768px) ── */}
        <div className="flex-1 flex flex-col min-h-0 md:hidden">
          <MobilePlannerView
            tasks={filteredTasks}
            lists={lists}
            viewMode={viewMode}
            onChangeViewMode={setViewMode}
            activeSmartView={activeSmartView}
            onSelectSmartView={(v) => {
              setActiveSmartView(v);
              setQuickFilter('all');
              setOrbitmailFilter(false);
              if (v === 'matrix') {
                setViewMode('matrix');
              } else if (viewMode === 'matrix') {
                setViewMode('list');
              }
            }}
            activeListId={activeListId}
            onSelectListId={(id) => {
              setActiveListId(id);
              setQuickFilter('all');
              setOrbitmailFilter(false);
            }}
            activeTag={activeTag}
            onSelectTag={(tg) => {
              setActiveTag(tg);
              setQuickFilter('all');
              setOrbitmailFilter(false);
            }}
            selectedDate={selectedDate}
            onSelectDate={(dt) => {
              setSelectedDate(dt);
              setQuickFilter('all');
              setOrbitmailFilter(false);
            }}
            quickFilter={quickFilter}
            onChangeQuickFilter={(f) => {
              setQuickFilter(f);
              setOrbitmailFilter(false);
            }}
            orbitmailFilter={orbitmailFilter}
            onToggleOrbitmailFilter={() => {
              setOrbitmailFilter((v) => !v);
              setQuickFilter('all');
            }}
            searchQuery={searchQuery}
            onChangeSearchQuery={setSearchQuery}
            selectedTaskId={selectedTaskId}
            onSelectTask={(id) => setSelectedTaskId(id)}
            isMultiSelectMode={isMultiSelectMode}
            onToggleMultiSelectMode={() => {
              setIsMultiSelectMode((prev) => !prev);
              if (isMultiSelectMode) setSelectedBatchIds([]);
            }}
            selectedBatchIds={selectedBatchIds}
            onToggleBatchSelect={handleToggleBatchSelect}
            onOpenSidebarDrawer={() => setIsMobileSidebarOpen(true)}
            onOpenCommandPalette={() => setIsCommandOpen(true)}
            onStartFocusSession={handleStartFocusSession}
            focusActiveTask={focusActiveTask}
            onReopenFocusModal={() => setIsFocusModalOpen(true)}
            onOpenCreateModalFromDraft={(draft) => {
              setCreateModalDraft(draft);
              setCreateModalDefaultPriority(draft.priority);
              setCreateModalDefaultStatus('todo');
              setIsCreateModalOpen(true);
            }}
            onOpenCreateModalForStatus={(defaultStatus) =>
              openFreshCreateModal({ status: defaultStatus || 'todo' })
            }
            onOpenCreateModalForPriority={(prio) =>
              openFreshCreateModal({ priority: prio || 'medium' })
            }
          />
        </div>

        {/* ── Desktop / Tablet Workspace (>= 768px, 100% untouched) ── */}
        <div className="hidden md:flex md:flex-1 md:flex-col md:min-h-0">
        {/* Workspace Top Header Bar */}
        <header className="px-3 py-2.5 flex flex-col gap-2 shrink-0 z-10 bg-background-primary-default/95 border-b border-separator-border sm:px-5 lg:px-6">
          <div className="flex items-center justify-between gap-2 min-h-11">
            {/* Left Title & Mobile Drawer Menu */}
            <div className="flex items-center space-x-2.5 min-w-0 sm:space-x-3">
              <button
                type="button"
                aria-label="Open planner lists"
                onClick={() => setIsMobileSidebarOpen(true)}
                className="lg:hidden p-2 rounded-xl text-text-secondary transition-colors hover:text-text-primary hover:bg-background-secondary-default"
              >
                <Menu className="size-5" />
              </button>

              <div className="flex items-center space-x-2 min-w-0 sm:space-x-2.5">
                <div className="rounded-2xl bg-accent-500/10 border border-accent-500/20 flex items-center justify-center text-accent-500 shrink-0 size-8 sm:size-9">
                  <HeaderIcon className="size-4" />
                </div>

                <div className="min-w-0">
                  <div className="flex items-center space-x-2">
                    <h1 className="text-sm font-bold text-text-primary truncate tracking-tight sm:text-base">
                      {pageHeader.title}
                    </h1>
                    <span className="inline-flex px-2 py-0.5 rounded-full text-[10px] font-mono font-semibold bg-background-secondary-default text-text-secondary border border-separator-border tabular-nums shrink-0 sm:text-[11px]">
                      {activeCount} · {completedCount}
                    </span>
                  </div>
                </div>
              </div>
            </div>

            {/* Right Controls */}
            <div className="flex items-center space-x-1.5 shrink-0 sm:space-x-2">
              <button
                type="button"
                aria-label="Search tasks"
                onClick={() => setIsMobileSearchOpen((prev) => !prev)}
                className={cx(
                  'lg:hidden p-2 rounded-xl border transition-colors',
                  isMobileSearchOpen || searchQuery
                    ? 'border-accent-500 bg-accent-500/10 text-accent-500'
                    : 'border-border-button-default bg-background-primary-default text-text-secondary'
                )}
              >
                <Search className="size-4" />
              </button>

              <div className="relative hidden w-44 lg:block xl:w-52">
                <Search className="text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2 size-4" />
                <input
                  type="text"
                  placeholder="Search tasks..."
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  className="w-full pl-9 pr-7 py-1.5 rounded-xl border border-border-button-default bg-background-primary-default text-xs text-text-primary transition-colors font-medium placeholder:text-text-placeholder focus:outline-none focus:border-accent-500 focus:ring-2 focus:ring-accent-500/15"
                />
                {searchQuery && (
                  <button
                    type="button"
                    onClick={() => setSearchQuery('')}
                    className="absolute right-2.5 top-1/2 -translate-y-1/2 text-text-tertiary hover:text-text-primary"
                  >
                    <X className="size-3" />
                  </button>
                )}
              </div>

              {/* Modular Widgets Tray Toggle */}
              <button
                type="button"
                title="Toggle Modular Widgets Tray"
                onClick={() => setIsWidgetsOpen((v) => !v)}
                className={cx(
                  'td-pressable inline-flex items-center gap-1.5 rounded-xl border p-2 text-xs font-medium transition-colors sm:px-2.5 sm:py-1.5',
                  isWidgetsOpen
                    ? 'border-accent-500 bg-accent-500/12 text-accent-500'
                    : 'border-border-button-default bg-background-primary-default text-text-secondary hover:border-border-button-hover hover:text-text-primary'
                )}
              >
                <LayoutGrid className="size-3.5" />
                <span className="hidden xl:inline">Widgets</span>
                <span className="px-1.5 py-0.5 rounded-md bg-background-secondary-default text-[10px] font-mono tabular-nums text-text-secondary">
                  {enabledWidgetIds.length}
                </span>
              </button>

              {/* ⌘K Command Palette Trigger */}
              <button
                type="button"
                title="Open Command Palette (Ctrl+K)"
                onClick={() => setIsCommandOpen(true)}
                className="inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-primary-default p-2 text-xs font-medium text-text-secondary transition-colors sm:px-2.5 sm:py-1.5 hover:border-border-button-hover hover:text-text-primary"
              >
                <Command className="size-3.5 text-accent-500" />
                <span className="hidden xl:inline">Commands</span>
                <Kbd className="hidden sm:inline-flex">⌘K</Kbd>
              </button>

              {viewMode === 'list' && !isTrashView && (
                <button
                  type="button"
                  title="Toggle multi-select batch actions"
                  onClick={() => {
                    setIsMultiSelectMode((prev) => !prev);
                    if (isMultiSelectMode) setSelectedBatchIds([]);
                  }}
                  className={cx(
                    'hidden items-center gap-1.5 rounded-xl border px-2.5 py-1.5 text-xs font-medium transition-colors md:inline-flex',
                    isMultiSelectMode
                      ? 'border-accent-500 bg-accent-500/12 text-accent-500'
                      : 'border-border-button-default bg-background-primary-default text-text-secondary hover:text-text-primary'
                  )}
                >
                  <CheckSquare className="size-3.5" />
                  <span className="hidden xl:inline">Select</span>
                </button>
              )}

              {/* View Mode Switcher */}
              <div className="hidden md:block">
                <SegmentedControl
                  aria-label="Planner view mode"
                  selectedKeys={[viewMode]}
                  onSelectionChange={(keys) => {
                    const next = Array.from(keys)[0] as ViewMode | undefined;
                    if (next) setViewMode(next);
                  }}
                  className="border border-separator-border"
                >
                  <SegmentedControlItem id="list">
                    <List className="size-3.5" />
                    <span>List</span>
                  </SegmentedControlItem>
                  <SegmentedControlItem id="kanban">
                    <Columns3 className="size-3.5" />
                    <span>Board</span>
                  </SegmentedControlItem>
                  <SegmentedControlItem id="matrix">
                    <Grid2X2 className="size-3.5" />
                    <span>Matrix</span>
                  </SegmentedControlItem>
                </SegmentedControl>
              </div>

              <MagneticButton
                type="button"
                onClick={() => {
                  setCreateModalDefaultPriority('medium');
                  setIsCreateModalOpen(true);
                }}
                className="px-3 py-1.5 rounded-full bg-button-primary text-text-white text-xs font-semibold shadow-sm flex items-center space-x-1.5 transition-shadow sm:px-4 hover:shadow-md"
              >
                <Plus className="stroke-[2.5] size-3.5" />
                <span className="hidden sm:inline">New Task</span>
              </MagneticButton>
            </div>
          </div>

          {isMobileSearchOpen && (
            <div className="lg:hidden relative">
              <Search className="text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2 size-4" />
              <input
                type="text"
                autoFocus
                placeholder="Search tasks by title, tag, or notes..."
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                className="w-full pl-9 pr-8 py-2 rounded-xl border border-border-button-default bg-background-primary-default text-xs text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-accent-500"
              />
              {searchQuery && (
                <button
                  type="button"
                  onClick={() => setSearchQuery('')}
                  className="absolute right-2.5 top-1/2 -translate-y-1/2 text-text-tertiary hover:text-text-primary"
                >
                  <X className="size-3.5" />
                </button>
              )}
            </div>
          )}

          {/* Mobile View Switcher (< 768px) */}
          <div className="md:hidden flex items-center justify-between gap-2 pt-0.5">
            <SegmentedControl
              aria-label="Mobile planner view mode"
              selectedKeys={[viewMode]}
              onSelectionChange={(keys) => {
                const next = Array.from(keys)[0] as ViewMode | undefined;
                if (next) setViewMode(next);
              }}
              className="border border-separator-border flex-1 justify-between"
            >
              <SegmentedControlItem id="list" className="flex-1">
                <List className="size-3.5" />
                <span>List</span>
              </SegmentedControlItem>
              <SegmentedControlItem id="kanban" className="flex-1">
                <Columns3 className="size-3.5" />
                <span>Board</span>
              </SegmentedControlItem>
              <SegmentedControlItem id="matrix" className="flex-1">
                <Grid2X2 className="size-3.5" />
                <span>Matrix</span>
              </SegmentedControlItem>
            </SegmentedControl>

            {viewMode === 'list' && !isTrashView && (
              <button
                type="button"
                onClick={() => {
                  setIsMultiSelectMode((prev) => !prev);
                  if (isMultiSelectMode) setSelectedBatchIds([]);
                }}
                className={cx(
                  'inline-flex items-center gap-1 rounded-xl border px-2.5 py-1.5 text-xs font-medium shrink-0',
                  isMultiSelectMode
                    ? 'border-accent-500 bg-accent-500/12 text-accent-500'
                    : 'border-border-button-default bg-background-primary-default text-text-secondary'
                )}
              >
                <CheckSquare className="size-3.5" />
                <span>Select</span>
              </button>
            )}
          </div>
        </header>

        {/* Scrollable Workspace Body */}
        <div className="relative z-1 flex-1 overflow-y-auto px-3 py-4 pb-24 space-y-5 custom-scrollbar sm:px-6 sm:py-6 sm:space-y-5 lg:px-8 md:pb-16">
          {/* ── Collapsible Modular Widgets Tray ── */}
          {isWidgetsOpen && (
            <div className={cx('mx-auto transition-[max-width] duration-200 ease-out', contentWidthClass)}>
              <PlannerWidgetsTray
                isOpen={isWidgetsOpen}
                enabledWidgetIds={enabledWidgetIds}
                onToggleWidget={handleToggleWidget}
                onCloseTray={() => setIsWidgetsOpen(false)}
                tasks={dateFilteredTasks}
                stats={stats}
                onSelectSmartView={(view) => {
                  setActiveListId(null);
                  setActiveTag(null);
                  setSelectedDate(null);
                  setOrbitmailFilter(false);
                  setActiveSmartView(view);
                  if (view === 'matrix') setViewMode('matrix');
                  else if (viewMode === 'matrix') setViewMode('list');
                }}
                onJumpToMatrix={() => setViewMode('matrix')}
                onSelectDate={(dt) => {
                  setSelectedDate(dt);
                  setActiveListId(null);
                  setActiveTag(null);
                  setOrbitmailFilter(false);
                }}
                onToggleOrbitMailFilter={() => {
                  setOrbitmailFilter((v) => !v);
                  setQuickFilter('all');
                }}
                focusTask={focusActiveTask}
                focusSecondsRemaining={focusSecondsRemaining}
                isFocusRunning={isFocusRunning}
                onStartFocusTask={(t) => {
                  setFocusActiveTask(t);
                  setFocusSecondsRemaining(FOCUS_DURATION_SECONDS);
                  setIsFocusRunning(true);
                }}
                onToggleFocusRunning={() => setIsFocusRunning((r) => !r)}
                onResetFocus={() => setFocusSecondsRemaining(FOCUS_DURATION_SECONDS)}
              />
            </div>
          )}

          {/* ── Interactive KPI Bento & Momentum Strip ── */}
          {!isTrashView && (
            <div className={cx('mx-auto transition-[max-width] duration-200 ease-out', contentWidthClass)}>
              <PlannerInsightsBar
                tasks={dateFilteredTasks}
                activeQuickFilter={quickFilter}
                onChangeQuickFilter={setQuickFilter}
                onJumpToMatrix={() => setViewMode('matrix')}
              />
            </div>
          )}

          {/* ── Quick Add Input (NLP Powered) ── */}
          {!isTrashView && (
            <div className="max-w-4xl mx-auto">
              <QuickAddTaskInput
                defaultListId={activeListId || (isInboxView ? resolvedActiveList?.id : null)}
                defaultDueDate={
                  selectedDate || (activeSmartView === 'tomorrow' ? 'tomorrow' : undefined)
                }
                onTaskCreated={(id) => {
                  setSelectedTaskId(id);
                  toast.success('Task added');
                }}
                onOpenFullModal={() => setIsCreateModalOpen(true)}
              />
            </div>
          )}

          {/* Active Quick Filter / OrbitMail Banner */}
          {(quickFilter !== 'all' || orbitmailFilter) && (
            <div
              className={cx(
                'mx-auto flex items-center justify-between rounded-xl border border-accent-500/30 bg-accent-500/10 px-3.5 py-2 text-xs transition-[max-width] duration-200 ease-out',
                contentWidthClass
              )}
            >
              <span className="font-medium text-text-primary">
                Filtered by:{' '}
                <span className="font-semibold capitalize text-accent-500">
                  {orbitmailFilter ? 'OrbitMail Alerts' : quickFilter.replace('_', ' ')}
                </span>{' '}
                (<span className="tabular-nums">{filteredTasks.length}</span> matching)
              </span>
              <button
                type="button"
                onClick={() => {
                  setQuickFilter('all');
                  setOrbitmailFilter(false);
                }}
                className="font-semibold text-accent-500 hover:underline"
              >
                Reset filter
              </button>
            </div>
          )}

          {/* ── View Rendering (List, Board, Matrix) ── */}
          <div
            className={cx(
              'mx-auto pb-20 transition-[max-width] duration-200 ease-out',
              viewMode === 'kanban' ? 'max-w-full' : contentWidthClass
            )}
          >
            {viewMode === 'list' && (
              <TaskListView
                tasks={filteredTasks}
                selectedTaskId={selectedTaskId}
                onSelectTask={(id) => setSelectedTaskId(id)}
                onStartFocus={handleStartFocusSession}
                onOpenCreateTask={() => setIsCreateModalOpen(true)}
                isMultiSelectMode={isMultiSelectMode}
                selectedBatchIds={selectedBatchIds}
                onToggleBatchSelect={handleToggleBatchSelect}
                activeSmartView={activeSmartView}
                isTrashView={isTrashView}
              />
            )}

            {viewMode === 'kanban' && (
              <TaskKanbanView
                tasks={filteredTasks}
                selectedTaskId={selectedTaskId}
                onSelectTask={(id) => setSelectedTaskId(id)}
                onStartFocus={handleStartFocusSession}
                onOpenCreateTask={(defaultStatus) => {
                  setCreateModalDefaultStatus(defaultStatus || 'todo');
                  setIsCreateModalOpen(true);
                }}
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
                tasks={filteredTasks}
                selectedTaskId={selectedTaskId}
                onSelectTask={(id) => setSelectedTaskId(id)}
                onStartFocus={handleStartFocusSession}
                onOpenCreateTask={(prio) => {
                  setCreateModalDefaultPriority(prio || 'medium');
                  setIsCreateModalOpen(true);
                }}
              />
            )}
          </div>
        </div>
        </div>
      </main>

      {/* ── Bencho Floating Multi-Select Batch Action Dock ── */}
      <BenchoBatchDock
        selectedCount={selectedBatchIds.length}
        isPending={batchMutation.isPending}
        onCompleteAll={() => runBatchAction('complete', 'Marked tasks completed')}
        onRescheduleToday={() =>
          runBatchAction('reschedule', 'Rescheduled to Today', { dueDate: getIsoDate(0) })
        }
        onRescheduleTomorrow={() =>
          runBatchAction('reschedule', 'Rescheduled to Tomorrow', { dueDate: getIsoDate(1) })
        }
        onSetPriority={(priority) =>
          runBatchAction('set_priority', `Updated priority to ${priority}`, { priority })
        }
        onDeleteSelected={() => runBatchAction('delete', 'Moved selected tasks to Trash')}
        onClearSelection={() => {
          setSelectedBatchIds([]);
          setIsMultiSelectMode(false);
        }}
      />

      {/* ── BoardUI ⌘K Planner Command Palette ── */}
      <PlannerCommandPalette
        isOpen={isCommandOpen}
        onOpenChange={setIsCommandOpen}
        tasks={tasks}
        lists={lists}
        isDark={isDark}
        onToggleTheme={toggleTheme}
        onSelectSmartView={(view) => {
          setActiveListId(null);
          setActiveTag(null);
          setSelectedDate(null);
          setOrbitmailFilter(false);
          setActiveSmartView(view);
          if (view === 'matrix') setViewMode('matrix');
        }}
        onSelectList={(listId) => {
          setActiveListId(listId);
          setActiveTag(null);
          setSelectedDate(null);
          setOrbitmailFilter(false);
        }}
        onSelectViewMode={setViewMode}
        onOpenCreateTask={() => setIsCreateModalOpen(true)}
        onToggleMultiSelect={() => setIsMultiSelectMode((prev) => !prev)}
        onSelectTask={(id) => setSelectedTaskId(id)}
        onStartFocus={handleStartFocusSession}
      />

      {/* ── Column 4: Task Detail Slide-in Drawer ── */}
      <TaskDetailDrawer
        task={selectedTask}
        isOpen={Boolean(selectedTaskId && selectedTask)}
        onClose={() => setSelectedTaskId(null)}
        onStartFocus={handleStartFocusSession}
      />

      {/* ── Dedicated Ultra-Minimal Create Task Modal ── */}
      <CreateTaskModal
        isOpen={isCreateModalOpen}
        onClose={() => {
          setIsCreateModalOpen(false);
          setCreateModalDraft(null);
        }}
        defaultListId={createModalDraft ? createModalDraft.listId : activeListId}
        defaultDueDate={
          createModalDraft
            ? createModalDraft.dueDate
            : selectedDate || (activeSmartView === 'tomorrow' ? 'tomorrow' : undefined)
        }
        defaultPriority={createModalDefaultPriority}
        defaultStatus={createModalDefaultStatus}
        defaultTitle={createModalDraft?.title}
        defaultTags={createModalDraft?.tags}
        defaultKind={createModalDraft?.kind}
        onTaskCreated={(id) => {
          setSelectedTaskId(id);
          toast.success('Task created');
        }}
      />

      {/* ── Aceternity + Obsidian Pomodoro Focus Session Modal ── */}
      {focusActiveTask && isFocusModalOpen && (
        <div className="fixed inset-0 bg-black/45 backdrop-blur-md z-50 flex items-center justify-center p-4">
          <SpotlightCard
            spotlightColor="rgba(139, 92, 246, 0.22)"
            className="td-popover-enter w-full max-w-md bg-background-primary-default/95 backdrop-blur-2xl border border-border-button-default rounded-3xl p-7 shadow-sidebar space-y-6 text-center font-sans"
          >
            <div className="rounded-2xl bg-accent-500/12 border border-accent-500/25 flex items-center justify-center text-accent-500 mx-auto shadow-sm size-14">
              <Sparkles className="size-7" />
            </div>

            <div className="space-y-1.5">
              <span className="text-xs uppercase font-mono font-bold tracking-wider text-accent-500">
                Focus Session Mode
              </span>
              <h2 className="text-lg font-bold text-text-primary line-clamp-2 px-2">
                {focusActiveTask.title}
              </h2>
              <p className="text-xs text-text-secondary">
                Pomodoro interval active. Distractions silenced.
              </p>
            </div>

            <div className="relative py-2 flex items-center justify-center">
              <div className="relative size-48 flex items-center justify-center">
                <svg className="size-full -rotate-90" viewBox="0 0 180 180" aria-hidden>
                  <circle
                    cx="90"
                    cy="90"
                    r={ringRadius}
                    fill="none"
                    strokeWidth="8"
                    className="stroke-border-button-default"
                  />
                  <circle
                    cx="90"
                    cy="90"
                    r={ringRadius}
                    fill="none"
                    strokeWidth="8"
                    strokeLinecap="round"
                    strokeDasharray={ringCircumference}
                    strokeDashoffset={ringCircumference * (1 - focusProgress)}
                    className="stroke-accent-500 transition-[stroke-dashoffset] duration-700 ease-out"
                  />
                </svg>
                <div className="absolute inset-0 flex flex-col items-center justify-center">
                  <div className="text-4xl font-mono font-bold text-text-primary tracking-tight tabular-nums">
                    <FlipCounter value={formatTimerDisplay(focusSecondsRemaining)} />
                  </div>
                  <span className="mt-1 text-[11px] font-medium text-text-tertiary">
                    {isFocusRunning ? 'Deep Focus' : 'Paused'}
                  </span>
                </div>
              </div>
            </div>

            <div className="flex items-center justify-center space-x-3">
              <MagneticButton
                type="button"
                onClick={() => setIsFocusRunning(!isFocusRunning)}
                className="px-5 py-2 rounded-xl bg-button-primary text-text-white text-xs font-semibold shadow-md flex items-center space-x-1.5"
              >
                {isFocusRunning ? (
                  <>
                    <Pause className="size-3.5" />
                    <span>Pause</span>
                  </>
                ) : (
                  <>
                    <Play className="size-3.5" />
                    <span>Resume</span>
                  </>
                )}
              </MagneticButton>

              <button
                type="button"
                onClick={() => setFocusSecondsRemaining(FOCUS_DURATION_SECONDS)}
                className="p-2.5 rounded-xl bg-background-secondary-default text-text-secondary transition-colors hover:bg-background-secondary-hover hover:text-text-primary"
                title="Reset to 25:00"
              >
                <RotateCcw className="size-4" />
              </button>

              <button
                type="button"
                onClick={() => setIsFocusModalOpen(false)}
                className="px-4 py-2 rounded-xl bg-background-secondary-default text-xs font-semibold text-text-primary transition-colors hover:bg-background-secondary-hover"
              >
                Minimize
              </button>
            </div>
          </SpotlightCard>
        </div>
      )}
    </div>
  );
};
