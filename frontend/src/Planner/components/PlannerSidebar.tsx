import React, { useState, useMemo } from 'react';
import {
  Inbox,
  CalendarDays,
  Calendar,
  CalendarRange,
  Grid2X2,
  ListCheck,
  Folder,
  ChevronRight,
  ChevronDown,
  Plus,
  Tag,
  ChevronLeft,
  X,
  Trash2,
  FolderPlus,
  Ban,
  CheckCircle2,
  Mail,
  AlertCircle,
  Flag,
  Pin,
  PanelLeftClose,
  PanelLeftOpen,
  Folders
} from 'lucide-react';
import type { SmartView, TaskList } from '../types';
import {
  useTaskLists,
  useTaskFolders,
  usePlannerStats,
  useTasks,
  useCreateList,
  useDeleteList,
  useCreateFolder,
  useToggleFolderCollapse,
  getIsoDate
} from '../hooks/usePlanner';
import type { QuickFocusFilter } from './PlannerInsightsBar';
import { cx } from '@/utils/cx';

interface PlannerSidebarProps {
  activeSmartView: SmartView | null;
  onSelectSmartView: (view: SmartView) => void;
  activeListId: string | null;
  onSelectListId: (listId: string | null) => void;
  activeTag: string | null;
  onSelectTag: (tag: string | null) => void;
  selectedDate: string | null;
  onSelectDate: (date: string | null) => void;
  activeQuickFilter?: QuickFocusFilter;
  onSelectQuickFilter?: (filter: QuickFocusFilter) => void;
  orbitmailFilter?: boolean;
  onToggleOrbitMailFilter?: () => void;
  isMobileOpen?: boolean;
  onCloseMobile?: () => void;
  onOpenCreateTask?: () => void;
  isCollapsed?: boolean;
  onToggleCollapse?: () => void;
}

const PRESET_COLORS = [
  '#8b5cf6',
  '#4772FA',
  '#06b6d4',
  '#10b981',
  '#f59e0b',
  '#f43f5e',
  '#ec4899'
];

const TAG_DOT_COLORS = [
  '#FFB000',
  '#8b5cf6',
  '#f43f5e',
  '#10b981',
  '#4772FA',
  '#06b6d4'
];

function getTagDotColor(tag: string): string {
  let hash = 0;
  for (let i = 0; i < tag.length; i++) {
    hash = (hash * 31 + tag.charCodeAt(i)) | 0;
  }
  return TAG_DOT_COLORS[Math.abs(hash) % TAG_DOT_COLORS.length];
}

