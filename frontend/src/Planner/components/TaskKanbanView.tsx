import React, { useState, useEffect, useRef, useMemo, useCallback } from 'react';
import {
  Plus,
  Calendar,
  CheckSquare,
  Tag,
  Wallet,
  Play,
  BellRing,
  Sun,
  MoreHorizontal,
  ChevronDown,
  ChevronRight,
  FileText,
  Mail,
  Pin,
  Columns3,
  Layers,
  Pencil,
  Trash2,
  X,
  Clock
} from 'lucide-react';
import type {
  Task,
  TaskList,
  TaskStatus,
  PriorityLevel,
  TaskKind
} from '../types';
import {
  useUpdateTask,
  useCreateTask,
  useToggleTaskComplete,
  useReorderTask,
  useCreateColumn,
  useUpdateColumn,
  useDeleteColumn,
  useInboxId,
  useTaskLists,
  formatDueDateLabel,
  getIsoDate
} from '../hooks/usePlanner';
import { BenchoTaskCheckbox } from '@/components/libraries/bencho/BenchoTaskCheckbox';
import { ProgressTrack } from '@/components/base/progress/progress';
import { toast } from '@/components/base/toast/toast';
import {
  QuickAddPopover,
  loadQuickAddSettings,
  type QuickAddBoxSettings,
  type QuickAddTemplate
} from './QuickAddPopover';
import { cx } from '@/utils/cx';

interface TaskKanbanViewProps {
  tasks: Task[];
  selectedTaskId: string | null;
  onSelectTask: (taskId: string) => void;
  onStartFocus?: (task: Task) => void;
  onOpenCreateTask?: (defaultStatus?: TaskStatus) => void;
  activeList?: TaskList | null;
  isInboxView?: boolean;
  defaultListId?: string | null;
  defaultDueDate?: string | null;
}

interface StatusColumnConfig {
  id: TaskStatus;
  title: string;
  dotColor: string;
}

const STATUS_COLUMNS: StatusColumnConfig[] = [
  { id: 'todo', title: 'To Do', dotColor: 'bg-slate-400' },
  { id: 'in_progress', title: 'In Progress', dotColor: 'bg-sky-500' },
  { id: 'done', title: 'Done', dotColor: 'bg-emerald-500' },
  { id: 'wont_do', title: "Won't Do", dotColor: 'bg-slate-500' }
];

function formatShortCardDate(dateStr?: string): {
  label: string;
  isOverdue: boolean;
  isToday: boolean;
} {
  if (!dateStr) return { label: '', isOverdue: false, isToday: false };
  const meta = formatDueDateLabel(dateStr);
  try {
    const parts = dateStr.split('-');
    if (parts.length === 3 && meta.isOverdue) {
      const d = new Date(
        parseInt(parts[0], 10),
        parseInt(parts[1], 10) - 1,
        parseInt(parts[2], 10)
      );
      return {
        label: d.toLocaleDateString('en-US', { month: 'short', day: 'numeric' }),
        isOverdue: true,
        isToday: false
      };
    }
  } catch {
    // fallback
  }
  return { label: meta.label, isOverdue: meta.isOverdue, isToday: meta.isToday };
}

interface ColumnQuickAddProps {
  columnId: string | null;
  listId: string | null;
  defaultDueDate?: string | null;
  lists: TaskList[];
  availableTags: string[];
  inputRef?: React.RefObject<HTMLInputElement | null>;
  placeholder?: string;
}

