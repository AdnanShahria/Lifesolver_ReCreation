import React, { useState } from 'react';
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
  Check
} from 'lucide-react';
import type { Task, PriorityLevel } from '../types';
import {
  useToggleTaskComplete,
  useDeleteTask,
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
}

export const TaskListView: React.FC<TaskListViewProps> = ({
  tasks,
  selectedTaskId,
  onSelectTask,
  onStartFocus,
  onOpenCreateTask,
  isMultiSelectMode = false,
  selectedBatchIds = [],
  onToggleBatchSelect
}) => {
  const { data: lists = [] } = useTaskLists();
  const toggleCompleteMutation = useToggleTaskComplete();
  const deleteTaskMutation = useDeleteTask();
  const updateTaskMutation = useUpdateTask();
  const setWontDoMutation = useSetTaskWontDo();

  const [completedCollapsed, setCompletedCollapsed] = useState(true);
  const [wontDoCollapsed, setWontDoCollapsed] = useState(true);

  const todayStr = getIsoDate(0);
  const tomorrowStr = getIsoDate(1);

  const overdueTasks: Task[] = [];
  const todayTasks: Task[] = [];
  const tomorrowTasks: Task[] = [];
  const upcomingTasks: Task[] = [];
  const completedTasks: Task[] = [];
  const wontDoTasks: Task[] = [];

  tasks.forEach((task) => {
    if (task.wontDo || task.status === 'wont_do') {
      wontDoTasks.push(task);
      return;
    }

    if (task.completed) {
      completedTasks.push(task);
      return;
    }

    if (!task.dueDate) {
      upcomingTasks.push(task);
    } else if (task.dueDate < todayStr) {
      overdueTasks.push(task);
    } else if (task.dueDate === todayStr) {
      todayTasks.push(task);
    } else if (task.dueDate === tomorrowStr) {
      tomorrowTasks.push(task);
    } else {
      upcomingTasks.push(task);
    }
  });

  const getPriorityStyle = (priority: PriorityLevel) => {
    switch (priority) {
      case 'urgent':
      case 'high':
        return {
          leftBar: 'border-l-[#E03131]',
          circleRing: 'border-[#E03131] hover:bg-red-500/10',
          completedBg: 'bg-[#E03131]'
        };
      case 'medium':
        return {
          leftBar: 'border-l-[#FFB000]',
          circleRing: 'border-[#FFB000] hover:bg-amber-500/10',
          completedBg: 'bg-[#FFB000]'
        };
      case 'low':
        return {
          leftBar: 'border-l-[#4772FA]',
          circleRing: 'border-[#4772FA] hover:bg-blue-500/10',
          completedBg: 'bg-[#4772FA]'
        };
      case 'none':
      default:
        return {
          leftBar: 'border-l-transparent',
          circleRing: 'border-neutral-300 dark:border-zinc-600 hover:border-neutral-400',
          completedBg: 'bg-[#4772FA]'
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
            ? 'bg-blue-50/80 border-[#4772FA]/35 shadow-sm ring-1 ring-[#4772FA]/30 dark:bg-blue-950/30'
            : isWontDo
            ? 'bg-background-secondary-default/70 border-separator-border opacity-55 hover:opacity-85'
            : task.completed
            ? 'bg-background-primary-default/65 border-separator-border opacity-65 hover:opacity-95'
            : 'bg-background-primary-default border-border-button-default shadow-card hover:shadow-md hover:border-border-button-hover'
        )}
      >
        {/* Left: Batch Check (when active or hovered) + Bencho Checkbox + Metadata */}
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

          {/* Details */}
          <div className="min-w-0 flex-1 space-y-1">
            <div className="flex items-center space-x-2">
              <span
                className={cx(
                  'text-body-medium tracking-tight truncate transition-colors',
                  isWontDo
                    ? 'line-through italic text-text-tertiary'
                    : task.completed
                    ? 'line-through text-text-tertiary'
                    : 'text-text-primary group-hover:text-accent-600 dark:group-hover:text-accent-400'
                )}
              >
                {task.title}
              </span>

              {task.isPinned && (
                <Pin className="w-3 h-3 text-[#4772FA] fill-[#4772FA]/30 shrink-0" />
              )}
            </div>

            {task.notes && !task.completed && !isWontDo && (
              <p className="text-caption-1-regular text-text-secondary truncate line-clamp-1">
                {task.notes}
              </p>
            )}

            {/* Badges / Chips Row */}
            <div className="flex flex-wrap items-center gap-2 text-xs pt-0.5">
              {isWontDo && (
                <span className="inline-flex items-center space-x-1 px-1.5 py-0.5 rounded text-[10px] font-bold uppercase tracking-wider bg-background-tertiary-default text-text-secondary border border-border-button-default">
                  <Ban className="size-2.5" />
                  <span>Won&apos;t Do</span>
                </span>
              )}

              {task.annoyingAlert && (
                <span
                  title="Persistent Annoying Alert enabled"
                  className="inline-flex items-center space-x-1 px-1.5 py-0.5 rounded text-[10px] font-bold uppercase tracking-wider bg-status-rose-background text-status-rose-text animate-pulse"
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
                      ? 'text-rose-500 font-semibold'
                      : dateMeta.isToday
                      ? 'text-[#4772FA] font-semibold'
                      : 'text-text-secondary'
                  )}
                >
                  <Calendar className="size-3" />
                  <span>{dateMeta.label}</span>
                  {task.dueTime && (
                    <span className="flex items-center space-x-0.5 ml-1">
                      <Clock className="size-2.5" />
                      <span>{task.dueTime}</span>
                    </span>
                  )}
                </span>
              )}

              {task.recurrence && task.recurrence !== 'none' && (
                <span
                  title={`Repeats: ${task.recurrence}`}
                  className="text-[#4772FA] inline-flex items-center"
                >
                  <Repeat className="size-3" />
                </span>
              )}

              {totalSubtasks > 0 && (
                <span className="inline-flex items-center gap-1.5 px-2 py-0.5 rounded-md text-[11px] font-mono text-text-secondary bg-background-secondary-default border border-separator-border">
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
                  className="inline-flex items-center text-[11px] text-[#4772FA] hover:underline"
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

        {/* Right Action buttons (always visible on mobile/tablet touch, hover-reveal on laptop+) */}
        <div className="flex items-center justify-end space-x-1 opacity-100 transition-opacity shrink-0 sm:opacity-0 sm:group-hover:opacity-100">
          <button
            type="button"
            title={isWontDo ? 'Re-open task' : "Won't Do (Abandon)"}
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
                : 'text-text-tertiary hover:text-amber-600 hover:bg-amber-500/10'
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
            className="p-1.5 rounded-lg text-text-tertiary transition-colors hover:text-accent-600 hover:bg-accent-500/10"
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
                ? 'text-[#4772FA] bg-blue-500/10'
                : 'text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default'
            )}
          >
            <Pin className="size-3.5" />
          </button>

          <button
            type="button"
            title="Delete task"
            onClick={(e) => {
              e.stopPropagation();
              deleteTaskMutation.mutate(task.id, {
                onSuccess: () => toast.info('Task deleted', { description: task.title })
              });
            }}
            className="p-1.5 rounded-lg text-text-tertiary transition-colors hover:text-rose-500 hover:bg-rose-500/10"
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
    badgeColor = 'bg-background-secondary-default text-text-secondary border border-separator-border'
  ) => {
    if (taskList.length === 0) return null;

    return (
      <div className="space-y-2.5">
        <div className="flex items-center justify-between px-1">
          <div className="flex items-center space-x-2 text-xs font-bold uppercase tracking-wider text-text-secondary">
            {headerIcon}
            <span>{title}</span>
          </div>
          <span className={`px-2 py-0.5 rounded-full text-[10px] font-mono font-semibold ${badgeColor}`}>
            {taskList.length}
          </span>
        </div>

        <div className="space-y-2">
          <AnimatePresence initial={false}>
            {taskList.map((task, idx) => renderTaskCard(task, idx))}
          </AnimatePresence>
        </div>
      </div>
    );
  };

  const totalActive =
    overdueTasks.length + todayTasks.length + tomorrowTasks.length + upcomingTasks.length;

  return (
    <div className="space-y-6">
      {totalActive === 0 && completedTasks.length === 0 && (
        <div className="text-center py-20 px-6 apple-card-glass rounded-3xl space-y-4">
          <div className="rounded-3xl bg-violet-500/10 border border-violet-500/20 mx-auto flex items-center justify-center text-violet-600 shadow-sm ring-4 ring-violet-500/5 size-16">
            <Sparkles className="size-8" />
          </div>
          <div className="space-y-1">
            <div className="text-base font-bold text-text-primary">All Clear in this View</div>
            <p className="text-xs text-text-secondary max-w-sm mx-auto">
              You are completely caught up! Add a new task above or launch the fast-creation modal.
            </p>
          </div>
          {onOpenCreateTask && (
            <button
              type="button"
              onClick={onOpenCreateTask}
              className="inline-flex items-center space-x-1.5 px-5 py-2.5 rounded-full bg-violet-600 text-text-white text-xs font-semibold shadow-[0_4px_14px_rgba(124,58,237,0.35),inset_0_1px_1px_rgba(255,255,255,0.35)] transition-all hover:bg-violet-700 active:scale-95"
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
        'bg-status-rose-background text-status-rose-text'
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

      {renderSection(
        'Upcoming',
        upcomingTasks,
        <Clock className="text-text-tertiary size-3.5" />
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
            <span className="px-2 py-0.5 rounded-full text-[10px] font-mono bg-background-secondary-default text-text-secondary">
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
            <span className="px-2 py-0.5 rounded-full text-[10px] font-mono bg-background-secondary-default text-text-secondary">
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
