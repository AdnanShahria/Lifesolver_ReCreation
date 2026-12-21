import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  Archive,
  ArchiveRestore,
  BookmarkCheck,
  Check,
  CheckSquare,
  ChevronDown,
  ChevronRight,
  FileText,
  Palette,
  Pin,
  Plus,
  RotateCcw,
  Sparkles,
  Tag,
  Trash2,
  X,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { Chip } from '@/components/base/badges/chip';
import { useAuth } from '../../_core/AuthContext';
import { clearDraft, loadDraft, saveDraft } from '../../_core/offline/draftStore';
import type {
  ChecklistItem,
  CreateNoteInput,
  NoteColorKey,
  NoteItem,
  NoteType,
  UpdateNoteInput,
} from '../types';
import { NOTE_COLOR_STYLES, getNoteColorStyle } from '../types';
import { CornerZoomPill } from './MindToolIcons';
import { MultiCanvasMarkers } from './MultiCanvasMarkers';

interface KeepNoteModalProps {
  isOpen: boolean;
  note: NoteItem | null;
  initialMode?: 'note' | 'checklist';
  defaultFolderId?: string | null;
  onClose: () => void;
  onCreate: (input: CreateNoteInput) => Promise<NoteItem>;
  onUpdate: (id: string, data: UpdateNoteInput) => Promise<NoteItem>;
  onDeleteForever: (id: string) => Promise<unknown>;
  onSummarize: (id: string, extraText?: string) => Promise<{
    summary: string;
    generatedBy: 'ai' | 'extractive';
    note: NoteItem;
  }>;
}