export const PlannerSidebar: React.FC<PlannerSidebarProps> = ({
  activeSmartView,
  onSelectSmartView,
  activeListId,
  onSelectListId,
  activeTag,
  onSelectTag,
  selectedDate,
  onSelectDate,
  activeQuickFilter = 'all',
  onSelectQuickFilter,
  orbitmailFilter = false,
  onToggleOrbitMailFilter,
  isMobileOpen = false,
  onCloseMobile,
  isCollapsed: isCollapsedProp,
  onToggleCollapse
}) => {
  const [internalExpanded, setInternalExpanded] = useState<boolean>(() => {
    try {
      const saved = localStorage.getItem('lifesolver_planner_sidebar_expanded');
      if (saved !== null) return saved === 'true';
    } catch {
      // ignore storage errors
    }
    return true;
  });

  const isCollapsed = isCollapsedProp ?? !internalExpanded;

  const handleToggleCollapse = () => {
    if (onToggleCollapse) {
      onToggleCollapse();
    } else {
      setInternalExpanded((prev) => {
        const next = !prev;
        try {
          localStorage.setItem('lifesolver_planner_sidebar_expanded', String(next));
        } catch {
          // ignore storage errors
        }
        return next;
      });
    }
  };
  const { data: stats } = usePlannerStats();
  const { data: lists = [] } = useTaskLists();
  const { data: folders = [] } = useTaskFolders();
  const { data: allTasks = [] } = useTasks();

  const createListMutation = useCreateList();
  const deleteListMutation = useDeleteList();
  const createFolderMutation = useCreateFolder();
  const toggleFolderMutation = useToggleFolderCollapse();

  // MiniCalendar State (toggleable inside Filters)
  const [showCalendar, setShowCalendar] = useState(false);
  const [calDate, setCalDate] = useState(() => new Date());

  // New List / Folder Form states
  const [isAddingList, setIsAddingList] = useState(false);
  const [newListName, setNewListName] = useState('');
  const [newListColor, setNewListColor] = useState(PRESET_COLORS[0]);
  const [newListFolderId, setNewListFolderId] = useState<string>('');

  const [isAddingFolder, setIsAddingFolder] = useState(false);
  const [newFolderName, setNewFolderName] = useState('');

  const nonInboxLists = useMemo(() => lists.filter((l) => !l.isInbox), [lists]);

  const availableTags = useMemo(() => {
    const tagsSet = new Set<string>();
    allTasks.forEach((t) => {
      if (t.status === 'trashed') return;
      (t.tags || []).forEach((tg) => tagsSet.add(tg.toLowerCase()));
    });
    return Array.from(tagsSet);
  }, [allTasks]);

  const taskDatesMap = useMemo(() => {
    const map = new Map<string, number>();
    allTasks.forEach((t) => {
      if (t.dueDate && !t.completed && t.status !== 'trashed') {
        map.set(t.dueDate, (map.get(t.dueDate) || 0) + 1);
      }
    });
    return map;
  }, [allTasks]);

  // MiniCalendar calculations
  const year = calDate.getFullYear();
  const month = calDate.getMonth();
  const monthName = calDate.toLocaleDateString('en-US', { month: 'long', year: 'numeric' });
  const todayStr = getIsoDate(0);

  const daysInMonth = new Date(year, month + 1, 0).getDate();
  const firstDayIndex = new Date(year, month, 1).getDay();

  const daysGrid = useMemo(() => {
    const grid: { dayNum: number; dateStr: string; isCurrentMonth: boolean }[] = [];
    const prevMonthDays = new Date(year, month, 0).getDate();
    for (let i = firstDayIndex - 1; i >= 0; i--) {
      const d = prevMonthDays - i;
      const prevM = month === 0 ? 11 : month - 1;
      const prevY = month === 0 ? year - 1 : year;
      const dateStr = `${prevY}-${String(prevM + 1).padStart(2, '0')}-${String(d).padStart(2, '0')}`;
      grid.push({ dayNum: d, dateStr, isCurrentMonth: false });
    }
    for (let d = 1; d <= daysInMonth; d++) {
      const dateStr = `${year}-${String(month + 1).padStart(2, '0')}-${String(d).padStart(2, '0')}`;
      grid.push({ dayNum: d, dateStr, isCurrentMonth: true });
    }
    const remaining = 35 - grid.length > 0 ? 35 - grid.length : 42 - grid.length;
    for (let d = 1; d <= remaining; d++) {
      const nextM = month === 11 ? 0 : month + 1;
      const nextY = month === 11 ? year + 1 : year;
      const dateStr = `${nextY}-${String(nextM + 1).padStart(2, '0')}-${String(d).padStart(2, '0')}`;
      grid.push({ dayNum: d, dateStr, isCurrentMonth: false });
    }
    return grid;
  }, [year, month, firstDayIndex, daysInMonth]);

  const handleCreateList = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!newListName.trim()) return;
    await createListMutation.mutateAsync({
      name: newListName.trim(),
      color: newListColor,
      folderId: newListFolderId || undefined
    });
    setNewListName('');
    setIsAddingList(false);
  };

  const handleCreateFolder = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!newFolderName.trim()) return;
    await createFolderMutation.mutateAsync(newFolderName.trim());
    setNewFolderName('');
    setIsAddingFolder(false);
  };

  const renderSmartNavItem = (
    view: SmartView,
    label: string,
    Icon: React.ElementType,
    count?: number,
    iconColor?: string,
    extraBadge?: React.ReactNode
  ) => {
    const isSelected =
      activeSmartView === view &&
      !activeListId &&
      !activeTag &&
      !selectedDate &&
      !orbitmailFilter;

    const hasOverdueDot = view === 'today' && (stats?.overdueCount ?? 0) > 0;
    const hasCountDot = (count !== undefined && count > 0) || hasOverdueDot;

    return (
      <button
        key={view}
        type="button"
        title={label}
        aria-label={label}
        onClick={() => {
          onSelectSmartView(view);
          onSelectListId(null);
          onSelectTag(null);
          onSelectDate(null);
          if (onCloseMobile) onCloseMobile();
        }}
        className={cx(
          'td-pill-slide td-pressable relative w-full flex items-center justify-between px-2.5 py-2 rounded-xl text-xs font-medium group select-none',
          isCollapsed && 'lg:size-9 lg:mx-auto lg:justify-center lg:px-0 lg:py-0',
          isSelected
            ? 'bg-background-secondary-default text-text-primary shadow-card border border-border-button-default font-semibold'
            : 'text-text-secondary border border-transparent hover:text-text-primary hover:bg-background-secondary-default/70'
        )}
      >
        <div className={cx('flex items-center gap-2.5 min-w-0', isCollapsed && 'lg:gap-0')}>
          <Icon
            className={cx(
              'shrink-0 size-4 transition-colors',
              iconColor || (isSelected ? 'text-accent-500' : 'text-text-tertiary')
            )}
          />
          <span className={cx('truncate', isCollapsed && 'md:hidden')}>{label}</span>
        </div>
        <div className={cx('flex items-center gap-1.5 shrink-0', isCollapsed && 'md:hidden')}>
          {extraBadge}
          {count !== undefined && count > 0 && (
            <span
              className={cx(
                'px-1.5 py-0.5 text-[11px] font-mono tabular-nums rounded-md',
                isSelected ? 'text-accent-500 font-semibold' : 'text-text-tertiary'
              )}
            >
              {count}
            </span>
          )}
        </div>
        {isCollapsed && hasCountDot && (
          <span
            aria-hidden
            className={cx(
              'hidden md:block absolute top-1.5 right-1.5 size-1.5 rounded-full',
              hasOverdueDot
                ? 'bg-rose-500'
                : isSelected
                ? 'bg-accent-500'
                : 'bg-text-tertiary/70'
            )}
          />
        )}
      </button>
    );
  };

  const renderListRow = (list: TaskList) => {
    const isSelected = activeListId === list.id && !selectedDate && !activeTag;
    const count = list.activeCount ?? list.taskCount ?? 0;

    return (
      <div
        key={list.id}
        onClick={() => {
          onSelectListId(list.id);
          onSelectTag(null);
          onSelectDate(null);
          if (onCloseMobile) onCloseMobile();
        }}
        className={cx(
          'td-pill-slide group flex items-center justify-between px-2.5 py-1.5 rounded-xl text-xs font-medium cursor-pointer select-none',
          isSelected
            ? 'bg-background-primary-default text-text-primary shadow-card border border-border-button-default font-semibold'
            : 'text-text-secondary border border-transparent hover:text-text-primary hover:bg-background-secondary-default/70'
        )}
      >
        <div className="flex items-center gap-2.5 min-w-0">
          <span
            className="rounded-full shrink-0 size-2.5"
            style={{ backgroundColor: list.color }}
          />
          <span className="truncate">{list.name}</span>
        </div>

        <div className="flex items-center gap-1">
          {count > 0 && (
            <span className="px-1.5 py-0.5 text-[11px] font-mono tabular-nums text-text-tertiary">
              {count}
            </span>
          )}
          <button
            type="button"
            title="Delete List"
            onClick={(e) => {
              e.stopPropagation();
              if (window.confirm(`Delete list "${list.name}"?`)) {
                deleteListMutation.mutate(list.id);
                if (activeListId === list.id) {
                  onSelectListId(null);
                  onSelectSmartView('today');
                }
              }
            }}
            className="opacity-0 p-1 rounded-md text-text-tertiary transition-opacity group-hover:opacity-100 hover:text-status-rose-text hover:bg-status-rose-background"
          >
            <Trash2 className="size-3.5" />
          </button>
        </div>
      </div>
    );
  };

  const eisenhowerPriorityCount =
    (stats?.eisenhower?.q1 ?? 0) + (stats?.eisenhower?.q2 ?? 0);

  return (
    <>
      {isMobileOpen && (
        <div
          onClick={onCloseMobile}
          className="fixed inset-0 bg-black/30 backdrop-blur-sm z-30 md:hidden"
        />
      )}

      <aside
        className={cx(
          'fixed top-0 bottom-0 left-0 z-50 w-[84vw] max-w-xs shrink-0 flex flex-col transition-[width,transform] duration-200 ease-out font-sans bg-background-primary-default border-r border-separator-border text-text-primary md:static md:z-20 sm:w-64',
          isCollapsed ? 'md:w-14' : 'md:w-56 lg:w-64',
          isMobileOpen ? 'translate-x-0' : '-translate-x-full md:translate-x-0'
        )}
      >
        {/* Desktop Collapse/Expand Header Row */}
        <div
          className={cx(
            'hidden md:flex items-center shrink-0 border-b border-separator-border h-12',
            isCollapsed ? 'justify-center px-2' : 'justify-between px-3.5'
          )}
        >
          {!isCollapsed && (
            <span className="text-sm font-bold tracking-tight text-text-primary truncate">
              Planner
            </span>
          )}
          <button
            type="button"
            onClick={handleToggleCollapse}
            title={isCollapsed ? 'Expand Planner Sidebar' : 'Collapse Planner Sidebar'}
            aria-label={isCollapsed ? 'Expand Planner Sidebar' : 'Collapse Planner Sidebar'}
            className="p-1.5 rounded-lg text-text-tertiary transition-colors hover:text-text-primary hover:bg-background-secondary-default"
          >
            {isCollapsed ? (
              <PanelLeftOpen className="size-4" />
            ) : (
              <PanelLeftClose className="size-3.5" />
            )}
          </button>
        </div>

        {/* Mobile Header Close */}
        <div className="md:hidden flex items-center justify-between p-4 border-b border-separator-border bg-background-primary-default">
          <span className="text-xs font-semibold uppercase tracking-wider text-text-tertiary">
            Planner Navigation
          </span>
          <button
            type="button"
            onClick={onCloseMobile}
            className="p-1.5 rounded-lg text-text-tertiary hover:text-text-primary"
          >
            <X className="size-4" />
          </button>
        </div>

        {/* Scrollable Body */}
        <div
          className={cx(
            'flex-1 overflow-y-auto overflow-x-hidden p-3 space-y-5 custom-scrollbar',
            isCollapsed && 'lg:px-2 lg:py-2.5 lg:space-y-2.5'
          )}
        >
          {/* ── Smart Views (TickTick Order) ── */}
          <div className={cx('space-y-0.5', isCollapsed && 'md:flex md:flex-col md:items-center md:gap-1 md:space-y-0')}>
            {renderSmartNavItem(
              'today',
              'Today',
              CalendarDays,
              stats?.todayCount,
              'text-[#4772FA]',
              stats && stats.overdueCount > 0 ? (
                <span
                  title={`${stats.overdueCount} overdue`}
                  className="px-1.5 py-0.5 rounded-md bg-status-rose-background text-status-rose-text text-[10px] font-mono font-semibold tabular-nums"
                >
                  {stats.overdueCount} late
                </span>
              ) : null
            )}
            {renderSmartNavItem(
              'tomorrow',
              'Tomorrow',
              Calendar,
              stats?.tomorrowCount,
              'text-[#FFB000]'
            )}
            {renderSmartNavItem(
              '7days',
              'Next 7 Days',
              CalendarRange,
              stats?.next7DaysCount,
              'text-[#8b5cf6]'
            )}
            {renderSmartNavItem(
              'inbox',
              'Inbox',
              Inbox,
              stats?.inboxCount,
              'text-[#4772FA]'
            )}
            {renderSmartNavItem(
              'matrix',
              'Eisenhower Matrix',
              Grid2X2,
              eisenhowerPriorityCount > 0 ? eisenhowerPriorityCount : undefined,
              'text-emerald-500'
            )}
            {renderSmartNavItem(
              'all',
              'All Tasks',
              ListCheck,
              stats?.allCount,
              'text-cyan-500'
            )}
          </div>

          {/* ── Collapsed Rail Quick Shortcuts (Expand to Lists/Folders or Calendar) ── */}
          {isCollapsed && (
            <div className="hidden md:flex md:flex-col md:items-center md:gap-1 pt-2.5 border-t border-separator-border">
              <button
                type="button"
                title="Lists & Folders"
                aria-label="Lists & Folders"
                onClick={handleToggleCollapse}
                className={cx(
                  'td-pressable size-9 flex items-center justify-center rounded-xl transition-colors border',
                  activeListId || activeTag
                    ? 'bg-background-secondary-default text-accent-500 border-border-button-default shadow-card'
                    : 'text-text-secondary border-transparent hover:text-text-primary hover:bg-background-secondary-default/70'
                )}
              >
                <Folders className="size-4" />
              </button>
              <button
                type="button"
                title="Calendar & Filters"
                aria-label="Calendar & Filters"
                onClick={() => {
                  setShowCalendar(true);
                  handleToggleCollapse();
                }}
                className={cx(
                  'td-pressable size-9 flex items-center justify-center rounded-xl transition-colors border',
                  selectedDate || activeQuickFilter !== 'all' || orbitmailFilter
                    ? 'bg-background-secondary-default text-accent-500 border-border-button-default shadow-card'
                    : 'text-text-secondary border-transparent hover:text-text-primary hover:bg-background-secondary-default/70'
                )}
              >
                <Calendar className="size-4" />
              </button>
            </div>
          )}

          {/* ── Expanded Lists, Tags & Filters ── */}
          <div className={cx('space-y-5', isCollapsed && 'md:hidden')}>
          {/* ── Lists & Folders ── */}
          <div className="space-y-1.5 pt-2 border-t border-separator-border">
            <div className="flex items-center justify-between px-2">
              <div className="flex items-center gap-2">
                <span className="text-[11px] font-semibold text-text-tertiary tracking-wide">
                  Lists
                </span>
                <span className="px-1.5 py-0.5 rounded bg-background-secondary-default border border-separator-border text-[10px] font-mono tabular-nums text-text-tertiary">
                  Used: {nonInboxLists.length}
                </span>
              </div>
              <div className="flex items-center gap-0.5">
                <button
                  type="button"
                  title="New Folder"
                  onClick={() => setIsAddingFolder((v) => !v)}
                  className="p-1 rounded-lg text-text-tertiary transition-colors hover:text-text-primary hover:bg-background-secondary-default"
                >
                  <FolderPlus className="size-3.5" />
                </button>
                <button
                  type="button"
                  title="New List"
                  onClick={() => setIsAddingList((v) => !v)}
                  className="p-1 rounded-lg text-text-tertiary transition-colors hover:text-text-primary hover:bg-background-secondary-default"
                >
                  <Plus className="size-3.5" />
                </button>
              </div>
            </div>

            {isAddingFolder && (
              <form
                onSubmit={handleCreateFolder}
                className="td-section-collapse p-2.5 rounded-2xl bg-background-primary-default border border-border-button-default shadow-card space-y-2"
              >
                <input
                  type="text"
                  autoFocus
                  placeholder="Folder name..."
                  value={newFolderName}
                  onChange={(e) => setNewFolderName(e.target.value)}
                  className="w-full px-2.5 py-1.5 rounded-xl bg-background-secondary-default border border-border-button-default text-xs text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-accent-500"
                />
                <div className="flex items-center justify-end gap-1.5">
                  <button
                    type="button"
                    onClick={() => setIsAddingFolder(false)}
                    className="px-2 py-1 text-[11px] text-text-secondary hover:text-text-primary"
                  >
                    Cancel
                  </button>
                  <button
                    type="submit"
                    className="px-2.5 py-1 text-[11px] bg-accent-600 text-text-white rounded-lg font-semibold hover:bg-accent-700"
                  >
                    Create
                  </button>
                </div>
              </form>
            )}

            {isAddingList && (
              <form
                onSubmit={handleCreateList}
                className="td-section-collapse p-2.5 rounded-2xl bg-background-primary-default border border-border-button-default shadow-card space-y-2"
              >
                <input
                  type="text"
                  autoFocus
                  placeholder="List name..."
                  value={newListName}
                  onChange={(e) => setNewListName(e.target.value)}
                  className="w-full px-2.5 py-1.5 rounded-xl bg-background-secondary-default border border-border-button-default text-xs text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-accent-500"
                />
                <div className="flex items-center gap-1.5 pt-0.5">
                  {PRESET_COLORS.map((c) => (
                    <button
                      key={c}
                      type="button"
                      onClick={() => setNewListColor(c)}
                      className={cx(
                        'rounded-full transition-transform size-4',
                        newListColor === c
                          ? 'scale-120 ring-2 ring-accent-500 ring-offset-1 ring-offset-background-primary-default'
                          : 'opacity-80 hover:opacity-100'
                      )}
                      style={{ backgroundColor: c }}
                    />
                  ))}
                </div>
                {folders.length > 0 && (
                  <select
                    value={newListFolderId}
                    onChange={(e) => setNewListFolderId(e.target.value)}
                    className="w-full px-2 py-1 rounded-xl bg-background-secondary-default border border-border-button-default text-[11px] text-text-primary cursor-pointer focus:outline-none"
                  >
                    <option value="">No Folder (Root)</option>
                    {folders.map((f) => (
                      <option key={f.id} value={f.id}>
                        {f.name}
                      </option>
                    ))}
                  </select>
                )}
                <div className="flex items-center justify-end gap-1.5">
                  <button
                    type="button"
                    onClick={() => setIsAddingList(false)}
                    className="px-2 py-1 text-[11px] text-text-secondary hover:text-text-primary"
                  >
                    Cancel
                  </button>
                  <button
                    type="submit"
                    className="px-2.5 py-1 text-[11px] bg-accent-600 text-text-white rounded-lg font-semibold hover:bg-accent-700"
                  >
                    Save
                  </button>
                </div>
              </form>
            )}

            <div className="space-y-0.5">
              {folders.map((folder) => {
                const folderLists = nonInboxLists.filter((l) => l.folderId === folder.id);
                const isCollapsed = folder.isCollapsed;
                return (
                  <div key={folder.id} className="space-y-0.5">
                    <button
                      type="button"
                      onClick={() => toggleFolderMutation.mutate(folder.id)}
                      className="w-full flex items-center justify-between px-2 py-1.5 rounded-xl text-xs font-medium text-text-secondary transition-colors hover:text-text-primary hover:bg-background-secondary-default/70"
                    >
                      <div className="flex items-center gap-2 truncate">
                        {isCollapsed ? (
                          <ChevronRight className="text-text-tertiary shrink-0 size-3.5" />
                        ) : (
                          <ChevronDown className="text-text-tertiary shrink-0 size-3.5" />
                        )}
                        <Folder className="text-text-tertiary shrink-0 size-3.5" />
                        <span className="truncate">{folder.name}</span>
                      </div>
                      <span className="text-[10px] font-mono tabular-nums text-text-tertiary">
                        {folderLists.length}
                      </span>
                    </button>

                    {!isCollapsed && (
                      <div className="pl-3 space-y-0.5 border-l border-separator-border ml-3">
                        {folderLists.map((l) => renderListRow(l))}
                      </div>
                    )}
                  </div>
                );
              })}

              {nonInboxLists.filter((l) => !l.folderId).map((l) => renderListRow(l))}
            </div>
          </div>

          {/* ── Tags (TickTick List Row Style) ── */}
          {availableTags.length > 0 && (
            <div className="space-y-1 pt-2 border-t border-separator-border">
              <div className="flex items-center justify-between px-2">
                <span className="text-[11px] font-semibold text-text-tertiary tracking-wide">
                  Tags
                </span>
                {activeTag && (
                  <button
                    type="button"
                    onClick={() => onSelectTag(null)}
                    className="text-[10px] text-accent-500 hover:underline"
                  >
                    Clear
                  </button>
                )}
              </div>
              <div className="space-y-0.5">
                {availableTags.map((tag) => {
                  const isSelected = activeTag?.toLowerCase() === tag.toLowerCase();
                  return (
                    <button
                      key={tag}
                      type="button"
                      onClick={() => {
                        onSelectTag(isSelected ? null : tag);
                        onSelectDate(null);
                        if (onCloseMobile) onCloseMobile();
                      }}
                      className={cx(
                        'td-pill-slide w-full flex items-center justify-between px-2.5 py-1.5 rounded-xl text-xs font-medium transition-colors',
                        isSelected
                          ? 'bg-background-primary-default text-text-primary border border-border-button-default shadow-card font-semibold'
                          : 'text-text-secondary hover:text-text-primary hover:bg-background-secondary-default/70'
                      )}
                    >
                      <span className="flex items-center gap-2.5 min-w-0">
                        <Tag className="size-3.5 text-text-tertiary shrink-0" />
                        <span className="truncate">{tag}</span>
                      </span>
                      <span
                        className="size-2 rounded-full shrink-0"
                        style={{ backgroundColor: getTagDotColor(tag) }}
                      />
                    </button>
                  );
                })}
              </div>
            </div>
          )}

          {/* ── Filters & Compact MiniCalendar ── */}
          <div className="space-y-2 pt-2 border-t border-separator-border">
            <div className="flex items-center justify-between px-2">
              <span className="text-[11px] font-semibold text-text-tertiary tracking-wide">
                Filters
              </span>
              <button
                type="button"
                onClick={() => setShowCalendar((v) => !v)}
                className={cx(
                  'inline-flex items-center gap-1 px-1.5 py-0.5 rounded-md text-[10px] font-medium transition-colors',
                  showCalendar || selectedDate
                    ? 'text-accent-500 bg-accent-500/10'
                    : 'text-text-tertiary hover:text-text-primary'
                )}
              >
                <Calendar className="size-3" />
                <span>{showCalendar ? 'Hide Cal' : 'Calendar'}</span>
              </button>
            </div>

            <div className="flex flex-wrap gap-1.5 px-1">
              {onSelectQuickFilter && (
                <>
                  <button
                    type="button"
                    onClick={() =>
                      onSelectQuickFilter(activeQuickFilter === 'overdue' ? 'all' : 'overdue')
                    }
                    className={cx(
                      'inline-flex items-center gap-1 px-2 py-1 rounded-lg border text-[11px] font-medium transition-colors',
                      activeQuickFilter === 'overdue'
                        ? 'bg-status-rose-background text-status-rose-text border-rose-500/30'
                        : 'bg-background-secondary-default text-text-secondary border-separator-border hover:text-text-primary'
                    )}
                  >
                    <AlertCircle className="size-3" />
                    <span>Overdue</span>
                  </button>

                  <button
                    type="button"
                    onClick={() =>
                      onSelectQuickFilter(
                        activeQuickFilter === 'high_priority' ? 'all' : 'high_priority'
                      )
                    }
                    className={cx(
                      'inline-flex items-center gap-1 px-2 py-1 rounded-lg border text-[11px] font-medium transition-colors',
                      activeQuickFilter === 'high_priority'
                        ? 'bg-status-orange-background text-status-orange-text border-amber-500/30'
                        : 'bg-background-secondary-default text-text-secondary border-separator-border hover:text-text-primary'
                    )}
                  >
                    <Flag className="size-3" />
                    <span>Urgent &amp; High</span>
                  </button>

                  <button
                    type="button"
                    onClick={() =>
                      onSelectQuickFilter(activeQuickFilter === 'pinned' ? 'all' : 'pinned')
                    }
                    className={cx(
                      'inline-flex items-center gap-1 px-2 py-1 rounded-lg border text-[11px] font-medium transition-colors',
                      activeQuickFilter === 'pinned'
                        ? 'bg-accent-500/12 text-accent-500 border-accent-500/30'
                        : 'bg-background-secondary-default text-text-secondary border-separator-border hover:text-text-primary'
                    )}
                  >
                    <Pin className="size-3" />
                    <span>Pinned</span>
                  </button>
                </>
              )}

              {onToggleOrbitMailFilter && (
                <button
                  type="button"
                  onClick={onToggleOrbitMailFilter}
                  className={cx(
                    'inline-flex items-center gap-1 px-2 py-1 rounded-lg border text-[11px] font-medium transition-colors',
                    orbitmailFilter
                      ? 'bg-accent-500/15 text-accent-500 border-accent-500/40'
                      : 'bg-background-secondary-default text-text-secondary border-separator-border hover:text-text-primary'
                  )}
                >
                  <Mail className="size-3" />
                  <span>OrbitMail Alerts</span>
                  {(stats?.orbitmailCount ?? 0) > 0 && (
                    <span className="font-mono tabular-nums text-[10px]">
                      {stats?.orbitmailCount}
                    </span>
                  )}
                </button>
              )}
            </div>

            {/* Toggleable Compact MiniCalendar */}
            {(showCalendar || selectedDate) && (
              <div className="td-section-collapse rounded-2xl p-2.5 bg-background-primary-default border border-border-button-default shadow-card">
                <div className="flex items-center justify-between mb-2 px-1">
                  <span className="text-[11px] font-semibold text-text-primary">{monthName}</span>
                  <div className="flex items-center gap-0.5">
                    <button
                      type="button"
                      onClick={() => setCalDate(new Date(year, month - 1, 1))}
                      className="p-1 rounded-md text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default"
                    >
                      <ChevronLeft className="size-3.5" />
                    </button>
                    <button
                      type="button"
                      onClick={() => setCalDate(new Date(year, month + 1, 1))}
                      className="p-1 rounded-md text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default"
                    >
                      <ChevronRight className="size-3.5" />
                    </button>
                  </div>
                </div>

                <div className="grid grid-cols-7 text-center text-[10px] font-medium text-text-tertiary mb-1">
                  <span>Su</span>
                  <span>Mo</span>
                  <span>Tu</span>
                  <span>We</span>
                  <span>Th</span>
                  <span>Fr</span>
                  <span>Sa</span>
                </div>

                <div className="grid grid-cols-7 gap-0.5 text-center">
                  {daysGrid.map((cell, idx) => {
                    const isToday = cell.dateStr === todayStr;
                    const isSelected = selectedDate === cell.dateStr;
                    const hasTasks = (taskDatesMap.get(cell.dateStr) || 0) > 0;
                    return (
                      <button
                        key={`${cell.dateStr}-${idx}`}
                        type="button"
                        onClick={() => {
                          if (selectedDate === cell.dateStr) {
                            onSelectDate(null);
                          } else {
                            onSelectDate(cell.dateStr);
                            onSelectListId(null);
                            onSelectTag(null);
                          }
                          if (onCloseMobile) onCloseMobile();
                        }}
                        className={cx(
                          'relative h-6 rounded-lg text-[11px] font-medium flex items-center justify-center transition-colors',
                          isSelected
                            ? 'bg-accent-600 text-text-white font-semibold'
                            : isToday
                            ? 'bg-accent-500/15 text-accent-500 font-semibold'
                            : cell.isCurrentMonth
                            ? 'text-text-primary hover:bg-background-secondary-default'
                            : 'text-text-tertiary/50 hover:text-text-tertiary'
                        )}
                      >
                        <span className="tabular-nums">{cell.dayNum}</span>
                        {hasTasks && (
                          <span
                            className={cx(
                              'absolute bottom-0.5 rounded-full size-1',
                              isSelected ? 'bg-white' : 'bg-accent-500'
                            )}
                          />
                        )}
                      </button>
                    );
                  })}
                </div>
              </div>
            )}
          </div>
          </div>
        </div>

        {/* ── Bottom Utility Links (Completed, Won't Do, Trash) ── */}
        <div
          className={cx(
            'p-3 pt-2 border-t border-separator-border space-y-0.5',
            isCollapsed && 'md:px-2 md:flex md:flex-col md:items-center md:gap-1 md:space-y-0'
          )}
        >
          {renderSmartNavItem(
            'completed',
            'Completed',
            CheckCircle2,
            stats?.completedCount,
            'text-emerald-500'
          )}
          {renderSmartNavItem(
            'wont_do',
            "Won't Do",
            Ban,
            stats?.wontDoCount,
            'text-text-tertiary'
          )}
          {renderSmartNavItem(
            'trash',
            'Trash',
            Trash2,
            stats?.trashedCount,
            'text-rose-500'
          )}
        </div>
      </aside>
    </>
  );
};
