import React, { useState, useRef, useEffect } from 'react';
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
  Clock,
} from 'lucide-react';
import type { PriorityLevel, Task, TaskKind, TaskList } from '../../types';
import { useCreateTask, useInboxId, getIsoDate } from '../../hooks/usePlanner';
import { toast } from '@/components/base/toast/toast';
import {
  QuickAddPopover,
  loadQuickAddSettings,
  type QuickAddBoxSettings,
  type QuickAddTemplate,
} from '../QuickAddPopover';
import { cx } from '@/utils/cx';

export interface ColumnQuickAddProps {
  columnId: string | null;
  listId: string | null;
  defaultDueDate?: string | null;
  lists: TaskList[];
  availableTags: string[];
  inputRef?: React.RefObject<HTMLInputElement | null>;
  placeholder?: string;
}

export const ColumnQuickAdd: React.FC<ColumnQuickAddProps> = React.memo(({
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
