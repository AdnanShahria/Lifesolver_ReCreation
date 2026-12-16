import React, { useState } from 'react';
import { motion } from 'motion/react';
import {
  AlertTriangle,
  Calendar,
  Users,
  Archive,
  Plus,
  Clock,
  CheckSquare,
  Tag,
  ArrowRight,
  Play,
  SlidersHorizontal
} from 'lucide-react';
import type { Task, PriorityLevel } from '../types';
import {
  useToggleTaskComplete,
  useCreateTask,
  useUpdateTask,
  formatDueDateLabel,
  getIsoDate
} from '../hooks/usePlanner';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { BenchoTaskCheckbox } from '@/components/libraries/bencho/BenchoTaskCheckbox';
import { toast } from '@/components/base/toast/toast';
import { cx } from '@/utils/cx';

interface EisenhowerMatrixViewProps {
  tasks: Task[];
  selectedTaskId: string | null;
  onSelectTask: (taskId: string) => void;
  onStartFocus?: (task: Task) => void;
  onOpenCreateTask?: (defaultPriority?: PriorityLevel) => void;
}

interface QuadrantConfig {
  id: 'q1' | 'q2' | 'q3' | 'q4';
  title: string;
  subtitle: string;
  actionLabel: string;
  priority: PriorityLevel;
  icon: React.ElementType;
  borderColor: string;
  spotlight: string;
  badgeColor: string;
  iconBg: string;
  ringColor: string;
}

const QUADRANTS: QuadrantConfig[] = [
  {
    id: 'q1',
    title: 'Urgent & Important',
    subtitle: 'Crises, deadlines, pressing issues',
    actionLabel: 'Do First',
    priority: 'urgent',
    icon: AlertTriangle,
    borderColor: 'border-rose-500/25 hover:border-rose-500/45',
    spotlight: 'rgba(244, 63, 94, 0.14)',
    badgeColor: 'bg-status-rose-background text-status-rose-text font-bold',
    iconBg: 'bg-rose-500/15 text-rose-500',
    ringColor: 'border-rose-500 hover:bg-rose-500/10'
  },
  {
    id: 'q2',
    title: 'Not Urgent & Important',
    subtitle: 'Planning, strategy, long-term focus',
    actionLabel: 'Schedule',
    priority: 'high',
    icon: Calendar,
    borderColor: 'border-amber-500/25 hover:border-amber-500/45',
    spotlight: 'rgba(245, 158, 11, 0.14)',
    badgeColor: 'bg-status-orange-background text-status-orange-text font-bold',
    iconBg: 'bg-amber-500/15 text-amber-500',
    ringColor: 'border-amber-500 hover:bg-amber-500/10'
  },
  {
    id: 'q3',
    title: 'Urgent & Not Important',
    subtitle: 'Interruptions, busywork, delegations',
    actionLabel: 'Delegate',
    priority: 'medium',
    icon: Users,
    borderColor: 'border-violet-500/25 hover:border-violet-500/45',
    spotlight: 'rgba(139, 92, 246, 0.14)',
    badgeColor: 'bg-status-purple-background text-status-purple-text font-bold',
    iconBg: 'bg-violet-500/15 text-violet-500',
    ringColor: 'border-violet-500 hover:bg-violet-500/10'
  },
  {
    id: 'q4',
    title: 'Not Urgent & Not Important',
    subtitle: 'Distractions, trivial tasks, time wasters',
    actionLabel: 'Eliminate',
    priority: 'low',
    icon: Archive,
    borderColor: 'border-blue-500/25 hover:border-blue-500/45',
    spotlight: 'rgba(59, 130, 246, 0.14)',
    badgeColor: 'bg-status-blue-background text-status-blue-text font-bold',
    iconBg: 'bg-blue-500/15 text-blue-500',
    ringColor: 'border-blue-500 hover:bg-blue-500/10'
  }
];

