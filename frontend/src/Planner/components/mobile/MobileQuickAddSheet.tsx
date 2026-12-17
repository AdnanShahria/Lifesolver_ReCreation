import React, { useState, useEffect, useMemo, useRef } from 'react';
import {
  DndContext,
  closestCenter,
  KeyboardSensor,
  PointerSensor,
  TouchSensor,
  useSensor,
  useSensors,
  type DragEndEvent
} from '@dnd-kit/core';
import {
  SortableContext,
  sortableKeyboardCoordinates,
  useSortable,
  verticalListSortingStrategy
} from '@dnd-kit/sortable';
import { CSS } from '@dnd-kit/utilities';
import {
  Calendar,
  Flag,
  Tag,
  Inbox,
  MoreHorizontal,
  SendHorizontal,
  Image as ImageIcon,
  FileCode2,
  StickyNote,
  Maximize2,
  Settings2,
  ArrowLeft,
  Menu,
  Minus,
  Plus,
  Check,
  X,
  ChevronUp,
  ChevronDown,
  Mic
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { toast } from '@/components/base/toast/toast';
import type { PriorityLevel, TaskKind, TaskList } from '../../types';
import { useCreateTask, getIsoDate } from '../../hooks/usePlanner';
import { QUICK_ADD_TEMPLATES, type QuickAddTemplate } from '../QuickAddPopover';
import {
  type QuickAddOptionId,
  type QuickAddMobileConfig,
  QUICK_ADD_OPTION_META,
  loadQuickAddMobileConfig,
  saveQuickAddMobileConfig,
  toggleQuickAddOption,
  reorderQuickAddOption,
  sanitizeImageUrl
} from './quickAddOptions';

export interface MobileQuickAddDraft {
  title: string;
  priority: PriorityLevel;
  dueDate: string;
  listId: string | null;
  tags: string[];
  kind: TaskKind;
}

interface MobileQuickAddSheetProps {
  isOpen: boolean;
  onClose: () => void;
  lists: TaskList[];
  availableTags: string[];
  defaultDate?: string | null;
  defaultListId?: string | null;
  initialOpenSettings?: boolean;
  onTaskCreated?: (taskId: string) => void;
  onExpandFullScreen: (draft: MobileQuickAddDraft) => void;
}

type ActivePopover =
  | 'date'
  | 'priority'
  | 'tag'
  | 'list'
  | 'image'
  | 'template'
  | 'more'
  | null;

const PRIORITY_MENU_ITEMS: Array<{
  id: PriorityLevel;
  label: string;
  colorHex: string;
}> = [
  { id: 'urgent', label: 'High Priority', colorHex: '#E03131' },
  { id: 'high', label: 'Medium Priority', colorHex: '#FFB000' },
  { id: 'low', label: 'Low Priority', colorHex: '#4D6BFE' },
  { id: 'none', label: 'No Priority', colorHex: '#71717A' }
];

function getPriorityColor(priority: PriorityLevel): string {
  if (priority === 'urgent') return '#E03131';
  if (priority === 'high') return '#FFB000';
  if (priority === 'low' || priority === 'medium') return '#4D6BFE';
  return '#71717A';
}

function formatDateChipLabel(isoDate: string): string {
  if (!isoDate) return '';
  const today = getIsoDate(0);
  const tomorrow = getIsoDate(1);
  if (isoDate === today) return 'Today';
  if (isoDate === tomorrow) return 'Tomorrow';
  try {
    const parts = isoDate.split('-').map((n) => parseInt(n, 10));
    if (parts.length === 3 && !parts.some(Number.isNaN)) {
      const d = new Date(parts[0], parts[1] - 1, parts[2]);
      return d.toLocaleDateString('en-US', { month: 'short', day: 'numeric' });
    }
  } catch {
    // fallback
  }
  return isoDate;
}

function renderOptionGlyph(
  id: QuickAddOptionId,
  className = 'size-[18px]',
  color?: string
) {
  switch (id) {
    case 'date':
      return <Calendar className={className} style={color ? { color } : undefined} />;
    case 'priority':
      return (
        <Flag
          className={className}
          style={color ? { color, fill: color !== '#71717A' ? color : 'transparent' } : undefined}
        />
      );
    case 'tag':
      return <Tag className={className} />;
    case 'list':
      return <Inbox className={className} />;
    case 'image':
      return <ImageIcon className={className} />;
    case 'template':
      return <FileCode2 className={className} />;
    case 'convert_note':
      return <StickyNote className={className} />;
    case 'fullscreen':
      return <Maximize2 className={className} />;
  }
}

// ── Sortable Row for Edit Options Settings ───────────────────────
interface SortableOptionRowProps {
  id: QuickAddOptionId;
  mode: 'active' | 'inactive';
  index: number;
  totalCount: number;
  onToggle: (id: QuickAddOptionId) => void;
  onMoveStep: (index: number, delta: -1 | 1) => void;
}

const SortableOptionRow: React.FC<SortableOptionRowProps> = ({
  id,
  mode,
  index,
  totalCount,
  onToggle,
  onMoveStep
}) => {
  const meta = QUICK_ADD_OPTION_META[id];
  const {
    attributes,
    listeners,
    setNodeRef,
    transform,
    transition,
    isDragging
  } = useSortable({ id });

  const style: React.CSSProperties = {
    transform: CSS.Transform.toString(transform),
    transition
  };

  const isLocked = mode === 'active' && meta.locked;

  return (
    <div
      ref={setNodeRef}
      style={style}
      className={cx(
        'flex min-h-12 items-center justify-between gap-3 px-4 py-2 bg-background-primary-default dark:bg-[#141416]',
        isDragging && 'z-20 rounded-xl shadow-lg ring-1 ring-[#4D6BFE]/40 opacity-95'
      )}
    >
      <div className="flex items-center gap-3 min-w-0">
        <button
          type="button"
          disabled={isLocked}
          onClick={() => onToggle(id)}
          aria-label={
            isLocked
              ? `${meta.label} is locked`
              : mode === 'active'
              ? `Remove ${meta.label} from toolbar`
              : `Add ${meta.label} to toolbar`
          }
          className={cx(
            'flex size-11 -ml-2.5 items-center justify-center rounded-full shrink-0 transition-transform active:scale-90',
            isLocked && 'cursor-not-allowed'
          )}
        >
          {mode === 'active' ? (
            <span
              className={cx(
                'flex size-5 items-center justify-center rounded-full text-white',
                isLocked ? 'bg-zinc-400 dark:bg-zinc-600' : 'bg-[#E03131]'
              )}
            >
              <Minus className="size-3 stroke-[2.75]" />
            </span>
          ) : (
            <span className="flex size-5 items-center justify-center rounded-full bg-emerald-500 text-white">
              <Plus className="size-3 stroke-[2.75]" />
            </span>
          )}
        </button>

        <span className="text-text-secondary shrink-0">
          {renderOptionGlyph(id, 'size-[18px]')}
        </span>

        <span className="text-[15px] font-medium text-text-primary truncate">
          {meta.label}
        </span>
      </div>

      <div className="flex items-center gap-0.5 shrink-0">
        <button
          type="button"
          disabled={index === 0}
          onClick={() => onMoveStep(index, -1)}
          aria-label={`Move ${meta.label} up`}
          className="flex size-9 items-center justify-center rounded-lg text-text-tertiary hover:text-text-primary disabled:opacity-25"
        >
          <ChevronUp className="size-4" />
        </button>
        <button
          type="button"
          disabled={index === totalCount - 1}
          onClick={() => onMoveStep(index, 1)}
          aria-label={`Move ${meta.label} down`}
          className="flex size-9 items-center justify-center rounded-lg text-text-tertiary hover:text-text-primary disabled:opacity-25"
        >
          <ChevronDown className="size-4" />
        </button>
        <button
          type="button"
          aria-label={`Drag to reorder ${meta.label}`}
          className="flex size-11 -mr-2 items-center justify-center rounded-lg text-text-tertiary touch-none cursor-grab active:cursor-grabbing hover:text-text-primary"
          {...attributes}
          {...listeners}
        >
          <Menu className="size-4" />
        </button>
      </div>
    </div>
  );
};

// ── Main MobileQuickAddSheet ─────────────────────────────────────
export const MobileQuickAddSheet: React.FC<MobileQuickAddSheetProps> = ({
  isOpen,
  onClose,
  lists,
  availableTags,
  defaultDate,
  defaultListId,
  initialOpenSettings = false,
  onTaskCreated,
  onExpandFullScreen
}) => {
  const createTaskMutation = useCreateTask();
  const inputRef = useRef<HTMLInputElement>(null);

  const [view, setView] = useState<'composer' | 'settings'>('composer');
  const [config, setConfig] = useState<QuickAddMobileConfig>(() =>
    loadQuickAddMobileConfig()
  );

  // Composer task state
  const [title, setTitle] = useState('');
  const [priority, setPriority] = useState<PriorityLevel>('none');
  const [dueDate, setDueDate] = useState<string>('');
  const [listId, setListId] = useState<string | null>(defaultListId || null);
  const [tags, setTags] = useState<string[]>([]);
  const [kind, setKind] = useState<TaskKind>('TEXT');
  const [notes, setNotes] = useState('');
  const [subtasks, setSubtasks] = useState<string[]>([]);
  const [attachedImageMarkdown, setAttachedImageMarkdown] = useState<string | null>(null);

  // Popovers & sub-inputs
  const [activePopover, setActivePopover] = useState<ActivePopover>(null);
  const [newTagText, setNewTagText] = useState('');
  const [imageUrlInput, setImageUrlInput] = useState('');
  const [imageCaptionInput, setImageCaptionInput] = useState('');
  const [imageUrlError, setImageUrlError] = useState('');

  // Sensors for @dnd-kit/sortable
  const sensors = useSensors(
    useSensor(PointerSensor, { activationConstraint: { distance: 5 } }),
    useSensor(TouchSensor, { activationConstraint: { delay: 120, tolerance: 5 } }),
    useSensor(KeyboardSensor, { coordinateGetter: sortableKeyboardCoordinates })
  );

  // Reset composer on open
  useEffect(() => {
    if (!isOpen) return;
    setConfig(loadQuickAddMobileConfig());
    setView(initialOpenSettings ? 'settings' : 'composer');
    setTitle('');
    setPriority('none');
    setDueDate(defaultDate || getIsoDate(0));
    setListId(defaultListId || null);
    setTags([]);
    setKind('TEXT');
    setNotes('');
    setSubtasks([]);
    setAttachedImageMarkdown(null);
    setActivePopover(null);
    setNewTagText('');
    setImageUrlInput('');
    setImageCaptionInput('');
    setImageUrlError('');

    if (!initialOpenSettings) {
      const timer = setTimeout(() => {
        inputRef.current?.focus();
      }, 60);
      return () => clearTimeout(timer);
    }
  }, [isOpen, defaultDate, defaultListId, initialOpenSettings]);

  // Escape key closes popover or sheet
  useEffect(() => {
    if (!isOpen) return;
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        if (activePopover) {
          setActivePopover(null);
        } else if (view === 'settings') {
          setView('composer');
        } else {
          onClose();
        }
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [isOpen, activePopover, view, onClose]);

  // Live inline NLP parser (!urgent, !high, !med, !low, #tag, @today, @tomorrow)
  const nlpDetected = useMemo(() => {
    if (!title) return null;
    let parsedPriority: PriorityLevel | null = null;
    let parsedDueDate: string | null = null;
    const parsedTags: string[] = [];

    const pMatch = title.match(/!(urgent|high|med(?:ium)?|low|none)\b/i);
    if (pMatch) {
      const p = pMatch[1].toLowerCase();
      if (p === 'urgent') parsedPriority = 'urgent';
      else if (p === 'high') parsedPriority = 'high';
      else if (p === 'med' || p === 'medium') parsedPriority = 'medium';
      else if (p === 'low') parsedPriority = 'low';
      else if (p === 'none') parsedPriority = 'none';
    }

    const tMatches = [...title.matchAll(/#([a-zA-Z0-9_-]+)/g)];
    tMatches.forEach((m) => parsedTags.push(m[1].toLowerCase()));

    if (/(?:^|\s)@today\b/i.test(title)) {
      parsedDueDate = getIsoDate(0);
    } else if (/(?:^|\s)@tomorrow\b/i.test(title)) {
      parsedDueDate = getIsoDate(1);
    }

    if (!parsedPriority && !parsedDueDate && parsedTags.length === 0) return null;
    return { priority: parsedPriority, dueDate: parsedDueDate, tags: parsedTags };
  }, [title]);

  if (!isOpen) return null;

  const updateConfig = (next: QuickAddMobileConfig) => {
    setConfig(next);
    saveQuickAddMobileConfig(next);
  };

  const handleToggleOption = (id: QuickAddOptionId) => {
    updateConfig(toggleQuickAddOption(config, id));
  };

  const handleDragEnd = (list: 'active' | 'inactive') => (event: DragEndEvent) => {
    const { active, over } = event;
    if (!over || active.id === over.id) return;
    const items = config[list];
    const oldIndex = items.indexOf(active.id as QuickAddOptionId);
    const newIndex = items.indexOf(over.id as QuickAddOptionId);
    if (oldIndex !== -1 && newIndex !== -1) {
      updateConfig(reorderQuickAddOption(config, list, oldIndex, newIndex));
    }
  };

  const handleMoveStep = (list: 'active' | 'inactive', index: number, delta: -1 | 1) => {
    updateConfig(reorderQuickAddOption(config, list, index, index + delta));
  };

  const handleToggleTag = (tag: string) => {
    const clean = tag.trim().toLowerCase().replace(/^#/, '');
    if (!clean) return;
    setTags((prev) =>
      prev.includes(clean) ? prev.filter((item) => item !== clean) : [...prev, clean]
    );
  };

  const handleAddTagSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const clean = newTagText.trim().toLowerCase().replace(/^#/, '');
    if (!clean) return;
    if (!tags.includes(clean)) {
      setTags((prev) => [...prev, clean]);
    }
    setNewTagText('');
  };

  const handleApplyTemplate = (tpl: QuickAddTemplate) => {
    setTitle(tpl.title);
    setPriority(tpl.priority);
    setTags(tpl.tags);
    setSubtasks(tpl.subtasks || []);
    setActivePopover(null);
    setTimeout(() => inputRef.current?.focus(), 20);
  };

  const handleAttachImage = (e: React.FormEvent) => {
    e.preventDefault();
    const safeUrl = sanitizeImageUrl(imageUrlInput);
    if (!safeUrl) {
      setImageUrlError('Enter a valid http:// or https:// image URL');
      return;
    }
    const cleanCaption = imageCaptionInput.trim().replace(/[\[\]]/g, '') || 'Attachment';
    const md = `![${cleanCaption}](${safeUrl})`;
    setAttachedImageMarkdown(md);
    setNotes((prev) => (prev ? `${prev}\n\n${md}` : md));
    setImageUrlInput('');
    setImageCaptionInput('');
    setImageUrlError('');
    setActivePopover(null);
  };

  const handleExpandToFullScreen = () => {
    const draft: MobileQuickAddDraft = {
      title: title.trim(),
      priority: priority === 'none' ? 'medium' : priority,
      dueDate,
      listId,
      tags,
      kind
    };
    setActivePopover(null);
    onClose();
    onExpandFullScreen(draft);
  };

  const handleSubmit = async () => {
    const trimmed = title.trim();
    if (!trimmed) {
      inputRef.current?.focus();
      return;
    }
    if (createTaskMutation.isPending) return;

    let effectivePriority = nlpDetected?.priority || priority;
    if (effectivePriority === 'none') {
      effectivePriority = 'none';
    }
    const effectiveDueDate = nlpDetected?.dueDate || dueDate;
    const effectiveTags = [...tags];
    if (nlpDetected?.tags) {
      nlpDetected.tags.forEach((tg) => {
        if (!effectiveTags.includes(tg)) effectiveTags.push(tg);
      });
    }

    const cleanedTitle =
      trimmed
        .replace(/!(urgent|high|med(?:ium)?|low|none)\b/gi, '')
        .replace(/#([a-zA-Z0-9_-]+)/g, '')
        .replace(/(?:^|\s)@today\b/gi, '')
        .replace(/(?:^|\s)@tomorrow\b/gi, '')
        .replace(/\s+/g, ' ')
        .trim() || trimmed;

    try {
      const created = await createTaskMutation.mutateAsync({
        title: cleanedTitle,
        priority: effectivePriority,
        kind,
        dueDate: effectiveDueDate || undefined,
        listId: listId || undefined,
        tags: effectiveTags,
        notes: notes.trim() || undefined,
        subtasks: subtasks.map((st) => ({ title: st, completed: false }))
      });

      toast.success(kind === 'NOTE' ? 'Note added' : 'Task added');
      if (onTaskCreated) onTaskCreated(created.id);
      onClose();
    } catch {
      toast.error('Could not save task');
    }
  };

  const allTagOptions = Array.from(new Set([...availableTags, ...tags]));
  const selectedList = lists.find((l) => l.id === listId);
  const todayIso = getIsoDate(0);
  const tomorrowIso = getIsoDate(1);
  const nextWeekIso = getIsoDate(7);
  const effectiveFlagColor = getPriorityColor(nlpDetected?.priority || priority);
  const canSend = title.trim().length > 0;

  // ── View 2: Settings (Edit Options) Screen (Screenshot 5) ───────
  if (view === 'settings') {
    return (
      <div
        role="dialog"
        aria-modal="true"
        aria-label="Quick Add Settings"
        className="fixed inset-0 z-50 md:hidden flex flex-col bg-background-full dark:bg-black text-text-primary"
      >
        {/* Top Navigation Bar */}
        <header className="flex min-h-14 items-center gap-2 px-2 border-b border-separator-border/60 shrink-0">
          <button
            type="button"
            onClick={() => setView('composer')}
            aria-label="Back to Quick Add"
            className="td-pressable flex size-11 items-center justify-center rounded-full text-text-primary active:bg-background-secondary-default"
          >
            <ArrowLeft className="size-5" />
          </button>
          <h1 className="text-lg font-semibold tracking-tight">Settings</h1>
        </header>

        <div className="flex-1 overflow-y-auto px-4 py-4 pb-10 space-y-5">
          {/* Live Preview Box */}
          <div className="rounded-2xl border border-separator-border/70 bg-background-primary-default dark:bg-[#1C1C1E] p-4 space-y-4">
            <div className="text-[15px] font-medium text-text-placeholder">
              What would you like to do?
            </div>

            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-3 overflow-x-auto py-1">
                {config.active.map((id) => (
                  <span
                    key={id}
                    className={cx(
                      'inline-flex items-center gap-1 shrink-0',
                      id === 'date' ? 'text-[#4D6BFE]' : 'text-text-secondary'
                    )}
                  >
                    {renderOptionGlyph(id, 'size-[18px]')}
                    {id === 'date' && (
                      <span className="text-xs font-semibold">Today</span>
                    )}
                  </span>
                ))}
                <MoreHorizontal className="size-[18px] text-text-secondary shrink-0" />
              </div>

              <span className="flex h-8 w-11 shrink-0 items-center justify-center rounded-full bg-[#24326B] text-[#7D96FF]">
                <SendHorizontal className="size-4" />
              </span>
            </div>
          </div>

          {/* Edit Options (Active) */}
          <div>
            <div className="px-1 pb-2 text-xs font-medium text-text-tertiary">
              Edit Options
            </div>
            <div className="rounded-2xl border border-separator-border/60 bg-background-primary-default dark:bg-[#141416] divide-y divide-separator-border/50 overflow-hidden">
              <DndContext
                sensors={sensors}
                collisionDetection={closestCenter}
                onDragEnd={handleDragEnd('active')}
              >
                <SortableContext
                  items={config.active}
                  strategy={verticalListSortingStrategy}
                >
                  {config.active.map((id, idx) => (
                    <SortableOptionRow
                      key={id}
                      id={id}
                      mode="active"
                      index={idx}
                      totalCount={config.active.length}
                      onToggle={handleToggleOption}
                      onMoveStep={(i, delta) => handleMoveStep('active', i, delta)}
                    />
                  ))}
                </SortableContext>
              </DndContext>
            </div>
          </div>

          {/* Centered More Divider + Inactive Options */}
          {config.inactive.length > 0 && (
            <div>
              <div className="flex items-center gap-3 px-2 py-2">
                <div className="h-px flex-1 bg-separator-border/60" />
                <span className="text-xs font-medium text-text-tertiary">More</span>
                <div className="h-px flex-1 bg-separator-border/60" />
              </div>

              <div className="mt-2 rounded-2xl border border-separator-border/60 bg-background-primary-default dark:bg-[#141416] divide-y divide-separator-border/50 overflow-hidden">
                <DndContext
                  sensors={sensors}
                  collisionDetection={closestCenter}
                  onDragEnd={handleDragEnd('inactive')}
                >
                  <SortableContext
                    items={config.inactive}
                    strategy={verticalListSortingStrategy}
                  >
                    {config.inactive.map((id, idx) => (
                      <SortableOptionRow
                        key={id}
                        id={id}
                        mode="inactive"
                        index={idx}
                        totalCount={config.inactive.length}
                        onToggle={handleToggleOption}
                        onMoveStep={(i, delta) => handleMoveStep('inactive', i, delta)}
                      />
                    ))}
                  </SortableContext>
                </DndContext>
              </div>
            </div>
          )}
        </div>
      </div>
    );
  }

  // ── View 1: Quick Add Bottom Sheet Composer (Screenshots 2, 3, 4) ──
  const renderToolbarOption = (id: QuickAddOptionId) => {
    const isActiveDate = id === 'date' && Boolean(dueDate);
    const isActivePriority = id === 'priority' && priority !== 'none';
    const isActiveTags = id === 'tag' && tags.length > 0;
    const isActiveNote = id === 'convert_note' && kind === 'NOTE';
    const isActiveImage = id === 'image' && Boolean(attachedImageMarkdown);

    const handlePress = () => {
      if (id === 'convert_note') {
        setKind((prev) => (prev === 'NOTE' ? 'TEXT' : 'NOTE'));
        setActivePopover(null);
        return;
      }
      if (id === 'fullscreen') {
        handleExpandToFullScreen();
        return;
      }
      setActivePopover((prev) => (prev === id ? null : id));
    };

    return (
      <button
        key={id}
        type="button"
        onClick={handlePress}
        aria-label={QUICK_ADD_OPTION_META[id].label}
        className={cx(
          'td-pressable flex min-h-11 min-w-11 shrink-0 items-center justify-center gap-1.5 rounded-xl px-2 text-sm font-medium transition-colors',
          isActiveDate || isActiveTags || isActiveNote || isActiveImage
            ? 'text-[#4D6BFE]'
            : 'text-text-secondary hover:text-text-primary'
        )}
      >
        {id === 'priority' ? (
          <Flag
            className="size-[19px]"
            style={{
              color: isActivePriority ? effectiveFlagColor : undefined,
              fill: isActivePriority ? effectiveFlagColor : 'transparent'
            }}
          />
        ) : id === 'list' && selectedList && !selectedList.isInbox ? (
          <span
            className="size-2.5 rounded-full shrink-0"
            style={{ backgroundColor: selectedList.color }}
          />
        ) : (
          renderOptionGlyph(id, 'size-[19px]')
        )}

        {id === 'date' && dueDate && (
          <span className="text-[13px] font-semibold text-[#4D6BFE] whitespace-nowrap">
            {formatDateChipLabel(dueDate)}
          </span>
        )}

        {id === 'tag' && tags.length > 0 && (
          <span className="text-xs font-semibold tabular-nums text-[#4D6BFE]">
            {tags.length}
          </span>
        )}

        {id === 'list' && selectedList && !selectedList.isInbox && (
          <span className="max-w-20 truncate text-xs font-semibold text-text-primary">
            {selectedList.name}
          </span>
        )}
      </button>
    );
  };

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label="Quick Add Task"
      className="fixed inset-0 z-50 md:hidden flex flex-col justify-end"
    >
      {/* Dimmed Backdrop */}
      <div
        aria-hidden
        onClick={() => {
          if (activePopover) {
            setActivePopover(null);
          } else {
            onClose();
          }
        }}
        className="fixed inset-0 bg-black/60 transition-opacity"
      />

      {/* Bottom Composer Card */}
      <div
        onClick={(e) => {
          e.stopPropagation();
          if (activePopover) setActivePopover(null);
        }}
        className="td-popover-enter relative z-10 w-full rounded-t-2xl border-t border-separator-border/70 bg-background-primary-default dark:bg-[#1C1C1E] px-4 pt-4 pb-[max(1rem,env(safe-area-inset-bottom))] shadow-2xl"
      >
        {/* Contextual Draft Pills (Note mode / Image attached / Template subtasks) */}
        {(kind === 'NOTE' || attachedImageMarkdown || subtasks.length > 0 || tags.length > 0) && (
          <div className="mb-2 flex flex-wrap items-center gap-1.5">
            {kind === 'NOTE' && (
              <button
                type="button"
                onClick={() => setKind('TEXT')}
                className="inline-flex min-h-7 items-center gap-1 rounded-full bg-[#4D6BFE]/15 px-2.5 py-0.5 text-xs font-semibold text-[#4D6BFE]"
              >
                <StickyNote className="size-3" />
                <span>Note</span>
                <X className="size-3 opacity-75" />
              </button>
            )}
            {attachedImageMarkdown && (
              <button
                type="button"
                onClick={() => {
                  setNotes((prev) => prev.replace(attachedImageMarkdown, '').trim());
                  setAttachedImageMarkdown(null);
                }}
                className="inline-flex min-h-7 items-center gap-1 rounded-full bg-emerald-500/15 px-2.5 py-0.5 text-xs font-semibold text-emerald-500"
              >
                <ImageIcon className="size-3" />
                <span>Image attached</span>
                <X className="size-3 opacity-75" />
              </button>
            )}
            {subtasks.length > 0 && (
              <span className="inline-flex min-h-7 items-center rounded-full bg-background-secondary-default dark:bg-white/8 px-2.5 py-0.5 text-xs font-medium text-text-secondary">
                {subtasks.length} subtasks
              </span>
            )}
            {tags.map((tg) => (
              <button
                key={tg}
                type="button"
                onClick={() => handleToggleTag(tg)}
                className="inline-flex min-h-7 items-center gap-1 rounded-full bg-[#4D6BFE]/12 px-2.5 py-0.5 text-xs font-medium text-[#4D6BFE]"
              >
                <span>#{tg}</span>
                <X className="size-3 opacity-75" />
              </button>
            ))}
          </div>
        )}

        {/* Borderless Task Input */}
        <input
          ref={inputRef}
          type="text"
          value={title}
          onChange={(e) => setTitle(e.target.value)}
          onKeyDown={(e) => {
            if (e.key === 'Enter' && !e.shiftKey) {
              e.preventDefault();
              void handleSubmit();
            }
          }}
          placeholder="What would you like to do?"
          className="w-full bg-transparent py-1 text-base font-medium text-text-primary placeholder:text-text-placeholder focus:outline-none"
        />

        {/* Standalone Popovers triggered from toolbar OR More menu (Image / Template) */}
        <div
          onClick={(e) => e.stopPropagation()}
          className="relative mt-2 flex items-center justify-between gap-2"
        >
          {/* Customizable Active Options + More (•••) */}
          <div className="flex items-center gap-0.5 overflow-x-auto no-scrollbar">
            {config.active.map((id) => renderToolbarOption(id))}

            {/* ••• More Button */}
            <button
              type="button"
              aria-label="More quick add options"
              onClick={() =>
                setActivePopover((prev) => (prev === 'more' ? null : 'more'))
              }
              className={cx(
                'td-pressable flex min-h-11 min-w-11 shrink-0 items-center justify-center rounded-xl transition-colors',
                activePopover === 'more'
                  ? 'text-[#4D6BFE] bg-[#4D6BFE]/10'
                  : 'text-text-secondary hover:text-text-primary'
              )}
            >
              <MoreHorizontal className="size-5" />
            </button>
          </div>

          {/* Anchored Priority Popover (Screenshot 3) — outside overflow-x-auto */}
          {activePopover === 'priority' && (
            <div
              onClick={(e) => e.stopPropagation()}
              className="td-popover-enter absolute bottom-full left-4 mb-2 z-60 w-48 rounded-xl border border-separator-border bg-background-primary-default/95 dark:bg-[#242426]/95 backdrop-blur-xl p-1.5 shadow-xl"
            >
              {PRIORITY_MENU_ITEMS.map((item) => {
                const selected =
                  item.id === 'low'
                    ? priority === 'low' || priority === 'medium'
                    : priority === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => {
                      setPriority(item.id);
                      setActivePopover(null);
                    }}
                    className={cx(
                      'flex min-h-11 w-full items-center justify-between gap-3 rounded-lg px-3 text-left text-sm font-medium transition-colors',
                      selected
                        ? 'bg-background-secondary-default dark:bg-white/8 text-text-primary'
                        : 'text-text-primary hover:bg-background-secondary-default/70 dark:hover:bg-white/5'
                    )}
                  >
                    <span className="flex items-center gap-3">
                      <Flag
                        className="size-4 shrink-0"
                        style={{
                          color: item.colorHex,
                          fill: item.id !== 'none' ? item.colorHex : 'transparent'
                        }}
                      />
                      <span>{item.label}</span>
                    </span>
                    {selected && <Check className="size-4 text-[#4D6BFE]" />}
                  </button>
                );
              })}
            </div>
          )}

          {/* Anchored Date Popover — outside overflow-x-auto */}
          {activePopover === 'date' && (
            <div
              onClick={(e) => e.stopPropagation()}
              className="td-popover-enter absolute bottom-full left-0 mb-2 z-60 w-56 rounded-xl border border-separator-border bg-background-primary-default/95 dark:bg-[#242426]/95 backdrop-blur-xl p-2 shadow-xl space-y-1"
            >
              <button
                type="button"
                onClick={() => {
                  setDueDate(todayIso);
                  setActivePopover(null);
                }}
                className="flex min-h-11 w-full items-center justify-between rounded-lg px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <span>Today</span>
                {dueDate === todayIso && <Check className="size-4 text-[#4D6BFE]" />}
              </button>
              <button
                type="button"
                onClick={() => {
                  setDueDate(tomorrowIso);
                  setActivePopover(null);
                }}
                className="flex min-h-11 w-full items-center justify-between rounded-lg px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <span>Tomorrow</span>
                {dueDate === tomorrowIso && <Check className="size-4 text-[#4D6BFE]" />}
              </button>
              <button
                type="button"
                onClick={() => {
                  setDueDate(nextWeekIso);
                  setActivePopover(null);
                }}
                className="flex min-h-11 w-full items-center justify-between rounded-lg px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <span>Next Week</span>
                {dueDate === nextWeekIso && <Check className="size-4 text-[#4D6BFE]" />}
              </button>
              <div className="px-2 py-1">
                <input
                  type="date"
                  aria-label="Pick custom due date"
                  value={dueDate}
                  onChange={(e) => {
                    setDueDate(e.target.value);
                    setActivePopover(null);
                  }}
                  className="min-h-10 w-full rounded-lg border border-separator-border bg-background-secondary-default dark:bg-[#1C1C1E] px-2.5 text-sm text-text-primary focus:outline-none focus:border-[#4D6BFE]"
                />
              </div>
              {dueDate && (
                <button
                  type="button"
                  onClick={() => {
                    setDueDate('');
                    setActivePopover(null);
                  }}
                  className="flex min-h-11 w-full items-center rounded-lg px-3 text-sm font-medium text-rose-500 hover:bg-rose-500/10"
                >
                  No Date
                </button>
              )}
            </div>
          )}

          {/* Anchored Tag Popover — outside overflow-x-auto */}
          {activePopover === 'tag' && (
            <div
              onClick={(e) => e.stopPropagation()}
              className="td-popover-enter absolute bottom-full left-4 mb-2 z-60 w-64 rounded-xl border border-separator-border bg-background-primary-default/95 dark:bg-[#242426]/95 backdrop-blur-xl p-2.5 shadow-xl space-y-2.5"
            >
              <form onSubmit={handleAddTagSubmit} className="flex items-center gap-1.5">
                <input
                  type="text"
                  value={newTagText}
                  onChange={(e) => setNewTagText(e.target.value)}
                  placeholder="Add #tag..."
                  className="min-h-10 flex-1 min-w-0 rounded-lg border border-separator-border bg-background-secondary-default dark:bg-[#1C1C1E] px-2.5 text-sm text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-[#4D6BFE]"
                />
                <button
                  type="submit"
                  disabled={!newTagText.trim()}
                  aria-label="Add tag"
                  className="flex size-10 shrink-0 items-center justify-center rounded-lg bg-[#4D6BFE] text-white disabled:opacity-40"
                >
                  <Plus className="size-4" />
                </button>
              </form>

              {allTagOptions.length > 0 ? (
                <div className="flex flex-wrap gap-1.5 max-h-36 overflow-y-auto">
                  {allTagOptions.map((tg) => {
                    const selected = tags.includes(tg);
                    return (
                      <button
                        key={tg}
                        type="button"
                        onClick={() => handleToggleTag(tg)}
                        className={cx(
                          'min-h-9 rounded-full border px-3 py-1 text-xs font-medium transition-colors',
                          selected
                            ? 'border-[#4D6BFE]/40 bg-[#4D6BFE]/15 text-[#4D6BFE]'
                            : 'border-separator-border bg-background-secondary-default dark:bg-[#1C1C1E] text-text-secondary'
                        )}
                      >
                        #{tg}
                      </button>
                    );
                  })}
                </div>
              ) : (
                <p className="text-xs text-text-tertiary px-1">Type a tag name above.</p>
              )}
            </div>
          )}

          {/* Anchored List Popover — outside overflow-x-auto */}
          {activePopover === 'list' && (
            <div
              onClick={(e) => e.stopPropagation()}
              className="td-popover-enter absolute bottom-full left-8 mb-2 z-60 w-56 max-h-60 overflow-y-auto rounded-xl border border-separator-border bg-background-primary-default/95 dark:bg-[#242426]/95 backdrop-blur-xl p-1.5 shadow-xl space-y-0.5"
            >
              <button
                type="button"
                onClick={() => {
                  setListId(null);
                  setActivePopover(null);
                }}
                className="flex min-h-11 w-full items-center justify-between gap-2 rounded-lg px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <span className="flex items-center gap-2.5">
                  <Inbox className="size-4 text-text-secondary" />
                  <span>Inbox</span>
                </span>
                {!listId && <Check className="size-4 text-[#4D6BFE]" />}
              </button>
              {lists
                .filter((l) => !l.isInbox)
                .map((l) => (
                  <button
                    key={l.id}
                    type="button"
                    onClick={() => {
                      setListId(l.id);
                      setActivePopover(null);
                    }}
                    className="flex min-h-11 w-full items-center justify-between gap-2 rounded-lg px-3 text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
                  >
                    <span className="flex items-center gap-2.5 min-w-0">
                      <span
                        className="size-2.5 rounded-full shrink-0"
                        style={{ backgroundColor: l.color }}
                      />
                      <span className="truncate">{l.name}</span>
                    </span>
                    {listId === l.id && <Check className="size-4 text-[#4D6BFE] shrink-0" />}
                  </button>
                ))}
            </div>
          )}

          {/* More Popover (Screenshot 4) — outside overflow-x-auto */}
          {activePopover === 'more' && (
            <div className="td-popover-enter absolute bottom-full right-12 mb-2 z-60 w-52 rounded-xl border border-separator-border bg-background-primary-default/95 dark:bg-[#242426]/95 backdrop-blur-xl p-1.5 shadow-xl">
              <button
                type="button"
                onClick={() => setActivePopover('image')}
                className="flex min-h-11 w-full items-center gap-3 rounded-lg px-3 text-left text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <ImageIcon className="size-4 text-text-secondary" />
                <span>Image</span>
              </button>
              <button
                type="button"
                onClick={() => setActivePopover('template')}
                className="flex min-h-11 w-full items-center gap-3 rounded-lg px-3 text-left text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <FileCode2 className="size-4 text-text-secondary" />
                <span>Template</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  setKind((prev) => (prev === 'NOTE' ? 'TEXT' : 'NOTE'));
                  setActivePopover(null);
                }}
                className="flex min-h-11 w-full items-center justify-between gap-3 rounded-lg px-3 text-left text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <span className="flex items-center gap-3">
                  <StickyNote className="size-4 text-text-secondary" />
                  <span>{kind === 'NOTE' ? 'Convert to Task' : 'Convert to Note'}</span>
                </span>
                {kind === 'NOTE' && <Check className="size-4 text-[#4D6BFE]" />}
              </button>
              <button
                type="button"
                onClick={handleExpandToFullScreen}
                className="flex min-h-11 w-full items-center gap-3 rounded-lg px-3 text-left text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <Maximize2 className="size-4 text-text-secondary" />
                <span>Full-Screen</span>
              </button>

              <div className="my-1 h-px bg-separator-border/60" />

              <button
                type="button"
                onClick={() => {
                  setActivePopover(null);
                  setView('settings');
                }}
                className="flex min-h-11 w-full items-center gap-3 rounded-lg px-3 text-left text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
              >
                <Settings2 className="size-4 text-text-secondary" />
                <span>Settings</span>
              </button>
            </div>
          )}

          {/* Image URL Safe Attachment Popover */}
          {activePopover === 'image' && (
            <form
              onSubmit={handleAttachImage}
              className="td-popover-enter absolute bottom-full left-0 right-0 mb-2 z-60 rounded-xl border border-separator-border bg-background-primary-default/95 dark:bg-[#242426]/95 backdrop-blur-xl p-3 shadow-xl space-y-2.5"
            >
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-text-primary">
                  Attach Image URL
                </span>
                <button
                  type="button"
                  aria-label="Close image attachment"
                  onClick={() => setActivePopover(null)}
                  className="p-1 text-text-tertiary hover:text-text-primary"
                >
                  <X className="size-4" />
                </button>
              </div>
              <input
                type="url"
                value={imageUrlInput}
                onChange={(e) => {
                  setImageUrlInput(e.target.value);
                  setImageUrlError('');
                }}
                placeholder="https://example.com/image.png"
                className="min-h-10 w-full rounded-lg border border-separator-border bg-background-secondary-default dark:bg-[#1C1C1E] px-2.5 text-sm text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-[#4D6BFE]"
              />
              <input
                type="text"
                value={imageCaptionInput}
                onChange={(e) => setImageCaptionInput(e.target.value)}
                placeholder="Caption (optional)"
                className="min-h-10 w-full rounded-lg border border-separator-border bg-background-secondary-default dark:bg-[#1C1C1E] px-2.5 text-sm text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-[#4D6BFE]"
              />
              {imageUrlError && (
                <p className="text-xs font-medium text-rose-500">{imageUrlError}</p>
              )}
              <button
                type="submit"
                className="min-h-11 w-full rounded-xl bg-[#4D6BFE] text-sm font-semibold text-white active:opacity-90"
              >
                Attach Image
              </button>
            </form>
          )}

          {/* Template Picker Popover */}
          {activePopover === 'template' && (
            <div className="td-popover-enter absolute bottom-full left-0 right-0 mb-2 z-60 rounded-xl border border-separator-border bg-background-primary-default/95 dark:bg-[#242426]/95 backdrop-blur-xl p-1.5 shadow-xl space-y-0.5">
              <div className="flex items-center justify-between px-3 py-1.5">
                <span className="text-xs font-semibold text-text-tertiary">
                  Templates
                </span>
                <button
                  type="button"
                  aria-label="Close templates"
                  onClick={() => setActivePopover(null)}
                  className="p-1 text-text-tertiary hover:text-text-primary"
                >
                  <X className="size-4" />
                </button>
              </div>
              {QUICK_ADD_TEMPLATES.map((tpl) => (
                <button
                  key={tpl.id}
                  type="button"
                  onClick={() => handleApplyTemplate(tpl)}
                  className="flex min-h-11 w-full items-center justify-between gap-2 rounded-lg px-3 text-left text-sm font-medium text-text-primary hover:bg-background-secondary-default dark:hover:bg-white/5"
                >
                  <span className="truncate">{tpl.label}</span>
                  <span className="text-xs font-mono uppercase text-text-tertiary shrink-0">
                    {tpl.priority}
                  </span>
                </button>
              ))}
            </div>
          )}

          {/* Circular #4D6BFE Send / Voice Button (Screenshots 2 & 5) */}
          <button
            type="button"
            disabled={createTaskMutation.isPending}
            onClick={() => {
              if (canSend) {
                void handleSubmit();
              } else {
                inputRef.current?.focus();
              }
            }}
            aria-label={canSend ? 'Create task' : 'Focus task title input'}
            className={cx(
              'td-pressable flex size-11 shrink-0 items-center justify-center rounded-full transition-colors',
              canSend
                ? 'bg-[#4D6BFE] text-white shadow-sm'
                : 'text-text-secondary hover:text-text-primary hover:bg-background-secondary-default/70'
            )}
          >
            {canSend ? (
              <SendHorizontal className="size-5" />
            ) : (
              <Mic className="size-5" />
            )}
          </button>
        </div>
      </div>
    </div>
  );
};
