import React, { useState, useEffect, useMemo } from 'react';
import ReactMarkdown from 'react-markdown';
import {
  X,
  Pin,
  Trash2,
  Calendar,
  Clock,
  Flag,
  Folder,
  Repeat,
  Wallet,
  Play,
  CheckSquare,
  FileText,
  Circle,
  CheckCircle2,
  Check,
  Ban,
  BellRing,
  Sun,
  StickyNote,
  Mail,
  Send,
  RotateCcw,
  Layers
} from 'lucide-react';
import type { Task, PriorityLevel, RecurrencePattern } from '../types';
import {
  useTaskLists,
  useUpdateTask,
  useDeleteTask,
  useRestoreTask,
  useSetTaskWontDo,
  useAddSubtask,
  useToggleSubtask,
  useDeleteSubtask,
  useSendTaskOrbitMailReminder,
  getIsoDate
} from '../hooks/usePlanner';
import { toast } from '@/components/base/toast/toast';
import { cx } from '@/utils/cx';

interface TaskDetailDrawerProps {
  task: Task | null;
  isOpen: boolean;
  onClose: () => void;
  onStartFocus?: (task: Task) => void;
}

const BUDGET_CATEGORIES = [
  'Infrastructure',
  'Software',
  'Design & UI',
  'Marketing',
  'Legal & Tax',
  'Health & Fitness',
  'Education',
  'Personal',
  'Miscellaneous'
];

