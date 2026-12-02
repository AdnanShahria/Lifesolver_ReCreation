import React, { useState } from 'react';
import {
  Plus,
  Calendar,
  CheckSquare,
  Tag,
  Wallet,
  Play,
  BellRing,
  Sun
} from 'lucide-react';
import type { Task, TaskStatus, PriorityLevel } from '../types';
import {
  useUpdateTask,
  useCreateTask,
  useToggleTaskComplete,
  formatDueDateLabel
} from '../hooks/usePlanner';
import { BenchoTaskCheckbox } from '@/components/libraries/bencho/BenchoTaskCheckbox';
import { ProgressTrack } from '@/components/base/progress/progress';
import { toast } from '@/components/base/toast/toast';
import { cx } from '@/utils/cx';

interface TaskKanbanViewProps {
  tasks: Task[];
  selectedTaskId: string | null;
  onSelectTask: (taskId: string) => void;
  onStartFocus?: (task: Task) => void;
  onOpenCreateTask?: (defaultStatus?: TaskStatus) => void;
}

interface ColumnConfig {
  id: TaskStatus;
  title: string;
  dotColor: string;
}

const COLUMNS: ColumnConfig[] = [
  { id: 'todo', title: 'To Do', dotColor: 'bg-slate-400' },
  { id: 'in_progress', title: 'In Progress', dotColor: 'bg-sky-500' },
  { id: 'done', title: 'Done', dotColor: 'bg-emerald-500' },
  { id: 'wont_do', title: "Won't Do", dotColor: 'bg-slate-500' }
];