export const KeepNoteModal: React.FC<KeepNoteModalProps> = ({
  isOpen,
  note,
  initialMode = 'note',
  defaultFolderId = null,
  onClose,
  onCreate,
  onUpdate,
  onDeleteForever,
  onSummarize,
}) => {
  const { user } = useAuth();
  const [noteId, setNoteId] = useState<string | null>(null);
  const [title, setTitle] = useState('');
  const [content, setContent] = useState('');
  const [noteType, setNoteType] = useState<NoteType>('note');
  const [checklist, setChecklist] = useState<ChecklistItem[]>([]);
  const [newCheckText, setNewCheckText] = useState('');
  const [showCompleted, setShowCompleted] = useState(true);
  const [color, setColor] = useState<string>('default');
  const [tags, setTags] = useState<string[]>([]);
  const [tagInput, setTagInput] = useState('');
  const [isPinned, setIsPinned] = useState(false);
  const [isImportant, setIsImportant] = useState(false);
  const [isArchived, setIsArchived] = useState(false);
  const [isTrashed, setIsTrashed] = useState(false);
  const [aiSummary, setAiSummary] = useState<string | null>(null);

  const [showColorMenu, setShowColorMenu] = useState(false);
  const [showTagInput, setShowTagInput] = useState(false);
  const [isSaving, setIsSaving] = useState(false);
  const [isSummarizing, setIsSummarizing] = useState(false);
  const [noteZoom, setNoteZoom] = useState(1);

  const initialSnapshotRef = useRef<string>('');
  const newCheckInputRef = useRef<HTMLInputElement | null>(null);
  const draftHydratedRef = useRef(false);

  const draftStorageKey = `keep-note:${user?.id || 'guest'}:${note?.id || noteId || 'new'}`;

  useEffect(() => {
    if (!isOpen) {
      draftHydratedRef.current = false;
      return;
    }
    let cancelled = false;

    if (note) {
      setNoteId(note.id);
      setTitle(note.title || '');
      setContent(note.content || '');
      setNoteType(note.noteType === 'checklist' ? 'checklist' : 'note');
      setChecklist(Array.isArray(note.checklist) ? note.checklist : []);
      setColor(note.color || 'default');
      setTags(Array.isArray(note.tags) ? note.tags : []);
      setIsPinned(Boolean(note.isPinned));
      setIsImportant(Boolean(note.isImportant));
      setIsArchived(Boolean(note.isArchived));
      setIsTrashed(Boolean(note.isTrashed));
      setAiSummary(note.aiSummary ?? null);
      initialSnapshotRef.current = JSON.stringify({
        title: note.title || '',
        content: note.content || '',
        noteType: note.noteType === 'checklist' ? 'checklist' : 'note',
        checklist: note.checklist || [],
        color: note.color || 'default',
        tags: note.tags || [],
        isPinned: Boolean(note.isPinned),
        isImportant: Boolean(note.isImportant),
        isArchived: Boolean(note.isArchived),
      });
    } else {
      setNoteId(null);
      setTitle('');
      setContent('');
      setNoteType(initialMode);
      setChecklist([]);
      setColor('default');
      setTags([]);
      setIsPinned(false);
      setIsImportant(false);
      setIsArchived(false);
      setIsTrashed(false);
      setAiSummary(null);
      initialSnapshotRef.current = '';
    }
    setNewCheckText('');
    setTagInput('');
    setShowColorMenu(false);
    setShowTagInput(false);
    setShowCompleted(true);

    // Recover unsaved local draft if newer than server note (resilient across restarts/offline crashes)
    const key = `keep-note:${user?.id || 'guest'}:${note?.id || 'new'}`;
    void loadDraft<{
      title?: string;
      content?: string;
      noteType?: NoteType;
      checklist?: ChecklistItem[];
      color?: string;
      tags?: string[];
      isPinned?: boolean;
      isImportant?: boolean;
      isArchived?: boolean;
    }>(key).then((stored) => {
      if (cancelled) return;
      draftHydratedRef.current = true;
      if (!stored?.data) return;
      const serverUpdatedMs = note?.updatedAt ? Date.parse(note.updatedAt) : 0;
      if (!note || stored.updatedAt > serverUpdatedMs) {
        if (stored.data.title !== undefined) setTitle(stored.data.title);
        if (stored.data.content !== undefined) setContent(stored.data.content);
        if (stored.data.noteType) setNoteType(stored.data.noteType);
        if (Array.isArray(stored.data.checklist)) setChecklist(stored.data.checklist);
        if (stored.data.color) setColor(stored.data.color);
        if (Array.isArray(stored.data.tags)) setTags(stored.data.tags);
        if (stored.data.isPinned !== undefined) setIsPinned(stored.data.isPinned);
        if (stored.data.isImportant !== undefined) setIsImportant(stored.data.isImportant);
        if (stored.data.isArchived !== undefined) setIsArchived(stored.data.isArchived);
      }
    });

    return () => {
      cancelled = true;
    };
  }, [isOpen, note, initialMode, user?.id]);

  // Continuous 250ms local draft autosave while typing
  useEffect(() => {
    if (!isOpen || !draftHydratedRef.current) return;
    const timer = setTimeout(() => {
      const hasAny =
        title.trim().length > 0 ||
        content.trim().length > 0 ||
        checklist.length > 0 ||
        tags.length > 0;
      if (!hasAny) return;
      void saveDraft(draftStorageKey, {
        title,
        content,
        noteType,
        checklist,
        color,
        tags,
        isPinned,
        isImportant,
        isArchived,
      });
    }, 250);
    return () => clearTimeout(timer);
  }, [
    isOpen,
    draftStorageKey,
    title,
    content,
    noteType,
    checklist,
    color,
    tags,
    isPinned,
    isImportant,
    isArchived,
  ]);

  const activeItems = useMemo(
    () => checklist.filter((item) => !item.checked),
    [checklist],
  );
  const completedItems = useMemo(
    () => checklist.filter((item) => item.checked),
    [checklist],
  );
  const totalCount = checklist.length;
  const doneCount = completedItems.length;
  const progressPct = totalCount > 0 ? Math.round((doneCount / totalCount) * 100) : 0;

  if (!isOpen) return null;

  const hasContent = () => {
    const cleanChecklist = checklist.filter((i) => i.text.trim().length > 0);
    return (
      title.trim().length > 0 ||
      content.trim().length > 0 ||
      cleanChecklist.length > 0 ||
      tags.length > 0
    );
  };

  const persistIfNeeded = async (): Promise<NoteItem | null> => {
    const cleanChecklist = checklist
      .map((item) => ({ ...item, text: item.text.trim() }))
      .filter((item) => item.text.length > 0);

    if (!noteId) {
      if (!hasContent()) return null;
      setIsSaving(true);
      try {
        const created = await onCreate({
          title: title.trim() || (noteType === 'checklist' ? 'Untitled Checklist' : 'Untitled Note'),
          content,
          noteType,
          folderId: defaultFolderId ?? null,
          checklist: cleanChecklist,
          color,
          tags,
          isPinned,
          isImportant,
        });
        setNoteId(created.id);
        void clearDraft(draftStorageKey);
        return created;
      } finally {
        setIsSaving(false);
      }
    }

    const currentSnapshot = JSON.stringify({
      title,
      content,
      noteType,
      checklist: cleanChecklist,
      color,
      tags,
      isPinned,
      isImportant,
      isArchived,
    });
    if (currentSnapshot === initialSnapshotRef.current) {
      return note;
    }

    setIsSaving(true);
    try {
      const updated = await onUpdate(noteId, {
        title: title.trim() || (noteType === 'checklist' ? 'Untitled Checklist' : 'Untitled Note'),
        content,
        noteType,
        checklist: cleanChecklist,
        color,
        tags,
        isPinned,
        isImportant,
        isArchived,
      });
      initialSnapshotRef.current = currentSnapshot;
      void clearDraft(draftStorageKey);
      return updated;
    } finally {
      setIsSaving(false);
    }
  };

  const handleClose = async () => {
    await persistIfNeeded();
    onClose();
  };

  const handleAddChecklistItem = () => {
    const text = newCheckText.trim();
    if (!text) return;
    setChecklist((prev) => [
      ...prev,
      { id: crypto.randomUUID(), text, checked: false },
    ]);
    setNewCheckText('');
    requestAnimationFrame(() => newCheckInputRef.current?.focus());
  };

  const handleToggleChecklistItem = (id: string) => {
    setChecklist((prev) =>
      prev.map((row) => (row.id === id ? { ...row, checked: !row.checked } : row)),
    );
  };

  const handleUpdateChecklistItemText = (id: string, text: string) => {
    setChecklist((prev) =>
      prev.map((row) => (row.id === id ? { ...row, text } : row)),
    );
  };

  const handleDeleteChecklistItem = (id: string) => {
    setChecklist((prev) => prev.filter((row) => row.id !== id));
  };

  const handleAddTag = (e: React.FormEvent) => {
    e.preventDefault();
    const cleaned = tagInput.trim().replace(/^#/, '');
    if (!cleaned) return;
    if (!tags.some((t) => t.toLowerCase() === cleaned.toLowerCase())) {
      setTags((prev) => [...prev, cleaned]);
    }
    setTagInput('');
  };

  const handleRunSummarize = async () => {
    if (isSummarizing) return;
    if (!noteId && !hasContent()) return;
    setIsSummarizing(true);
    try {
      const saved = await persistIfNeeded();
      const targetId = saved?.id ?? noteId;
      if (!targetId) return;
      const res = await onSummarize(targetId);
      setAiSummary(res.summary);
    } finally {
      setIsSummarizing(false);
    }
  };

  const colorStyle = getNoteColorStyle(color);

  const renderChecklistRow = (item: ChecklistItem, isCompletedRow: boolean) => (
    <div
      key={item.id}
      className={cx(
        'group flex items-center gap-3 rounded-xl border px-3 py-2 transition-all',
        isCompletedRow
          ? 'border-slate-200/70 bg-slate-100/70 opacity-70 hover:opacity-95 dark:border-white/8 dark:bg-white/[0.025]'
          : 'border-slate-200 bg-slate-50/90 hover:border-cyan-400/50 dark:border-white/10 dark:bg-white/[0.04] dark:hover:border-cyan-400/35',
      )}
    >
      <button
        type="button"
        role="checkbox"
        aria-checked={item.checked}
        onClick={() => handleToggleChecklistItem(item.id)}
        className={cx(
          'flex size-5 shrink-0 items-center justify-center rounded-md border-2 transition-all duration-150 active:scale-90',
          item.checked
            ? 'border-emerald-400 bg-gradient-to-br from-emerald-500 to-cyan-500 text-white shadow-xs shadow-emerald-500/30'
            : 'border-slate-300 bg-white hover:border-cyan-500 dark:border-white/25 dark:bg-white/[0.03] dark:hover:border-cyan-400',
        )}
      >
        {item.checked && <Check className="size-3.5 stroke-[2.8]" />}
      </button>

      <input
        type="text"
        value={item.text}
        onChange={(e) => handleUpdateChecklistItemText(item.id, e.target.value)}
        placeholder="Checklist item..."
        className={cx(
          'min-w-0 flex-1 bg-transparent text-sm outline-none',
          isCompletedRow
            ? 'line-through text-slate-400 dark:text-slate-400'
            : 'font-medium text-slate-900 dark:text-slate-100',
        )}
      />

      <button
        type="button"
        aria-label="Delete checklist item"
        onClick={() => handleDeleteChecklistItem(item.id)}
        className="opacity-0 group-hover:opacity-100 flex size-6 shrink-0 items-center justify-center rounded-lg text-slate-400 hover:bg-rose-500/15 hover:text-rose-500 dark:text-slate-400 dark:hover:text-rose-400 transition-all"
      >
        <X className="size-3.5" />
      </button>
    </div>
  );

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 p-3 sm:p-4 backdrop-blur-sm"
      onClick={handleClose}
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className={cx(
          'relative flex max-h-[88dvh] w-full max-w-xl flex-col overflow-hidden rounded-2xl border shadow-2xl backdrop-blur-2xl transition-colors td-popover-enter',
          colorStyle.modalBg,
          colorStyle.modalBorder,
        )}
      >
        {/* Top Header */}
        <div className="flex items-center gap-2.5 px-5 pt-4 pb-2.5">
          <input
            type="text"
            value={title}
            onChange={(e) => setTitle(e.target.value)}
            placeholder={noteType === 'checklist' ? 'Checklist title...' : 'Note title...'}
            autoFocus
            className="min-w-0 flex-1 bg-transparent text-lg font-semibold tracking-tight text-slate-900 outline-none placeholder:text-slate-400 dark:text-white dark:placeholder:text-slate-500"
          />

          {noteType === 'checklist' && (
            <span className="shrink-0 inline-flex items-center gap-1.5 rounded-full border border-emerald-500/30 bg-emerald-500/12 px-2.5 py-1 text-[11px] font-semibold text-emerald-700 tabular-nums dark:border-emerald-400/30 dark:bg-emerald-500/15 dark:text-emerald-300">
              <span>
                {doneCount} / {totalCount} Done
              </span>
              <span className="opacity-60">•</span>
              <span>{progressPct}%</span>
            </span>
          )}

          <button
            type="button"
            onClick={() => setIsPinned((p) => !p)}
            title={isPinned ? 'Unpin note' : 'Pin note'}
            className={cx(
              'flex size-8 shrink-0 items-center justify-center rounded-xl transition-colors',
              isPinned
                ? 'bg-blue-500/18 text-blue-600 dark:bg-blue-500/20 dark:text-blue-400'
                : 'text-slate-500 hover:bg-slate-100 hover:text-slate-900 dark:text-slate-400 dark:hover:bg-white/10 dark:hover:text-white',
            )}
          >
            <Pin className={cx('size-4', isPinned && 'fill-current')} />
          </button>

          <button
            type="button"
            onClick={handleClose}
            title="Save & Close"
            className="flex size-8 shrink-0 items-center justify-center rounded-xl text-slate-500 hover:bg-slate-100 hover:text-slate-900 dark:text-slate-400 dark:hover:bg-white/10 dark:hover:text-white"
          >
            <X className="size-4" />
          </button>
        </div>

        {/* Thin Emerald/Cyan Progress Bar right under the header in Checklist mode */}
        {noteType === 'checklist' && (
          <div className="px-5 pb-2">
            <div className="h-1.5 w-full overflow-hidden rounded-full bg-slate-200 dark:bg-white/10">
              <div
                className="h-full rounded-full bg-gradient-to-r from-emerald-400 via-teal-400 to-cyan-400 transition-all duration-300"
                style={{ width: `${progressPct}%` }}
              />
            </div>
          </div>
        )}

        {/* Body */}
        <div className="relative flex-1 overflow-y-auto px-5 py-2.5 space-y-3.5 custom-scrollbar">
          {/* Unlimited Multi-Canvas & Rounded Note Markers on every Note page */}
          <div className="flex flex-wrap items-center justify-between gap-2">
            <MultiCanvasMarkers
              scopeKey={`note:${noteId || note?.id || 'draft'}`}
              label="Marks"
              compact
            />
            <CornerZoomPill
              zoom={noteZoom}
              min={0.75}
              max={2.0}
              step={0.15}
              onChange={setNoteZoom}
              onFit={() => setNoteZoom(1)}
            />
          </div>

          <div
            style={{ fontSize: `${Math.round(noteZoom * 100)}%` }}
            className="space-y-3.5 transition-all duration-100"
          >
          {noteType === 'checklist' && (
            <div className="space-y-2">
              {/* Active Unchecked Checklist Items */}
              {activeItems.length > 0 && (
                <div className="space-y-1.5">
                  {activeItems.map((item) => renderChecklistRow(item, false))}
                </div>
              )}

              {/* Add Checklist Item Glass Pill Bar */}
              <div className="flex items-center gap-2.5 rounded-xl border border-dashed border-slate-300 bg-slate-50/70 px-3 py-2 transition-colors focus-within:border-cyan-500 focus-within:bg-white dark:border-white/15 dark:bg-white/[0.03] dark:focus-within:border-cyan-400/60 dark:focus-within:bg-white/[0.06]">
                <Plus className="size-4 shrink-0 text-cyan-600 dark:text-cyan-400" />
                <input
                  ref={newCheckInputRef}
                  type="text"
                  value={newCheckText}
                  onChange={(e) => setNewCheckText(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter') {
                      e.preventDefault();
                      handleAddChecklistItem();
                    }
                  }}
                  placeholder="+ Add checklist item (press Enter)..."
                  className="min-w-0 flex-1 bg-transparent text-sm text-slate-900 outline-none placeholder:text-slate-400 dark:text-slate-100 dark:placeholder:text-slate-500"
                />
                {newCheckText.trim() && (
                  <button
                    type="button"
                    onClick={handleAddChecklistItem}
                    className="rounded-lg bg-[#1d63ff] px-2.5 py-1 text-xs font-semibold text-white hover:bg-blue-500"
                  >
                    Add
                  </button>
                )}
              </div>

              {/* Visually Separated Collapsible Completed List */}
              {completedItems.length > 0 && (
                <div className="pt-2 border-t border-slate-200 dark:border-white/10 space-y-2">
                  <button
                    type="button"
                    onClick={() => setShowCompleted((v) => !v)}
                    className="flex w-full items-center justify-between rounded-lg px-1.5 py-1 text-xs font-semibold text-slate-500 hover:text-slate-800 dark:text-slate-400 dark:hover:text-slate-200"
                  >
                    <span className="flex items-center gap-1.5">
                      {showCompleted ? (
                        <ChevronDown className="size-3.5" />
                      ) : (
                        <ChevronRight className="size-3.5" />
                      )}
                      <span>Completed ({completedItems.length})</span>
                    </span>
                    <span className="text-[11px] font-normal opacity-75">
                      {showCompleted ? 'Hide' : 'Show'}
                    </span>
                  </button>

                  {showCompleted && (
                    <div className="space-y-1.5">
                      {completedItems.map((item) => renderChecklistRow(item, true))}
                    </div>
                  )}
                </div>
              )}
            </div>
          )}

          <textarea
            value={content}
            onChange={(e) => setContent(e.target.value)}
            placeholder={
              noteType === 'checklist'
                ? 'Optional checklist notes or context...'
                : 'Write your thoughts, formulas, or study notes...'
            }
            rows={noteType === 'checklist' ? 3 : 8}
            className="w-full resize-none bg-transparent text-sm text-slate-800 outline-none placeholder:text-slate-400 leading-relaxed dark:text-slate-100 dark:placeholder:text-slate-500"
          />
          </div>

          {/* Tags Chips */}
          {(tags.length > 0 || showTagInput) && (
            <div className="flex flex-wrap items-center gap-1.5 pt-1">
              {tags.map((tg) => (
                <Chip
                  key={tg}
                  variant="caption"
                  color="purple"
                  className="gap-1 pe-1"
                >
                  <span>#{tg}</span>
                  <button
                    type="button"
                    onClick={() =>
                      setTags((prev) => prev.filter((item) => item !== tg))
                    }
                    className="rounded-full p-0.5 hover:bg-black/10 dark:hover:bg-white/10"
                  >
                    <X className="size-3" />
                  </button>
                </Chip>
              ))}
              {showTagInput && (
                <form onSubmit={handleAddTag} className="inline-flex items-center gap-1">
                  <input
                    autoFocus
                    type="text"
                    value={tagInput}
                    onChange={(e) => setTagInput(e.target.value)}
                    placeholder="Add tag..."
                    className="w-28 rounded-lg border border-slate-300 bg-slate-50 px-2 py-0.5 text-xs text-slate-900 outline-none focus:border-blue-500 dark:border-white/15 dark:bg-white/5 dark:text-slate-100"
                  />
                </form>
              )}
            </div>
          )}

          {/* AI Summary Box */}
          {aiSummary && (
            <div className="rounded-xl border border-indigo-400/30 bg-indigo-500/10 p-3 space-y-1">
              <div className="flex items-center gap-1.5 text-xs font-semibold text-indigo-600 dark:text-indigo-300">
                <Sparkles className="size-3.5" />
                <span>AI Summary</span>
              </div>
              <p className="whitespace-pre-wrap text-xs text-slate-700 dark:text-slate-200 leading-relaxed">
                {aiSummary}
              </p>
            </div>
          )}
        </div>

        {/* Bottom Action Toolbar */}
        <div className="relative flex flex-wrap items-center justify-between gap-2 border-t border-slate-200 bg-slate-50/80 px-4 py-2.5 dark:border-white/10 dark:bg-black/25">
          <div className="flex flex-wrap items-center gap-1">
            {/* Color Palette */}
            <div className="relative">
              <button
                type="button"
                onClick={() => setShowColorMenu((s) => !s)}
                title="Note color"
                className="flex size-8 items-center justify-center rounded-xl text-slate-600 hover:bg-slate-200/70 hover:text-slate-900 dark:text-slate-300 dark:hover:bg-white/10 dark:hover:text-white"
              >
                <Palette className="size-4" />
              </button>
              {showColorMenu && (
                <div className="absolute bottom-full left-0 mb-2 flex items-center gap-1.5 rounded-2xl border border-slate-200 bg-white p-2 shadow-2xl z-20 dark:border-white/15 dark:bg-[#161b29] td-popover-enter">
                  {(Object.keys(NOTE_COLOR_STYLES) as NoteColorKey[]).map((key) => (
                    <button
                      key={key}
                      type="button"
                      title={NOTE_COLOR_STYLES[key].label}
                      onClick={() => {
                        setColor(key);
                        setShowColorMenu(false);
                      }}
                      className={cx(
                        'size-5 rounded-full border border-black/20 dark:border-white/25 transition-transform hover:scale-110',
                        NOTE_COLOR_STYLES[key].dot,
                        color === key && 'ring-2 ring-blue-500 ring-offset-2 ring-offset-white dark:ring-offset-[#161b29]',
                      )}
                    />
                  ))}
                </div>
              )}
            </div>

            {/* Toggle Checklist / Text */}
            <button
              type="button"
              onClick={() =>
                setNoteType((t) => (t === 'checklist' ? 'note' : 'checklist'))
              }
              title={
                noteType === 'checklist' ? 'Switch to text note' : 'Switch to checklist'
              }
              className={cx(
                'flex size-8 items-center justify-center rounded-xl transition-colors',
                noteType === 'checklist'
                  ? 'bg-emerald-500/15 text-emerald-600 dark:text-emerald-400'
                  : 'text-slate-600 hover:bg-slate-200/70 hover:text-slate-900 dark:text-slate-300 dark:hover:bg-white/10 dark:hover:text-white',
              )}
            >
              {noteType === 'checklist' ? (
                <FileText className="size-4" />
              ) : (
                <CheckSquare className="size-4" />
              )}
            </button>

            {/* Tags */}
            <button
              type="button"
              onClick={() => setShowTagInput((s) => !s)}
              title="Add tags"
              className={cx(
                'flex size-8 items-center justify-center rounded-xl transition-colors',
                showTagInput
                  ? 'bg-blue-500/15 text-blue-600 dark:text-blue-400'
                  : 'text-slate-600 hover:bg-slate-200/70 hover:text-slate-900 dark:text-slate-300 dark:hover:bg-white/10 dark:hover:text-white',
              )}
            >
              <Tag className="size-4" />
            </button>

            {/* Mark Important */}
            <button
              type="button"
              onClick={() => setIsImportant((v) => !v)}
              title={isImportant ? 'Unmark Important' : 'Mark Important'}
              className={cx(
                'flex items-center gap-1 rounded-xl px-2.5 h-8 text-xs font-semibold transition-colors',
                isImportant
                  ? 'bg-amber-500/18 text-amber-600 dark:text-amber-300 border border-amber-400/30'
                  : 'text-slate-600 hover:bg-slate-200/70 hover:text-slate-900 dark:text-slate-300 dark:hover:bg-white/10 dark:hover:text-white',
              )}
            >
              <BookmarkCheck className="size-3.5" />
              <span className="hidden sm:inline">Important</span>
            </button>

            {/* AI Summarize */}
            <button
              type="button"
              disabled={isSummarizing || (!noteId && !hasContent())}
              onClick={handleRunSummarize}
              title="AI Summarize"
              className="flex items-center gap-1 rounded-xl px-2.5 h-8 text-xs font-semibold text-indigo-600 hover:bg-indigo-500/12 disabled:opacity-40 transition-colors dark:text-indigo-300 dark:hover:bg-indigo-500/20"
            >
              <Sparkles className={cx('size-3.5', isSummarizing && 'animate-spin')} />
              <span className="hidden sm:inline">
                {isSummarizing ? 'Summarizing...' : 'AI Summarize'}
              </span>
            </button>

            {/* Pin button in toolbar too */}
            <button
              type="button"
              onClick={() => setIsPinned((p) => !p)}
              title={isPinned ? 'Unpin' : 'Pin'}
              className={cx(
                'hidden sm:flex size-8 items-center justify-center rounded-xl transition-colors',
                isPinned
                  ? 'bg-blue-500/15 text-blue-600 dark:text-blue-400'
                  : 'text-slate-600 hover:bg-slate-200/70 hover:text-slate-900 dark:text-slate-300 dark:hover:bg-white/10 dark:hover:text-white',
              )}
            >
              <Pin className={cx('size-4', isPinned && 'fill-current')} />
            </button>

            {/* Archive / Trash actions for existing notes */}
            {noteId && !isTrashed && (
              <>
                <button
                  type="button"
                  onClick={async () => {
                    const next = !isArchived;
                    setIsArchived(next);
                    await onUpdate(noteId, { isArchived: next, isPinned: false });
                    onClose();
                  }}
                  title={isArchived ? 'Unarchive' : 'Archive'}
                  className="flex size-8 items-center justify-center rounded-xl text-slate-600 hover:bg-slate-200/70 hover:text-slate-900 dark:text-slate-300 dark:hover:bg-white/10 dark:hover:text-white"
                >
                  {isArchived ? (
                    <ArchiveRestore className="size-4" />
                  ) : (
                    <Archive className="size-4" />
                  )}
                </button>
                <button
                  type="button"
                  onClick={async () => {
                    await onUpdate(noteId, { isTrashed: true, isPinned: false });
                    onClose();
                  }}
                  title="Move to Trash"
                  className="flex size-8 items-center justify-center rounded-xl text-slate-600 hover:bg-rose-500/15 hover:text-rose-500 dark:text-slate-300 dark:hover:text-rose-400"
                >
                  <Trash2 className="size-4" />
                </button>
              </>
            )}

            {noteId && isTrashed && (
              <>
                <button
                  type="button"
                  onClick={async () => {
                    await onUpdate(noteId, { isTrashed: false, isArchived: false });
                    onClose();
                  }}
                  className="flex items-center gap-1 rounded-xl px-2.5 h-8 text-xs font-semibold text-emerald-600 hover:bg-emerald-500/12 dark:text-emerald-400"
                >
                  <RotateCcw className="size-3.5" />
                  <span>Restore</span>
                </button>
                <button
                  type="button"
                  onClick={async () => {
                    await onDeleteForever(noteId);
                    onClose();
                  }}
                  className="flex items-center gap-1 rounded-xl px-2.5 h-8 text-xs font-semibold text-rose-600 hover:bg-rose-500/12 dark:text-rose-400"
                >
                  <Trash2 className="size-3.5" />
                  <span>Delete forever</span>
                </button>
              </>
            )}
          </div>

          <button
            type="button"
            disabled={isSaving}
            onClick={handleClose}
            className="rounded-xl bg-[#1d63ff] px-4 py-1.5 text-xs font-semibold text-white shadow-md shadow-blue-600/25 hover:bg-blue-500 disabled:opacity-50 transition-all"
          >
            {isSaving ? 'Saving...' : 'Done'}
          </button>
        </div>
      </div>
    </div>
  );
};
