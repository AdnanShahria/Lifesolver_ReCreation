import React, { useState, useRef, useEffect, useMemo } from 'react';
import {
  Plus,
  Calendar,
  Flag,
  Folder,
  Tag,
  X,
  ArrowRight,
  Clock,
  SlidersHorizontal,
  ChevronDown,
  Mail,
  StickyNote,
  CheckSquare
} from 'lucide-react';
import type { PriorityLevel, TaskKind } from '../types';
import { useTaskLists, useTasks, useCreateTask, getIsoDate } from '../hooks/usePlanner';
import {
  QuickAddPopover,
  loadQuickAddSettings,
  type QuickAddBoxSettings,
  type QuickAddTemplate
} from './QuickAddPopover';
import { cx } from '@/utils/cx';

interface QuickAddTaskInputProps {
  defaultListId?: string | null;
  defaultColumnId?: string | null;
  defaultDueDate?: string | null;
  onTaskCreated?: (taskId: string) => void;
  onOpenFullModal?: () => void;
  placeholder?: string;
}

export const QuickAddTaskInput: React.FC<QuickAddTaskInputProps> = ({
  defaultListId,
  defaultColumnId,
  defaultDueDate,
  onTaskCreated,
  onOpenFullModal,
  placeholder = 'Add task... (!urgent, @today, #tag, ^list)'
}) => {
  const { data: lists = [] } = useTaskLists();
  const { data: existingTasks = [] } = useTasks();
  const createTaskMutation = useCreateTask();

  const [rawText, setRawText] = useState('');
  const [isFocused, setIsFocused] = useState(false);

  // Explicit overrides (null / default keeps default state ultra-clean)
  const [manualPriority, setManualPriority] = useState<PriorityLevel | null>(null);
  const [manualDueDate, setManualDueDate] = useState<string | null>(null);
  const [manualListId, setManualListId] = useState<string | null>(defaultListId || null);
  const [manualTags, setManualTags] = useState<string[]>([]);
  const [orbitmailNotify, setOrbitmailNotify] = useState(false);
  const [taskKind, setTaskKind] = useState<TaskKind>('TEXT');
  const [templateSubtasks, setTemplateSubtasks] = useState<string[]>([]);

  const [settings, setSettings] = useState<QuickAddBoxSettings>(() => loadQuickAddSettings());
  const [openMenu, setOpenMenu] = useState<'date' | 'more' | null>(null);

  const containerRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<HTMLInputElement>(null);

  const availableTags = useMemo(() => {
    const set = new Set<string>();
    existingTasks.forEach((t) => {
      (t.tags || []).forEach((tg) => set.add(tg.toLowerCase()));
    });
    return Array.from(set);
  }, [existingTasks]);

  useEffect(() => {
    function handleClickOutside(event: MouseEvent) {
      if (containerRef.current && !containerRef.current.contains(event.target as Node)) {
        setOpenMenu(null);
      }
    }
    document.addEventListener('mousedown', handleClickOutside);
    return () => document.removeEventListener('mousedown', handleClickOutside);
  }, []);

  useEffect(() => {
    setManualListId(defaultListId || null);
  }, [defaultListId]);

  useEffect(() => {
    if (defaultDueDate) {
      setManualDueDate(
        defaultDueDate === 'tomorrow'
          ? getIsoDate(1)
          : defaultDueDate === 'today'
          ? getIsoDate(0)
          : defaultDueDate
      );
    } else {
      setManualDueDate(null);
    }
  }, [defaultDueDate]);

  // ── Real-time NLP Parser ─────────────────────────────────────────
  const parsed = useMemo(() => {
    if (!settings.smartNlp || !rawText) {
      return {
        priority: undefined as PriorityLevel | undefined,
        dueDate: undefined as string | undefined,
        listId: undefined as string | undefined,
        tags: [] as string[]
      };
    }

    const text = rawText;
    let priority: PriorityLevel | undefined;
    let dueDate: string | undefined;
    let listId: string | undefined;
    const tags: string[] = [];

    const priorityMatch = text.match(/!(urgent|high|med(?:ium)?|low|none)\b/i);
    if (priorityMatch) {
      const p = priorityMatch[1].toLowerCase();
      if (p === 'urgent') priority = 'urgent';
      else if (p === 'high') priority = 'high';
      else if (p === 'med' || p === 'medium') priority = 'medium';
      else if (p === 'low') priority = 'low';
      else if (p === 'none') priority = 'none';
    }

    const tagMatches = [...text.matchAll(/#([a-zA-Z0-9_-]+)/g)];
    tagMatches.forEach((m) => tags.push(m[1].toLowerCase()));

    const listMatch = text.match(/\^([a-zA-Z0-9_-]+)/i);
    if (listMatch) {
      const listQuery = listMatch[1].toLowerCase();
      const foundList = lists.find((l) =>
        l.name.toLowerCase().replace(/\s+/g, '').includes(listQuery)
      );
      if (foundList) listId = foundList.id;
    }

    const todayMatch = text.match(/(?:^|\s)(?:@today\b|today\b)/i);
    const tomorrowMatch = text.match(/(?:^|\s)(?:@tomorrow\b|tomorrow\b)/i);
    const nextDayMatch = text.match(
      /(?:^|\s)(?:@|next\s+)(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b/i
    );

    if (todayMatch) {
      dueDate = getIsoDate(0);
    } else if (tomorrowMatch) {
      dueDate = getIsoDate(1);
    } else if (nextDayMatch) {
      const dayName = nextDayMatch[1].toLowerCase();
      const dayMap: Record<string, number> = {
        sunday: 0,
        monday: 1,
        tuesday: 2,
        wednesday: 3,
        thursday: 4,
        friday: 5,
        saturday: 6
      };
      const targetDay = dayMap[dayName];
      const now = new Date();
      let daysUntil = (targetDay + 7 - now.getDay()) % 7;
      if (daysUntil === 0) daysUntil = 7;
      dueDate = getIsoDate(daysUntil);
    }

    return { priority, dueDate, listId, tags };
  }, [rawText, lists, settings.smartNlp]);

  const effectivePriority: PriorityLevel = manualPriority || parsed.priority || 'none';
  const effectiveDueDate = manualDueDate !== null ? manualDueDate : parsed.dueDate || undefined;
  const effectiveListId =
    manualListId !== null ? manualListId : parsed.listId || defaultListId || undefined;
  const effectiveTags = Array.from(new Set([...parsed.tags, ...manualTags]));

  const selectedList = lists.find((l) => l.id === effectiveListId);

  const getCleanTitle = () => {
    if (!settings.smartNlp) return rawText.trim();
    let t = rawText;
    t = t.replace(/!(urgent|high|med(?:ium)?|low|none)\b/gi, '');
    t = t.replace(/#([a-zA-Z0-9_-]+)/g, '');
    t = t.replace(/\^([a-zA-Z0-9_-]+)/gi, '');
    t = t.replace(/(?:^|\s)(?:@today\b|today\b)/gi, '');
    t = t.replace(/(?:^|\s)(?:@tomorrow\b|tomorrow\b)/gi, '');
    t = t.replace(
      /(?:^|\s)(?:@|next\s+)(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b/gi,
      ''
    );
    return t.replace(/\s+/g, ' ').trim();
  };

  const handleApplyTemplate = (tpl: QuickAddTemplate) => {
    setRawText(tpl.title);
    setManualPriority(tpl.priority);
    setManualTags(tpl.tags);
    setTemplateSubtasks(tpl.subtasks || []);
    inputRef.current?.focus();
  };

  const handleFormSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const cleanTitle = getCleanTitle();
    if (!cleanTitle && !rawText.trim()) return;

    const taskTitle = cleanTitle || rawText.trim();

    try {
      const created = await createTaskMutation.mutateAsync({
        title: taskTitle,
        priority: effectivePriority === 'none' ? 'medium' : effectivePriority,
        kind: taskKind,
        dueDate: effectiveDueDate,
        listId: effectiveListId,
        columnId: defaultColumnId || undefined,
        tags: effectiveTags,
        orbitmailNotify,
        subtasks: templateSubtasks.map((st) => ({ title: st, completed: false }))
      });

      setRawText('');
      setManualPriority(null);
      setManualDueDate(
        defaultDueDate
          ? defaultDueDate === 'tomorrow'
            ? getIsoDate(1)
            : defaultDueDate === 'today'
            ? getIsoDate(0)
            : defaultDueDate
          : null
      );
      setManualTags([]);
      setOrbitmailNotify(false);
      setTaskKind('TEXT');
      setTemplateSubtasks([]);
      setOpenMenu(null);

      if (settings.keepFocusAfterAdd) {
        inputRef.current?.focus();
      }
      if (onTaskCreated) onTaskCreated(created.id);
    } catch (err) {
      console.error('Failed to create task:', err);
    }
  };

  const hasNonDefaultMeta =
    effectivePriority !== 'none' ||
    Boolean(effectiveDueDate) ||
    Boolean(selectedList && selectedList.id !== defaultListId) ||
    effectiveTags.length > 0 ||
    orbitmailNotify ||
    taskKind === 'NOTE' ||
    templateSubtasks.length > 0;

  const priorityChipTone = {
    urgent: 'bg-status-rose-background text-status-rose-text border-rose-500/30',
    high: 'bg-status-orange-background text-status-orange-text border-amber-500/30',
    medium: 'bg-status-blue-background text-status-blue-text border-blue-500/30',
    low: 'bg-status-blue-background text-status-blue-text border-blue-500/30',
    none: 'bg-background-secondary-default text-text-secondary border-separator-border'
  }[effectivePriority];

  return (
    <div
      ref={containerRef}
      className={cx(
        'relative w-full rounded-2xl transition-all duration-150 font-sans bg-background-primary-default border shadow-card',
        isFocused || openMenu
          ? 'border-accent-500 ring-2 ring-accent-500/20'
          : 'border-border-button-default hover:border-border-button-hover'
      )}
    >
      <form onSubmit={handleFormSubmit} className="px-3 py-2 sm:px-3.5 sm:py-2.5">
        {/* Ultra-Minimal Single-Row Capture */}
        <div className="flex items-center gap-2.5">
          <div className="size-6 rounded-full bg-accent-500/10 flex items-center justify-center shrink-0 text-accent-500">
            <Plus className="size-3.5 stroke-[2.5]" />
          </div>

          <input
            ref={inputRef}
            type="text"
            value={rawText}
            onChange={(e) => setRawText(e.target.value)}
            onFocus={() => setIsFocused(true)}
            onBlur={() => setIsFocused(false)}
            placeholder={placeholder}
            className="flex-1 min-w-0 bg-transparent text-sm text-text-primary font-medium placeholder:text-text-placeholder focus:outline-none"
          />

          {/* Right Action Cluster inside Input Row */}
          <div className="relative flex items-center gap-1 shrink-0">
            {/* Calendar Quick Date Trigger */}
            <div className="relative">
              <button
                type="button"
                title="Set due date"
                onClick={() => setOpenMenu(openMenu === 'date' ? null : 'date')}
                className={cx(
                  'td-pressable p-1.5 rounded-lg transition-colors',
                  effectiveDueDate || openMenu === 'date'
                    ? 'text-accent-500 bg-accent-500/12'
                    : 'text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default'
                )}
              >
                <Calendar className="size-4" />
              </button>

              {openMenu === 'date' && (
                <div className="td-popover-enter absolute top-full right-0 mt-2 z-50 w-52 rounded-2xl border border-border-button-default bg-background-primary-default/95 backdrop-blur-2xl shadow-sidebar p-1.5 space-y-0.5 text-xs">
                  <button
                    type="button"
                    onClick={() => {
                      setManualDueDate(getIsoDate(0));
                      setOpenMenu(null);
                    }}
                    className="w-full flex items-center justify-between px-2.5 py-1.5 rounded-xl text-text-primary hover:bg-background-secondary-default"
                  >
                    <span className="flex items-center gap-2">
                      <Clock className="size-3.5 text-accent-500" />
                      <span>Today</span>
                    </span>
                    <span className="text-[10px] font-mono text-text-tertiary">
                      {getIsoDate(0).slice(5)}
                    </span>
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setManualDueDate(getIsoDate(1));
                      setOpenMenu(null);
                    }}
                    className="w-full flex items-center justify-between px-2.5 py-1.5 rounded-xl text-text-primary hover:bg-background-secondary-default"
                  >
                    <span className="flex items-center gap-2">
                      <Calendar className="size-3.5 text-amber-500" />
                      <span>Tomorrow</span>
                    </span>
                    <span className="text-[10px] font-mono text-text-tertiary">
                      {getIsoDate(1).slice(5)}
                    </span>
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setManualDueDate(getIsoDate(7));
                      setOpenMenu(null);
                    }}
                    className="w-full flex items-center justify-between px-2.5 py-1.5 rounded-xl text-text-primary hover:bg-background-secondary-default"
                  >
                    <span className="flex items-center gap-2">
                      <Calendar className="size-3.5 text-cyan-500" />
                      <span>Next Week</span>
                    </span>
                    <span className="text-[10px] font-mono text-text-tertiary">
                      {getIsoDate(7).slice(5)}
                    </span>
                  </button>

                  <div className="pt-1 mt-1 border-t border-separator-border px-1.5 pb-1">
                    <input
                      type="date"
                      value={effectiveDueDate || ''}
                      onChange={(e) => {
                        setManualDueDate(e.target.value || '');
                        setOpenMenu(null);
                      }}
                      className="w-full px-2 py-1 rounded-lg border border-border-button-default bg-background-secondary-default text-[11px] text-text-primary focus:outline-none focus:border-accent-500"
                    />
                  </div>

                  {effectiveDueDate && (
                    <button
                      type="button"
                      onClick={() => {
                        setManualDueDate('');
                        setOpenMenu(null);
                      }}
                      className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-xl text-status-rose-text hover:bg-status-rose-background"
                    >
                      <X className="size-3.5" />
                      <span>Clear Date</span>
                    </button>
                  )}
                </div>
              )}
            </div>

            {/* Chevron (v) TickTick Floating Menu Trigger */}
            <div className="relative">
              <button
                type="button"
                title="Task options (Priority, List, Tags, OrbitMail, Template)"
                onClick={() => setOpenMenu(openMenu === 'more' ? null : 'more')}
                className={cx(
                  'td-pressable p-1.5 rounded-lg transition-colors',
                  openMenu === 'more'
                    ? 'text-accent-500 bg-accent-500/12'
                    : 'text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default'
                )}
              >
                <ChevronDown
                  className={cx('size-4 transition-transform', openMenu === 'more' && 'rotate-180')}
                />
              </button>

              {openMenu === 'more' && (
                <QuickAddPopover
                  priority={effectivePriority}
                  onChangePriority={(p) => setManualPriority(p)}
                  listId={effectiveListId || null}
                  onChangeListId={(id) => setManualListId(id)}
                  lists={lists}
                  tags={effectiveTags}
                  availableTags={availableTags}
                  onChangeTags={(next) => setManualTags(next)}
                  orbitmailNotify={orbitmailNotify}
                  onToggleOrbitmail={setOrbitmailNotify}
                  kind={taskKind}
                  onChangeKind={setTaskKind}
                  settings={settings}
                  onChangeSettings={setSettings}
                  onApplyTemplate={handleApplyTemplate}
                  onClose={() => setOpenMenu(null)}
                />
              )}
            </div>

            {/* Expand to Full Modal */}
            {onOpenFullModal && (
              <button
                type="button"
                title="Open task sheet"
                onClick={onOpenFullModal}
                className="td-pressable p-1.5 rounded-lg text-text-tertiary transition-colors hover:text-text-primary hover:bg-background-secondary-default"
              >
                <SlidersHorizontal className="size-3.5" />
              </button>
            )}

            {/* Submit Arrow Button */}
            <button
              type="submit"
              disabled={!rawText.trim() || createTaskMutation.isPending}
              title="Add Task (Enter)"
              className="td-pressable size-7 rounded-full bg-accent-600 flex items-center justify-center text-text-white shadow-xs transition-opacity hover:bg-accent-700 disabled:opacity-30 disabled:cursor-not-allowed"
            >
              <ArrowRight className="size-3.5 stroke-[2.5]" />
            </button>
          </div>
        </div>

        {/* Active Metadata Chips — shown ONLY when non-default or set by NLP/user */}
        {hasNonDefaultMeta && (
          <div className="td-section-collapse flex flex-wrap items-center gap-1.5 mt-2 pt-2 border-t border-separator-border text-[11px]">
            {effectivePriority !== 'none' && (
              <span
                className={cx(
                  'inline-flex items-center gap-1 px-2 py-0.5 rounded-md border font-semibold capitalize',
                  priorityChipTone
                )}
              >
                <Flag className="size-2.5" />
                <span>{effectivePriority}</span>
                <button
                  type="button"
                  onClick={() => setManualPriority('none')}
                  className="hover:opacity-70"
                >
                  <X className="size-2.5" />
                </button>
              </span>
            )}

            {effectiveDueDate && (
              <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-md border border-accent-500/30 bg-accent-500/10 text-accent-500 font-medium">
                <Calendar className="size-2.5" />
                <span>
                  {effectiveDueDate === getIsoDate(0)
                    ? 'Today'
                    : effectiveDueDate === getIsoDate(1)
                    ? 'Tomorrow'
                    : effectiveDueDate}
                </span>
                <button
                  type="button"
                  onClick={() => setManualDueDate('')}
                  className="hover:opacity-70"
                >
                  <X className="size-2.5" />
                </button>
              </span>
            )}

            {selectedList && selectedList.id !== defaultListId && (
              <span className="inline-flex items-center gap-1.5 px-2 py-0.5 rounded-md border border-separator-border bg-background-secondary-default text-text-primary font-medium">
                <span
                  className="size-2 rounded-full"
                  style={{ backgroundColor: selectedList.color }}
                />
                <Folder className="size-2.5 text-text-tertiary hidden" />
                <span>{selectedList.name}</span>
                <button
                  type="button"
                  onClick={() => setManualListId(defaultListId || null)}
                  className="hover:text-status-rose-text"
                >
                  <X className="size-2.5" />
                </button>
              </span>
            )}

            {taskKind === 'NOTE' && (
              <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-md border border-amber-500/30 bg-status-orange-background text-status-orange-text font-medium">
                <StickyNote className="size-2.5" />
                <span>Note</span>
                <button
                  type="button"
                  onClick={() => setTaskKind('TEXT')}
                  className="hover:opacity-70"
                >
                  <X className="size-2.5" />
                </button>
              </span>
            )}

            {orbitmailNotify && (
              <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-md border border-accent-500/30 bg-accent-500/10 text-accent-500 font-medium">
                <Mail className="size-2.5" />
                <span>OrbitMail</span>
                <button
                  type="button"
                  onClick={() => setOrbitmailNotify(false)}
                  className="hover:opacity-70"
                >
                  <X className="size-2.5" />
                </button>
              </span>
            )}

            {templateSubtasks.length > 0 && (
              <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-md border border-separator-border bg-background-secondary-default text-text-secondary font-mono tabular-nums">
                <CheckSquare className="size-2.5 text-accent-500" />
                <span>{templateSubtasks.length} subtasks</span>
                <button
                  type="button"
                  onClick={() => setTemplateSubtasks([])}
                  className="hover:text-status-rose-text"
                >
                  <X className="size-2.5" />
                </button>
              </span>
            )}

            {effectiveTags.map((tg) => (
              <span
                key={tg}
                className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full border border-separator-border bg-background-secondary-default text-text-secondary font-medium"
              >
                <Tag className="size-2.5 text-accent-500" />
                <span>#{tg}</span>
                <button
                  type="button"
                  onClick={() => setManualTags(manualTags.filter((t) => t !== tg))}
                  className="hover:text-status-rose-text"
                >
                  <X className="size-2.5" />
                </button>
              </span>
            ))}
          </div>
        )}
      </form>
    </div>
  );
};