const ColumnQuickAdd: React.FC<ColumnQuickAddProps> = React.memo(({
  columnId,
  listId,
  defaultDueDate,
  lists,
  availableTags,
  inputRef: externalRef,
  placeholder = '+ Add task'
}) => {
  const createTaskMutation = useCreateTask();
  const internalRef = useRef<HTMLInputElement>(null);
  const inputRef = externalRef || internalRef;
  const containerRef = useRef<HTMLDivElement>(null);

  const [title, setTitle] = useState('');
  const [isFocused, setIsFocused] = useState(false);
  const [priority, setPriority] = useState<PriorityLevel>('none');
  const [dueDate, setDueDate] = useState<string>(defaultDueDate || '');
  const [overrideListId, setOverrideListId] = useState<string | null>(listId);
  const [tags, setTags] = useState<string[]>([]);
  const [orbitmailNotify, setOrbitmailNotify] = useState(false);
  const [kind, setKind] = useState<TaskKind>('TEXT');
  const [subtasks, setSubtasks] = useState<string[]>([]);
  const [settings, setSettings] = useState<QuickAddBoxSettings>(() => loadQuickAddSettings());
  const [openMenu, setOpenMenu] = useState<'date' | 'more' | null>(null);

  useEffect(() => {
    setOverrideListId(listId);
  }, [listId]);

  useEffect(() => {
    if (defaultDueDate) {
      setDueDate(
        defaultDueDate === 'tomorrow'
          ? getIsoDate(1)
          : defaultDueDate === 'today'
          ? getIsoDate(0)
          : defaultDueDate
      );
    }
  }, [defaultDueDate]);

  useEffect(() => {
    function handleOutside(e: MouseEvent) {
      if (containerRef.current && !containerRef.current.contains(e.target as Node)) {
        setOpenMenu(null);
      }
    }
    document.addEventListener('mousedown', handleOutside);
    return () => document.removeEventListener('mousedown', handleOutside);
  }, []);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!title.trim() || createTaskMutation.isPending) return;

    try {
      await createTaskMutation.mutateAsync({
        title: title.trim(),
        priority: priority === 'none' ? 'medium' : priority,
        kind,
        dueDate: dueDate || undefined,
        listId: overrideListId || undefined,
        columnId: columnId || undefined,
        tags,
        orbitmailNotify,
        subtasks: subtasks.map((st) => ({ title: st, completed: false }))
      });

      setTitle('');
      setPriority('none');
      setDueDate(defaultDueDate || '');
      setTags([]);
      setOrbitmailNotify(false);
      setKind('TEXT');
      setSubtasks([]);
      setOpenMenu(null);
      if (settings.keepFocusAfterAdd) {
        inputRef.current?.focus();
      }
    } catch {
      toast.error('Failed to add task');
    }
  };

  const handleApplyTemplate = (tpl: QuickAddTemplate) => {
    setTitle(tpl.title);
    setPriority(tpl.priority);
    setTags(tpl.tags);
    setSubtasks(tpl.subtasks || []);
    inputRef.current?.focus();
  };

  return (
    <div ref={containerRef} className="relative mb-2.5">
      <form
        onSubmit={handleSubmit}
        className={cx(
          'flex items-center gap-1.5 px-2.5 py-1.5 rounded-xl bg-background-primary-default border transition-[border-color,box-shadow]',
          isFocused || openMenu
            ? 'border-accent-500 ring-2 ring-accent-500/20'
            : 'border-border-button-default hover:border-border-button-hover'
        )}
      >
        <input
          ref={inputRef}
          type="text"
          value={title}
          onChange={(e) => setTitle(e.target.value)}
          onFocus={() => setIsFocused(true)}
          onBlur={() => setIsFocused(false)}
          placeholder={placeholder}
          className="flex-1 min-w-0 bg-transparent text-xs text-text-primary placeholder:text-text-placeholder focus:outline-none"
        />

        {/* Quick Date Button */}
        <div className="relative">
          <button
            type="button"
            title="Set due date"
            onClick={() => setOpenMenu(openMenu === 'date' ? null : 'date')}
            className={cx(
              'p-1 rounded-lg transition-colors',
              dueDate || openMenu === 'date'
                ? 'text-accent-500 bg-accent-500/12'
                : 'text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default'
            )}
          >
            <Calendar className="size-3.5" />
          </button>

          {openMenu === 'date' && (
            <div className="td-popover-enter absolute top-full right-0 mt-1.5 z-50 w-44 rounded-2xl border border-border-button-default bg-background-primary-default/95 backdrop-blur-md shadow-sidebar p-1.5 space-y-0.5 text-xs">
              <button
                type="button"
                onClick={() => {
                  setDueDate(getIsoDate(0));
                  setOpenMenu(null);
                }}
                className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-xl text-text-primary hover:bg-background-secondary-default"
              >
                <Clock className="size-3.5 text-accent-500" />
                <span>Today</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  setDueDate(getIsoDate(1));
                  setOpenMenu(null);
                }}
                className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-xl text-text-primary hover:bg-background-secondary-default"
              >
                <Calendar className="size-3.5 text-amber-500" />
                <span>Tomorrow</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  setDueDate(getIsoDate(7));
                  setOpenMenu(null);
                }}
                className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-xl text-text-primary hover:bg-background-secondary-default"
              >
                <Calendar className="size-3.5 text-cyan-500" />
                <span>Next Week</span>
              </button>
              <input
                type="date"
                value={dueDate}
                onChange={(e) => {
                  setDueDate(e.target.value);
                  setOpenMenu(null);
                }}
                className="w-full px-2 py-1 rounded-lg border border-border-button-default bg-background-secondary-default text-[11px] text-text-primary focus:outline-none"
              />
              {dueDate && (
                <button
                  type="button"
                  onClick={() => {
                    setDueDate('');
                    setOpenMenu(null);
                  }}
                  className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-xl text-status-rose-text hover:bg-status-rose-background"
                >
                  <X className="size-3.5" />
                  <span>Clear</span>
                </button>
              )}
            </div>
          )}
        </div>

        {/* Chevron (v) QuickAddPopover Trigger */}
        <div className="relative">
          <button
            type="button"
            title="More options"
            onClick={() => setOpenMenu(openMenu === 'more' ? null : 'more')}
            className={cx(
              'p-1 rounded-lg transition-colors',
              openMenu === 'more'
                ? 'text-accent-500 bg-accent-500/12'
                : 'text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default'
            )}
          >
            <ChevronDown
              className={cx('size-3.5 transition-transform', openMenu === 'more' && 'rotate-180')}
            />
          </button>

          {openMenu === 'more' && (
            <QuickAddPopover
              priority={priority}
              onChangePriority={setPriority}
              listId={overrideListId}
              onChangeListId={setOverrideListId}
              lists={lists}
              tags={tags}
              availableTags={availableTags}
              onChangeTags={setTags}
              orbitmailNotify={orbitmailNotify}
              onToggleOrbitmail={setOrbitmailNotify}
              kind={kind}
              onChangeKind={setKind}
              settings={settings}
              onChangeSettings={setSettings}
              onApplyTemplate={handleApplyTemplate}
              onClose={() => setOpenMenu(null)}
            />
          )}
        </div>
      </form>
    </div>
  );
});