export const EisenhowerMatrixView: React.FC<EisenhowerMatrixViewProps> = ({
  tasks,
  selectedTaskId,
  onSelectTask,
  onStartFocus,
  onOpenCreateTask
}) => {
  const toggleCompleteMutation = useToggleTaskComplete();
  const createTaskMutation = useCreateTask();
  const updateTaskMutation = useUpdateTask();

  const [activeAddQuadrant, setActiveAddQuadrant] = useState<string | null>(null);
  const [quickTitle, setQuickTitle] = useState('');
  const [draggedTaskId, setDraggedTaskId] = useState<string | null>(null);
  const [dragOverQuadrant, setDragOverQuadrant] = useState<string | null>(null);

  const todayStr = getIsoDate(0);

  const handleCreateInQuadrant = async (priority: PriorityLevel) => {
    if (!quickTitle.trim()) {
      setActiveAddQuadrant(null);
      return;
    }

    await createTaskMutation.mutateAsync({
      title: quickTitle.trim(),
      priority,
      status: 'todo'
    });

    toast.success('Added to matrix', { description: quickTitle.trim() });
    setQuickTitle('');
    setActiveAddQuadrant(null);
  };

  const handleDropToQuadrant = (e: React.DragEvent, quad: QuadrantConfig) => {
    e.preventDefault();
    const taskId = e.dataTransfer.getData('text/plain') || draggedTaskId;
    setDragOverQuadrant(null);
    setDraggedTaskId(null);

    if (taskId) {
      updateTaskMutation.mutate(
        { taskId, data: { priority: quad.priority } },
        { onSuccess: () => toast.info(`Moved to ${quad.actionLabel} (${quad.priority})`) }
      );
    }
  };

  return (
    <div className="grid grid-cols-1 gap-4 items-start font-sans md:grid-cols-2 md:gap-5">
      {QUADRANTS.map((quad) => {
        const quadTasks = tasks.filter(
          (t) =>
            !t.completed &&
            !t.wontDo &&
            t.status !== 'wont_do' &&
            t.status !== 'trashed' &&
            (quad.priority === 'low'
              ? t.priority === 'low' || t.priority === 'none'
              : t.priority === quad.priority)
        );
        const overdueInQuad = quadTasks.filter((t) => t.dueDate && t.dueDate < todayStr).length;
        const Icon = quad.icon;
        const isAdding = activeAddQuadrant === quad.id;
        const isDragOver = dragOverQuadrant === quad.id;

        return (
          <SpotlightCard
            key={quad.id}
            spotlightColor={quad.spotlight}
            onDragOver={(e) => {
              e.preventDefault();
              if (dragOverQuadrant !== quad.id) setDragOverQuadrant(quad.id);
            }}
            onDragLeave={() => setDragOverQuadrant(null)}
            onDrop={(e) => handleDropToQuadrant(e, quad)}
            className={cx(
              'flex flex-col rounded-3xl p-4 border transition-[border-color,box-shadow] duration-150 min-h-75 shadow-card sm:p-5 md:min-h-105',
              'bg-background-secondary-default/80',
              isDragOver ? 'border-2 border-dashed border-accent-500 shadow-lg scale-[1.01]' : quad.borderColor
            )}
          >
            {/* Quadrant Header */}
            <div className="flex items-start justify-between pb-3.5 border-b border-separator-border">
              <div className="space-y-1">
                <div className="flex items-center space-x-2.5">
                  <div className={`p-2 rounded-2xl ${quad.iconBg} shadow-xs`}>
                    <Icon className="size-4" />
                  </div>
                  <div>
                    <h3 className="text-sm font-bold text-text-primary flex items-center flex-wrap gap-1.5">
                      <span>{quad.title}</span>
                      <span className={`px-2 py-0.5 rounded-full text-[10px] font-mono ${quad.badgeColor}`}>
                        {quad.actionLabel}
                      </span>
                    </h3>
                  </div>
                </div>
                <p className="text-[11px] text-text-secondary pl-10 font-medium">{quad.subtitle}</p>
              </div>

              <div className="flex items-center space-x-1.5 shrink-0">
                {overdueInQuad > 0 && (
                  <span
                    title={`${overdueInQuad} overdue in ${quad.actionLabel}`}
                    className="px-2 py-0.5 rounded-full text-[10px] font-mono tabular-nums font-semibold bg-status-rose-background text-status-rose-text"
                  >
                    {overdueInQuad} late
                  </span>
                )}
                <span className="px-2 py-0.5 rounded-full text-xs font-mono tabular-nums font-semibold bg-background-primary-default text-text-primary border border-border-button-default shadow-xs">
                  {quadTasks.length}
                </span>

                {onOpenCreateTask && (
                  <button
                    type="button"
                    title={`Open full modal for ${quad.actionLabel}`}
                    onClick={() => onOpenCreateTask(quad.priority)}
                    className="p-1.5 rounded-xl bg-background-primary-default text-text-tertiary border border-border-button-default shadow-xs transition-colors hover:text-text-primary hover:bg-background-primary-hover"
                  >
                    <SlidersHorizontal className="size-3.5" />
                  </button>
                )}

                <button
                  type="button"
                  title={`Quick add to ${quad.actionLabel} (Shift+Click for full sheet)`}
                  onClick={(e) => {
                    if (e.shiftKey && onOpenCreateTask) {
                      onOpenCreateTask(quad.priority);
                    } else {
                      setActiveAddQuadrant(isAdding ? null : quad.id);
                      setQuickTitle('');
                    }
                  }}
                  className={cx(
                    'td-pressable p-1.5 rounded-xl border shadow-xs transition-colors',
                    isAdding
                      ? 'bg-accent-600 text-text-white border-accent-600'
                      : 'bg-background-primary-default text-text-primary border-border-button-default hover:bg-background-primary-hover'
                  )}
                >
                  <Plus className="size-3.5" />
                </button>
              </div>
            </div>

            {isAdding && (
              <div className="td-popover-enter mt-3 p-2.5 rounded-2xl bg-background-primary-default border border-accent-500 shadow-card space-y-2">
                <div className="flex items-center gap-2">
                  <input
                    type="text"
                    autoFocus
                    placeholder={`Add task to ${quad.actionLabel} and press Enter...`}
                    value={quickTitle}
                    onChange={(e) => setQuickTitle(e.target.value)}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter') {
                        e.preventDefault();
                        handleCreateInQuadrant(quad.priority);
                      } else if (e.key === 'Escape') {
                        setActiveAddQuadrant(null);
                      }
                    }}
                    className="flex-1 bg-background-secondary-default border border-border-button-default rounded-xl px-3 py-1.5 text-xs text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-accent-500"
                  />
                  <button
                    type="button"
                    onClick={() => handleCreateInQuadrant(quad.priority)}
                    disabled={!quickTitle.trim()}
                    className="td-pressable p-1.5 rounded-xl bg-accent-600 text-text-white hover:bg-accent-700 disabled:opacity-40"
                    title="Add Task"
                  >
                    <ArrowRight className="size-3.5" />
                  </button>
                </div>
              </div>
            )}

            {/* Tasks list */}
            <div className="flex-1 space-y-2 mt-3.5 overflow-y-auto">
              {quadTasks.map((task, idx) => {
                const isSelected = selectedTaskId === task.id;
                const dateMeta = formatDueDateLabel(task.dueDate);
                const completedSubtasks = (task.subtasks || []).filter((s) => s.completed).length;
                const totalSubtasks = (task.subtasks || []).length;

                return (
                  <motion.div
                    key={task.id}
                    layout
                    initial={{ opacity: 0, y: 4 }}
                    animate={{ opacity: 1, y: 0 }}
                    transition={{ duration: 0.16, delay: Math.min(idx * 0.015, 0.12) }}
                    draggable
                    onDragStart={(e: any) => {
                      e.dataTransfer?.setData('text/plain', task.id);
                      setDraggedTaskId(task.id);
                    }}
                    onClick={() => onSelectTask(task.id)}
                    className={cx(
                      'td-card-interactive group flex items-center justify-between p-3.5 rounded-2xl cursor-grab select-none active:cursor-grabbing',
                      draggedTaskId === task.id && 'opacity-50',
                      isSelected
                        ? 'bg-accent-500/10 border-2 border-accent-500 shadow-sm ring-2 ring-accent-500/20'
                        : 'bg-background-primary-default border border-border-button-default shadow-card hover:border-border-button-hover'
                    )}
                  >
                    <div className="flex items-center space-x-2.5 min-w-0 flex-1">
                      <BenchoTaskCheckbox
                        checked={task.completed}
                        ringClassName={quad.ringColor}
                        completedBgClassName="bg-accent-600"
                        onClick={(e) => {
                          e.stopPropagation();
                          toggleCompleteMutation.mutate(task.id, {
                            onSuccess: () => toast.success('Task completed', { description: task.title })
                          });
                        }}
                      />

                      <div className="min-w-0 flex-1">
                        <span className="text-xs font-semibold text-text-primary truncate block transition-colors group-hover:text-accent-500">
                          {task.title}
                        </span>

                        <div className="flex flex-wrap items-center gap-1.5 mt-1.5 text-[10px]">
                          {task.dueDate && (
                            <span
                              className={cx(
                                'inline-flex items-center space-x-1 px-1.5 py-0.5 rounded',
                                dateMeta.isOverdue
                                  ? 'bg-status-rose-background text-status-rose-text font-semibold'
                                  : 'bg-background-secondary-default text-text-secondary'
                              )}
                            >
                              <Clock className="size-2.5" />
                              <span>{dateMeta.label}</span>
                            </span>
                          )}

                          {totalSubtasks > 0 && (
                            <span className="inline-flex items-center space-x-1 px-1.5 py-0.5 rounded bg-background-secondary-default text-text-secondary font-mono tabular-nums">
                              <CheckSquare className="text-accent-500 size-2.5" />
                              <span>
                                {completedSubtasks}/{totalSubtasks}
                              </span>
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
                      </div>
                    </div>

                    {onStartFocus && (
                      <button
                        type="button"
                        title="Start Focus Session"
                        onClick={(e) => {
                          e.stopPropagation();
                          onStartFocus(task);
                        }}
                        className="opacity-0 p-1.5 rounded-lg text-text-tertiary transition-colors group-hover:opacity-100 hover:text-accent-500 hover:bg-accent-500/10"
                      >
                        <Play className="size-3.5" />
                      </button>
                    )}
                  </motion.div>
                );
              })}

              {quadTasks.length === 0 && (
                <div className="py-12 text-center text-xs text-text-tertiary border border-dashed border-separator-border rounded-2xl bg-background-primary-default/35">
                  Drag any task here to mark as {quad.actionLabel}
                </div>
              )}
            </div>
          </SpotlightCard>
        );
      })}
    </div>
  );
};
