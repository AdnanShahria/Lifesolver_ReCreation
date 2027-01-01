import React, { useMemo, useRef, useState } from 'react';
import {
  BookOpen,
  CheckSquare,
  ChevronDown,
  ChevronRight,
  File,
  FileText,
  FileUp,
  Folder,
  FolderOpen,
  FolderPlus,
  GraduationCap,
  Layers,
  Loader2,
  Lock,
  PanelLeftClose,
  PanelLeftOpen,
  PenTool,
  Plus,
  Search,
  Trash2,
  X,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import type { MindCounts, MindView, NoteFolder, NoteItem } from '../types';
import { STUDY_SUBJECT_PRESETS } from '../types';

const FOLDER_COLORS = [
  '#3b82f6',
  '#8b5cf6',
  '#06b6d4',
  '#10b981',
  '#f59e0b',
  '#f43f5e',
];

const CUSTOM_SUBJECTS_STORAGE_KEY = 'lifesolver_mind_custom_subjects';

interface FoldersSidebarProps {
  folders: NoteFolder[];
  notes: NoteItem[];
  subjects: string[];
  counts: MindCounts;
  activeView: MindView;
  activeFolderId: string | null;
  activeNoteId?: string | null;
  activeSubject: string | null;
  isCollapsed: boolean;
  isMobileOpen: boolean;
  isUploadingPdf?: boolean;
  onToggleCollapse: () => void;
  onCloseMobile: () => void;
  onSelectFolder: (folderId: string | null) => void;
  onSelectSubject: (subject: string | null) => void;
  onSelectView: (view: MindView) => void;
  onOpenNote: (note: NoteItem) => void;
  onUploadPdfToFolder: (folderId: string | null, file: File) => void;
  onCreateFolder: (payload: {
    name: string;
    parentFolderId?: string | null;
    color?: string;
  }) => Promise<unknown>;
  onToggleFolderCollapse: (folder: NoteFolder) => void;
  onDeleteFolder: (folderId: string) => void;
}

export const FoldersSidebar: React.FC<FoldersSidebarProps> = ({
  folders,
  notes,
  subjects,
  counts,
  activeView,
  activeFolderId,
  activeNoteId = null,
  activeSubject,
  isCollapsed,
  isMobileOpen,
  isUploadingPdf = false,
  onToggleCollapse,
  onCloseMobile,
  onSelectFolder,
  onSelectSubject,
  onSelectView,
  onOpenNote,
  onUploadPdfToFolder,
  onCreateFolder,
  onToggleFolderCollapse,
  onDeleteFolder,
}) => {
  const [creatingParentId, setCreatingParentId] = useState<string | null | undefined>(
    undefined,
  );
  const [newFolderName, setNewFolderName] = useState('');
  const [newFolderColor, setNewFolderColor] = useState(FOLDER_COLORS[0]);
  const [isSubmittingFolder, setIsSubmittingFolder] = useState(false);

  const [sidebarSearch, setSidebarSearch] = useState('');
  const [isCustomSubjectOpen, setIsCustomSubjectOpen] = useState(false);
  const [customSubjectInput, setCustomSubjectInput] = useState('');
  const [savedCustomSubjects, setSavedCustomSubjects] = useState<string[]>(() => {
    try {
      const raw = localStorage.getItem(CUSTOM_SUBJECTS_STORAGE_KEY);
      const parsed = raw ? (JSON.parse(raw) as unknown) : [];
      return Array.isArray(parsed)
        ? parsed.filter((s): s is string => typeof s === 'string' && s.trim().length > 0)
        : [];
    } catch {
      return [];
    }
  });

  const pdfInputRef = useRef<HTMLInputElement | null>(null);
  const uploadTargetFolderRef = useRef<string | null>(null);

  const childrenMap = useMemo(() => {
    const map = new Map<string | null, NoteFolder[]>();
    for (const folder of folders) {
      const key = folder.parentFolderId ?? null;
      const list = map.get(key) ?? [];
      list.push(folder);
      map.set(key, list);
    }
    return map;
  }, [folders]);

  const notesByFolder = useMemo(() => {
    const map = new Map<string, NoteItem[]>();
    for (const note of notes) {
      if (note.isTrashed || note.isArchived || !note.folderId) continue;
      const list = map.get(note.folderId) ?? [];
      list.push(note);
      map.set(note.folderId, list);
    }
    return map;
  }, [notes]);

  const searchLower = sidebarSearch.trim().toLowerCase();

  const matchingFolderIds = useMemo(() => {
    if (!searchLower) return null;
    const matched = new Set<string>();
    const folderMatches = (folder: NoteFolder): boolean => {
      const selfHit = folder.name.toLowerCase().includes(searchLower);
      const folderFiles = notesByFolder.get(folder.id) ?? [];
      const fileHit = folderFiles.some(
        (n) =>
          (n.title || '').toLowerCase().includes(searchLower) ||
          (n.canvasData?.sourcePdfName || '').toLowerCase().includes(searchLower) ||
          (n.studySubject || '').toLowerCase().includes(searchLower),
      );
      const subFolders = childrenMap.get(folder.id) ?? [];
      let childHit = false;
      for (const sub of subFolders) {
        if (folderMatches(sub)) childHit = true;
      }
      const ok = selfHit || fileHit || childHit;
      if (ok) matched.add(folder.id);
      return ok;
    };

    for (const root of childrenMap.get(null) ?? []) {
      folderMatches(root);
    }
    return matched;
  }, [searchLower, childrenMap, notesByFolder]);

  const allSubjectChoices = useMemo(() => {
    const merged = new Set<string>([
      ...STUDY_SUBJECT_PRESETS,
      ...savedCustomSubjects,
    ]);
    for (const s of subjects) {
      if (s.trim()) merged.add(s.trim());
    }
    if (activeSubject && activeSubject.trim()) {
      merged.add(activeSubject.trim());
    }
    return Array.from(merged);
  }, [subjects, savedCustomSubjects, activeSubject]);

  const handleSubmitFolder = async (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = newFolderName.trim();
    if (!trimmed || isSubmittingFolder) return;
    setIsSubmittingFolder(true);
    try {
      await onCreateFolder({
        name: trimmed,
        parentFolderId: creatingParentId ?? null,
        color: newFolderColor,
      });
      setNewFolderName('');
      setCreatingParentId(undefined);
    } finally {
      setIsSubmittingFolder(false);
    }
  };

  const handleApplyCustomSubject = (e: React.FormEvent) => {
    e.preventDefault();
    const val = customSubjectInput.trim();
    if (!val) return;
    setSavedCustomSubjects((prev) => {
      if (prev.some((s) => s.toLowerCase() === val.toLowerCase())) return prev;
      const next = [...prev, val];
      try {
        localStorage.setItem(CUSTOM_SUBJECTS_STORAGE_KEY, JSON.stringify(next));
      } catch {
        // ignore storage errors
      }
      return next;
    });
    onSelectSubject(val);
    setCustomSubjectInput('');
    setIsCustomSubjectOpen(false);
    onCloseMobile();
  };

  const triggerPdfUploadForFolder = (folderId: string | null) => {
    uploadTargetFolderRef.current = folderId;
    pdfInputRef.current?.click();
  };

  const handlePdfInputChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    onUploadPdfToFolder(uploadTargetFolderRef.current, file);
    onCloseMobile();
  };

  const renderFileItem = (note: NoteItem) => {
    const isPdf =
      note.noteType === 'study_canvas' && Boolean(note.canvasData?.sourcePdfName);
    const isStudy = note.noteType === 'study_canvas' && !isPdf;
    const isChecklist = note.noteType === 'checklist';
    const isFileActive = activeNoteId === note.id;

    return (
      <button
        key={note.id}
        type="button"
        onClick={() => {
          onOpenNote(note);
          onCloseMobile();
        }}
        className={cx(
          'group flex w-full items-center justify-between gap-2 rounded-lg px-2 py-1.5 text-left text-xs transition-all',
          isFileActive
            ? 'bg-[#1d63ff] text-white shadow-md shadow-blue-600/25 font-semibold'
            : 'text-slate-700 hover:bg-slate-200/70 hover:text-slate-950 dark:text-slate-200 dark:hover:bg-white/8 dark:hover:text-white',
        )}
      >
        <span className="flex min-w-0 flex-1 items-center gap-2">
          {isPdf ? (
            <FileText
              className={cx(
                'size-3.5 shrink-0',
                isFileActive ? 'text-white' : 'text-rose-500 dark:text-rose-400',
              )}
            />
          ) : isStudy ? (
            <PenTool
              className={cx(
                'size-3.5 shrink-0',
                isFileActive ? 'text-white' : 'text-violet-500 dark:text-violet-400',
              )}
            />
          ) : isChecklist ? (
            <CheckSquare
              className={cx(
                'size-3.5 shrink-0',
                isFileActive ? 'text-white' : 'text-emerald-500 dark:text-emerald-400',
              )}
            />
          ) : (
            <File
              className={cx(
                'size-3.5 shrink-0',
                isFileActive ? 'text-white' : 'text-cyan-600 dark:text-cyan-400',
              )}
            />
          )}
          <span className="truncate">
            {note.title || note.canvasData?.sourcePdfName || 'Untitled'}
          </span>
        </span>

        {isPdf && (
          <span
            className={cx(
              'shrink-0 rounded px-1.5 py-0.2 text-[9px] font-bold tracking-wider uppercase',
              isFileActive
                ? 'bg-white/20 text-white'
                : 'border border-rose-500/30 bg-rose-500/15 text-rose-600 dark:text-rose-300',
            )}
          >
            PDF
          </span>
        )}
      </button>
    );
  };

  const renderFolderTree = (parentId: string | null): React.ReactNode => {
    const list = childrenMap.get(parentId) ?? [];
    const visibleList = matchingFolderIds
      ? list.filter((f) => matchingFolderIds.has(f.id))
      : list;

    if (visibleList.length === 0 && creatingParentId !== parentId) return null;

    return (
      <div className="space-y-0.5">
        {visibleList.map((folder) => {
          const nestedFolders = childrenMap.get(folder.id) ?? [];
          const folderFiles = notesByFolder.get(folder.id) ?? [];
          const filteredFiles = searchLower
            ? folderFiles.filter(
                (n) =>
                  (n.title || '').toLowerCase().includes(searchLower) ||
                  (n.canvasData?.sourcePdfName || '').toLowerCase().includes(searchLower) ||
                  folder.name.toLowerCase().includes(searchLower),
              )
            : folderFiles;

          const hasExpandableContent =
            nestedFolders.length > 0 ||
            filteredFiles.length > 0 ||
            creatingParentId === folder.id;

          const isExpanded = searchLower
            ? true
            : !folder.isCollapsed || creatingParentId === folder.id;

          const isSelected = activeFolderId === folder.id && !activeNoteId;
          const fileCount = folderFiles.length || folder.noteCount || 0;
          const folderAccent = folder.color || '#3b82f6';

          return (
            <div key={folder.id} className="space-y-0.5">
              {/* Folder Row */}
              <div
                className={cx(
                  'group flex items-center justify-between gap-1 rounded-xl px-2 py-1.5 text-xs transition-all cursor-pointer',
                  isSelected
                    ? 'bg-[#1d63ff] text-white shadow-md shadow-blue-600/25 font-semibold'
                    : 'text-slate-800 hover:bg-slate-200/75 dark:text-slate-100 dark:hover:bg-white/[0.07]',
                )}
                onClick={() => {
                  onSelectFolder(isSelected ? null : folder.id);
                  if (folder.isCollapsed && hasExpandableContent) {
                    onToggleFolderCollapse(folder);
                  }
                  onCloseMobile();
                }}
              >
                <div className="flex min-w-0 flex-1 items-center gap-1.5">
                  <button
                    type="button"
                    aria-label={folder.isCollapsed ? 'Expand folder' : 'Collapse folder'}
                    onClick={(e) => {
                      e.stopPropagation();
                      onToggleFolderCollapse(folder);
                    }}
                    className={cx(
                      'flex size-4 shrink-0 items-center justify-center rounded transition-colors',
                      isSelected
                        ? 'text-white/85 hover:text-white'
                        : 'text-slate-400 hover:text-slate-700 dark:text-slate-400 dark:hover:text-white',
                      !hasExpandableContent && 'opacity-30',
                    )}
                  >
                    {isExpanded ? (
                      <ChevronDown className="size-3.5" />
                    ) : (
                      <ChevronRight className="size-3.5" />
                    )}
                  </button>

                  {/* Status dot */}
                  <span
                    className="size-2 shrink-0 rounded-full ring-1 ring-white/25"
                    style={{
                      backgroundColor: isSelected ? '#ffffff' : folderAccent,
                    }}
                  />

                  {isExpanded ? (
                    <FolderOpen
                      className="size-3.5 shrink-0"
                      style={{ color: isSelected ? '#ffffff' : folderAccent }}
                    />
                  ) : (
                    <Folder
                      className="size-3.5 shrink-0"
                      style={{ color: isSelected ? '#ffffff' : folderAccent }}
                    />
                  )}

                  <span
                    className={cx(
                      'truncate font-semibold',
                      isSelected
                        ? 'text-white'
                        : 'text-slate-800 dark:text-slate-100',
                    )}
                  >
                    {folder.name}
                  </span>
                </div>

                <div className="flex items-center gap-0.5 shrink-0">
                  {fileCount > 0 && (
                    <span
                      className={cx(
                        'rounded-md px-1.5 py-0.2 text-[10px] font-semibold tabular-nums group-hover:hidden',
                        isSelected
                          ? 'bg-white/20 text-white'
                          : 'bg-slate-200/80 text-slate-600 dark:bg-white/10 dark:text-slate-300',
                      )}
                    >
                      {fileCount}
                    </span>
                  )}

                  {/* Hover Quick Action 1: + Subfolder / Subject */}
                  <button
                    type="button"
                    title="Add subfolder / subject"
                    onClick={(e) => {
                      e.stopPropagation();
                      setCreatingParentId(folder.id);
                      setNewFolderName('');
                      if (folder.isCollapsed) onToggleFolderCollapse(folder);
                    }}
                    className={cx(
                      'hidden group-hover:flex size-5 items-center justify-center rounded-md transition-colors',
                      isSelected
                        ? 'text-white/90 hover:bg-white/20 hover:text-white'
                        : 'text-slate-500 hover:bg-slate-300/70 hover:text-slate-900 dark:text-slate-300 dark:hover:bg-white/15 dark:hover:text-white',
                    )}
                  >
                    <Plus className="size-3" />
                  </button>

                  {/* Hover Quick Action 2: + Upload PDF into folder */}
                  <button
                    type="button"
                    title="Upload PDF into this folder"
                    onClick={(e) => {
                      e.stopPropagation();
                      triggerPdfUploadForFolder(folder.id);
                    }}
                    className={cx(
                      'hidden group-hover:flex size-5 items-center justify-center rounded-md transition-colors',
                      isSelected
                        ? 'text-white/90 hover:bg-white/20 hover:text-white'
                        : 'text-rose-500 hover:bg-rose-500/15 dark:text-rose-400 dark:hover:bg-rose-500/20',
                    )}
                  >
                    <FileUp className="size-3" />
                  </button>

                  {/* Hover Quick Action 3: Delete folder */}
                  <button
                    type="button"
                    title="Delete folder"
                    onClick={(e) => {
                      e.stopPropagation();
                      onDeleteFolder(folder.id);
                    }}
                    className={cx(
                      'hidden group-hover:flex size-5 items-center justify-center rounded-md transition-colors',
                      isSelected
                        ? 'text-white/90 hover:bg-white/20 hover:text-white'
                        : 'text-slate-400 hover:bg-rose-500/15 hover:text-rose-500 dark:text-slate-400 dark:hover:text-rose-400',
                    )}
                  >
                    <Trash2 className="size-3" />
                  </button>
                </div>
              </div>

              {/* Expanded Children with Vertical Tree Guide Line */}
              {isExpanded &&
                (hasExpandableContent || creatingParentId === folder.id) && (
                  <div className="ml-3.5 border-l border-slate-300 pl-2.5 space-y-0.5 dark:border-white/15">
                    {creatingParentId === folder.id && (
                      <form
                        onSubmit={handleSubmitFolder}
                        className="my-1 rounded-xl border border-slate-200 bg-slate-50 p-2 space-y-1.5 dark:border-white/14 dark:bg-white/5 td-popover-enter"
                      >
                        <input
                          autoFocus
                          type="text"
                          value={newFolderName}
                          onChange={(e) => setNewFolderName(e.target.value)}
                          placeholder="Term / Subject subfolder..."
                          className="w-full rounded-lg border border-slate-300 bg-white px-2 py-1 text-xs text-slate-900 outline-none focus:border-blue-500 dark:border-white/15 dark:bg-[#0d111b] dark:text-slate-100"
                        />
                        <div className="flex items-center justify-between gap-1">
                          <div className="flex items-center gap-1">
                            {FOLDER_COLORS.map((c) => (
                              <button
                                key={c}
                                type="button"
                                onClick={() => setNewFolderColor(c)}
                                className={cx(
                                  'size-3 rounded-full transition-transform',
                                  newFolderColor === c && 'scale-125 ring-2 ring-white/80',
                                )}
                                style={{ backgroundColor: c }}
                              />
                            ))}
                          </div>
                          <div className="flex items-center gap-1">
                            <button
                              type="button"
                              onClick={() => setCreatingParentId(undefined)}
                              className="rounded px-1.5 py-0.5 text-[10px] text-slate-500 hover:text-slate-800 dark:text-slate-400 dark:hover:text-white"
                            >
                              Cancel
                            </button>
                            <button
                              type="submit"
                              className="rounded bg-[#1d63ff] px-2 py-0.5 text-[10px] font-semibold text-white hover:bg-blue-500"
                            >
                              Add
                            </button>
                          </div>
                        </div>
                      </form>
                    )}

                    {/* Nested Subfolders */}
                    {renderFolderTree(folder.id)}

                    {/* Files / Notes / PDFs inside this folder */}
                    {filteredFiles.length > 0 && (
                      <div className="space-y-0.5 pt-0.5">
                        {filteredFiles.map(renderFileItem)}
                      </div>
                    )}
                  </div>
                )}
            </div>
          );
        })}
      </div>
    );
  };

  const isAllMindActive =
    !activeFolderId && !activeSubject && !activeNoteId && activeView === 'all';

  const sidebarBody = (
    <div className="flex h-full flex-col overflow-hidden">
      {/* Hidden PDF Upload Input for Folder Hover Actions */}
      <input
        ref={pdfInputRef}
        type="file"
        accept="application/pdf,.pdf"
        onChange={handlePdfInputChange}
        className="hidden"
      />

      {/* Header */}
      <div className="flex items-center justify-between border-b border-slate-200 px-3.5 py-3 dark:border-white/10">
        <div className="flex items-center gap-2 min-w-0">
          <BookOpen className="size-4 shrink-0 text-blue-600 dark:text-blue-400" />
          <span className="truncate text-xs font-bold uppercase tracking-wider text-slate-700 dark:text-slate-200">
            Second Mind Explorer
          </span>
          {isUploadingPdf && (
            <Loader2 className="size-3.5 animate-spin text-blue-500 shrink-0" />
          )}
        </div>
        <div className="flex items-center gap-1">
          <button
            type="button"
            onClick={onToggleCollapse}
            title="Collapse Second Mind Explorer"
            className="hidden md:flex size-7 items-center justify-center rounded-lg text-slate-500 hover:bg-slate-200/70 hover:text-slate-900 dark:text-slate-400 dark:hover:bg-white/10 dark:hover:text-white"
          >
            <PanelLeftClose className="size-3.5" />
          </button>
          <button
            type="button"
            onClick={onCloseMobile}
            title="Close"
            className="md:hidden flex size-7 items-center justify-center rounded-lg text-slate-500 hover:bg-slate-200/70 hover:text-slate-900 dark:text-slate-400 dark:hover:bg-white/10 dark:hover:text-white"
          >
            <X className="size-4" />
          </button>
        </div>
      </div>

      <div className="flex-1 overflow-y-auto px-2.5 py-3 space-y-5 custom-scrollbar">
        {/* Top Section: Workspace / Smart Views + Quick Search */}
        <div className="space-y-2">
          <div className="px-2 text-[10px] font-bold uppercase tracking-widest text-slate-500 dark:text-slate-400">
            Workspace
          </div>

          <button
            type="button"
            onClick={() => {
              onSelectFolder(null);
              onSelectSubject(null);
              onSelectView('all');
              onCloseMobile();
            }}
            className={cx(
              'flex w-full items-center justify-between rounded-xl px-2.5 py-2 text-xs transition-all',
              isAllMindActive
                ? 'bg-[#1d63ff] text-white font-semibold shadow-md shadow-blue-600/25'
                : 'text-slate-700 hover:bg-slate-200/70 hover:text-slate-950 dark:text-slate-200 dark:hover:bg-white/[0.07] dark:hover:text-white',
            )}
          >
            <span className="flex items-center gap-2">
              <Layers className="size-3.5" />
              <span>Workspace</span>
            </span>
            <span
              className={cx(
                'rounded-md px-1.5 py-0.2 text-[11px] font-semibold tabular-nums',
                isAllMindActive
                  ? 'bg-white/20 text-white'
                  : 'text-slate-500 dark:text-slate-400',
              )}
            >
              {counts.all}
            </span>
          </button>

          <button
            type="button"
            onClick={() => {
              onSelectFolder(null);
              onSelectSubject(null);
              onSelectView('vault');
              onCloseMobile();
            }}
            className={cx(
              'flex w-full items-center justify-between rounded-xl px-2.5 py-2 text-xs transition-all',
              activeView === 'vault' && !activeNoteId
                ? 'bg-[#1d63ff] text-white font-semibold shadow-md shadow-blue-600/25'
                : 'text-slate-700 hover:bg-slate-200/70 hover:text-slate-950 dark:text-slate-200 dark:hover:bg-white/[0.07] dark:hover:text-white',
            )}
          >
            <span className="flex items-center gap-2">
              <Lock className="size-3.5" />
              <span>Private Vault</span>
            </span>
          </button>

          {/* Quick Sidebar Filter */}
          <div className="relative">
            <Search className="pointer-events-none absolute left-2.5 top-1/2 size-3.5 -translate-y-1/2 text-slate-400 dark:text-slate-500" />
            <input
              type="text"
              value={sidebarSearch}
              onChange={(e) => setSidebarSearch(e.target.value)}
              placeholder="Jump or filter folders/files..."
              className="w-full rounded-xl border border-slate-200 bg-slate-100/80 py-1.5 ps-8 pe-7 text-xs text-slate-900 outline-none placeholder:text-slate-400 focus:border-blue-500 dark:border-white/12 dark:bg-white/4 dark:text-slate-100 dark:placeholder:text-slate-500 dark:focus:border-blue-400"
            />
            {sidebarSearch && (
              <button
                type="button"
                onClick={() => setSidebarSearch('')}
                className="absolute right-2 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-700 dark:hover:text-white"
              >
                <X className="size-3" />
              </button>
            )}
          </div>
        </div>

        {/* Folder & File Tree */}
        <div className="space-y-1.5">
          <div className="flex items-center justify-between px-2">
            <span className="text-[10px] font-bold uppercase tracking-widest text-slate-500 dark:text-slate-400">
              Study Folders &amp; Files
            </span>
            <div className="flex items-center gap-0.5">
              <button
                type="button"
                title="Upload PDF"
                onClick={() => triggerPdfUploadForFolder(activeFolderId)}
                className="flex size-5 items-center justify-center rounded-md text-rose-500 hover:bg-rose-500/15 dark:text-rose-400"
              >
                <FileUp className="size-3.5" />
              </button>
              <button
                type="button"
                title="New root folder (e.g. University)"
                onClick={() => {
                  setCreatingParentId(null);
                  setNewFolderName('');
                }}
                className="flex size-5 items-center justify-center rounded-md text-slate-500 hover:bg-slate-200/70 hover:text-slate-900 dark:text-slate-300 dark:hover:bg-white/10 dark:hover:text-white"
              >
                <FolderPlus className="size-3.5" />
              </button>
            </div>
          </div>

          {creatingParentId === null && (
            <form
              onSubmit={handleSubmitFolder}
              className="mx-1 rounded-xl border border-slate-200 bg-slate-50 p-2 space-y-2 dark:border-white/15 dark:bg-white/5 td-popover-enter"
            >
              <input
                autoFocus
                type="text"
                value={newFolderName}
                onChange={(e) => setNewFolderName(e.target.value)}
                placeholder="Folder name (e.g. University)..."
                className="w-full rounded-lg border border-slate-300 bg-white px-2.5 py-1.5 text-xs text-slate-900 outline-none focus:border-blue-500 dark:border-white/15 dark:bg-[#0d111b] dark:text-slate-100"
              />
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-1">
                  {FOLDER_COLORS.map((c) => (
                    <button
                      key={c}
                      type="button"
                      onClick={() => setNewFolderColor(c)}
                      className={cx(
                        'size-3.5 rounded-full transition-transform',
                        newFolderColor === c && 'scale-125 ring-2 ring-white/80',
                      )}
                      style={{ backgroundColor: c }}
                    />
                  ))}
                </div>
                <div className="flex items-center gap-1">
                  <button
                    type="button"
                    onClick={() => setCreatingParentId(undefined)}
                    className="rounded px-2 py-0.5 text-[11px] text-slate-500 hover:text-slate-800 dark:text-slate-400 dark:hover:text-white"
                  >
                    Cancel
                  </button>
                  <button
                    type="submit"
                    disabled={isSubmittingFolder}
                    className="rounded-md bg-[#1d63ff] px-2.5 py-0.5 text-[11px] font-semibold text-white hover:bg-blue-500 disabled:opacity-50"
                  >
                    Create
                  </button>
                </div>
              </div>
            </form>
          )}

          {folders.length === 0 && creatingParentId === undefined ? (
            <button
              type="button"
              onClick={() => setCreatingParentId(null)}
              className="flex w-full items-center gap-2 rounded-xl border border-dashed border-slate-300 px-3 py-2 text-xs font-medium text-slate-600 hover:border-blue-500/50 hover:text-slate-900 dark:border-white/15 dark:text-slate-300 dark:hover:border-blue-400/50 dark:hover:text-white"
            >
              <FolderPlus className="size-3.5" />
              <span>Create first folder</span>
            </button>
          ) : (
            renderFolderTree(null)
          )}
        </div>

        {/* Study Subjects */}
        <div className="space-y-2">
          <div className="flex items-center justify-between px-2">
            <span className="flex items-center gap-1.5 text-[10px] font-bold uppercase tracking-widest text-slate-500 dark:text-slate-400">
              <GraduationCap className="size-3.5 text-indigo-500 dark:text-indigo-400" />
              Study Subjects
            </span>
            {activeSubject && (
              <button
                type="button"
                onClick={() => onSelectSubject(null)}
                className="text-[10px] font-semibold text-blue-600 hover:underline dark:text-blue-400"
              >
                Clear
              </button>
            )}
          </div>

          <div className="flex flex-wrap gap-1.5 px-1">
            {allSubjectChoices.map((subject) => {
              const isSelected =
                activeSubject?.toLowerCase() === subject.toLowerCase();
              return (
                <button
                  key={subject}
                  type="button"
                  onClick={() => {
                    onSelectSubject(isSelected ? null : subject);
                    onCloseMobile();
                  }}
                  className={cx(
                    'rounded-lg border px-2.5 py-1 text-[11px] font-semibold transition-all td-pressable',
                    isSelected
                      ? 'border-[#1d63ff] bg-[#1d63ff] text-white shadow-sm shadow-blue-600/25'
                      : 'border-slate-200 bg-slate-100/90 text-slate-700 hover:border-blue-400 hover:text-slate-950 dark:border-white/14 dark:bg-white/6 dark:text-slate-200 dark:hover:border-blue-400/50 dark:hover:bg-white/11 dark:hover:text-white',
                  )}
                >
                  {subject}
                </button>
              );
            })}

            <button
              type="button"
              onClick={() => setIsCustomSubjectOpen((prev) => !prev)}
              className="rounded-lg border border-dashed border-slate-300 px-2.5 py-1 text-[11px] font-semibold text-slate-600 hover:border-blue-400 hover:text-slate-900 dark:border-white/20 dark:text-slate-300 dark:hover:border-blue-400/60 dark:hover:text-white"
            >
              + Add Subject
            </button>
          </div>

          {isCustomSubjectOpen && (
            <form
              onSubmit={handleApplyCustomSubject}
              className="mx-1 flex items-center gap-1.5 rounded-xl border border-slate-200 bg-slate-50 p-1.5 dark:border-white/15 dark:bg-white/5 td-popover-enter"
            >
              <input
                autoFocus
                type="text"
                value={customSubjectInput}
                onChange={(e) => setCustomSubjectInput(e.target.value)}
                placeholder="e.g. Calculus II"
                className="min-w-0 flex-1 bg-transparent px-1.5 text-xs text-slate-900 outline-none placeholder:text-slate-400 dark:text-slate-100 dark:placeholder:text-slate-500"
              />
              <button
                type="submit"
                className="rounded-lg bg-[#1d63ff] px-2.5 py-1 text-[11px] font-semibold text-white hover:bg-blue-500"
              >
                Add
              </button>
            </form>
          )}
        </div>
      </div>
    </div>
  );

  return (
    <>
      {/* Desktop Secondary Sidebar */}
      {isCollapsed ? (
        <div className="hidden md:flex flex-col items-center border-e border-slate-200 bg-white/95 py-3 px-1.5 shrink-0 dark:border-white/10 dark:bg-[#0b0e17]/95">
          <button
            type="button"
            onClick={onToggleCollapse}
            title="Expand Second Mind Explorer"
            className="flex size-8 items-center justify-center rounded-xl text-slate-600 hover:bg-slate-100 hover:text-slate-900 dark:text-slate-300 dark:hover:bg-white/10 dark:hover:text-white"
          >
            <PanelLeftOpen className="size-4" />
          </button>
        </div>
      ) : (
        <aside className="hidden md:flex w-64 lg:w-72 shrink-0 flex-col border-e border-slate-200 bg-white/95 backdrop-blur-xl dark:border-white/10 dark:bg-[#0b0e17]/95">
          {sidebarBody}
        </aside>
      )}

      {/* Mobile Slide-Over Drawer */}
      {isMobileOpen && (
        <div
          className="fixed inset-0 z-50 flex md:hidden bg-black/65 backdrop-blur-xs"
          onClick={onCloseMobile}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="h-full w-72 max-w-[85vw] border-e border-slate-200 bg-white shadow-2xl dark:border-white/12 dark:bg-[#0b0e17]"
          >
            {sidebarBody}
          </div>
        </div>
      )}
    </>
  );
};