const getPriorityStyle = (priority: PriorityLevel) => {
  switch (priority) {
    case 'urgent':
      return {
        border: 'border-l-[#E03131]',
        badge: 'bg-status-rose-background text-status-rose-text',
        completedBg: 'bg-[#E03131]',
        ring: 'border-[#E03131] hover:bg-red-500/10'
      };
    case 'high':
      return {
        border: 'border-l-[#FFB000]',
        badge: 'bg-status-orange-background text-status-orange-text',
        completedBg: 'bg-[#FFB000]',
        ring: 'border-[#FFB000] hover:bg-amber-500/10'
      };
    case 'medium':
      return {
        border: 'border-l-[#4772FA]',
        badge: 'bg-status-blue-background text-status-blue-text',
        completedBg: 'bg-[#4772FA]',
        ring: 'border-[#4772FA] hover:bg-blue-500/10'
      };
    case 'low':
      return {
        border: 'border-l-sky-400',
        badge: 'bg-status-blue-background text-status-blue-text',
        completedBg: 'bg-sky-500',
        ring: 'border-sky-400 hover:bg-sky-500/10'
      };
    case 'none':
    default:
      return {
        border: 'border-l-transparent',
        badge: 'bg-background-tertiary-default text-text-secondary',
        completedBg: 'bg-accent-600',
        ring: 'border-border-checkbox-default hover:border-border-checkbox-hover'
      };
  }
};

interface KanbanTaskCardProps {
  task: Task;
  compactSectionCard: boolean;
  isSelected: boolean;
  isDragged: boolean;
  onSelectTask: (taskId: string) => void;
  onStartFocus?: (task: Task) => void;
  onDragStart: (taskId: string, e: React.DragEvent) => void;
  onToggleComplete: (task: Task) => void;
  onTogglePin: (task: Task) => void;
}

const KanbanTaskCard: React.FC<KanbanTaskCardProps> = React.memo(
  ({
    task,
    compactSectionCard,
    isSelected,
    isDragged,
    onSelectTask,
    onStartFocus,
    onDragStart,
    onToggleComplete,
    onTogglePin
  }) => {
    const isWontDo = task.wontDo || task.status === 'wont_do';
    const prioStyle = getPriorityStyle(task.priority);
    const dateMeta = useMemo(() => formatShortCardDate(task.dueDate), [task.dueDate]);
    const completedSubtasks = useMemo(
      () => (task.subtasks || []).filter((s) => s.completed).length,
      [task.subtasks]
    );
    const totalSubtasks = (task.subtasks || []).length;
    const subtaskPct =
      totalSubtasks > 0 ? Math.round((completedSubtasks / totalSubtasks) * 100) : 0;
    const hasNotes = Boolean((task.notes && task.notes.trim()) || task.kind === 'NOTE');

    return (
      <div
        draggable
        onDragStart={(e) => onDragStart(task.id, e)}
        onClick={() => onSelectTask(task.id)}
        className={cx(
          'td-card-interactive group relative rounded-2xl cursor-grab select-none active:cursor-grabbing border',
          compactSectionCard ? 'p-3' : 'p-3.5 border-l-4',
          !compactSectionCard && prioStyle.border,
          isDragged && 'opacity-50 scale-[0.98]',
          isSelected
            ? 'bg-accent-500/10 border-accent-500/45 shadow-sm ring-1 ring-accent-500/30'
            : isWontDo
            ? 'bg-background-primary-default/55 border-separator-border opacity-60 hover:opacity-90'
            : task.completed
            ? 'bg-background-primary-default/70 border-separator-border opacity-70 hover:opacity-100'
            : 'bg-background-primary-default border-border-button-default shadow-card hover:border-border-button-hover'
        )}
      >
        <div className="flex items-start gap-2.5">
          <BenchoTaskCheckbox
            checked={task.completed}
            wontDo={isWontDo}
            ringClassName={prioStyle.ring}
            completedBgClassName={prioStyle.completedBg}
            onClick={(e) => {
              e.stopPropagation();
              onToggleComplete(task);
            }}
          />

          <div className="flex-1 min-w-0">
            <h4
              className={cx(
                'text-xs font-medium leading-snug line-clamp-2',
                isWontDo
                  ? 'line-through italic text-text-tertiary'
                  : task.completed
                  ? 'line-through text-text-tertiary'
                  : 'text-text-primary'
              )}
            >
              {task.title}
            </h4>

            {(task.dueDate ||
              hasNotes ||
              task.orbitmailNotify ||
              task.annoyingAlert ||
              task.isAllDay ||
              (task.tags || []).length > 0 ||
              (task.expectedCost ?? 0) > 0) && (
              <div className="flex flex-wrap items-center gap-1.5 mt-1.5 text-[11px]">
                {task.dueDate && (
                  <span
                    className={cx(
                      'inline-flex items-center gap-1 font-medium',
                      task.completed
                        ? 'text-text-tertiary'
                        : dateMeta.isOverdue
                        ? 'text-[#E03131]'
                        : dateMeta.isToday
                        ? 'text-accent-500'
                        : 'text-text-secondary'
                    )}
                  >
                    <span>{dateMeta.label}</span>
                  </span>
                )}

                {hasNotes && (
                  <span title="Has notes" className="text-text-tertiary inline-flex items-center">
                    <FileText className="size-3" />
                  </span>
                )}

                {task.orbitmailNotify && (
                  <span
                    title="OrbitMail Alert Enabled"
                    className="inline-flex items-center gap-0.5 px-1.5 py-0.5 rounded bg-accent-500/12 text-accent-500 text-[10px] font-medium"
                  >
                    <Mail className="size-2.5" />
                  </span>
                )}

                {task.annoyingAlert && (
                  <span
                    title="Persistent Annoying Alert"
                    className="inline-flex items-center px-1.5 py-0.5 rounded bg-status-rose-background text-status-rose-text text-[10px]"
                  >
                    <BellRing className="size-2.5" />
                  </span>
                )}

                {task.isAllDay && (
                  <span className="inline-flex items-center gap-0.5 px-1.5 py-0.5 rounded bg-status-yellow-background text-status-yellow-text text-[10px]">
                    <Sun className="size-2.5" />
                  </span>
                )}

                {task.expectedCost !== undefined && task.expectedCost > 0 && (
                  <span className="inline-flex items-center gap-0.5 px-1.5 py-0.5 rounded bg-status-lime-background text-status-lime-text text-[10px] font-mono tabular-nums">
                    <Wallet className="size-2.5" />
                    <span>${task.expectedCost}</span>
                  </span>
                )}

                {(task.tags || []).slice(0, 2).map((tg) => (
                  <span
                    key={tg}
                    className="inline-flex items-center gap-0.5 px-1.5 py-0.5 rounded-full text-text-secondary bg-background-secondary-default text-[10px]"
                  >
                    <Tag className="size-2 text-accent-500" />
                    <span>#{tg}</span>
                  </span>
                ))}
              </div>
            )}
          </div>

          <div className="flex items-center gap-0.5 opacity-0 group-hover:opacity-100 transition-opacity shrink-0">
            <button
              type="button"
              title={task.isPinned ? 'Unpin' : 'Pin'}
              onClick={(e) => {
                e.stopPropagation();
                onTogglePin(task);
              }}
              className={cx(
                'p-1 rounded-lg transition-colors',
                task.isPinned
                  ? 'text-accent-500 bg-accent-500/10'
                  : 'text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default'
              )}
            >
              <Pin className="size-3" />
            </button>
            {onStartFocus && !task.completed && !isWontDo && (
              <button
                type="button"
                title="Start Focus"
                onClick={(e) => {
                  e.stopPropagation();
                  onStartFocus(task);
                }}
                className="p-1 rounded-lg text-text-tertiary transition-colors hover:text-accent-500 hover:bg-accent-500/10"
              >
                <Play className="size-3" />
              </button>
            )}
          </div>
        </div>

        {totalSubtasks > 0 && (
          <div className="mt-2 pt-1.5 border-t border-separator-border space-y-1">
            <div className="flex items-center justify-between text-[10px] text-text-secondary font-mono tabular-nums">
              <span className="inline-flex items-center gap-1">
                <CheckSquare className="text-accent-500 size-2.5" />
                <span>Subtasks</span>
              </span>
              <span>
                {completedSubtasks}/{totalSubtasks}
              </span>
            </div>
            <ProgressTrack percentage={subtaskPct} size="sm" />
          </div>
        )}
      </div>
    );
  }
);