export const TaskKanbanView: React.FC<TaskKanbanViewProps> = ({
  tasks,
  selectedTaskId,
  onSelectTask,
  onStartFocus,
  onOpenCreateTask
}) => {
  const updateTaskMutation = useUpdateTask();
  const createTaskMutation = useCreateTask();
  const toggleCompleteMutation = useToggleTaskComplete();

  const [addingInColumn, setAddingInColumn] = useState<TaskStatus | null>(null);
  const [newCardTitle, setNewCardTitle] = useState('');

  const [draggedTaskId, setDraggedTaskId] = useState<string | null>(null);
  const [dragOverColumn, setDragOverColumn] = useState<TaskStatus | null>(null);

  const getPriorityStyle = (priority: PriorityLevel) => {
    switch (priority) {
      case 'urgent':
        return {
          border: 'border-l-red-500',
          badge: 'bg-status-rose-background text-status-rose-text',
          completedBg: 'bg-red-500',
          ring: 'border-red-500 hover:bg-red-500/10'
        };
      case 'high':
        return {
          border: 'border-l-amber-500',
          badge: 'bg-status-orange-background text-status-orange-text',
          completedBg: 'bg-amber-500',
          ring: 'border-amber-500 hover:bg-amber-500/10'
        };
      case 'medium':
        return {
          border: 'border-l-violet-500',
          badge: 'bg-status-purple-background text-status-purple-text',
          completedBg: 'bg-violet-500',
          ring: 'border-violet-500 hover:bg-violet-500/10'
        };
      case 'none':
        return {
          border: 'border-l-neutral-300 dark:border-l-zinc-700',
          badge: 'bg-background-tertiary-default text-text-secondary',
          completedBg: 'bg-[#4772FA]',
          ring: 'border-neutral-300 dark:border-zinc-600'
        };
      case 'low':
      default:
        return {
          border: 'border-l-blue-400',
          badge: 'bg-status-blue-background text-status-blue-text',
          completedBg: 'bg-blue-500',
          ring: 'border-blue-400 hover:bg-blue-500/10'
        };
    }
  };

  const handleCreateInColumn = async (status: TaskStatus) => {
    if (!newCardTitle.trim()) {
      setAddingInColumn(null);
      return;
    }

    await createTaskMutation.mutateAsync({
      title: newCardTitle.trim(),
      status,
      completed: status === 'done',
      priority: 'medium'
    });

    toast.success('Card added', { description: newCardTitle.trim() });
    setNewCardTitle('');
    setAddingInColumn(null);
  };

  const handleDragStart = (e: React.DragEvent, taskId: string) => {
    e.dataTransfer.setData('text/plain', taskId);
    setDraggedTaskId(taskId);
  };

  const handleDragOver = (e: React.DragEvent, colId: TaskStatus) => {
    e.preventDefault();
    if (dragOverColumn !== colId) {
      setDragOverColumn(colId);
    }
  };

  const moveTaskToStatus = (taskId: string, targetStatus: TaskStatus) => {
    const colLabel = COLUMNS.find((c) => c.id === targetStatus)?.title || targetStatus;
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
  };

  const handleDrop = (e: React.DragEvent, targetStatus: TaskStatus) => {
    e.preventDefault();
    const taskId = e.dataTransfer.getData('text/plain') || draggedTaskId;
    setDragOverColumn(null);
    setDraggedTaskId(null);

    if (taskId) {
      moveTaskToStatus(taskId, targetStatus);
    }
  };

  return (
    <div className="grid grid-cols-1 gap-5 items-start font-sans md:grid-cols-2 xl:grid-cols-4">
      {COLUMNS.map((col) => {
        const columnTasks = tasks.filter((t) => {
          const isWontDo = t.wontDo || t.status === 'wont_do';
          if (col.id === 'wont_do') return isWontDo;
          if (isWontDo) return false;
          if (col.id === 'done') return t.completed || t.status === 'done';
          if (col.id === 'in_progress') return !t.completed && t.status === 'in_progress';
          return !t.completed && (t.status === 'todo' || !t.status);
        });

        const isOver = dragOverColumn === col.id;

        return (
          <div
            key={col.id}
            onDragOver={(e) => handleDragOver(e, col.id)}
            onDragLeave={() => setDragOverColumn(null)}
            onDrop={(e) => handleDrop(e, col.id)}
            className={cx(
              'flex flex-col rounded-3xl p-3.5 transition-all min-h-72 sm:p-4 md:min-h-105 xl:min-h-137.5',
              isOver
                ? 'bg-accent-500/10 border-2 border-dashed border-accent-500 shadow-lg scale-101'
                : 'bg-background-secondary-default/80 border border-border-button-default backdrop-blur-md'
            )}
          >
            {/* Column Header */}
            <div className="flex items-center justify-between px-2 py-1.5 mb-3">
              <div className="flex items-center space-x-2">
                <span className={`rounded-full size-2.5 ${col.dotColor} ring-1 ring-black/8`} />
                <h3 className="text-xs font-bold tracking-wider uppercase text-text-primary">
                  {col.title}
                </h3>
                <span className="px-2 py-0.5 rounded-full text-[10px] font-mono font-semibold bg-background-primary-default text-text-secondary shadow-xs border border-separator-border">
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
                    setAddingInColumn(col.id);
                    setNewCardTitle('');
                  }
                }}
                className="p-1 rounded-lg text-text-tertiary transition-colors hover:text-text-primary hover:bg-background-primary-default"
              >
                <Plus className="size-4" />
              </button>
            </div>

            {addingInColumn === col.id && (
              <div className="td-popover-enter mb-3 p-3 rounded-2xl bg-background-primary-default border border-accent-400 shadow-md space-y-2">
                <textarea
                  autoFocus
                  rows={2}
                  placeholder={`What needs to be done in ${col.title}?`}
                  value={newCardTitle}
                  onChange={(e) => setNewCardTitle(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter' && !e.shiftKey) {
                      e.preventDefault();
                      handleCreateInColumn(col.id);
                    }
                  }}
                  className="w-full bg-background-secondary-default border border-border-button-default rounded-xl p-2.5 text-xs text-text-primary resize-none placeholder:text-text-placeholder focus:outline-none focus:border-accent-500"
                />
                <div className="flex items-center justify-end space-x-2">
                  <button
                    type="button"
                    onClick={() => setAddingInColumn(null)}
                    className="px-2.5 py-1 text-xs text-text-secondary hover:text-text-primary"
                  >
                    Cancel
                  </button>
                  <button
                    type="button"
                    onClick={() => handleCreateInColumn(col.id)}
                    className="px-3 py-1 text-xs font-semibold bg-accent-600 text-text-white rounded-lg shadow-sm hover:bg-accent-700"
                  >
                    Add Card
                  </button>
                </div>
              </div>
            )}

            {/* Task Cards */}
            <div className="flex-1 space-y-2.5 overflow-y-auto">
              {columnTasks.map((task) => {
                const isSelected = selectedTaskId === task.id;
                const isWontDo = task.wontDo || task.status === 'wont_do';
                const prioStyle = getPriorityStyle(task.priority);
                const dateMeta = formatDueDateLabel(task.dueDate);
                const completedSubtasks = (task.subtasks || []).filter((s) => s.completed).length;
                const totalSubtasks = (task.subtasks || []).length;
                const subtaskPct =
                  totalSubtasks > 0 ? Math.round((completedSubtasks / totalSubtasks) * 100) : 0;

                return (
                  <div
                    key={task.id}
                    draggable
                    onDragStart={(e) => handleDragStart(e, task.id)}
                    onClick={() => onSelectTask(task.id)}
                    className={cx(
                      'td-card-interactive group relative p-3.5 rounded-2xl border-l-4 cursor-grab select-none active:cursor-grabbing',
                      prioStyle.border,
                      draggedTaskId === task.id && 'opacity-50 scale-98',
                      isSelected
                        ? 'bg-accent-500/10 border border-l-4 border-accent-500/40 shadow-md ring-1 ring-accent-500/30'
                        : isWontDo
                        ? 'bg-background-primary-default/55 border border-l-4 border-separator-border opacity-60 hover:opacity-90'
                        : task.completed
                        ? 'bg-background-primary-default/70 border border-l-4 border-separator-border opacity-75 hover:opacity-100'
                        : 'bg-background-primary-default border border-l-4 border-border-button-default shadow-card hover:shadow-md hover:border-border-button-hover'
                    )}
                  >
                    <div className="flex items-start space-x-2.5">
                      <BenchoTaskCheckbox
                        checked={task.completed}
                        wontDo={isWontDo}
                        ringClassName={prioStyle.ring}
                        completedBgClassName={prioStyle.completedBg}
                        onClick={(e) => {
                          e.stopPropagation();
                          if (isWontDo) {
                            moveTaskToStatus(task.id, 'todo');
                          } else {
                            toggleCompleteMutation.mutate(task.id);
                          }
                        }}
                      />

                      <div className="flex-1 min-w-0">
                        <h4
                          className={cx(
                            'text-xs font-semibold line-clamp-2',
                            isWontDo
                              ? 'line-through italic text-text-tertiary'
                              : task.completed
                              ? 'line-through text-text-tertiary'
                              : 'text-text-primary'
                          )}
                        >
                          {task.title}
                        </h4>
                      </div>
                    </div>

                    {totalSubtasks > 0 && (
                      <div className="mt-2.5 space-y-1">
                        <div className="flex items-center justify-between text-[10px] text-text-secondary font-mono">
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

                    {/* Metadata chips */}
                    <div className="flex flex-wrap items-center gap-1.5 mt-2.5 pt-2 border-t border-separator-border text-[10px]">
                      {isWontDo && (
                        <span className="px-1.5 py-0.5 rounded font-bold uppercase bg-background-tertiary-default text-text-secondary">
                          Won&apos;t Do
                        </span>
                      )}

                      {task.annoyingAlert && (
                        <span
                          title="Persistent Annoying Alert"
                          className="inline-flex items-center space-x-1 px-1.5 py-0.5 rounded bg-status-rose-background text-status-rose-text animate-pulse"
                        >
                          <BellRing className="size-2.5" />
                        </span>
                      )}

                      {task.isAllDay && (
                        <span className="inline-flex items-center space-x-1 px-1.5 py-0.5 rounded bg-status-yellow-background text-status-yellow-text">
                          <Sun className="size-2.5" />
                          <span>All-day</span>
                        </span>
                      )}

                      {task.priority && task.priority !== 'none' && (
                        <span className={`px-1.5 py-0.5 rounded font-bold uppercase ${prioStyle.badge}`}>
                          {task.priority}
                        </span>
                      )}

                      {task.dueDate && (
                        <span
                          className={cx(
                            'inline-flex items-center space-x-1 px-1.5 py-0.5 rounded',
                            dateMeta.isOverdue
                              ? 'bg-status-rose-background text-status-rose-text font-semibold'
                              : 'bg-background-secondary-default text-text-secondary'
                          )}
                        >
                          <Calendar className="size-2.5" />
                          <span>{dateMeta.label}</span>
                        </span>
                      )}

                      {task.expectedCost !== undefined && task.expectedCost > 0 && (
                        <span className="inline-flex items-center space-x-1 px-1.5 py-0.5 rounded bg-status-lime-background text-status-lime-text">
                          <Wallet className="size-2.5" />
                          <span>${task.expectedCost}</span>
                        </span>
                      )}

                      {(task.tags || []).slice(0, 2).map((tg) => (
                        <span
                          key={tg}
                          className="inline-flex items-center space-x-0.5 px-1.5 py-0.5 rounded-full text-text-secondary bg-background-secondary-default"
                        >
                          <Tag className="text-cyan-500 size-2" />
                          <span>#{tg}</span>
                        </span>
                      ))}
                    </div>

                    {/* Status quick mover bar */}
                    <div className="flex items-center justify-between mt-2 pt-1 text-[10px] text-text-tertiary">
                      <div className="flex items-center space-x-1 flex-wrap gap-y-1">
                        {col.id !== 'todo' && (
                          <button
                            type="button"
                            onClick={(e) => {
                              e.stopPropagation();
                              moveTaskToStatus(task.id, 'todo');
                            }}
                            className="px-1.5 py-0.5 rounded-md font-medium hover:bg-background-secondary-default hover:text-text-primary"
                          >
                            To Do
                          </button>
                        )}
                        {col.id !== 'in_progress' && (
                          <button
                            type="button"
                            onClick={(e) => {
                              e.stopPropagation();
                              moveTaskToStatus(task.id, 'in_progress');
                            }}
                            className="px-1.5 py-0.5 rounded-md font-medium hover:bg-sky-500/15 hover:text-sky-500"
                          >
                            In Progress
                          </button>
                        )}
                        {col.id !== 'done' && (
                          <button
                            type="button"
                            onClick={(e) => {
                              e.stopPropagation();
                              moveTaskToStatus(task.id, 'done');
                            }}
                            className="px-1.5 py-0.5 rounded-md font-medium hover:bg-emerald-500/15 hover:text-emerald-500"
                          >
                            Done
                          </button>
                        )}
                        {col.id !== 'wont_do' && (
                          <button
                            type="button"
                            onClick={(e) => {
                              e.stopPropagation();
                              moveTaskToStatus(task.id, 'wont_do');
                            }}
                            className="px-1.5 py-0.5 rounded-md font-medium hover:bg-background-secondary-default hover:text-text-primary"
                          >
                            Won&apos;t Do
                          </button>
                        )}
                      </div>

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
                );
              })}

              {columnTasks.length === 0 && (
                <div className="py-12 text-center text-xs text-text-tertiary border border-dashed border-border-button-default rounded-2xl bg-background-primary-default/40">
                  Drop cards here
                </div>
              )}
            </div>
          </div>
        );
      })}
    </div>
  );
};