export const TaskDetailDrawer: React.FC<TaskDetailDrawerProps> = ({
  task,
  isOpen,
  onClose,
  onStartFocus
}) => {
  const { data: lists = [] } = useTaskLists();
  const updateTaskMutation = useUpdateTask();
  const deleteTaskMutation = useDeleteTask();
  const restoreTaskMutation = useRestoreTask();
  const setTaskWontDoMutation = useSetTaskWontDo();
  const addSubtaskMutation = useAddSubtask();
  const toggleSubtaskMutation = useToggleSubtask();
  const deleteSubtaskMutation = useDeleteSubtask();
  const sendReminderMutation = useSendTaskOrbitMailReminder();

  const [title, setTitle] = useState('');
  const [notes, setNotes] = useState('');
  const [editorMode, setEditorMode] = useState<'checklist' | 'markdown'>('checklist');
  const [isMarkdownPreview, setIsMarkdownPreview] = useState(false);
  const [newSubtaskTitle, setNewSubtaskTitle] = useState('');

  useEffect(() => {
    if (task) {
      setTitle(task.title || '');
      setNotes(task.notes || '');
      if (task.kind === 'NOTE' || (task.notes && task.notes.trim() && (!task.subtasks || task.subtasks.length === 0))) {
        setEditorMode('markdown');
      } else {
        setEditorMode('checklist');
      }
    }
  }, [task?.id]);

  const currentList = useMemo(() => {
    if (!task) return null;
    if (task.listId) return lists.find((l) => l.id === task.listId) || null;
    return lists.find((l) => l.isInbox) || null;
  }, [task, lists]);

  const availableColumns = useMemo(() => {
    return [...(currentList?.columns || [])].sort((a, b) => a.orderIndex - b.orderIndex);
  }, [currentList]);

  if (!isOpen || !task) return null;

  const isTrashed = task.status === 'trashed';

  const handleTitleBlur = () => {
    if (title.trim() && title !== task.title) {
      updateTaskMutation.mutate({
        taskId: task.id,
        data: { title: title.trim() }
      });
    }
  };

  const handleNotesBlur = () => {
    if (notes !== task.notes) {
      updateTaskMutation.mutate({
        taskId: task.id,
        data: { notes }
      });
    }
  };

  const handleAddSubtask = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!newSubtaskTitle.trim()) return;
    await addSubtaskMutation.mutateAsync({
      taskId: task.id,
      title: newSubtaskTitle.trim()
    });
    setNewSubtaskTitle('');
  };

  const subtasks = task.subtasks || [];
  const completedCount = subtasks.filter((s) => s.completed).length;
  const progressPercent =
    subtasks.length > 0 ? Math.round((completedCount / subtasks.length) * 100) : 0;

  const priorityColors =
    {
      urgent: 'text-status-rose-text bg-status-rose-background border-rose-500/30',
      high: 'text-status-orange-text bg-status-orange-background border-amber-500/30',
      medium: 'text-status-blue-text bg-status-blue-background border-blue-500/30',
      low: 'text-status-blue-text bg-status-blue-background border-blue-500/30',
      none: 'text-text-secondary bg-background-primary-default border-border-button-default'
    }[task.priority] || 'text-text-secondary bg-background-primary-default border-border-button-default';

  const prioRingColor =
    {
      urgent: 'border-[#E03131]',
      high: 'border-[#FFB000]',
      medium: 'border-[#4772FA]',
      low: 'border-sky-400',
      none: 'border-border-checkbox-default'
    }[task.priority] || 'border-border-checkbox-default';

  const topStripColor =
    {
      urgent: 'bg-[#E03131]',
      high: 'bg-[#FFB000]',
      medium: 'bg-[#4772FA]',
      low: 'bg-sky-400',
      none: 'bg-separator-border'
    }[task.priority] || 'bg-separator-border';

  return (
    <>
      <div
        onClick={onClose}
        className="fixed inset-0 bg-black/30 backdrop-blur-sm z-40 md:hidden"
      />

      <aside className="fixed top-0 bottom-0 right-0 z-50 w-full bg-background-primary-default border-l border-separator-border shadow-sidebar flex flex-col transition-transform duration-300 font-sans sm:w-110">
        <div className={cx('h-1 w-full', topStripColor)} />

        {/* ── Top App Bar ── */}
        <div className="flex items-center justify-between px-4 py-3 border-b border-separator-border bg-background-primary-default">
          <div className="flex items-center gap-1.5">
            {!isTrashed && (
              <>
                <button
                  type="button"
                  title={task.completed ? 'Mark incomplete' : 'Mark complete'}
                  onClick={() => {
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: { completed: !task.completed }
                    });
                  }}
                  className="td-pressable p-1"
                >
                  {task.completed ? (
                    <div className="size-5 rounded-full bg-accent-600 text-text-white flex items-center justify-center shadow-2xs">
                      <Check className="stroke-3 size-3.5" />
                    </div>
                  ) : (
                    <div className={cx('rounded-full border-2 size-5', prioRingColor)} />
                  )}
                </button>

                <button
                  type="button"
                  title={task.wontDo ? 'Reopen task' : "Mark as Won't Do"}
                  onClick={() => {
                    setTaskWontDoMutation.mutate({
                      taskId: task.id,
                      wontDo: !task.wontDo
                    });
                  }}
                  className={cx(
                    'td-pressable flex items-center gap-1 px-2 py-1 rounded-xl text-xs font-semibold border transition-colors',
                    task.wontDo
                      ? 'bg-accent-500/12 text-accent-500 border-accent-500/30'
                      : 'text-text-secondary border-transparent hover:text-text-primary hover:bg-background-secondary-default'
                  )}
                >
                  <Ban className="size-3.5" />
                  <span>Won&apos;t Do</span>
                </button>

                {/* Convert to Note toggle */}
                <button
                  type="button"
                  title={task.kind === 'NOTE' ? 'Convert to Task' : 'Convert to Note'}
                  onClick={() => {
                    const nextKind = task.kind === 'NOTE' ? 'TEXT' : 'NOTE';
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: { kind: nextKind }
                    });
                    if (nextKind === 'NOTE') setEditorMode('markdown');
                  }}
                  className={cx(
                    'td-pressable flex items-center gap-1 px-2 py-1 rounded-xl text-xs font-semibold border transition-colors',
                    task.kind === 'NOTE'
                      ? 'bg-status-orange-background text-status-orange-text border-amber-500/30'
                      : 'text-text-secondary border-transparent hover:text-text-primary hover:bg-background-secondary-default'
                  )}
                >
                  <StickyNote className="size-3.5" />
                  <span>{task.kind === 'NOTE' ? 'Note' : 'To Note'}</span>
                </button>
              </>
            )}

            {isTrashed && (
              <span className="px-2.5 py-1 rounded-xl bg-status-rose-background text-status-rose-text text-xs font-semibold">
                In Trash
              </span>
            )}
          </div>

          <div className="flex items-center gap-1">
            {!isTrashed && (
              <>
                <button
                  type="button"
                  title="Start Focus Session"
                  onClick={() => {
                    if (onStartFocus) onStartFocus(task);
                  }}
                  className="p-2 rounded-xl text-text-secondary transition-colors hover:text-accent-500 hover:bg-accent-500/10"
                >
                  <Play className="size-4" />
                </button>

                <button
                  type="button"
                  title={task.isPinned ? 'Unpin task' : 'Pin task'}
                  onClick={() => {
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: { isPinned: !task.isPinned }
                    });
                  }}
                  className={cx(
                    'p-2 rounded-xl transition-colors',
                    task.isPinned
                      ? 'text-accent-500 bg-accent-500/10'
                      : 'text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default'
                  )}
                >
                  <Pin className="size-4" />
                </button>
              </>
            )}

            <button
              type="button"
              title={isTrashed ? 'Delete forever' : 'Move to Trash'}
              onClick={() => {
                if (isTrashed) {
                  deleteTaskMutation.mutate({ taskId: task.id, permanent: true });
                  toast.info('Task deleted permanently');
                  onClose();
                } else {
                  deleteTaskMutation.mutate(task.id, {
                    onSuccess: () =>
                      toast.info('Moved to Trash', {
                        description: task.title,
                        actions: [
                          {
                            label: 'Undo',
                            variant: 'secondary',
                            onClick: () => restoreTaskMutation.mutate(task.id)
                          }
                        ]
                      })
                  });
                  onClose();
                }
              }}
              className="p-2 rounded-xl text-text-tertiary transition-colors hover:text-status-rose-text hover:bg-status-rose-background"
            >
              <Trash2 className="size-4" />
            </button>

            <button
              type="button"
              onClick={onClose}
              className="p-2 rounded-xl text-text-tertiary transition-colors hover:text-text-primary hover:bg-background-secondary-default"
            >
              <X className="size-4" />
            </button>
          </div>
        </div>

        {/* Trashed Banner */}
        {isTrashed && (
          <div className="px-5 py-3 bg-status-rose-background/60 border-b border-separator-border flex items-center justify-between gap-2">
            <span className="text-xs font-medium text-status-rose-text">
              This task is in Trash.
            </span>
            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={() => {
                  restoreTaskMutation.mutate(task.id, {
                    onSuccess: () => toast.success('Task restored')
                  });
                }}
                className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-background-primary-default border border-border-button-default text-xs font-semibold text-text-primary hover:border-accent-500"
              >
                <RotateCcw className="size-3" />
                <span>Restore</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  deleteTaskMutation.mutate({ taskId: task.id, permanent: true });
                  onClose();
                }}
                className="px-2.5 py-1 rounded-lg bg-rose-600 text-white text-xs font-semibold hover:bg-rose-700"
              >
                Delete Forever
              </button>
            </div>
          </div>
        )}

        {/* ── Scrollable Body ── */}
        <div className="flex-1 overflow-y-auto p-5 space-y-5 custom-scrollbar">
          {/* Editable Title */}
          <div>
            <textarea
              rows={2}
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              onBlur={handleTitleBlur}
              placeholder="Task title..."
              className={cx(
                'w-full bg-transparent font-bold tracking-tight text-text-primary resize-none text-lg/snug sm:text-xl placeholder:text-text-placeholder focus:outline-none',
                task.completed && 'line-through text-text-tertiary'
              )}
            />
          </div>

          {/* ── Metadata Matrix ── */}
          <div className="p-4 rounded-2xl bg-background-secondary-default border border-separator-border space-y-3">
            <div className="grid grid-cols-2 gap-3">
              {/* Priority */}
              <div className="space-y-1">
                <label className="text-[10px] uppercase font-bold text-text-secondary tracking-wider flex items-center gap-1">
                  <Flag className="text-accent-500 size-3" />
                  <span>Priority</span>
                </label>
                <select
                  value={task.priority}
                  onChange={(e) => {
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: { priority: e.target.value as PriorityLevel }
                    });
                  }}
                  className={cx(
                    'w-full px-2.5 py-1.5 rounded-xl border text-xs font-semibold capitalize cursor-pointer focus:outline-none',
                    priorityColors
                  )}
                >
                  <option value="urgent">Urgent</option>
                  <option value="high">High</option>
                  <option value="medium">Medium</option>
                  <option value="low">Low</option>
                  <option value="none">None</option>
                </select>
              </div>

              {/* List */}
              <div className="space-y-1">
                <label className="text-[10px] uppercase font-bold text-text-secondary tracking-wider flex items-center gap-1">
                  <Folder className="text-accent-500 size-3" />
                  <span>List / Project</span>
                </label>
                <select
                  value={task.listId || ''}
                  onChange={(e) => {
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: {
                        listId: e.target.value || undefined,
                        columnId: undefined
                      }
                    });
                  }}
                  className="w-full px-2.5 py-1.5 rounded-xl bg-background-primary-default border border-border-button-default text-xs font-medium text-text-primary cursor-pointer focus:outline-none focus:border-accent-500"
                >
                  <option value="">Inbox</option>
                  {lists
                    .filter((l) => !l.isInbox)
                    .map((l) => (
                      <option key={l.id} value={l.id}>
                        {l.name}
                      </option>
                    ))}
                </select>
              </div>
            </div>

            {/* Section Selector (if list/Inbox has custom sections) */}
            {availableColumns.length > 0 && (
              <div className="pt-2 border-t border-separator-border space-y-1">
                <label className="text-[10px] uppercase font-bold text-text-secondary tracking-wider flex items-center gap-1">
                  <Layers className="text-accent-500 size-3" />
                  <span>Section</span>
                </label>
                <select
                  value={task.columnId || ''}
                  onChange={(e) => {
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: { columnId: e.target.value || undefined }
                    });
                  }}
                  className="w-full px-2.5 py-1.5 rounded-xl bg-background-primary-default border border-border-button-default text-xs font-medium text-text-primary cursor-pointer focus:outline-none focus:border-accent-500"
                >
                  <option value="">Not Sectioned</option>
                  {availableColumns.map((col) => (
                    <option key={col.id} value={col.id}>
                      {col.name}
                    </option>
                  ))}
                </select>
              </div>
            )}

            {/* Date & Time Row */}
            <div className="grid grid-cols-2 gap-3 pt-2 border-t border-separator-border">
              <div className="space-y-1">
                <label className="text-[10px] uppercase font-bold text-text-secondary tracking-wider flex items-center gap-1">
                  <Calendar className="text-accent-500 size-3" />
                  <span>Due Date</span>
                </label>
                <input
                  type="date"
                  value={task.dueDate || ''}
                  onChange={(e) => {
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: { dueDate: e.target.value || undefined }
                    });
                  }}
                  className="w-full px-2.5 py-1.5 rounded-xl bg-background-primary-default border border-border-button-default text-xs font-medium text-text-primary cursor-pointer focus:outline-none focus:border-accent-500"
                />
              </div>

              <div className="space-y-1">
                <label className="text-[10px] uppercase font-bold text-text-secondary tracking-wider flex items-center gap-1">
                  <Clock className="text-amber-500 size-3" />
                  <span>Due Time</span>
                </label>
                <input
                  type="time"
                  disabled={Boolean(task.isAllDay)}
                  value={task.isAllDay ? '' : task.dueTime || ''}
                  onChange={(e) => {
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: { dueTime: e.target.value || undefined }
                    });
                  }}
                  className={cx(
                    'w-full px-2.5 py-1.5 rounded-xl border text-xs font-medium cursor-pointer focus:outline-none focus:border-accent-500',
                    task.isAllDay
                      ? 'bg-background-tertiary-default text-text-tertiary border-transparent'
                      : 'bg-background-primary-default text-text-primary border-border-button-default'
                  )}
                />
              </div>
            </div>

            {/* Quick Snooze Pills */}
            {task.dueDate && (
              <div className="flex flex-wrap items-center gap-1.5 pt-1">
                <span className="text-[10px] text-text-tertiary font-semibold">Snooze:</span>
                {[
                  { label: '+15m', mins: 15 },
                  { label: '+1h', mins: 60 },
                  { label: '+3h', mins: 180 }
                ].map((opt) => (
                  <button
                    key={opt.label}
                    type="button"
                    onClick={() => {
                      const now = new Date();
                      now.setMinutes(now.getMinutes() + opt.mins);
                      const hh = String(now.getHours()).padStart(2, '0');
                      const mm = String(now.getMinutes()).padStart(2, '0');
                      updateTaskMutation.mutate({
                        taskId: task.id,
                        data: { dueDate: getIsoDate(0), dueTime: `${hh}:${mm}` }
                      });
                    }}
                    className="px-2 py-0.5 rounded-lg bg-background-primary-default border border-border-button-default text-[10px] text-text-secondary font-medium transition-colors hover:text-accent-500 hover:border-accent-500/40"
                  >
                    {opt.label}
                  </button>
                ))}
                <button
                  type="button"
                  onClick={() => {
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: { dueDate: getIsoDate(1), dueTime: task.dueTime || '09:00' }
                    });
                  }}
                  className="px-2 py-0.5 rounded-lg bg-background-primary-default border border-border-button-default text-[10px] text-text-secondary font-medium transition-colors hover:text-accent-500 hover:border-accent-500/40"
                >
                  Tomorrow
                </button>
              </div>
            )}

            {/* All-Day & Annoying Alert Switches */}
            <div className="grid grid-cols-2 gap-3 pt-2 border-t border-separator-border">
              <label className="flex items-center gap-2 text-xs text-text-primary font-medium cursor-pointer">
                <input
                  type="checkbox"
                  checked={Boolean(task.isAllDay)}
                  onChange={(e) => {
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: { isAllDay: e.target.checked }
                    });
                  }}
                  className="rounded accent-accent-600"
                />
                <span className="flex items-center gap-1">
                  <Sun className="text-amber-500 size-3.5" />
                  <span>All-Day Task</span>
                </span>
              </label>

              <label className="flex items-center gap-2 text-xs text-text-primary font-medium cursor-pointer">
                <input
                  type="checkbox"
                  checked={Boolean(task.annoyingAlert)}
                  onChange={(e) => {
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: { annoyingAlert: e.target.checked }
                    });
                  }}
                  className="rounded accent-rose-600"
                />
                <span className="flex items-center gap-1">
                  <BellRing
                    className={cx(
                      'size-3.5',
                      task.annoyingAlert ? 'text-status-rose-text' : 'text-text-tertiary'
                    )}
                  />
                  <span className={task.annoyingAlert ? 'text-status-rose-text font-semibold' : ''}>
                    Annoying Alert
                  </span>
                </span>
              </label>
            </div>

            {/* OrbitMail Reminder Row */}
            <div className="pt-2 border-t border-separator-border flex items-center justify-between gap-2">
              <label className="flex items-center gap-2 text-xs text-text-primary font-medium cursor-pointer">
                <input
                  type="checkbox"
                  checked={Boolean(task.orbitmailNotify)}
                  onChange={(e) => {
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: { orbitmailNotify: e.target.checked }
                    });
                  }}
                  className="rounded accent-accent-600"
                />
                <Mail
                  className={cx(
                    'size-3.5',
                    task.orbitmailNotify ? 'text-accent-500' : 'text-text-tertiary'
                  )}
                />
                <span>OrbitMail Reminder</span>
              </label>

              <button
                type="button"
                disabled={sendReminderMutation.isPending}
                onClick={() => {
                  sendReminderMutation.mutate(task.id, {
                    onSuccess: (res) =>
                      toast.success('OrbitMail reminder sent', {
                        description: `Dispatched via ${res.dispatch.provider}`
                      }),
                    onError: () => toast.error('Failed to send OrbitMail reminder')
                  });
                }}
                className="td-pressable inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-accent-500/12 text-accent-500 text-[11px] font-semibold hover:bg-accent-500/20 disabled:opacity-50"
              >
                <Send className="size-3" />
                <span>{sendReminderMutation.isPending ? 'Sending...' : 'Send Reminder Now'}</span>
              </button>
            </div>

            {/* Recurrence Pattern */}
            <div className="pt-2 border-t border-separator-border space-y-1.5">
              <label className="text-[10px] uppercase font-bold text-text-secondary tracking-wider flex items-center gap-1">
                <Repeat className="text-accent-500 size-3" />
                <span>Recurrence</span>
              </label>
              <select
                value={task.recurrence || 'none'}
                onChange={(e) => {
                  updateTaskMutation.mutate({
                    taskId: task.id,
                    data: { recurrence: e.target.value as RecurrencePattern }
                  });
                }}
                className="w-full px-2.5 py-1.5 rounded-xl bg-background-primary-default border border-border-button-default text-xs font-medium text-text-primary cursor-pointer focus:outline-none focus:border-accent-500"
              >
                <option value="none">Does not repeat</option>
                <option value="daily">Daily</option>
                <option value="weekdays">Every weekday (Mon - Fri)</option>
                <option value="weekly">Weekly</option>
                <option value="biweekly">Bi-weekly</option>
                <option value="monthly">Monthly</option>
                <option value="yearly">Yearly</option>
              </select>

              {task.recurrence && task.recurrence !== 'none' && (
                <div className="flex items-center justify-between text-xs pt-1">
                  <span className="text-[10px] uppercase font-bold text-text-secondary">
                    Repeat From:
                  </span>
                  <div className="inline-flex rounded-lg bg-background-tertiary-default p-0.5">
                    <button
                      type="button"
                      onClick={() => {
                        updateTaskMutation.mutate({
                          taskId: task.id,
                          data: { repeatFrom: 'due_date' }
                        });
                      }}
                      className={cx(
                        'px-2 py-0.5 rounded-md text-[10px] font-semibold transition-all',
                        task.repeatFrom !== 'completion_date'
                          ? 'bg-background-primary-default text-text-primary shadow-2xs'
                          : 'text-text-secondary hover:text-text-primary'
                      )}
                    >
                      Due Date
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        updateTaskMutation.mutate({
                          taskId: task.id,
                          data: { repeatFrom: 'completion_date' }
                        });
                      }}
                      className={cx(
                        'px-2 py-0.5 rounded-md text-[10px] font-semibold transition-all',
                        task.repeatFrom === 'completion_date'
                          ? 'bg-background-primary-default text-text-primary shadow-2xs'
                          : 'text-text-secondary hover:text-text-primary'
                      )}
                    >
                      Completion Date
                    </button>
                  </div>
                </div>
              )}
            </div>
          </div>

          {/* ── Finance OS Link ── */}
          <div className="p-4 rounded-2xl bg-background-secondary-default border border-separator-border space-y-3">
            <div className="flex items-center gap-2 text-xs font-bold text-emerald-500 uppercase tracking-wider">
              <Wallet className="size-4" />
              <span>Finance OS Integration</span>
            </div>

            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1">
                <label className="text-[10px] font-semibold text-text-secondary">
                  Expected Cost ($)
                </label>
                <input
                  type="number"
                  min="0"
                  step="0.01"
                  placeholder="0.00"
                  value={task.expectedCost || ''}
                  onChange={(e) => {
                    const val = parseFloat(e.target.value);
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: { expectedCost: isNaN(val) ? 0 : val }
                    });
                  }}
                  className="w-full px-2.5 py-1.5 rounded-xl bg-background-primary-default border border-border-button-default text-xs font-mono text-text-primary focus:outline-none focus:border-accent-500"
                />
              </div>

              <div className="space-y-1">
                <label className="text-[10px] font-semibold text-text-secondary">
                  Budget Category
                </label>
                <select
                  value={task.budgetCategory || ''}
                  onChange={(e) => {
                    updateTaskMutation.mutate({
                      taskId: task.id,
                      data: { budgetCategory: e.target.value }
                    });
                  }}
                  className="w-full px-2.5 py-1.5 rounded-xl bg-background-primary-default border border-border-button-default text-xs text-text-primary cursor-pointer focus:outline-none focus:border-accent-500"
                >
                  <option value="">Unassigned</option>
                  {BUDGET_CATEGORIES.map((cat) => (
                    <option key={cat} value={cat}>
                      {cat}
                    </option>
                  ))}
                </select>
              </div>
            </div>
          </div>

          {/* ── Mode Switcher: Subtasks Checklist vs Markdown Note ── */}
          <div className="space-y-3">
            <div className="flex items-center justify-between border-b border-separator-border pb-2">
              <div className="flex items-center gap-1 bg-background-secondary-default p-1 rounded-xl border border-separator-border">
                <button
                  type="button"
                  onClick={() => setEditorMode('checklist')}
                  className={cx(
                    'td-pill-slide flex items-center gap-1.5 px-3 py-1 rounded-lg text-xs font-semibold',
                    editorMode === 'checklist'
                      ? 'bg-background-primary-default text-text-primary shadow-2xs'
                      : 'text-text-secondary hover:text-text-primary'
                  )}
                >
                  <CheckSquare className="text-accent-500 size-3.5" />
                  <span>Subtasks ({subtasks.length})</span>
                </button>
                <button
                  type="button"
                  onClick={() => setEditorMode('markdown')}
                  className={cx(
                    'td-pill-slide flex items-center gap-1.5 px-3 py-1 rounded-lg text-xs font-semibold',
                    editorMode === 'markdown'
                      ? 'bg-background-primary-default text-text-primary shadow-2xs'
                      : 'text-text-secondary hover:text-text-primary'
                  )}
                >
                  <FileText className="text-accent-500 size-3.5" />
                  <span>Notes</span>
                </button>
              </div>

              {editorMode === 'markdown' && (
                <button
                  type="button"
                  onClick={() => setIsMarkdownPreview(!isMarkdownPreview)}
                  className="text-xs text-accent-500 font-semibold hover:underline"
                >
                  {isMarkdownPreview ? 'Edit' : 'Preview'}
                </button>
              )}
            </div>

            {editorMode === 'checklist' && (
              <div className="space-y-3">
                {subtasks.length > 0 && (
                  <div className="space-y-1.5">
                    <div className="flex items-center justify-between text-[11px] text-text-secondary font-mono tabular-nums">
                      <span>Progress</span>
                      <span>
                        {completedCount} of {subtasks.length} ({progressPercent}%)
                      </span>
                    </div>
                    <div className="w-full h-2 bg-background-secondary-default rounded-full overflow-hidden border border-separator-border">
                      <div
                        className="h-full bg-accent-600 transition-all duration-300 rounded-full"
                        style={{ width: `${progressPercent}%` }}
                      />
                    </div>
                  </div>
                )}

                <div className="space-y-1.5">
                  {subtasks.map((st) => (
                    <div
                      key={st.id}
                      className="group flex items-center justify-between p-2.5 rounded-xl bg-background-secondary-default border border-separator-border transition-colors hover:bg-background-primary-default hover:border-border-button-hover"
                    >
                      <div className="flex items-center gap-2.5 min-w-0 flex-1">
                        <button
                          type="button"
                          onClick={() => {
                            toggleSubtaskMutation.mutate({
                              taskId: task.id,
                              subtaskId: st.id
                            });
                          }}
                          className="text-text-tertiary shrink-0 transition-colors hover:text-accent-500"
                        >
                          {st.completed ? (
                            <CheckCircle2 className="text-accent-500 size-4" />
                          ) : (
                            <Circle className="size-4" />
                          )}
                        </button>
                        <span
                          className={cx(
                            'text-xs truncate',
                            st.completed ? 'line-through text-text-tertiary' : 'text-text-primary font-medium'
                          )}
                        >
                          {st.title}
                        </span>
                      </div>

                      <button
                        type="button"
                        onClick={() => {
                          deleteSubtaskMutation.mutate({
                            taskId: task.id,
                            subtaskId: st.id
                          });
                        }}
                        className="opacity-0 p-1 text-text-tertiary transition-opacity group-hover:opacity-100 hover:text-status-rose-text"
                      >
                        <Trash2 className="size-3.5" />
                      </button>
                    </div>
                  ))}
                </div>

                <form onSubmit={handleAddSubtask} className="flex items-center gap-2 pt-1">
                  <input
                    type="text"
                    placeholder="Add a subtask..."
                    value={newSubtaskTitle}
                    onChange={(e) => setNewSubtaskTitle(e.target.value)}
                    className="flex-1 px-3 py-1.5 rounded-xl bg-background-secondary-default border border-border-button-default text-xs text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-accent-500"
                  />
                  <button
                    type="submit"
                    disabled={!newSubtaskTitle.trim()}
                    className="td-pressable px-3.5 py-1.5 rounded-xl bg-accent-600 text-xs text-text-white font-semibold shadow-2xs transition-colors hover:bg-accent-700 disabled:opacity-40"
                  >
                    Add
                  </button>
                </form>
              </div>
            )}

            {editorMode === 'markdown' && (
              <div>
                {isMarkdownPreview ? (
                  <div className="p-4 rounded-2xl bg-background-secondary-default border border-separator-border min-h-40 text-xs text-text-primary prose prose-sm dark:prose-invert max-w-none">
                    {notes ? (
                      <ReactMarkdown>{notes}</ReactMarkdown>
                    ) : (
                      <span className="text-text-tertiary italic">No notes written yet</span>
                    )}
                  </div>
                ) : (
                  <textarea
                    rows={8}
                    value={notes}
                    onChange={(e) => setNotes(e.target.value)}
                    onBlur={handleNotesBlur}
                    placeholder="Type notes here... Supports # headers, - lists, `code`, **bold**"
                    className="w-full p-3.5 rounded-2xl bg-background-secondary-default border border-border-button-default text-text-primary font-mono resize-y text-xs/relaxed placeholder:text-text-placeholder focus:outline-none focus:border-accent-500"
                  />
                )}
              </div>
            )}
          </div>
        </div>

        {/* ── Bottom Action Toolbar ── */}
        <div className="p-4 border-t border-separator-border bg-background-secondary-default/70 flex items-center justify-between">
          <div className="text-[11px] font-mono text-text-tertiary">
            Created {new Date(task.createdAt).toLocaleDateString()}
          </div>

          {!isTrashed && (
            <button
              type="button"
              onClick={() => {
                if (onStartFocus) onStartFocus(task);
              }}
              className="td-pressable px-4 py-2 rounded-xl bg-accent-600 text-text-white font-semibold text-xs flex items-center gap-2 shadow-xs transition-colors hover:bg-accent-700"
            >
              <Play className="size-3.5" />
              <span>Start Focus Session</span>
            </button>
          )}
        </div>
      </aside>
    </>
  );
};
