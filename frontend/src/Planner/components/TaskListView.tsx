import React, { useState, useMemo } from 'react';
import { motion, AnimatePresence } from 'motion/react';
import {
  Calendar,
  Clock,
  CheckSquare,
  Pin,
  Trash2,
  Play,
  ChevronDown,
  ChevronRight,
  AlertCircle,
  Sparkles,
  Ban,
  BellRing,
  Sun,
  Repeat,
  Check,
  Mail,
  RotateCcw,
  CalendarCheck2
} from 'lucide-react';
import type { Task, PriorityLevel, SmartView } from '../types';
import {
  useToggleTaskComplete,
  useDeleteTask,
  useRestoreTask,
  useEmptyTrash,
  useBatchTasks,
  useSendTaskOrbitMailReminder,
  useUpdateTask,
  useSetTaskWontDo,
  useTaskLists,
  formatDueDateLabel,
  getIsoDate
} from '../hooks/usePlanner';
import { BenchoTaskCheckbox } from '@/components/libraries/bencho/BenchoTaskCheckbox';
import { ProgressTrack } from '@/components/base/progress/progress';
import { toast } from '@/components/base/toast/toast';
import { cx } from '@/utils/cx';

interface TaskListViewProps {
  tasks: Task[];
  selectedTaskId: string | null;
  onSelectTask: (taskId: string) => void;
  onStartFocus?: (task: Task) => void;
  onOpenCreateTask?: () => void;
  isMultiSelectMode?: boolean;
  selectedBatchIds?: string[];
  onToggleBatchSelect?: (taskId: string) => void;
  activeSmartView?: SmartView | null;
  isTrashView?: boolean;
}

function formatDayGroupLabel(isoDate: string): string {
  try {
    const parts = isoDate.split('-');
    if (parts.length === 3) {
      const d = new Date(
        parseInt(parts[0], 10),
        parseInt(parts[1], 10) - 1,
        parseInt(parts[2], 10)
      );
      return d.toLocaleDateString('en-US', {
        weekday: 'short',
        month: 'short',
        day: 'numeric'
      });
    }
  } catch {
    // fallback
  }
  return isoDate;
}