export const TaskKanbanView: React.FC<TaskKanbanViewProps> = ({
  tasks,
  selectedTaskId,
  onSelectTask,
  onStartFocus,
  onOpenCreateTask,
  activeList,
  isInboxView = false,
  defaultListId,
  defaultDueDate
}) => {
  const { data: lists = [] } = useTaskLists();
  const { data: inboxId } = useInboxId();
  const updateTaskMutation = useUpdateTask();
  const createTaskMutation = useCreateTask();
  const toggleCompleteMutation = useToggleTaskComplete();
  const reorderTaskMutation = useReorderTask();
  const createColumnMutation = useCreateColumn();
  const updateColumnMutation = useUpdateColumn();
  const deleteColumnMutation = useDeleteColumn();

  const supportsSections = Boolean(activeList || isInboxView);
  const [boardMode, setBoardMode] = useState<'sections' | 'status'>(() =>
    supportsSections ? 'sections' : 'status'
  );

  // Sync default boardMode when switching between List/Inbox vs Smart Views
  useEffect(() => {
    setBoardMode(supportsSections ? 'sections' : 'status');
  }, [supportsSections, activeList?.id, isInboxView]);

  // Status mode inline quick-add
  const [addingInStatusCol, setAddingInStatusCol] = useState<TaskStatus | null>(null);
  const [newCardTitle, setNewCardTitle] = useState('');

  // Section mode UI states
  const [isAddingSection, setIsAddingSection] = useState(false);
  const [newSectionName, setNewSectionName] = useState('');
  const [editingSectionId, setEditingSectionId] = useState<string | null>(null);
  const [editingSectionName, setEditingSectionName] = useState('');
  const [openColumnMenuId, setOpenColumnMenuId] = useState<string | null>(null);

  // Per-column collapsible group states
  const [collapsedActiveGroups, setCollapsedActiveGroups] = useState<Record<string, boolean>>({});
  const [collapsedCompletedGroups, setCollapsedCompletedGroups] = useState<
    Record<string, boolean>
  >({});
  const [expandedCompletedMore, setExpandedCompletedMore] = useState<Record<string, boolean>>({});

  // Drag & Drop state
  const [draggedTaskId, setDraggedTaskId] = useState<string | null>(null);
  const [dragOverKey, setDragOverKey] = useState<string | null>(null);

  // Refs for focusing column inline inputs from `+` button
  const columnInputRefs = useRef<Record<string, React.RefObject<HTMLInputElement | null>>>({});
  const getColInputRef = (key: string) => {
    if (!columnInputRefs.current[key]) {
      columnInputRefs.current[key] = React.createRef<HTMLInputElement | null>();
    }
    return columnInputRefs.current[key];
  };

  const availableTags = useMemo(() => {
    const s = new Set<string>();
    tasks.forEach((t) => (t.tags || []).forEach((tg) => s.add(tg.toLowerCase())));
    return Array.from(s);
  }, [tasks]);

  const targetListId = activeList?.id || defaultListId || (isInboxView ? inboxId || null : null);

  const sortedSections = useMemo(() => {
    const cols = activeList?.columns || [];
    return [...cols].sort((a, b) => a.orderIndex - b.orderIndex);
  }, [activeList?.columns]);

  const moveTaskToStatus = useCallback(
    (taskId: string, targetStatus: TaskStatus) => {
      const colLabel = STATUS_COLUMNS.find((c) => c.id === targetStatus)?.title || targetStatus;
      updateTaskMutation.mutate(
        {
          taskId,
          data: {
            status: targetStatus,
            completed: targetStatus === 'done'
          }
        },
        {
          onSuccess: () => toast.info(`Moved to ${colLabel}`)
        }
      );
    },
    [updateTaskMutation]
  );

  const handleCardDragStart = useCallback((taskId: string, e: React.DragEvent) => {
    e.dataTransfer.setData('text/plain', taskId);
    setDraggedTaskId(taskId);
  }, []);

  const handleCardToggleComplete = useCallback(
    (task: Task) => {
      const isWontDo = task.wontDo || task.status === 'wont_do';
      if (isWontDo) {
        moveTaskToStatus(task.id, 'todo');
      } else {
        toggleCompleteMutation.mutate(task.id);
      }
    },
    [moveTaskToStatus, toggleCompleteMutation]
  );

  const handleCardTogglePin = useCallback(
    (task: Task) => {
      updateTaskMutation.mutate({
        taskId: task.id,
        data: { isPinned: !task.isPinned }
      });
    },
    [updateTaskMutation]
  );

  const handleCreateSection = async (e: React.FormEvent) => {
    e.preventDefault();
    const listIdForSection = activeList?.id || inboxId;
    if (!newSectionName.trim() || !listIdForSection) return;
    try {
      await createColumnMutation.mutateAsync({
        listId: listIdForSection,
        name: newSectionName.trim(),
        orderIndex: sortedSections.length
      });
      setNewSectionName('');
      setIsAddingSection(false);
      toast.success('Section created');
    } catch {
      toast.error('Failed to create section');
    }
  };

  const handleRenameSection = async (columnId: string) => {
    if (!editingSectionName.trim()) {
      setEditingSectionId(null);
      return;
    }
    try {
      await updateColumnMutation.mutateAsync({
        columnId,
        name: editingSectionName.trim()
      });
      setEditingSectionId(null);
    } catch {
      toast.error('Failed to rename section');
    }
  };

  const handleDeleteSection = async (columnId: string, name: string) => {
    if (!window.confirm(`Delete section "${name}"? Tasks will move to Not Sectioned.`)) return;
    try {
      await deleteColumnMutation.mutateAsync(columnId);
      setOpenColumnMenuId(null);
      toast.info(`Deleted section "${name}"`);
    } catch {
      toast.error('Failed to delete section');
    }
  };

  const handleCreateInStatusColumn = async (status: TaskStatus) => {
    if (!newCardTitle.trim()) {
      setAddingInStatusCol(null);
      return;
    }
    await createTaskMutation.mutateAsync({
      title: newCardTitle.trim(),
      status,
      completed: status === 'done',
      priority: 'medium',
      listId: targetListId || undefined
    });
    toast.success('Card added', { description: newCardTitle.trim() });
    setNewCardTitle('');
    setAddingInStatusCol(null);
  };

  const handleDropToSection = (
    e: React.DragEvent,
    targetColumnId: string | null,
    targetOrderIndex: number
  ) => {
    e.preventDefault();
    const taskId = e.dataTransfer.getData('text/plain') || draggedTaskId;
    setDragOverKey(null);
    setDraggedTaskId(null);
    if (!taskId) return;

    reorderTaskMutation.mutate(
      {
        taskId,
        orderIndex: targetOrderIndex,
        columnId: targetColumnId,
        listId: targetListId
      },
      {
        onError: () => toast.error('Could not move task')
      }
    );
  };

  const handleDropToStatus = (e: React.DragEvent, targetStatus: TaskStatus) => {
    e.preventDefault();
    const taskId = e.dataTransfer.getData('text/plain') || draggedTaskId;
    setDragOverKey(null);
    setDraggedTaskId(null);
    if (taskId) {
      moveTaskToStatus(taskId, targetStatus);
    }
  };

  // Build Section Columns for Sections Mode (pre-split active & completed tasks in single O(N) pass)
  const sectionColumns = useMemo(() => {
    const validColumnIds = new Set(sortedSections.map((s) => s.id));
    const bucketMap = new Map<string, { activeTasks: Task[]; completedTasks: Task[] }>();
    bucketMap.set('__not_sectioned__', { activeTasks: [], completedTasks: [] });
    sortedSections.forEach((sec) => {
      bucketMap.set(sec.id, { activeTasks: [], completedTasks: [] });
    });

    for (const t of tasks) {
      const key = t.columnId && validColumnIds.has(t.columnId) ? t.columnId : '__not_sectioned__';
      const bucket = bucketMap.get(key)!;
      if (t.completed) {
        bucket.completedTasks.push(t);
      } else if (!t.wontDo && t.status !== 'wont_do') {
        bucket.activeTasks.push(t);
      }
    }

    return [
      {
        id: null as string | null,
        key: '__not_sectioned__',
        name: 'Not Sectioned',
        ...bucketMap.get('__not_sectioned__')!
      },
      ...sortedSections.map((sec) => ({
        id: sec.id as string | null,
        key: sec.id,
        name: sec.name,
        ...bucketMap.get(sec.id)!
      }))
    ];
  }, [tasks, sortedSections]);

  // Single O(N) pass for Status Mode columns
  const tasksByStatus = useMemo(() => {
    const grouped: Record<TaskStatus, Task[]> = {
      todo: [],
      in_progress: [],
      done: [],
      wont_do: [],
      archived: [],
      trashed: []
    };
    for (const t of tasks) {
      if (t.wontDo || t.status === 'wont_do') {
        grouped.wont_do.push(t);
      } else if (t.completed || t.status === 'done') {
        grouped.done.push(t);
      } else if (t.status === 'in_progress') {
        grouped.in_progress.push(t);
      } else {
        grouped.todo.push(t);
      }
    }
    return grouped;
  }, [tasks]);

  return (
    <div className="space-y-4 font-sans">
      {/* Crisp Board Mode Toolbar */}
      <div className="flex items-center justify-between gap-2">
        <div className="inline-flex items-center gap-1 p-1 rounded-xl bg-background-secondary-default border border-separator-border">
          <button
            type="button"
            onClick={() => setBoardMode('sections')}
            className={cx(
              'td-pill-slide inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg text-xs font-medium',
              boardMode === 'sections'
                ? 'bg-background-primary-default text-text-primary shadow-card'
                : 'text-text-secondary hover:text-text-primary'
            )}
          >
            <Layers className="size-3.5 text-accent-500" />
            <span>Sections</span>
          </button>

          <button
            type="button"
            onClick={() => setBoardMode('status')}
            className={cx(
              'td-pill-slide inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg text-xs font-medium',
              boardMode === 'status'
                ? 'bg-background-primary-default text-text-primary shadow-card'
                : 'text-text-secondary hover:text-text-primary'
            )}
          >
            <Columns3 className="size-3.5 text-accent-500" />
            <span>Status</span>
          </button>
        </div>

        <span className="text-[11px] font-mono tabular-nums text-text-tertiary">
          {boardMode === 'sections'
            ? `${sectionColumns.length} sections`
            : `${STATUS_COLUMNS.length} stages`}
        </span>
      </div>

      {/* ── Mode 1: TickTick Sectioned Board ── */}
      {boardMode === 'sections' && (
        <div className="flex gap-4 overflow-x-auto pb-4 items-start custom-scrollbar">
          {sectionColumns.map((col) => {
            const { activeTasks, completedTasks } = col;
            const isOver = dragOverKey === col.key;
            const isActiveCollapsed = Boolean(collapsedActiveGroups[col.key]);
            const isCompletedCollapsed = Boolean(collapsedCompletedGroups[col.key]);
            const showAllCompleted = Boolean(expandedCompletedMore[col.key]);
            const visibleCompleted = showAllCompleted
              ? completedTasks
              : completedTasks.slice(0, 5);

            return (
              <div
                key={col.key}
                onDragOver={(e) => {
                  e.preventDefault();
                  if (dragOverKey !== col.key) setDragOverKey(col.key);
                }}
                onDragLeave={() => setDragOverKey(null)}
                onDrop={(e) => handleDropToSection(e, col.id, activeTasks.length)}
                className={cx(
                  'w-76 sm:w-80 shrink-0 flex flex-col rounded-2xl p-3 border transition-colors min-h-96',
                  isOver
                    ? 'bg-accent-500/8 border-dashed border-accent-500'
                    : 'bg-background-secondary-default/70 border-separator-border'
                )}
              >
                {/* Section Header */}
                <div className="flex items-center justify-between px-1 pb-2.5">
                  <div className="flex items-center gap-2 min-w-0 flex-1">
                    {editingSectionId === col.id && col.id ? (
                      <input
                        type="text"
                        autoFocus
                        value={editingSectionName}
                        onChange={(e) => setEditingSectionName(e.target.value)}
                        onBlur={() => handleRenameSection(col.id!)}
                        onKeyDown={(e) => {
                          if (e.key === 'Enter') handleRenameSection(col.id!);
                          if (e.key === 'Escape') setEditingSectionId(null);
                        }}
                        className="w-full px-2 py-0.5 rounded-lg bg-background-primary-default border border-accent-500 text-xs font-semibold text-text-primary focus:outline-none"
                      />
                    ) : (
                      <>
                        <h3 className="text-xs font-bold text-text-primary truncate">
                          {col.name}
                        </h3>
                        <span className="text-xs font-mono tabular-nums text-text-tertiary">
                          {activeTasks.length}
                        </span>
                      </>
                    )}
                  </div>

                  <div className="relative flex items-center gap-0.5 shrink-0">
                    <button
                      type="button"
                      title={`Quick add in ${col.name}`}
                      onClick={() => getColInputRef(col.key).current?.focus()}
                      className="p-1 rounded-lg text-text-tertiary transition-colors hover:text-text-primary hover:bg-background-primary-default"
                    >
                      <Plus className="size-4" />
                    </button>

                    <button
                      type="button"
                      title="Section actions"
                      onClick={() =>
                        setOpenColumnMenuId(openColumnMenuId === col.key ? null : col.key)
                      }
                      className="p-1 rounded-lg text-text-tertiary transition-colors hover:text-text-primary hover:bg-background-primary-default"
                    >
                      <MoreHorizontal className="size-4" />
                    </button>

                    {openColumnMenuId === col.key && (
                      <div className="td-popover-enter absolute top-full right-0 mt-1 z-40 w-40 rounded-xl border border-border-button-default bg-background-primary-default/95 backdrop-blur-md shadow-sidebar p-1 text-xs space-y-0.5">
                        {col.id ? (
                          <>
                            <button
                              type="button"
                              onClick={() => {
                                setEditingSectionId(col.id);
                                setEditingSectionName(col.name);
                                setOpenColumnMenuId(null);
                              }}
                              className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-text-primary hover:bg-background-secondary-default"
                            >
                              <Pencil className="size-3.5 text-text-tertiary" />
                              <span>Rename Section</span>
                            </button>
                            <button
                              type="button"
                              onClick={() => handleDeleteSection(col.id!, col.name)}
                              className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-status-rose-text hover:bg-status-rose-background"
                            >
                              <Trash2 className="size-3.5" />
                              <span>Delete Section</span>
                            </button>
                          </>
                        ) : (
                          <button
                            type="button"
                            onClick={() => {
                              setCollapsedCompletedGroups((prev) => ({
                                ...prev,
                                [col.key]: !prev[col.key]
                              }));
                              setOpenColumnMenuId(null);
                            }}
                            className="w-full text-left px-2.5 py-1.5 rounded-lg text-text-primary hover:bg-background-secondary-default"
                          >
                            {isCompletedCollapsed ? 'Show Completed' : 'Hide Completed'}
                          </button>
                        )}
                      </div>
                    )}
                  </div>
                </div>

                {/* Inline Minimal Quick-Add Box */}
                <ColumnQuickAdd
                  columnId={col.id}
                  listId={targetListId}
                  defaultDueDate={defaultDueDate}
                  lists={lists}
                  availableTags={availableTags}
                  inputRef={getColInputRef(col.key)}
                  placeholder={`Add to ${col.name}...`}
                />

                {/* Active ("None") Group */}
                <div className="space-y-2">
                  <button
                    type="button"
                    onClick={() =>
                      setCollapsedActiveGroups((prev) => ({
                        ...prev,
                        [col.key]: !prev[col.key]
                      }))
                    }
                    className="flex items-center gap-1.5 px-1 text-[11px] font-medium text-text-tertiary hover:text-text-primary"
                  >
                    {isActiveCollapsed ? (
                      <ChevronRight className="size-3.5" />
                    ) : (
                      <ChevronDown className="size-3.5" />
                    )}
                    <span>None</span>
                    <span className="font-mono tabular-nums">{activeTasks.length}</span>
                  </button>

                  {!isActiveCollapsed && (
                    <div className="space-y-2">
                      {activeTasks.map((t) => (
                        <KanbanTaskCard
                          key={t.id}
                          task={t}
                          compactSectionCard
                          isSelected={selectedTaskId === t.id}
                          isDragged={draggedTaskId === t.id}
                          onSelectTask={onSelectTask}
                          onStartFocus={onStartFocus}
                          onDragStart={handleCardDragStart}
                          onToggleComplete={handleCardToggleComplete}
                          onTogglePin={handleCardTogglePin}
                        />
                      ))}
                      {activeTasks.length === 0 && (
                        <div className="py-6 text-center text-[11px] text-text-tertiary border border-dashed border-separator-border rounded-xl">
                          No active tasks
                        </div>
                      )}
                    </div>
                  )}
                </div>

                {/* Completed Group (max 5 + View More) */}
                {completedTasks.length > 0 && (
                  <div className="mt-3 pt-2.5 border-t border-separator-border space-y-2">
                    <button
                      type="button"
                      onClick={() =>
                        setCollapsedCompletedGroups((prev) => ({
                          ...prev,
                          [col.key]: !prev[col.key]
                        }))
                      }
                      className="flex items-center gap-1.5 px-1 text-[11px] font-medium text-text-tertiary hover:text-text-primary"
                    >
                      {isCompletedCollapsed ? (
                        <ChevronRight className="size-3.5" />
                      ) : (
                        <ChevronDown className="size-3.5" />
                      )}
                      <span>Completed</span>
                      <span className="font-mono tabular-nums">{completedTasks.length}</span>
                    </button>

                    {!isCompletedCollapsed && (
                      <div className="space-y-2">
                        {visibleCompleted.map((t) => (
                          <KanbanTaskCard
                            key={t.id}
                            task={t}
                            compactSectionCard
                            isSelected={selectedTaskId === t.id}
                            isDragged={draggedTaskId === t.id}
                            onSelectTask={onSelectTask}
                            onStartFocus={onStartFocus}
                            onDragStart={handleCardDragStart}
                            onToggleComplete={handleCardToggleComplete}
                            onTogglePin={handleCardTogglePin}
                          />
                        ))}

                        {completedTasks.length > 5 && (
                          <button
                            type="button"
                            onClick={() =>
                              setExpandedCompletedMore((prev) => ({
                                ...prev,
                                [col.key]: !prev[col.key]
                              }))
                            }
                            className="w-full py-1.5 text-left px-2 text-xs font-medium text-text-secondary hover:text-accent-500 transition-colors"
                          >
                            {showAllCompleted
                              ? 'Show Less'
                              : `View More (${completedTasks.length - 5})`}
                          </button>
                        )}
                      </div>
                    )}
                  </div>
                )}
              </div>
            );
          })}

          {/* + Add Section Control */}
          {(activeList?.id || inboxId) && (
            <div className="w-68 shrink-0">
              {isAddingSection ? (
                <form
                  onSubmit={handleCreateSection}
                  className="td-section-collapse p-3 rounded-2xl border border-accent-500/40 bg-background-primary-default shadow-card space-y-2"
                >
                  <input
                    type="text"
                    autoFocus
                    value={newSectionName}
                    onChange={(e) => setNewSectionName(e.target.value)}
                    placeholder="Section name..."
                    className="w-full px-2.5 py-1.5 rounded-xl bg-background-secondary-default border border-border-button-default text-xs text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-accent-500"
                  />
                  <div className="flex items-center justify-end gap-1.5">
                    <button
                      type="button"
                      onClick={() => {
                        setIsAddingSection(false);
                        setNewSectionName('');
                      }}
                      className="px-2.5 py-1 text-xs text-text-secondary hover:text-text-primary"
                    >
                      Cancel
                    </button>
                    <button
                      type="submit"
                      disabled={!newSectionName.trim() || createColumnMutation.isPending}
                      className="px-3 py-1 rounded-lg bg-accent-600 text-xs font-semibold text-text-white hover:bg-accent-700 disabled:opacity-40"
                    >
                      Add Section
                    </button>
                  </div>
                </form>
              ) : (
                <button
                  type="button"
                  onClick={() => setIsAddingSection(true)}
                  className="td-pressable w-full flex items-center gap-2 px-3 py-2.5 rounded-2xl border border-dashed border-border-button-default text-xs font-semibold text-accent-500 hover:bg-accent-500/8 hover:border-accent-500/40 transition-colors"
                >
                  <Plus className="size-4" />
                  <span>Add Section</span>
                </button>
              )}
            </div>
          )}
        </div>
      )}

      {/* ── Mode 2: Status Board (To Do / In Progress / Done / Won't Do) ── */}
      {boardMode === 'status' && (
        <div className="grid grid-cols-1 gap-4 items-start md:grid-cols-2 xl:grid-cols-4">
          {STATUS_COLUMNS.map((col) => {
            const columnTasks = tasksByStatus[col.id];
            const isOver = dragOverKey === `status:${col.id}`;

            return (
              <div
                key={col.id}
                onDragOver={(e) => {
                  e.preventDefault();
                  if (dragOverKey !== `status:${col.id}`) setDragOverKey(`status:${col.id}`);
                }}
                onDragLeave={() => setDragOverKey(null)}
                onDrop={(e) => handleDropToStatus(e, col.id)}
                className={cx(
                  'flex flex-col rounded-2xl p-3.5 transition-colors min-h-72 sm:p-4 md:min-h-105',
                  isOver
                    ? 'bg-accent-500/10 border-2 border-dashed border-accent-500'
                    : 'bg-background-secondary-default/75 border border-separator-border'
                )}
              >
                <div className="flex items-center justify-between px-1 py-1 mb-3">
                  <div className="flex items-center gap-2">
                    <span className={cx('rounded-full size-2.5', col.dotColor)} />
                    <h3 className="text-xs font-bold tracking-wider uppercase text-text-primary">
                      {col.title}
                    </h3>
                    <span className="px-2 py-0.5 rounded-full text-[10px] font-mono tabular-nums font-semibold bg-background-primary-default text-text-secondary border border-separator-border">
                      {columnTasks.length}
                    </span>
                  </div>

                  <button
                    type="button"
                    title={`Add card to ${col.title}`}
                    onClick={() => {
                      if (onOpenCreateTask) {
                        onOpenCreateTask(col.id);
                      } else {
                        setAddingInStatusCol(col.id);
                        setNewCardTitle('');
                      }
                    }}
                    className="p-1 rounded-lg text-text-tertiary transition-colors hover:text-text-primary hover:bg-background-primary-default"
                  >
                    <Plus className="size-4" />
                  </button>
                </div>

                {addingInStatusCol === col.id && (
                  <div className="td-popover-enter mb-3 p-2.5 rounded-2xl bg-background-primary-default border border-accent-500 shadow-card space-y-2">
                    <input
                      type="text"
                      autoFocus
                      placeholder={`Add to ${col.title}...`}
                      value={newCardTitle}
                      onChange={(e) => setNewCardTitle(e.target.value)}
                      onKeyDown={(e) => {
                        if (e.key === 'Enter') {
                          e.preventDefault();
                          handleCreateInStatusColumn(col.id);
                        }
                        if (e.key === 'Escape') setAddingInStatusCol(null);
                      }}
                      className="w-full bg-background-secondary-default border border-border-button-default rounded-xl px-2.5 py-1.5 text-xs text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-accent-500"
                    />
                    <div className="flex items-center justify-end gap-1.5">
                      <button
                        type="button"
                        onClick={() => setAddingInStatusCol(null)}
                        className="px-2 py-1 text-xs text-text-secondary hover:text-text-primary"
                      >
                        Cancel
                      </button>
                      <button
                        type="button"
                        onClick={() => handleCreateInStatusColumn(col.id)}
                        className="px-2.5 py-1 text-xs font-semibold bg-accent-600 text-text-white rounded-lg hover:bg-accent-700"
                      >
                        Add
                      </button>
                    </div>
                  </div>
                )}

                <div className="flex-1 space-y-2 overflow-y-auto">
                  {columnTasks.map((task) => (
                    <KanbanTaskCard
                      key={task.id}
                      task={task}
                      compactSectionCard={false}
                      isSelected={selectedTaskId === task.id}
                      isDragged={draggedTaskId === task.id}
                      onSelectTask={onSelectTask}
                      onStartFocus={onStartFocus}
                      onDragStart={handleCardDragStart}
                      onToggleComplete={handleCardToggleComplete}
                      onTogglePin={handleCardTogglePin}
                    />
                  ))}

                  {columnTasks.length === 0 && (
                    <div className="py-12 text-center text-xs text-text-tertiary border border-dashed border-separator-border rounded-2xl bg-background-primary-default/40">
                      Drop cards here
                    </div>
                  )}
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
};
