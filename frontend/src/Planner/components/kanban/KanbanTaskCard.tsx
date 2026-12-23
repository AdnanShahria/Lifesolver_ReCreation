import React, { useMemo } from 'react';
import {
  BellRing,
  Calendar,
  CheckSquare,
  Clock,
  FileText,
  Mail,
  Pin,
  Play,
  Sun,
  Tag,
  Wallet,
} from 'lucide-react';
import type { Task } from '../../types';
import { formatDueDateLabel } from '../../hooks/usePlanner';
import { BenchoTaskCheckbox } from '@/components/libraries/bencho/BenchoTaskCheckbox';
import { ProgressTrack } from '@/components/base/progress/progress';
import { cx } from '@/utils/cx';
import { formatShortCardDate, getPriorityStyle } from './kanbanHelpers';

export interface KanbanTaskCardProps {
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

export const KanbanTaskCard: React.FC<KanbanTaskCardProps> = React.memo(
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