export const TaskListView: React.FC<TaskListViewProps> = ({
  tasks,
  selectedTaskId,
  onSelectTask,
  onStartFocus,
  onOpenCreateTask,
  isMultiSelectMode = false,
  selectedBatchIds = [],
  onToggleBatchSelect,
  activeSmartView,
  isTrashView: isTrashViewProp
}) => {
  const { data: lists = [] } = useTaskLists();
  const toggleCompleteMutation = useToggleTaskComplete();
  const deleteTaskMutation = useDeleteTask();
  const restoreTaskMutation = useRestoreTask();
  const emptyTrashMutation = useEmptyTrash();
  const batchMutation = useBatchTasks();
  const sendReminderMutation = useSendTaskOrbitMailReminder();
  const updateTaskMutation = useUpdateTask();
  const setWontDoMutation = useSetTaskWontDo();

  const [completedCollapsed, setCompletedCollapsed] = useState(true);
  const [wontDoCollapsed, setWontDoCollapsed] = useState(true);
  const [confirmEmptyTrash, setConfirmEmptyTrash] = useState(false);

  const isTrashView = Boolean(isTrashViewProp || activeSmartView === 'trash');

  const todayStr = getIsoDate(0);
  const tomorrowStr = getIsoDate(1);
  const next5Dates = useMemo(
    () => [2, 3, 4, 5, 6].map((offset) => getIsoDate(offset)),
    []
  );

  // Separate active / completed / wontDo / trashed
  const {
    trashedTasks,
    overdueTasks,
    todayTasks,
    tomorrowTasks,
    sevenDayBuckets,
    upcomingTasks,
    unscheduledTasks,
    completedTasks,
    wontDoTasks
  } = useMemo(() => {
    const trashed: Task[] = [];
    const overdue: Task[] = [];
    const today: Task[] = [];
    const tomorrow: Task[] = [];
    const buckets: Record<string, Task[]> = {};
    next5Dates.forEach((dt) => {
      buckets[dt] = [];
    });
    const upcoming: Task[] = [];
    const unscheduled: Task[] = [];
    const completed: Task[] = [];
    const wontDo: Task[] = [];

    tasks.forEach((task) => {
      if (isTrashView || task.status === 'trashed') {
        trashed.push(task);
        return;
      }
      if (task.wontDo || task.status === 'wont_do') {
        wontDo.push(task);
        return;
      }
      if (task.completed) {
        completed.push(task);
        return;
      }
      if (!task.dueDate) {
        unscheduled.push(task);
        upcoming.push(task);
      } else if (task.dueDate < todayStr) {
        overdue.push(task);
      } else if (task.dueDate === todayStr) {
        today.push(task);
      } else if (task.dueDate === tomorrowStr) {
        tomorrow.push(task);
      } else if (buckets[task.dueDate]) {
        buckets[task.dueDate].push(task);
        upcoming.push(task);
      } else {
        upcoming.push(task);
      }
    });

    return {
      trashedTasks: trashed,
      overdueTasks: overdue,
      todayTasks: today,
      tomorrowTasks: tomorrow,
      sevenDayBuckets: buckets,
      upcomingTasks: upcoming,
      unscheduledTasks: unscheduled,
      completedTasks: completed,
      wontDoTasks: wontDo
    };
  }, [tasks, isTrashView, todayStr, tomorrowStr, next5Dates]);

  const getPriorityStyle = (priority: PriorityLevel) => {
    switch (priority) {
      case 'urgent':
      case 'high':
        return {
          leftBar: priority === 'urgent' ? 'border-l-[#E03131]' : 'border-l-[#FFB000]',
          circleRing:
            priority === 'urgent'
              ? 'border-[#E03131] hover:bg-red-500/10'
              : 'border-[#FFB000] hover:bg-amber-500/10',
          completedBg: priority === 'urgent' ? 'bg-[#E03131]' : 'bg-[#FFB000]'
        };
      case 'medium':
        return {
          leftBar: 'border-l-[#4772FA]',
          circleRing: 'border-[#4772FA] hover:bg-blue-500/10',
          completedBg: 'bg-[#4772FA]'
        };
      case 'low':
        return {
          leftBar: 'border-l-sky-400',
          circleRing: 'border-sky-400 hover:bg-sky-500/10',
          completedBg: 'bg-sky-500'
        };
      case 'none':
      default:
        return {
          leftBar: 'border-l-transparent',
          circleRing: 'border-border-checkbox-default hover:border-border-checkbox-hover',
          completedBg: 'bg-accent-600'
        };
    }
  };

  const handleToggleComplete = (task: Task, isWontDo: boolean) => {
    if (isWontDo) {
      setWontDoMutation.mutate(
        { taskId: task.id, wontDo: false },
        { onSuccess: () => toast.info(`Re-opened "${task.title}"`) }
      );
      return;
    }
    const willComplete = !task.completed;
    toggleCompleteMutation.mutate(task.id, {
      onSuccess: () => {
        if (willComplete) {
          toast.success('Task completed', {
            description: task.title,
            actions: [
              {
                label: 'Undo',
                variant: 'secondary',
                onClick: () => toggleCompleteMutation.mutate(task.id)
              }
            ]
          });
        }
      }
    });
  };

  const handleMoveToTrash = (task: Task) => {
    deleteTaskMutation.mutate(task.id, {
      onSuccess: () => {
        toast.info('Moved to Trash', {
          description: task.title,
          actions: [
            {
              label: 'Undo',
              variant: 'secondary',
              onClick: () => restoreTaskMutation.mutate(task.id)
            }
          ]
        });
      }
    });
  };

  const handleRescheduleAllOverdue = () => {
    if (overdueTasks.length === 0) return;
    batchMutation.mutate(
      {
        taskIds: overdueTasks.map((t) => t.id),
        action: 'reschedule',
        data: { dueDate: todayStr }
      },
      {
        onSuccess: () =>
          toast.success(`Rescheduled ${overdueTasks.length} overdue tasks to Today`),
        onError: () => toast.error('Failed to reschedule tasks')
      }
    );
  };

  const handleEmptyTrash = () => {
    emptyTrashMutation.mutate(undefined, {
      onSuccess: (res) => {
        setConfirmEmptyTrash(false);
        toast.success(`Permanently deleted ${res.count} tasks`);
      },
      onError: () => toast.error('Failed to empty trash')
    });
  };

  const renderTrashCard = (task: Task, index: number) => {
    const isSelected = selectedTaskId === task.id;
    return (
      <motion.div
        key={task.id}
        layout
        initial={{ opacity: 0, y: 6 }}
        animate={{ opacity: 1, y: 0 }}
        exit={{ opacity: 0, scale: 0.98 }}
        transition={{ duration: 0.16, delay: Math.min(index * 0.02, 0.14) }}
        onClick={() => onSelectTask(task.id)}
        className={cx(
          'group flex flex-col sm:flex-row sm:items-center justify-between gap-2 px-3.5 py-3 rounded-2xl border cursor-pointer transition-colors',
          isSelected
            ? 'bg-accent-500/10 border-accent-500/40'
            : 'bg-background-primary-default border-border-button-default hover:border-border-button-hover'
        )}
      >
        <div className="min-w-0 flex-1 space-y-0.5">
          <div className="text-sm font-medium text-text-primary truncate">{task.title}</div>
          <div className="flex items-center gap-2 text-[11px] text-text-tertiary">
            {task.dueDate && <span>Due {task.dueDate}</span>}
            {task.priority && task.priority !== 'none' && (
              <span className="capitalize">· {task.priority}</span>
            )}
          </div>
        </div>

        <div className="flex items-center gap-1.5 shrink-0">
          <button
            type="button"
            onClick={(e) => {
              e.stopPropagation();
              restoreTaskMutation.mutate(task.id, {
                onSuccess: () => toast.success('Task restored', { description: task.title })
              });
            }}
            className="td-pressable inline-flex items-center gap-1 px-2.5 py-1.5 rounded-xl bg-background-secondary-default border border-border-button-default text-xs font-medium text-text-primary hover:border-accent-500/50 hover:text-accent-500"
          >
            <RotateCcw className="size-3.5" />
            <span>Restore</span>
          </button>

          <button
            type="button"
            onClick={(e) => {
              e.stopPropagation();
              deleteTaskMutation.mutate(
                { taskId: task.id, permanent: true },
                {
                  onSuccess: () =>
                    toast.info('Deleted permanently', { description: task.title })
                }
              );
            }}
            className="td-pressable inline-flex items-center gap-1 px-2.5 py-1.5 rounded-xl bg-status-rose-background text-status-rose-text text-xs font-medium hover:opacity-90"
          >
            <Trash2 className="size-3.5" />
            <span>Delete Forever</span>
          </button>
        </div>
      </motion.div>
    );
  };

  const renderTaskCard = (task: Task, index: number) => {
    const isSelected = selectedTaskId === task.id;
    const isBatchChecked = selectedBatchIds.includes(task.id);
    const isWontDo = task.wontDo || task.status === 'wont_do';
    const prioStyle = getPriorityStyle(task.priority);
    const dateMeta = formatDueDateLabel(task.dueDate);
    const completedSubtasks = (task.subtasks || []).filter((s) => s.completed).length;
    const totalSubtasks = (task.subtasks || []).length;
    const subtaskPct = totalSubtasks > 0 ? Math.round((completedSubtasks / totalSubtasks) * 100) : 0;
    const taskList = lists.find((l) => l.id === task.listId);

    return (
      <motion.div
        key={task.id}
        layout
        initial={{ opacity: 0, y: 6 }}
        animate={{ opacity: 1, y: 0 }}
        exit={{ opacity: 0, scale: 0.98 }}
        transition={{ duration: 0.18, delay: Math.min(index * 0.02, 0.16) }}
        onClick={() => {
          if (isMultiSelectMode && onToggleBatchSelect) {
            onToggleBatchSelect(task.id);
          } else {
            onSelectTask(task.id);
          }
        }}
        className={cx(
          'td-card-interactive group relative flex flex-col justify-between gap-2 px-3 py-3 rounded-2xl cursor-pointer select-none border border-l-4 font-sans sm:flex-row sm:items-center sm:gap-0 sm:px-3.5',
          prioStyle.leftBar,
          isBatchChecked
            ? 'bg-accent-500/10 border-accent-500/45 shadow-sm ring-1 ring-accent-500/30'
            : isSelected
            ? 'bg-accent-500/10 border-accent-500/35 shadow-sm ring-1 ring-accent-500/30'
            : isWontDo
            ? 'bg-background-secondary-default/70 border-separator-border opacity-55 hover:opacity-85'
            : task.completed
            ? 'bg-background-primary-default/65 border-separator-border opacity-65 hover:opacity-95'
            : 'bg-background-primary-default border-border-button-default shadow-card hover:border-border-button-hover'
        )}
      >
        {/* Left: Batch Check + Bencho Checkbox + Metadata */}
        <div className="flex items-start space-x-3 min-w-0 flex-1 pr-3">
          {onToggleBatchSelect && (isMultiSelectMode || isBatchChecked) && (
            <button
              type="button"
              aria-label={`Select ${task.title}`}
              onClick={(e) => {
                e.stopPropagation();
                onToggleBatchSelect(task.id);
              }}
              className={cx(
                'mt-0.5 size-4 rounded-md border flex items-center justify-center shrink-0 transition-all',
                isBatchChecked
                  ? 'bg-accent-600 border-accent-600 text-text-white shadow-2xs'
                  : 'border-border-button-hover bg-background-secondary-default hover:border-accent-500'
              )}
            >
              {isBatchChecked && <Check className="size-3 stroke-3" />}
            </button>
          )}

          <BenchoTaskCheckbox
            checked={task.completed}
            wontDo={isWontDo}
            ringClassName={prioStyle.circleRing}
            completedBgClassName={prioStyle.completedBg}
            title={
              isWontDo
                ? "Won't Do (Click to Re-open)"
                : task.completed
                ? 'Mark incomplete'
                : 'Mark complete'
            }
            onClick={(e) => {
              e.stopPropagation();
              handleToggleComplete(task, isWontDo);
            }}
          />

          <div className="min-w-0 flex-1 space-y-1">
            <div className="flex items-center space-x-2">
              <span
                className={cx(
                  'text-body-medium tracking-tight truncate transition-colors',
                  isWontDo
                    ? 'line-through italic text-text-tertiary'
                    : task.completed
                    ? 'line-through text-text-tertiary'
                    : 'text-text-primary group-hover:text-accent-500'
                )}
              >
                {task.title}
              </span>

              {task.isPinned && (
                <Pin className="size-3 text-accent-500 fill-accent-500/30 shrink-0" />
              )}
            </div>

            {task.notes && !task.completed && !isWontDo && (
              <p className="text-caption-1-regular text-text-secondary truncate line-clamp-1">
                {task.notes}
              </p>
            )}

            <div className="flex flex-wrap items-center gap-2 text-xs pt-0.5">
              {isWontDo && (
                <span className="inline-flex items-center space-x-1 px-1.5 py-0.5 rounded text-[10px] font-bold uppercase tracking-wider bg-background-tertiary-default text-text-secondary border border-border-button-default">
                  <Ban className="size-2.5" />
                  <span>Won&apos;t Do</span>
                </span>
              )}

              {task.orbitmailNotify && (
                <span
                  title="OrbitMail Alert Enabled"
                  className="inline-flex items-center gap-1 px-1.5 py-0.5 rounded text-[10px] font-semibold bg-accent-500/12 text-accent-500"
                >
                  <Mail className="size-2.5" />
                  <span>OrbitMail</span>
                </span>
              )}

              {task.annoyingAlert && (
                <span
                  title="Persistent Annoying Alert enabled"
                  className="inline-flex items-center space-x-1 px-1.5 py-0.5 rounded text-[10px] font-bold uppercase tracking-wider bg-status-rose-background text-status-rose-text"
                >
                  <BellRing className="size-2.5" />
                  <span>Persistent</span>
                </span>
              )}

              {task.isAllDay && (
                <span className="inline-flex items-center space-x-1 px-1.5 py-0.5 rounded text-[10px] font-medium bg-status-yellow-background text-status-yellow-text">
                  <Sun className="size-2.5" />
                  <span>All-day</span>
                </span>
              )}

              {task.dueDate && (
                <span
                  className={cx(
                    'inline-flex items-center space-x-1 text-[11px] font-medium',
                    dateMeta.isOverdue
                      ? 'text-status-rose-text font-semibold'
                      : dateMeta.isToday
                      ? 'text-accent-500 font-semibold'
                      : 'text-text-secondary'
                  )}
                >
                  <Calendar className="size-3" />
                  <span>{dateMeta.label}</span>
                  {task.dueTime && (
                    <span className="flex items-center space-x-0.5 ml-1 font-mono tabular-nums">
                      <Clock className="size-2.5" />
                      <span>{task.dueTime}</span>
                    </span>
                  )}
                </span>
              )}

              {task.recurrence && task.recurrence !== 'none' && (
                <span
                  title={`Repeats: ${task.recurrence}`}
                  className="text-accent-500 inline-flex items-center"
                >
                  <Repeat className="size-3" />
                </span>
              )}

              {totalSubtasks > 0 && (
                <span className="inline-flex items-center gap-1.5 px-2 py-0.5 rounded-md text-[11px] font-mono tabular-nums text-text-secondary bg-background-secondary-default border border-separator-border">
                  <CheckSquare className="text-accent-500 size-3" />
                  <span>
                    {completedSubtasks}/{totalSubtasks}
                  </span>
                  <span className="w-10">
                    <ProgressTrack percentage={subtaskPct} size="sm" />
                  </span>
                </span>
              )}

              {(task.tags || []).map((t) => (
                <span
                  key={t}
                  className="inline-flex items-center text-[11px] text-accent-500"
                >
                  #{t}
                </span>
              ))}

              {taskList && (
                <span className="inline-flex items-center space-x-1.5 text-[11px] text-text-secondary ml-auto">
                  <span
                    className="rounded-full size-2"
                    style={{ backgroundColor: taskList.color }}
                  />
                  <span>{taskList.name}</span>
                </span>
              )}
            </div>
          </div>
        </div>

        {/* Right Action buttons */}
        <div className="flex items-center justify-end space-x-1 opacity-100 transition-opacity shrink-0 sm:opacity-0 sm:group-hover:opacity-100">
          {!task.completed && !isWontDo && (
            <button
              type="button"
              title="Remind via OrbitMail"
              onClick={(e) => {
                e.stopPropagation();
                sendReminderMutation.mutate(task.id, {
                  onSuccess: (res) =>
                    toast.success('OrbitMail reminder sent', {
                      description: `Dispatched via ${res.dispatch.provider}`
                    }),
                  onError: () => toast.error('Failed to send OrbitMail reminder')
                });
              }}
              className="p-1.5 rounded-lg text-text-tertiary transition-colors hover:text-accent-500 hover:bg-accent-500/10"
            >
              <Mail className="size-3.5" />
            </button>
          )}

          <button
            type="button"
            title={isWontDo ? 'Re-open task' : "Won't Do"}
            onClick={(e) => {
              e.stopPropagation();
              setWontDoMutation.mutate(
                { taskId: task.id, wontDo: !isWontDo },
                {
                  onSuccess: () =>
                    toast.info(isWontDo ? 'Task restored' : "Marked as Won't Do", {
                      description: task.title
                    })
                }
              );
            }}
            className={cx(
              'p-1.5 rounded-lg transition-colors',
              isWontDo
                ? 'text-text-primary bg-background-tertiary-default'
                : 'text-text-tertiary hover:text-amber-500 hover:bg-amber-500/10'
            )}
          >
            <Ban className="size-3.5" />
          </button>

          <button
            type="button"
            title="Start Focus Session"
            onClick={(e) => {
              e.stopPropagation();
              if (onStartFocus) onStartFocus(task);
            }}
            className="p-1.5 rounded-lg text-text-tertiary transition-colors hover:text-accent-500 hover:bg-accent-500/10"
          >
            <Play className="size-3.5" />
          </button>

          <button
            type="button"
            title={task.isPinned ? 'Unpin task' : 'Pin task'}
            onClick={(e) => {
              e.stopPropagation();
              updateTaskMutation.mutate(
                {
                  taskId: task.id,
                  data: { isPinned: !task.isPinned }
                },
                {
                  onSuccess: () =>
                    toast.info(task.isPinned ? 'Unpinned task' : 'Pinned to focus', {
                      description: task.title
                    })
                }
              );
            }}
            className={cx(
              'p-1.5 rounded-lg transition-colors',
              task.isPinned
                ? 'text-accent-500 bg-accent-500/10'
                : 'text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default'
            )}
          >
            <Pin className="size-3.5" />
          </button>

          <button
            type="button"
            title="Move to Trash"
            onClick={(e) => {
              e.stopPropagation();
              handleMoveToTrash(task);
            }}
            className="p-1.5 rounded-lg text-text-tertiary transition-colors hover:text-status-rose-text hover:bg-status-rose-background"
          >
            <Trash2 className="size-3.5" />
          </button>
        </div>
      </motion.div>
    );
  };

  const renderSection = (
    title: string,
    taskList: Task[],
    headerIcon?: React.ReactNode,
    badgeColor = 'bg-background-secondary-default text-text-secondary border border-separator-border',
    rightAction?: React.ReactNode
  ) => {
    if (taskList.length === 0) return null;

    return (
      <div className="space-y-2.5">
        <div className="flex items-center justify-between px-1 gap-2">
          <div className="flex items-center space-x-2 text-xs font-bold uppercase tracking-wider text-text-secondary">
            {headerIcon}
            <span>{title}</span>
            <span
              className={cx(
                'px-2 py-0.5 rounded-full text-[10px] font-mono tabular-nums font-semibold',
                badgeColor
              )}
            >
              {taskList.length}
            </span>
          </div>
          {rightAction}
        </div>

        <div className="space-y-2">
          <AnimatePresence initial={false}>
            {taskList.map((task, idx) => renderTaskCard(task, idx))}
          </AnimatePresence>
        </div>
      </div>
    );
  };

  // ── Trash View Rendering ──────────────────────────────────────────
  if (isTrashView) {
    return (
      <div className="space-y-4">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 p-4 rounded-2xl border border-separator-border bg-background-secondary-default/70">
          <div className="flex items-center gap-2.5">
            <div className="size-9 rounded-xl bg-status-rose-background text-status-rose-text flex items-center justify-center">
              <Trash2 className="size-4" />
            </div>
            <div>
              <div className="text-sm font-semibold text-text-primary flex items-center gap-2">
                <span>Trash</span>
                <span className="px-2 py-0.5 rounded-full text-[11px] font-mono tabular-nums bg-background-primary-default border border-separator-border text-text-secondary">
                  {trashedTasks.length}
                </span>
              </div>
              <p className="text-xs text-text-secondary">
                Restore tasks or permanently delete them.
              </p>
            </div>
          </div>

          {trashedTasks.length > 0 && (
            <div className="flex items-center gap-2">
              {confirmEmptyTrash ? (
                <div className="flex items-center gap-1.5">
                  <span className="text-xs text-status-rose-text font-medium">
                    Delete all {trashedTasks.length}?
                  </span>
                  <button
                    type="button"
                    disabled={emptyTrashMutation.isPending}
                    onClick={handleEmptyTrash}
                    className="px-3 py-1.5 rounded-xl bg-rose-600 text-white text-xs font-semibold hover:bg-rose-700"
                  >
                    Confirm
                  </button>
                  <button
                    type="button"
                    onClick={() => setConfirmEmptyTrash(false)}
                    className="px-2.5 py-1.5 rounded-xl border border-border-button-default text-xs text-text-secondary hover:text-text-primary"
                  >
                    Cancel
                  </button>
                </div>
              ) : (
                <button
                  type="button"
                  onClick={() => setConfirmEmptyTrash(true)}
                  className="td-pressable inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl bg-status-rose-background text-status-rose-text text-xs font-semibold hover:opacity-90"
                >
                  <Trash2 className="size-3.5" />
                  <span>Empty Trash</span>
                </button>
              )}
            </div>
          )}
        </div>

        {trashedTasks.length === 0 ? (
          <div className="text-center py-16 px-6 rounded-3xl border border-separator-border bg-background-secondary-default/40 space-y-2">
            <Trash2 className="size-8 text-text-tertiary mx-auto" />
            <div className="text-sm font-semibold text-text-primary">Trash is Empty</div>
            <p className="text-xs text-text-secondary">Deleted tasks will appear here.</p>
          </div>
        ) : (
          <div className="space-y-2">
            <AnimatePresence initial={false}>
              {trashedTasks.map((t, i) => renderTrashCard(t, i))}
            </AnimatePresence>
          </div>
        )}
      </div>
    );
  }

  const totalActive =
    overdueTasks.length + todayTasks.length + tomorrowTasks.length + upcomingTasks.length;

  const overdueRescheduleAction = (
    <button
      type="button"
      disabled={batchMutation.isPending}
      onClick={handleRescheduleAllOverdue}
      className="td-pressable inline-flex items-center gap-1.5 px-2.5 py-1 rounded-xl border border-border-button-default bg-background-primary-default text-[11px] font-semibold text-accent-500 hover:border-accent-500/40"
    >
      <CalendarCheck2 className="size-3.5" />
      <span>Reschedule All to Today</span>
    </button>
  );

  return (
    <div className="space-y-6">
      {totalActive === 0 && completedTasks.length === 0 && wontDoTasks.length === 0 && (
        <div className="text-center py-16 px-6 rounded-3xl border border-separator-border bg-background-secondary-default/40 space-y-4">
          <div className="rounded-3xl bg-accent-500/10 border border-accent-500/20 mx-auto flex items-center justify-center text-accent-500 size-14">
            <Sparkles className="size-7" />
          </div>
          <div className="space-y-1">
            <div className="text-base font-bold text-text-primary">All Clear in this View</div>
            <p className="text-xs text-text-secondary max-w-sm mx-auto">
              You are completely caught up. Add a task above or launch the quick-capture sheet.
            </p>
          </div>
          {onOpenCreateTask && (
            <button
              type="button"
              onClick={onOpenCreateTask}
              className="td-pressable inline-flex items-center space-x-1.5 px-4 py-2 rounded-full bg-accent-600 text-text-white text-xs font-semibold shadow-xs hover:bg-accent-700"
            >
              <Sparkles className="size-3.5" />
              <span>Create New Task</span>
            </button>
          )}
        </div>
      )}

      {renderSection(
        'Overdue',
        overdueTasks,
        <AlertCircle className="text-rose-500 size-3.5" />,
        'bg-status-rose-background text-status-rose-text',
        overdueRescheduleAction
      )}

      {renderSection(
        'Today',
        todayTasks,
        <Calendar className="text-accent-500 size-3.5" />,
        'bg-status-purple-background text-status-purple-text'
      )}

      {renderSection(
        'Tomorrow',
        tomorrowTasks,
        <Clock className="text-cyan-500 size-3.5" />
      )}

      {/* Chronological Day Buckets when in Next 7 Days view */}
      {activeSmartView === '7days' ? (
        <>
          {next5Dates.map((iso) =>
            renderSection(
              formatDayGroupLabel(iso),
              sevenDayBuckets[iso] || [],
              <Calendar className="text-text-tertiary size-3.5" />
            )
          )}
          {renderSection(
            'Unscheduled',
            unscheduledTasks,
            <Clock className="text-text-tertiary size-3.5" />
          )}
        </>
      ) : (
        renderSection(
          'Upcoming',
          upcomingTasks,
          <Clock className="text-text-tertiary size-3.5" />
        )
      )}

      {completedTasks.length > 0 && (
        <div className="pt-4 border-t border-separator-border space-y-3">
          <button
            type="button"
            onClick={() => setCompletedCollapsed(!completedCollapsed)}
            className="flex items-center space-x-2 text-xs font-bold uppercase tracking-wider text-text-secondary transition-colors hover:text-text-primary"
          >
            {completedCollapsed ? (
              <ChevronRight className="size-4" />
            ) : (
              <ChevronDown className="size-4" />
            )}
            <span>Completed</span>
            <span className="px-2 py-0.5 rounded-full text-[10px] font-mono tabular-nums bg-background-secondary-default text-text-secondary">
              {completedTasks.length}
            </span>
          </button>

          {!completedCollapsed && (
            <div className="space-y-2">{completedTasks.map((t, i) => renderTaskCard(t, i))}</div>
          )}
        </div>
      )}

      {wontDoTasks.length > 0 && (
        <div className="pt-4 border-t border-separator-border space-y-3">
          <button
            type="button"
            onClick={() => setWontDoCollapsed(!wontDoCollapsed)}
            className="flex items-center space-x-2 text-xs font-bold uppercase tracking-wider text-text-secondary transition-colors hover:text-text-primary"
          >
            {wontDoCollapsed ? (
              <ChevronRight className="size-4" />
            ) : (
              <ChevronDown className="size-4" />
            )}
            <Ban className="text-text-tertiary size-3.5" />
            <span>Won&apos;t Do</span>
            <span className="px-2 py-0.5 rounded-full text-[10px] font-mono tabular-nums bg-background-secondary-default text-text-secondary">
              {wontDoTasks.length}
            </span>
          </button>

          {!wontDoCollapsed && (
            <div className="space-y-2">{wontDoTasks.map((t, i) => renderTaskCard(t, i))}</div>
          )}
        </div>
      )}
    </div>
  );
};
