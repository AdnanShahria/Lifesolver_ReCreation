import React, { useState, useEffect, useMemo, useRef } from 'react';
import {
  X,
  Plus,
  Calendar,
  Flag,
  Folder,
  Tag,
  Wallet,
  CheckSquare,
  Sparkles,
  Trash2,
  ArrowRight,
  BellRing,
  Sun,
  Mail,
  ChevronDown,
  Repeat
} from 'lucide-react';
import type { PriorityLevel, RecurrencePattern, TaskKind, TaskStatus } from '../types';
import { useTaskLists, useCreateTask, getIsoDate } from '../hooks/usePlanner';
import { cx } from '@/utils/cx';

interface CreateTaskModalProps {
  isOpen: boolean;
  onClose: () => void;
  defaultListId?: string | null;
  defaultDueDate?: string | null;
  defaultPriority?: PriorityLevel;
  defaultStatus?: TaskStatus;
  defaultTitle?: string;
  defaultTags?: string[];
  defaultKind?: TaskKind;
  onTaskCreated?: (taskId: string) => void;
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

const PRIORITY_OPTIONS: Array<{ id: PriorityLevel; label: string; colorHex: string }> = [
  { id: 'none', label: 'None', colorHex: '#8d8d93' },
  { id: 'low', label: 'Low', colorHex: '#4772FA' },
  { id: 'medium', label: 'Medium', colorHex: '#8b5cf6' },
  { id: 'high', label: 'High', colorHex: '#FFB000' },
  { id: 'urgent', label: 'Urgent', colorHex: '#E03131' }
];

export const CreateTaskModal: React.FC<CreateTaskModalProps> = ({
  isOpen,
  onClose,
  defaultListId,
  defaultDueDate,
  defaultPriority = 'medium',
  defaultStatus = 'todo',
  defaultTitle = '',
  defaultTags,
  defaultKind = 'TEXT',
  onTaskCreated
}) => {
  const { data: lists = [] } = useTaskLists();
  const createTaskMutation = useCreateTask();

  const titleInputRef = useRef<HTMLInputElement>(null);

  const [title, setTitle] = useState('');
  const [notes, setNotes] = useState('');
  const [priority, setPriority] = useState<PriorityLevel>(defaultPriority);
  const [dueDate, setDueDate] = useState<string>('');
  const [dueTime, setDueTime] = useState<string>('');
  const [listId, setListId] = useState<string>(defaultListId || '');
  const [status, setStatus] = useState<TaskStatus>(defaultStatus);
  const [kind, setKind] = useState<TaskKind>(defaultKind);
  const [orbitmailNotify, setOrbitmailNotify] = useState(false);

  // Compact inline pill popovers
  const [activePill, setActivePill] = useState<'date' | 'priority' | 'list' | 'tags' | null>(null);

  // Collapsible "+ More" power fields
  const [showMore, setShowMore] = useState(false);
  const [recurrence, setRecurrence] = useState<RecurrencePattern>('none');
  const [repeatFrom, setRepeatFrom] = useState<'due_date' | 'completion_date'>('due_date');
  const [isAllDay, setIsAllDay] = useState(false);
  const [annoyingAlert, setAnnoyingAlert] = useState(false);
  const [tags, setTags] = useState<string[]>([]);
  const [tagInput, setTagInput] = useState('');
  const [expectedCost, setExpectedCost] = useState<number | ''>('');
  const [budgetCategory, setBudgetCategory] = useState<string>('');
  const [subtasks, setSubtasks] = useState<string[]>([]);
  const [newSubtaskInput, setNewSubtaskInput] = useState('');

  useEffect(() => {
    if (isOpen) {
      setTitle(defaultTitle || '');
      setNotes('');
      setPriority(defaultPriority);
      setDueDate(
        defaultDueDate === 'tomorrow'
          ? getIsoDate(1)
          : defaultDueDate === 'today'
          ? getIsoDate(0)
          : defaultDueDate || ''
      );
      setDueTime('');
      setIsAllDay(false);
      setAnnoyingAlert(false);
      setOrbitmailNotify(false);
      setRepeatFrom('due_date');
      setListId(defaultListId || '');
      setStatus(defaultStatus);
      setKind(defaultKind);
      setRecurrence('none');
      setTags(defaultTags ? [...defaultTags] : []);
      setTagInput('');
      setExpectedCost('');
      setBudgetCategory('');
      setSubtasks([]);
      setNewSubtaskInput('');
      setActivePill(null);
      setShowMore(false);

      setTimeout(() => {
        titleInputRef.current?.focus();
      }, 40);
    }
  }, [
    isOpen,
    defaultListId,
    defaultDueDate,
    defaultPriority,
    defaultStatus,
    defaultTitle,
    defaultTags,
    defaultKind
  ]);

  useEffect(() => {
    if (!isOpen) return;
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        if (activePill) {
          setActivePill(null);
        } else {
          onClose();
        }
      } else if ((e.metaKey || e.ctrlKey) && e.key === 'Enter') {
        e.preventDefault();
        handleSubmit();
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  });

  const nlpPreview = useMemo(() => {
    if (!title) return null;
    let detectedPriority: PriorityLevel | null = null;
    let detectedDueDate: string | null = null;
    const detectedTags: string[] = [];

    const pMatch = title.match(/!(urgent|high|med(?:ium)?|low|none)\b/i);
    if (pMatch) {
      const p = pMatch[1].toLowerCase();
      if (p === 'urgent') detectedPriority = 'urgent';
      else if (p === 'high') detectedPriority = 'high';
      else if (p === 'med' || p === 'medium') detectedPriority = 'medium';
      else if (p === 'low') detectedPriority = 'low';
      else if (p === 'none') detectedPriority = 'none';
    }

    const tMatches = [...title.matchAll(/#([a-zA-Z0-9_-]+)/g)];
    tMatches.forEach((m) => detectedTags.push(m[1].toLowerCase()));

    if (/(?:^|\s)(?:@today\b|today\b)/i.test(title)) {
      detectedDueDate = getIsoDate(0);
    } else if (/(?:^|\s)(?:@tomorrow\b|tomorrow\b)/i.test(title)) {
      detectedDueDate = getIsoDate(1);
    }

    if (!detectedPriority && !detectedDueDate && detectedTags.length === 0) return null;
    return { priority: detectedPriority, dueDate: detectedDueDate, tags: detectedTags };
  }, [title]);

  if (!isOpen) return null;

  const handleAddSubtask = () => {
    if (!newSubtaskInput.trim()) return;
    setSubtasks((prev) => [...prev, newSubtaskInput.trim()]);
    setNewSubtaskInput('');
  };

  const handleAddTag = (e: React.KeyboardEvent<HTMLInputElement>) => {
    if (e.key === 'Enter' || e.key === ',') {
      e.preventDefault();
      e.stopPropagation();
      const clean = tagInput.trim().toLowerCase().replace(/^#/, '');
      if (clean && !tags.includes(clean)) {
        setTags([...tags, clean]);
        setTagInput('');
      }
    }
  };

  const handleSubmit = async () => {
    if (!title.trim() || createTaskMutation.isPending) return;

    let effectiveTitle = title;
    let effectivePriority = priority;
    let effectiveDueDate = dueDate;
    const effectiveTags = [...tags];

    if (nlpPreview?.priority) effectivePriority = nlpPreview.priority;
    if (nlpPreview?.dueDate) effectiveDueDate = nlpPreview.dueDate;
    if (nlpPreview?.tags) {
      nlpPreview.tags.forEach((t) => {
        if (!effectiveTags.includes(t)) effectiveTags.push(t);
      });
    }

    effectiveTitle = effectiveTitle
      .replace(/!(urgent|high|med(?:ium)?|low|none)\b/gi, '')
      .replace(/#([a-zA-Z0-9_-]+)/g, '')
      .replace(/(?:^|\s)(?:@today\b|today\b)/gi, '')
      .replace(/(?:^|\s)(?:@tomorrow\b|tomorrow\b)/gi, '')
      .replace(/\s+/g, ' ')
      .trim();

    try {
      const created = await createTaskMutation.mutateAsync({
        title: effectiveTitle || title.trim(),
        priority: effectivePriority,
        kind,
        dueDate: effectiveDueDate || undefined,
        dueTime: isAllDay ? undefined : dueTime || undefined,
        isAllDay,
        annoyingAlert,
        orbitmailNotify,
        listId: listId || undefined,
        status,
        completed: status === 'done',
        tags: effectiveTags,
        notes: notes.trim() || undefined,
        recurrence,
        repeatFrom: recurrence !== 'none' ? repeatFrom : undefined,
        expectedCost: typeof expectedCost === 'number' ? expectedCost : undefined,
        budgetCategory: budgetCategory || undefined,
        subtasks: subtasks.map((st) => ({ title: st, completed: false }))
      });

      if (onTaskCreated) onTaskCreated(created.id);
      onClose();
    } catch (err) {
      console.error('Failed to create task:', err);
    }
  };

  const todayStr = getIsoDate(0);
  const tomorrowStr = getIsoDate(1);
  const nextWeekStr = getIsoDate(7);

  const selectedList = lists.find((l) => l.id === listId);
  const activePriorityObj =
    PRIORITY_OPTIONS.find((p) => p.id === priority) || PRIORITY_OPTIONS[2];

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-3 overflow-y-auto sm:p-6">
      <div
        onClick={onClose}
        className="fixed inset-0 bg-black/35 backdrop-blur-md transition-opacity"
      />

      <div
        onClick={(e) => {
          e.stopPropagation();
          setActivePill(null);
        }}
        className="td-popover-enter relative z-10 w-full max-w-lg rounded-3xl border border-border-button-default bg-background-primary-default/95 backdrop-blur-2xl shadow-sidebar flex flex-col max-h-[88dvh] overflow-hidden font-sans"
      >
        {/* Minimal Body */}
        <div className="p-5 space-y-3 overflow-y-auto custom-scrollbar">
          {/* Primary Title Input (Only required field; Enter submits immediately) */}
          <div className="flex items-start justify-between gap-3">
            <input
              ref={titleInputRef}
              type="text"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter' && !e.shiftKey) {
                  e.preventDefault();
                  handleSubmit();
                }
              }}
              placeholder="What would you like to do?"
              className="flex-1 bg-transparent text-base sm:text-lg font-semibold text-text-primary placeholder:text-text-placeholder focus:outline-none"
            />
            <button
              type="button"
              onClick={onClose}
              aria-label="Close"
              className="p-1 rounded-lg text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default"
            >
              <X className="size-4" />
            </button>
          </div>

          {/* Quiet 1-line optional notes */}
          <input
            type="text"
            value={notes}
            onChange={(e) => setNotes(e.target.value)}
            placeholder="Description (optional)..."
            className="w-full bg-transparent text-xs text-text-secondary placeholder:text-text-placeholder focus:outline-none"
          />

          {/* NLP hint only when active */}
          {nlpPreview && (
            <div className="td-section-collapse flex items-center flex-wrap gap-1.5 text-[11px] text-accent-500">
              <Sparkles className="size-3 shrink-0" />
              {nlpPreview.priority && (
                <span className="px-1.5 py-0.5 rounded-md bg-accent-500/10 font-medium capitalize">
                  {nlpPreview.priority}
                </span>
              )}
              {nlpPreview.dueDate && (
                <span className="px-1.5 py-0.5 rounded-md bg-accent-500/10 font-medium">
                  {nlpPreview.dueDate}
                </span>
              )}
              {nlpPreview.tags.map((tg) => (
                <span key={tg} className="px-1.5 py-0.5 rounded-md bg-accent-500/10">
                  #{tg}
                </span>
              ))}
            </div>
          )}

          {/* Compact Inline Pill Bar */}
          <div
            className="flex flex-wrap items-center gap-1.5 pt-2"
            onClick={(e) => e.stopPropagation()}
          >
            {/* Due Date Pill */}
            <div className="relative">
              <button
                type="button"
                onClick={() => setActivePill(activePill === 'date' ? null : 'date')}
                className={cx(
                  'td-pressable inline-flex items-center gap-1.5 px-2.5 py-1 rounded-xl border text-xs font-medium transition-colors',
                  dueDate
                    ? 'border-accent-500/40 bg-accent-500/10 text-accent-500'
                    : 'border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary'
                )}
              >
                <Calendar className="size-3.5" />
                <span>
                  {dueDate === todayStr
                    ? 'Today'
                    : dueDate === tomorrowStr
                    ? 'Tomorrow'
                    : dueDate || 'Due Date'}
                </span>
              </button>

              {activePill === 'date' && (
                <div className="td-popover-enter absolute top-full left-0 mt-1.5 z-40 w-48 rounded-2xl border border-border-button-default bg-background-primary-default/95 backdrop-blur-2xl shadow-sidebar p-1.5 space-y-1 text-xs">
                  <button
                    type="button"
                    onClick={() => {
                      setDueDate(todayStr);
                      setActivePill(null);
                    }}
                    className="w-full text-left px-2.5 py-1.5 rounded-xl text-text-primary hover:bg-background-secondary-default"
                  >
                    Today
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setDueDate(tomorrowStr);
                      setActivePill(null);
                    }}
                    className="w-full text-left px-2.5 py-1.5 rounded-xl text-text-primary hover:bg-background-secondary-default"
                  >
                    Tomorrow
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setDueDate(nextWeekStr);
                      setActivePill(null);
                    }}
                    className="w-full text-left px-2.5 py-1.5 rounded-xl text-text-primary hover:bg-background-secondary-default"
                  >
                    Next Week
                  </button>
                  <input
                    type="date"
                    value={dueDate}
                    onChange={(e) => setDueDate(e.target.value)}
                    className="w-full px-2 py-1 rounded-lg border border-border-button-default bg-background-secondary-default text-[11px] text-text-primary focus:outline-none"
                  />
                  {dueDate && (
                    <button
                      type="button"
                      onClick={() => {
                        setDueDate('');
                        setActivePill(null);
                      }}
                      className="w-full text-left px-2.5 py-1 rounded-xl text-status-rose-text hover:bg-status-rose-background"
                    >
                      Clear
                    </button>
                  )}
                </div>
              )}
            </div>

            {/* Priority Flag Pill */}
            <div className="relative">
              <button
                type="button"
                onClick={() => setActivePill(activePill === 'priority' ? null : 'priority')}
                className="td-pressable inline-flex items-center gap-1.5 px-2.5 py-1 rounded-xl border border-border-button-default bg-background-secondary-default text-xs font-medium text-text-primary hover:border-border-button-hover"
              >
                <Flag className="size-3.5" style={{ color: activePriorityObj.colorHex }} />
                <span>{activePriorityObj.label}</span>
              </button>

              {activePill === 'priority' && (
                <div className="td-popover-enter absolute top-full left-0 mt-1.5 z-40 w-36 rounded-2xl border border-border-button-default bg-background-primary-default/95 backdrop-blur-2xl shadow-sidebar p-1 space-y-0.5 text-xs">
                  {PRIORITY_OPTIONS.map((opt) => (
                    <button
                      key={opt.id}
                      type="button"
                      onClick={() => {
                        setPriority(opt.id);
                        setActivePill(null);
                      }}
                      className={cx(
                        'w-full flex items-center gap-2 px-2.5 py-1.5 rounded-xl text-left hover:bg-background-secondary-default',
                        priority === opt.id ? 'bg-background-secondary-default font-semibold' : ''
                      )}
                    >
                      <Flag className="size-3.5" style={{ color: opt.colorHex }} />
                      <span>{opt.label}</span>
                    </button>
                  ))}
                </div>
              )}
            </div>

            {/* List / Inbox Pill */}
            <div className="relative">
              <button
                type="button"
                onClick={() => setActivePill(activePill === 'list' ? null : 'list')}
                className="td-pressable inline-flex items-center gap-1.5 px-2.5 py-1 rounded-xl border border-border-button-default bg-background-secondary-default text-xs font-medium text-text-primary hover:border-border-button-hover"
              >
                {selectedList ? (
                  <span
                    className="size-2 rounded-full"
                    style={{ backgroundColor: selectedList.color }}
                  />
                ) : (
                  <Folder className="size-3.5 text-text-tertiary" />
                )}
                <span className="max-w-28 truncate">
                  {selectedList ? selectedList.name : 'Inbox'}
                </span>
              </button>

              {activePill === 'list' && (
                <div className="td-popover-enter absolute top-full left-0 mt-1.5 z-40 w-44 max-h-48 overflow-y-auto rounded-2xl border border-border-button-default bg-background-primary-default/95 backdrop-blur-2xl shadow-sidebar p-1 space-y-0.5 text-xs">
                  <button
                    type="button"
                    onClick={() => {
                      setListId('');
                      setActivePill(null);
                    }}
                    className="w-full text-left px-2.5 py-1.5 rounded-xl text-text-secondary hover:text-text-primary hover:bg-background-secondary-default"
                  >
                    Inbox
                  </button>
                  {lists
                    .filter((l) => !l.isInbox)
                    .map((l) => (
                      <button
                        key={l.id}
                        type="button"
                        onClick={() => {
                          setListId(l.id);
                          setActivePill(null);
                        }}
                        className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-xl text-left text-text-primary hover:bg-background-secondary-default"
                      >
                        <span
                          className="size-2 rounded-full shrink-0"
                          style={{ backgroundColor: l.color }}
                        />
                        <span className="truncate">{l.name}</span>
                      </button>
                    ))}
                </div>
              )}
            </div>

            {/* Tags Pill */}
            <div className="relative">
              <button
                type="button"
                onClick={() => setActivePill(activePill === 'tags' ? null : 'tags')}
                className={cx(
                  'td-pressable inline-flex items-center gap-1.5 px-2.5 py-1 rounded-xl border text-xs font-medium transition-colors',
                  tags.length > 0
                    ? 'border-accent-500/40 bg-accent-500/10 text-accent-500'
                    : 'border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary'
                )}
              >
                <Tag className="size-3.5" />
                <span>{tags.length > 0 ? `${tags.length} tags` : 'Tags'}</span>
              </button>

              {activePill === 'tags' && (
                <div className="td-popover-enter absolute top-full left-0 mt-1.5 z-40 w-56 rounded-2xl border border-border-button-default bg-background-primary-default/95 backdrop-blur-2xl shadow-sidebar p-2 space-y-2 text-xs">
                  <input
                    type="text"
                    value={tagInput}
                    onChange={(e) => setTagInput(e.target.value)}
                    onKeyDown={handleAddTag}
                    placeholder="Type #tag and press Enter..."
                    className="w-full px-2.5 py-1.5 rounded-xl border border-border-button-default bg-background-secondary-default text-xs text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-accent-500"
                  />
                  {tags.length > 0 && (
                    <div className="flex flex-wrap gap-1">
                      {tags.map((t) => (
                        <span
                          key={t}
                          className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full bg-accent-500/12 text-accent-500 text-[11px]"
                        >
                          #{t}
                          <button
                            type="button"
                            onClick={() => setTags(tags.filter((x) => x !== t))}
                          >
                            <X className="size-2.5" />
                          </button>
                        </span>
                      ))}
                    </div>
                  )}
                </div>
              )}
            </div>

            {/* OrbitMail Toggle Pill */}
            <button
              type="button"
              onClick={() => setOrbitmailNotify((v) => !v)}
              className={cx(
                'td-pressable inline-flex items-center gap-1.5 px-2.5 py-1 rounded-xl border text-xs font-medium transition-colors',
                orbitmailNotify
                  ? 'border-accent-500/40 bg-accent-500/10 text-accent-500'
                  : 'border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary'
              )}
            >
              <Mail className="size-3.5" />
              <span>OrbitMail</span>
            </button>

            {/* + More Collapsible Drawer Trigger */}
            <button
              type="button"
              onClick={() => setShowMore((v) => !v)}
              className={cx(
                'td-pressable inline-flex items-center gap-1 px-2.5 py-1 rounded-xl border text-xs font-medium transition-colors ml-auto',
                showMore
                  ? 'border-accent-500/40 bg-accent-500/10 text-accent-500'
                  : 'border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary'
              )}
            >
              <Plus className="size-3" />
              <span>More</span>
              <ChevronDown
                className={cx('size-3 transition-transform', showMore && 'rotate-180')}
              />
            </button>
          </div>

          {/* Collapsible "+ More" Power Fields */}
          {showMore && (
            <div className="td-section-collapse pt-3 mt-2 border-t border-separator-border space-y-4">
              {/* Time, All-Day & Annoying Alert */}
              <div className="grid grid-cols-1 sm:grid-cols-3 gap-2 items-center">
                {!isAllDay ? (
                  <input
                    type="time"
                    value={dueTime}
                    onChange={(e) => setDueTime(e.target.value)}
                    className="px-2.5 py-1.5 rounded-xl border border-border-button-default bg-background-secondary-default text-xs text-text-primary focus:outline-none focus:border-accent-500"
                  />
                ) : (
                  <div className="px-2.5 py-1.5 rounded-xl bg-status-yellow-background text-status-yellow-text text-xs font-medium">
                    All-day
                  </div>
                )}

                <label className="flex items-center gap-1.5 text-xs text-text-secondary cursor-pointer">
                  <input
                    type="checkbox"
                    checked={isAllDay}
                    onChange={(e) => setIsAllDay(e.target.checked)}
                    className="rounded accent-accent-600"
                  />
                  <Sun className="size-3.5 text-amber-500" />
                  <span>All-day</span>
                </label>

                <label className="flex items-center gap-1.5 text-xs text-text-secondary cursor-pointer">
                  <input
                    type="checkbox"
                    checked={annoyingAlert}
                    onChange={(e) => setAnnoyingAlert(e.target.checked)}
                    className="rounded accent-rose-500"
                  />
                  <BellRing className="size-3.5 text-rose-500" />
                  <span>Annoying Alert</span>
                </label>
              </div>

              {/* Recurrence + Repeat From */}
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                <div className="flex items-center gap-2 px-2.5 py-1.5 rounded-xl border border-border-button-default bg-background-secondary-default">
                  <Repeat className="size-3.5 text-text-tertiary shrink-0" />
                  <select
                    value={recurrence}
                    onChange={(e) => setRecurrence(e.target.value as RecurrencePattern)}
                    className="flex-1 bg-transparent text-xs text-text-primary focus:outline-none cursor-pointer"
                  >
                    <option value="none">No Repeat</option>
                    <option value="daily">Daily</option>
                    <option value="weekdays">Every Weekday</option>
                    <option value="weekly">Weekly</option>
                    <option value="biweekly">Bi-weekly</option>
                    <option value="monthly">Monthly</option>
                    <option value="yearly">Yearly</option>
                  </select>
                </div>

                {recurrence !== 'none' && (
                  <select
                    value={repeatFrom}
                    onChange={(e) => setRepeatFrom(e.target.value as 'due_date' | 'completion_date')}
                    className="px-2.5 py-1.5 rounded-xl border border-border-button-default bg-background-secondary-default text-xs text-text-primary focus:outline-none cursor-pointer"
                  >
                    <option value="due_date">Repeat from: Due Date</option>
                    <option value="completion_date">Repeat from: Completion Date</option>
                  </select>
                )}
              </div>

              {/* Checklist / Subtasks Builder */}
              <div className="rounded-2xl border border-separator-border bg-background-secondary-default/60 p-3 space-y-2">
                <div className="flex items-center justify-between text-[11px] font-semibold text-text-secondary">
                  <span className="flex items-center gap-1.5">
                    <CheckSquare className="size-3.5 text-accent-500" />
                    <span>Subtasks ({subtasks.length})</span>
                  </span>
                </div>

                {subtasks.length > 0 && (
                  <div className="space-y-1">
                    {subtasks.map((st, idx) => (
                      <div
                        key={idx}
                        className="flex items-center justify-between px-2.5 py-1 rounded-lg bg-background-primary-default border border-separator-border text-xs text-text-primary"
                      >
                        <span className="truncate">{st}</span>
                        <button
                          type="button"
                          onClick={() => setSubtasks((prev) => prev.filter((_, i) => i !== idx))}
                          className="text-text-tertiary hover:text-status-rose-text p-0.5"
                        >
                          <Trash2 className="size-3" />
                        </button>
                      </div>
                    ))}
                  </div>
                )}

                <div className="flex items-center gap-1.5">
                  <input
                    type="text"
                    value={newSubtaskInput}
                    onChange={(e) => setNewSubtaskInput(e.target.value)}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter') {
                        e.preventDefault();
                        handleAddSubtask();
                      }
                    }}
                    placeholder="Add subtask..."
                    className="flex-1 px-2.5 py-1.5 rounded-xl border border-border-button-default bg-background-primary-default text-xs text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-accent-500"
                  />
                  <button
                    type="button"
                    onClick={handleAddSubtask}
                    disabled={!newSubtaskInput.trim()}
                    className="px-2.5 py-1.5 rounded-xl bg-background-tertiary-default text-xs font-medium text-text-primary hover:bg-accent-600 hover:text-text-white disabled:opacity-40"
                  >
                    Add
                  </button>
                </div>
              </div>

              {/* Expected Cost / Finance OS Link */}
              <div className="grid grid-cols-2 gap-2">
                <div className="flex items-center gap-1.5 px-2.5 py-1.5 rounded-xl border border-border-button-default bg-background-secondary-default">
                  <Wallet className="size-3.5 text-emerald-500 shrink-0" />
                  <input
                    type="number"
                    min="0"
                    step="0.01"
                    placeholder="Cost ($)"
                    value={expectedCost}
                    onChange={(e) =>
                      setExpectedCost(e.target.value === '' ? '' : parseFloat(e.target.value))
                    }
                    className="w-full bg-transparent text-xs font-mono text-text-primary placeholder:text-text-placeholder focus:outline-none"
                  />
                </div>

                <select
                  value={budgetCategory}
                  onChange={(e) => setBudgetCategory(e.target.value)}
                  className="px-2.5 py-1.5 rounded-xl border border-border-button-default bg-background-secondary-default text-xs text-text-primary focus:outline-none cursor-pointer"
                >
                  <option value="">Budget category...</option>
                  {BUDGET_CATEGORIES.map((cat) => (
                    <option key={cat} value={cat}>
                      {cat}
                    </option>
                  ))}
                </select>
              </div>
            </div>
          )}
        </div>

        {/* Clean Footer */}
        <div className="flex items-center justify-between px-5 py-3 border-t border-separator-border bg-background-secondary-default/50">
          <span className="text-[11px] font-mono text-text-tertiary">
            Enter to create · Esc to close
          </span>

          <button
            type="button"
            disabled={!title.trim() || createTaskMutation.isPending}
            onClick={handleSubmit}
            className="td-pressable px-4 py-1.5 rounded-full bg-accent-600 text-xs font-semibold text-text-white shadow-xs flex items-center gap-1.5 hover:bg-accent-700 disabled:opacity-40"
          >
            <span>{createTaskMutation.isPending ? 'Creating...' : 'Create Task'}</span>
            <ArrowRight className="size-3.5" />
          </button>
        </div>
      </div>
    </div>
  );
};
