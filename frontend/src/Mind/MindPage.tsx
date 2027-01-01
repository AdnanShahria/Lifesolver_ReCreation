import React, { Suspense, lazy, useEffect, useMemo, useRef, useState } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import { useQueryClient } from '@tanstack/react-query';
import {
  Archive,
  ArchiveRestore,
  BookmarkCheck,
  Brain,
  Check,
  CheckSquare,
  Command,
  FileText,
  FileUp,
  FolderOpen,
  GraduationCap,
  HelpCircle,
  LayoutGrid,
  Layers,
  List,
  Loader2,
  Lock,
  Menu,
  PenTool,
  Pin,
  Plus,
  Presentation,
  Quote,
  RotateCcw,
  Search,
  Sparkles,
  Trash2,
  X,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { useAuth } from '../_core/AuthContext';
import {
  SegmentedControl,
  SegmentedControlItem,
} from '@/components/base/segmented-control/segmented-control';
import { Chip } from '@/components/base/badges/chip';
import {
  CommandPalette,
  CommandPaletteItem,
  CommandPaletteSection,
} from '@/components/base/command-palette/command-palette';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
import { toast } from '@/components/base/toast/toast';

import { MIND_KEYS, fetchMindNoteDetail, uploadStudyFile, useMind } from './hooks/useMind';
import { FoldersSidebar } from './components/FoldersSidebar';
import { KeepNoteModal } from './components/KeepNoteModal';
import { dehydrateCanvasForCloud } from './utils/studyCache';
import { buildMindPath, resolveMindPath } from './utils/mindUrl';
import { MAX_PDF_UPLOAD_BYTES } from './utils/studyMedia';
import { MindBatchDock } from './components/MindBatchDock';
import {
  StudyFocusCornerPrompt,
  type StudyFocusContextInfo,
} from '../Focus/components/StudyFocusCornerPrompt';

const StudyCanvasStudio = lazy(() =>
  import('./components/StudyCanvasStudio').then((m) => ({ default: m.StudyCanvasStudio }))
);
const FlashcardsDeckView = lazy(() =>
  import('./components/FlashcardsDeckView').then((m) => ({ default: m.FlashcardsDeckView }))
);
const McqVaultView = lazy(() =>
  import('./components/McqVaultView').then((m) => ({ default: m.McqVaultView }))
);
const ImportantBentoView = lazy(() =>
  import('./components/ImportantBentoView').then((m) => ({ default: m.ImportantBentoView }))
);
const PrivateVaultView = lazy(() =>
  import('./components/PrivateVaultView').then((m) => ({ default: m.PrivateVaultView }))
);
import {
  PAPER_PATTERN_LABELS,
  STUDY_SUBJECT_PRESETS,
  getNoteColorStyle,
  type BatchNoteAction,
  type MindView,
  type NoteItem,
  type PaperPattern,
} from './types';

const WHITEBOARD_TEMPLATES: Array<{
  id: string;
  label: string;
  subtitle: string;
  pattern: PaperPattern;
  darkPaper: boolean;
  title: string;
}> = [
  {
    id: 'blank',
    label: 'Blank Whiteboard',
    subtitle: 'Clean open canvas',
    pattern: 'none',
    darkPaper: false,
    title: 'Untitled Whiteboard',
  },
  {
    id: 'dots',
    label: 'Dotted Whiteboard',
    subtitle: 'Precision dot matrix',
    pattern: 'dots',
    darkPaper: false,
    title: 'Dotted Whiteboard',
  },
  {
    id: 'grid',
    label: 'Grid / Graph Board',
    subtitle: 'Math & diagrams',
    pattern: 'grid',
    darkPaper: false,
    title: 'Grid Whiteboard',
  },
  {
    id: 'lined',
    label: 'Ruled / Lined',
    subtitle: 'Classic wide lines',
    pattern: 'lined',
    darkPaper: false,
    title: 'Lined Whiteboard',
  },
  {
    id: 'college',
    label: 'College Ruled',
    subtitle: 'Lines + red margin',
    pattern: 'college',
    darkPaper: false,
    title: 'College Whiteboard',
  },
  {
    id: 'cornell',
    label: 'Cornell Notes',
    subtitle: 'Cue + notes + summary',
    pattern: 'cornell',
    darkPaper: false,
    title: 'Cornell Whiteboard',
  },
  {
    id: 'staffs',
    label: 'Music Staff',
    subtitle: '5-line stave sheet',
    pattern: 'staffs',
    darkPaper: false,
    title: 'Staff Whiteboard',
  },
  {
    id: 'dark-blank',
    label: 'Dark Blackboard',
    subtitle: 'Low-glare dark sheet',
    pattern: 'none',
    darkPaper: true,
    title: 'Dark Blackboard',
  },
  {
    id: 'dark-dots',
    label: 'Dark Dotted Board',
    subtitle: 'Dark dot matrix',
    pattern: 'dots',
    darkPaper: true,
    title: 'Dark Dotted Board',
  },
];

function getWhiteboardPreviewStyle(
  pattern: PaperPattern,
  darkPaper: boolean,
): React.CSSProperties {
  const bg = darkPaper ? '#111318' : '#FFFFFF';
  const line = darkPaper ? 'rgba(255,255,255,0.16)' : 'rgba(15,23,42,0.15)';
  const dot = darkPaper ? 'rgba(255,255,255,0.28)' : 'rgba(15,23,42,0.26)';
  const margin = darkPaper ? 'rgba(244,63,94,0.45)' : 'rgba(239,68,68,0.4)';

  if (pattern === 'dots') {
    return {
      backgroundColor: bg,
      backgroundImage: `radial-gradient(${dot} 1px, transparent 1px)`,
      backgroundSize: '10px 10px',
    };
  }
  if (pattern === 'grid') {
    return {
      backgroundColor: bg,
      backgroundImage: `linear-gradient(to right, ${line} 1px, transparent 1px), linear-gradient(to bottom, ${line} 1px, transparent 1px)`,
      backgroundSize: '12px 12px',
    };
  }
  if (pattern === 'lined') {
    return {
      backgroundColor: bg,
      backgroundImage: `repeating-linear-gradient(to bottom, transparent 0, transparent 11px, ${line} 11px, ${line} 12px)`,
    };
  }
  if (pattern === 'college') {
    return {
      backgroundColor: bg,
      backgroundImage: `linear-gradient(to right, transparent 18px, ${margin} 18px, ${margin} 19px, transparent 19px), repeating-linear-gradient(to bottom, transparent 0, transparent 10px, ${line} 10px, ${line} 11px)`,
    };
  }
  if (pattern === 'cornell') {
    return {
      backgroundColor: bg,
      backgroundImage: `linear-gradient(to right, transparent 26%, ${margin} 26%, ${margin} calc(26% + 1px), transparent calc(26% + 1px)), linear-gradient(to bottom, transparent 74%, ${line} 74%, ${line} calc(74% + 1px), transparent calc(74% + 1px)), repeating-linear-gradient(to bottom, transparent 0, transparent 11px, ${line} 11px, ${line} 12px)`,
    };
  }
  if (pattern === 'staffs') {
    return {
      backgroundColor: bg,
      backgroundImage: `repeating-linear-gradient(to bottom, transparent 0 4px, ${line} 4px 5px, transparent 5px 8px, ${line} 8px 9px, transparent 9px 12px, ${line} 12px 13px, transparent 13px 16px, ${line} 16px 17px, transparent 17px 20px, ${line} 20px 21px, transparent 21px 32px)`,
    };
  }
  return { backgroundColor: bg };
}

export const MindPage: React.FC = () => {
  const { user } = useAuth();
  const queryClient = useQueryClient();
  const navigate = useNavigate();
  const location = useLocation();
  const mind = useMind();
  const hasResolvedInitialUrlRef = useRef(false);

  // Layout & UI state
  const [layoutMode, setLayoutMode] = useState<'masonry' | 'list'>('masonry');
  const [isSidebarCollapsed, setIsSidebarCollapsed] = useState<boolean>(() => {
    try {
      return localStorage.getItem('lifesolver_mind_sidebar_collapsed') === 'true';
    } catch {
      return false;
    }
  });
  const [isMobileSidebarOpen, setIsMobileSidebarOpen] = useState(false);
  const [isCommandOpen, setIsCommandOpen] = useState(false);
  const [isCreateMenuOpen, setIsCreateMenuOpen] = useState(false);
  const createMenuRef = useRef<HTMLDivElement | null>(null);

  // Modals / Studios
  const [keepModalState, setKeepModalState] = useState<{
    open: boolean;
    note: NoteItem | null;
    mode: 'note' | 'checklist';
  }>({ open: false, note: null, mode: 'note' });

  const [studyStudioState, setStudyStudioState] = useState<{
    open: boolean;
    note: NoteItem | null;
    defaultPaperPattern?: PaperPattern;
    defaultTitle?: string;
    defaultDarkPaper?: boolean;
  }>({ open: false, note: null });
  const [isWhiteboardPickerOpen, setIsWhiteboardPickerOpen] = useState(false);
  const [focusReopenTrigger, setFocusReopenTrigger] = useState(0);

  const [openExternalCardModal, setOpenExternalCardModal] = useState(false);
  const [openExternalMcqModal, setOpenExternalMcqModal] = useState(false);
  const [isUploadingPdf, setIsUploadingPdf] = useState(false);
  const pdfUploadInputRef = useRef<HTMLInputElement | null>(null);

  // Multi-select batch mode
  const [isMultiSelect, setIsMultiSelect] = useState(false);
  const [selectedIds, setSelectedIds] = useState<string[]>([]);

  const handleToggleSidebarCollapse = () => {
    setIsSidebarCollapsed((prev) => {
      const next = !prev;
      try {
        localStorage.setItem('lifesolver_mind_sidebar_collapsed', String(next));
      } catch {
        // ignore storage errors
      }
      return next;
    });
  };

  const toggleSelectNote = (id: string) => {
    setSelectedIds((prev) =>
      prev.includes(id) ? prev.filter((item) => item !== id) : [...prev, id],
    );
  };

  const handleBatchAction = async (
    action: BatchNoteAction,
    data?: Record<string, unknown>,
  ) => {
    if (selectedIds.length === 0) return;
    try {
      await mind.batchNotes.mutateAsync({ noteIds: selectedIds, action, data });
      toast.success(`Updated ${selectedIds.length} note(s)`);
      setSelectedIds([]);
      setIsMultiSelect(false);
    } catch {
      toast.error('Batch action failed');
    }
  };

  const uploadDataUrlAsStudyFile = async (
    dataUrl: string,
    id: string,
    opts?: { folderId?: string | null; noteId?: string | null },
  ): Promise<string | null> => {
    try {
      const blob = await fetch(dataUrl).then((r) => r.blob());
      const ext = blob.type.includes('webp')
        ? 'webp'
        : blob.type.includes('jpeg')
          ? 'jpg'
          : 'png';
      const imgFile = new File([blob], `${id}.${ext}`, {
        type: blob.type || 'image/png',
      });
      const uploaded = await uploadStudyFile(imgFile, opts);
      return uploaded?.url || null;
    } catch {
      return null;
    }
  };

  const handleUploadPdfFile = async (folderId: string | null, file: File) => {
    if (isUploadingPdf) return;
    if (file.size > MAX_PDF_UPLOAD_BYTES) {
      toast.error('PDF must be 20MB or smaller');
      return;
    }
    setIsUploadingPdf(true);
    try {
      const { rasterizePdfToStudyPages } = await import('./components/StudyCanvasStudio');
      const [uploaded, rasterized] = await Promise.all([
        uploadStudyFile(file, { folderId }),
        rasterizePdfToStudyPages(file),
      ]);

      if (rasterized.pages.length === 0) {
        toast.error('No pages found in PDF');
        return;
      }

      const rawCanvasData = {
        version: 1,
        activePageIndex: 0,
        darkPaper: false,
        darkBackdrop: true,
        sourcePdfName: file.name,
        sourcePdfUrl: uploaded?.url,
        sourcePdfPageCount: rasterized.totalPages,
        pages: rasterized.pages,
      };
      const { payload: cloudCanvasData } = await dehydrateCanvasForCloud(
        rawCanvasData,
        {
          alwaysUploadInlineMedia: true,
          uploadImage: (dataUrl, id) =>
            uploadDataUrlAsStudyFile(dataUrl, id, { folderId }),
        },
      );

      const cleanTitle = file.name.replace(/\.pdf$/i, '').trim() || 'PDF Study Notebook';
      const created = await mind.createNote.mutateAsync({
        title: cleanTitle,
        content: `PDF Study Notebook: ${file.name} (${rasterized.totalPages} pages)`,
        noteType: 'study_canvas',
        folderId: folderId ?? null,
        studySubject: mind.activeSubject || null,
        paperPattern: 'none',
        paperColor: '#FFFFFF',
        color: 'indigo',
        canvasData: cloudCanvasData,
      });

      if (folderId) {
        mind.setActiveFolderId(folderId);
      }

      toast.success(
        rasterized.totalPages > rasterized.pages.length
          ? `Loaded first ${rasterized.pages.length} of ${rasterized.totalPages} PDF pages`
          : `Loaded ${rasterized.pages.length} PDF page(s)`,
      );
      setStudyStudioState({ open: true, note: created });
    } catch {
      toast.error('Failed to process PDF file');
    } finally {
      setIsUploadingPdf(false);
    }
  };

  const isDeferredCanvas = (note: NoteItem): boolean =>
    Boolean(note.canvasData && typeof note.canvasData === 'object' && 'deferred' in note.canvasData && (note.canvasData as { deferred?: boolean }).deferred);

  const prefetchStudyNote = (note: NoteItem) => {
    if (note.noteType !== 'study_canvas') return;
    if (!isDeferredCanvas(note)) return;
    void fetchMindNoteDetail(queryClient, note.id);
  };

  const openNoteItem = async (note: NoteItem) => {
    if (isMultiSelect) {
      toggleSelectNote(note.id);
      return;
    }
    if (note.noteType === 'study_canvas') {
      let resolvedNote = note;
      if (isDeferredCanvas(note)) {
        const cached = queryClient.getQueryData<NoteItem>(MIND_KEYS.noteDetail(note.id));
        if (cached && !isDeferredCanvas(cached)) {
          resolvedNote = cached;
        } else {
          const full = await fetchMindNoteDetail(queryClient, note.id);
          if (full) {
            resolvedNote = full;
          }
        }
      }
      setStudyStudioState({ open: true, note: resolvedNote });
      navigate(buildMindPath(mind.folders, resolvedNote.folderId, resolvedNote), { replace: false });
    } else {
      setKeepModalState({
        open: true,
        note,
        mode: note.noteType === 'checklist' ? 'checklist' : 'note',
      });
      navigate(buildMindPath(mind.folders, note.folderId, note), { replace: false });
    }
  };

  // Resolve deep-linked `/mind/<folder>/<subfolder>/<file.pdf>` securely against ONLY the current user's data
  useEffect(() => {
    if (hasResolvedInitialUrlRef.current) return;
    if (mind.folders.length === 0 && mind.notes.length === 0) return;
    if (location.pathname.toLowerCase() === '/mind' || location.pathname.toLowerCase() === '/mind/') {
      hasResolvedInitialUrlRef.current = true;
      return;
    }
    const { folder, note } = resolveMindPath(location.pathname, mind.folders, mind.notes);
    hasResolvedInitialUrlRef.current = true;
    if (folder) {
      mind.setActiveFolderId(folder.id);
    }
    if (note) {
      void openNoteItem(note);
    } else if (!folder) {
      navigate('/mind', { replace: true });
    }
  }, [mind.folders, mind.notes, location.pathname]);

  const activeFolder = useMemo(
    () => mind.folders.find((f) => f.id === mind.activeFolderId) ?? null,
    [mind.folders, mind.activeFolderId],
  );

  const studySubjectChips = useMemo(() => {
    const merged = new Set<string>([...STUDY_SUBJECT_PRESETS]);
    for (const s of mind.subjects) {
      if (s.trim()) merged.add(s.trim());
    }
    if (mind.activeSubject) merged.add(mind.activeSubject);
    return Array.from(merged);
  }, [mind.subjects, mind.activeSubject]);

  const showNotesGrid =
    mind.activeView !== 'cards' &&
    mind.activeView !== 'mcq' &&
    mind.activeView !== 'important' &&
    mind.activeView !== 'vault';

  const pinnedNotes = useMemo(
    () => mind.notes.filter((n) => n.isPinned && mind.activeView !== 'trash'),
    [mind.notes, mind.activeView],
  );
  const regularNotes = useMemo(
    () =>
      mind.activeView === 'trash'
        ? mind.notes
        : mind.notes.filter((n) => !n.isPinned),
    [mind.notes, mind.activeView],
  );

  const renderNoteCard = (note: NoteItem) => {
    const colorStyle = getNoteColorStyle(note.color);
    const isSelected = selectedIds.includes(note.id);
    const isStudy = note.noteType === 'study_canvas';
    const isPdf = isStudy && Boolean(note.canvasData?.sourcePdfName);
    const isChecklist = note.noteType === 'checklist';

    const checklistDone = isChecklist
      ? note.checklist.filter((item) => item.checked).length
      : 0;
    const checklistTotal = isChecklist ? note.checklist.length : 0;
    const checklistPct =
      checklistTotal > 0 ? Math.round((checklistDone / checklistTotal) * 100) : 0;

    const cardSurfaceClass =
      isChecklist && (!note.color || note.color === 'default')
        ? 'backdrop-blur-xl bg-gradient-to-br from-emerald-100/55 via-white/55 to-cyan-100/50 dark:from-[#0c2325]/60 dark:via-[#101824]/55 dark:to-[#0c111b]/65'
        : colorStyle.cardBg;

    const cardBorderClass = isSelected
      ? 'border-blue-500 ring-2 ring-blue-500/35'
      : isChecklist && (!note.color || note.color === 'default')
        ? 'border-emerald-300/45 border-t-white/60 dark:border-emerald-400/25 dark:border-t-emerald-300/35'
        : colorStyle.cardBorder;

    return (
      <div key={note.id} className={layoutMode === 'masonry' ? 'break-inside-avoid mb-4' : ''}>
        <SpotlightCard
          onClick={() => void openNoteItem(note)}
          onMouseEnter={() => prefetchStudyNote(note)}
          spotlightColor={
            isChecklist
              ? 'rgba(16, 185, 129, 0.18)'
              : isStudy
                ? 'rgba(99, 102, 241, 0.22)'
                : 'rgba(139, 92, 246, 0.14)'
          }
          className={cx(
            'group relative cursor-pointer rounded-2xl border p-4 backdrop-blur-xl shadow-[0_8px_30px_rgba(15,23,42,0.06),inset_0_1px_0_0_rgba(255,255,255,0.45)] dark:shadow-[0_8px_30px_rgba(0,0,0,0.35),inset_0_1px_0_0_rgba(255,255,255,0.12)] transition-all td-card-interactive',
            cardSurfaceClass,
            cardBorderClass,
          )}
        >
          {/* Card Header */}
          <div className="flex items-start justify-between gap-2 mb-2">
            <div className="flex flex-wrap items-center gap-1.5 min-w-0">
              {isPdf ? (
                <Chip variant="caption" color="rose" className="gap-1">
                  <FileText className="size-3" />
                  <span>PDF</span>
                </Chip>
              ) : isStudy ? (
                <Chip variant="caption" color="purple" className="gap-1">
                  <PenTool className="size-3" />
                  <span>Study</span>
                </Chip>
              ) : null}
              {isChecklist && (
                <Chip variant="caption" color="cyan" className="gap-1">
                  <CheckSquare className="size-3" />
                  <span>Checklist</span>
                </Chip>
              )}
              {note.studySubject && (
                <Chip variant="caption" color="blue">
                  {note.studySubject}
                </Chip>
              )}
              {isStudy && note.paperPattern && note.paperPattern !== 'none' && (
                <Chip variant="caption" color="neutral">
                  {PAPER_PATTERN_LABELS[note.paperPattern]}
                </Chip>
              )}
            </div>

            <div className="flex items-center gap-1 shrink-0">
              {/* Multi-select checkbox */}
              <button
                type="button"
                aria-label="Select note"
                onClick={(e) => {
                  e.stopPropagation();
                  if (!isMultiSelect) setIsMultiSelect(true);
                  toggleSelectNote(note.id);
                }}
                className={cx(
                  'flex size-6 items-center justify-center rounded-lg border transition-opacity',
                  isSelected
                    ? 'border-accent-500 bg-accent-600 text-white opacity-100'
                    : 'border-border-button-default bg-background-primary-default/80 text-transparent opacity-0 group-hover:opacity-100',
                )}
              >
                <Check className="size-3.5" />
              </button>

              {note.isImportant && (
                <span
                  title="Important"
                  className="flex size-6 items-center justify-center rounded-lg bg-amber-500/15 text-amber-500"
                >
                  <BookmarkCheck className="size-3.5" />
                </span>
              )}

              {note.isPinned && !note.isTrashed && (
                <span
                  title="Pinned"
                  className="flex size-6 items-center justify-center rounded-lg bg-accent-500/15 text-accent-500"
                >
                  <Pin className="size-3.5 fill-current" />
                </span>
              )}
            </div>
          </div>

          {/* Study / PDF Page Preview Thumbnail */}
          {isStudy && (() => {
            const rawThumb = (note.canvasData?.thumbnailUrl || '').trim();
            const firstImg = note.canvasData?.pages?.[0]?.images?.[0];
            const candidate =
              rawThumb || (firstImg?.dataUrl || firstImg?.src || '').trim();
            const usable =
              candidate &&
              !candidate.startsWith('idb://') &&
              !candidate.startsWith('local://');
            if (!usable) return null;
            return (
              <div className="mb-2.5 overflow-hidden rounded-xl border border-slate-200/80 bg-white dark:border-white/10 dark:bg-slate-900 aspect-16/10 relative">
                <img
                  src={candidate}
                  alt={note.title || 'Study preview'}
                  loading="lazy"
                  className={cx(
                    'h-full w-full object-cover object-top transition-transform duration-300 group-hover:scale-[1.02]',
                    note.canvasData?.darkPaper && 'invert hue-rotate-180',
                  )}
                />
              </div>
            );
          })()}

          {/* Title */}
          <h3 className="text-headline-semibold text-slate-900 dark:text-slate-50 line-clamp-2 mb-1.5">
            {note.title || (isChecklist ? 'Untitled Checklist' : 'Untitled Note')}
          </h3>

          {/* Body / Checklist / Study Preview */}
          {isChecklist && note.checklist.length > 0 ? (
            <div className="space-y-2 my-2.5">
              {/* Live Progress Bar */}
              <div className="space-y-1">
                <div className="flex items-center justify-between text-[11px] font-semibold tabular-nums">
                  <span className="text-emerald-700 dark:text-emerald-300">
                    {checklistDone} / {checklistTotal} done
                  </span>
                  <span className="text-slate-500 dark:text-slate-400">
                    {checklistPct}%
                  </span>
                </div>
                <div className="h-1.5 w-full overflow-hidden rounded-full bg-slate-200 dark:bg-white/10">
                  <div
                    className="h-full rounded-full bg-linear-to-r from-emerald-400 via-teal-400 to-cyan-400 transition-all duration-300"
                    style={{ width: `${checklistPct}%` }}
                  />
                </div>
              </div>

              <div className="space-y-1.5">
                {note.checklist.slice(0, 5).map((item) => (
                  <button
                    key={item.id}
                    type="button"
                    onClick={(e) => {
                      e.stopPropagation();
                      const updatedChecklist = note.checklist.map((row) =>
                        row.id === item.id ? { ...row, checked: !row.checked } : row,
                      );
                      mind.updateNote.mutate({
                        id: note.id,
                        data: { checklist: updatedChecklist },
                      });
                    }}
                    className="flex w-full items-center gap-2 rounded-lg px-1.5 py-1 text-left text-xs transition-colors hover:bg-black/5 dark:hover:bg-white/6"
                  >
                    <span
                      className={cx(
                        'flex size-4 shrink-0 items-center justify-center rounded-[5px] border transition-all',
                        item.checked
                          ? 'border-emerald-400 bg-linear-to-br from-emerald-500 to-cyan-500 text-white'
                          : 'border-slate-300 bg-white dark:border-white/25 dark:bg-white/4',
                      )}
                    >
                      {item.checked && <Check className="size-2.5 stroke-3" />}
                    </span>
                    <span
                      className={cx(
                        'line-clamp-1 font-medium',
                        item.checked
                          ? 'line-through text-slate-400 dark:text-slate-500'
                          : 'text-slate-800 dark:text-slate-100',
                      )}
                    >
                      {item.text}
                    </span>
                  </button>
                ))}
              </div>
              {note.checklist.length > 5 && (
                <div className="ps-1 text-[11px] font-semibold text-cyan-600 dark:text-cyan-400">
                  +{note.checklist.length - 5} more items
                </div>
              )}
            </div>
          ) : (
            note.content && (
              <p className="text-body-2-regular text-slate-600 dark:text-slate-300 line-clamp-5 whitespace-pre-wrap leading-relaxed mb-2">
                {note.content}
              </p>
            )
          )}

          {/* Marked Snippet */}
          {note.markedSnippet && (
            <div className="mt-2 flex items-start gap-1.5 rounded-xl border border-cyan-500/25 bg-cyan-500/8 px-2.5 py-2 text-xs text-text-primary">
              <Quote className="mt-0.5 size-3.5 shrink-0 text-cyan-500" />
              <span className="line-clamp-2">{note.markedSnippet}</span>
            </div>
          )}

          {/* AI Summary Pill */}
          {note.aiSummary && (
            <div className="mt-2 flex items-start gap-1.5 rounded-xl border border-indigo-500/20 bg-indigo-500/[0.07] px-2.5 py-2 text-xs text-text-secondary">
              <Sparkles className="mt-0.5 size-3.5 shrink-0 text-indigo-500" />
              <span className="line-clamp-2">{note.aiSummary}</span>
            </div>
          )}

          {/* Study Canvas Stats */}
          {isStudy && note.canvasData?.pages && (
            <div className="mt-2 flex items-center gap-2 text-[11px] font-medium text-text-tertiary">
              <Layers className="size-3.5 text-indigo-500" />
              <span>{note.canvasData.pages.length} page(s)</span>
              <span>·</span>
              <span>
                {note.canvasData.pages.reduce(
                  (sum, p) => sum + (p.strokes?.length ?? 0),
                  0,
                )}{' '}
                strokes
              </span>
            </div>
          )}

          {/* Tags */}
          {note.tags.length > 0 && (
            <div className="mt-2.5 flex flex-wrap gap-1">
              {note.tags.slice(0, 4).map((tg) => (
                <Chip key={tg} variant="caption" color="neutral">
                  #{tg}
                </Chip>
              ))}
            </div>
          )}

          {/* Hover Quick Actions */}
          <div
            onClick={(e) => e.stopPropagation()}
            className="mt-3 flex items-center justify-between border-t border-separator-border/60 pt-2 opacity-100 sm:opacity-0 sm:group-hover:opacity-100 transition-opacity"
          >
            {!note.isTrashed ? (
              <div className="flex items-center gap-1">
                <button
                  type="button"
                  title={note.isPinned ? 'Unpin' : 'Pin'}
                  onClick={() =>
                    mind.updateNote.mutate({
                      id: note.id,
                      data: { isPinned: !note.isPinned },
                    })
                  }
                  className={cx(
                    'flex size-7 items-center justify-center rounded-lg transition-colors',
                    note.isPinned
                      ? 'bg-accent-500/15 text-accent-500'
                      : 'text-text-tertiary hover:bg-background-secondary-default hover:text-text-primary',
                  )}
                >
                  <Pin className="size-3.5" />
                </button>
                <button
                  type="button"
                  title={note.isImportant ? 'Unmark Important' : 'Mark Important'}
                  onClick={() =>
                    mind.updateNote.mutate({
                      id: note.id,
                      data: { isImportant: !note.isImportant },
                    })
                  }
                  className={cx(
                    'flex size-7 items-center justify-center rounded-lg transition-colors',
                    note.isImportant
                      ? 'bg-amber-500/15 text-amber-500'
                      : 'text-text-tertiary hover:bg-background-secondary-default hover:text-text-primary',
                  )}
                >
                  <BookmarkCheck className="size-3.5" />
                </button>
                <button
                  type="button"
                  title={note.isArchived ? 'Unarchive' : 'Archive'}
                  onClick={() =>
                    mind.updateNote.mutate({
                      id: note.id,
                      data: { isArchived: !note.isArchived, isPinned: false },
                    })
                  }
                  className="flex size-7 items-center justify-center rounded-lg text-text-tertiary hover:bg-background-secondary-default hover:text-text-primary"
                >
                  {note.isArchived ? (
                    <ArchiveRestore className="size-3.5" />
                  ) : (
                    <Archive className="size-3.5" />
                  )}
                </button>
                <button
                  type="button"
                  title="Move to Trash"
                  onClick={() =>
                    mind.updateNote.mutate({
                      id: note.id,
                      data: { isTrashed: true, isPinned: false },
                    })
                  }
                  className="flex size-7 items-center justify-center rounded-lg text-text-tertiary hover:bg-rose-500/12 hover:text-rose-500"
                >
                  <Trash2 className="size-3.5" />
                </button>
              </div>
            ) : (
              <div className="flex items-center gap-1.5">
                <button
                  type="button"
                  onClick={() =>
                    mind.updateNote.mutate({
                      id: note.id,
                      data: { isTrashed: false, isArchived: false },
                    })
                  }
                  className="inline-flex items-center gap-1 rounded-lg px-2 py-1 text-[11px] font-semibold text-emerald-500 hover:bg-emerald-500/12"
                >
                  <RotateCcw className="size-3" />
                  <span>Restore</span>
                </button>
                <button
                  type="button"
                  onClick={() => mind.deleteNote.mutate(note.id)}
                  className="inline-flex items-center gap-1 rounded-lg px-2 py-1 text-[11px] font-semibold text-rose-500 hover:bg-rose-500/12"
                >
                  <Trash2 className="size-3" />
                  <span>Delete</span>
                </button>
              </div>
            )}

            <span className="text-[10px] text-text-tertiary">
              {new Date(note.updatedAt).toLocaleDateString('en-US', {
                month: 'short',
                day: 'numeric',
              })}
            </span>
          </div>
        </SpotlightCard>
      </div>
    );
  };

  return (
    <div className="flex h-full w-full overflow-hidden font-sans bg-slate-100 text-slate-900 dark:bg-[#07090f] dark:text-slate-100 selection:bg-blue-500/20">
      {/* Hidden Global PDF Upload Input */}
      <input
        ref={pdfUploadInputRef}
        type="file"
        accept="application/pdf,.pdf"
        onChange={(e) => {
          const file = e.target.files?.[0];
          e.target.value = '';
          if (file) handleUploadPdfFile(mind.activeFolderId, file);
        }}
        className="hidden"
      />

      {/* Column 2: Mind Study Explorer Secondary Sidebar */}
      <div data-tour="mind-folders" className="shrink-0 flex">
      <FoldersSidebar
        folders={mind.folders}
        notes={mind.allNotes}
        subjects={mind.subjects}
        counts={mind.counts}
        activeView={mind.activeView}
        activeFolderId={mind.activeFolderId}
        activeNoteId={
          studyStudioState.open
            ? studyStudioState.note?.id ?? null
            : keepModalState.open
              ? keepModalState.note?.id ?? null
              : null
        }
        activeSubject={mind.activeSubject}
        isCollapsed={isSidebarCollapsed}
        isMobileOpen={isMobileSidebarOpen}
        isUploadingPdf={isUploadingPdf}
        onToggleCollapse={handleToggleSidebarCollapse}
        onCloseMobile={() => setIsMobileSidebarOpen(false)}
        onSelectFolder={(id) => {
          mind.setActiveFolderId(id);
          if (id && (mind.activeView === 'cards' || mind.activeView === 'mcq')) {
            mind.setActiveView('all');
          }
        }}
        onSelectSubject={(subj) => {
          mind.setActiveSubject(subj);
          if (subj && (mind.activeView === 'cards' || mind.activeView === 'mcq')) {
            mind.setActiveView('study');
          }
        }}
        onSelectView={(v) => mind.setActiveView(v)}
        onOpenNote={openNoteItem}
        onUploadPdfToFolder={handleUploadPdfFile}
        onCreateFolder={(payload) => mind.createFolder.mutateAsync(payload)}
        onToggleFolderCollapse={(folder) =>
          mind.updateFolder.mutate({
            id: folder.id,
            data: { isCollapsed: !folder.isCollapsed },
          })
        }
        onDeleteFolder={(id) => {
          if (mind.activeFolderId === id) mind.setActiveFolderId(null);
          mind.deleteFolder.mutate(id);
          toast.success('Folder deleted');
        }}
      />
      </div>

      {/* Column 3: Main Mind Workspace */}
      <div className="flex min-w-0 flex-1 flex-col overflow-hidden">
        {/* Clean Compact Top Bar (Finance / Assets HIG parity — no bulky title banner) */}
        <header className="shrink-0 border-b border-separator-border bg-background-primary-default/85 px-3 py-2.5 backdrop-blur-xl sm:px-5 space-y-2">
          <div className="flex flex-wrap items-center justify-between gap-2">
            {/* Mobile Sidebar Trigger + Context Chip + Search */}
            <div className="flex items-center gap-2 min-w-0 flex-1">
              <button
                type="button"
                onClick={() => setIsMobileSidebarOpen(true)}
                aria-label="Open second mind explorer"
                className="flex md:hidden size-8 shrink-0 items-center justify-center rounded-xl border border-border-button-default bg-background-secondary-default text-text-primary"
              >
                <Menu className="size-4" />
              </button>

              {(activeFolder || mind.activeSubject) && (
                <div className="flex items-center gap-1.5 shrink-0">
                  {activeFolder && (
                    <span className="inline-flex items-center gap-1.5 rounded-full border border-indigo-500/25 bg-indigo-500/10 px-2.5 py-1 text-xs font-semibold text-indigo-700 dark:text-indigo-300">
                      <Brain className="size-3.5" />
                      <span className="truncate max-w-35">{activeFolder.name}</span>
                    </span>
                  )}
                  {mind.activeSubject && (
                    <Chip variant="caption" color="blue" className="gap-1">
                      <GraduationCap className="size-3" />
                      <span>{mind.activeSubject}</span>
                      <button
                        type="button"
                        onClick={() => mind.setActiveSubject(null)}
                        className="ms-0.5 hover:text-text-primary"
                      >
                        <X className="size-3" />
                      </button>
                    </Chip>
                  )}
                </div>
              )}

              <div className="relative flex-1 max-w-sm">
                <Search className="pointer-events-none absolute left-3 top-1/2 size-3.5 -translate-y-1/2 text-text-tertiary" />
                <input
                  type="text"
                  value={mind.searchQuery}
                  onChange={(e) => mind.setSearchQuery(e.target.value)}
                  placeholder="Search Second Mind..."
                  className="w-full rounded-full border border-border-button-default bg-background-secondary-default/80 py-1.5 ps-8 pe-7 text-xs text-text-primary outline-none focus:border-accent-500"
                />
                {mind.searchQuery && (
                  <button
                    type="button"
                    onClick={() => mind.setSearchQuery('')}
                    className="absolute right-2.5 top-1/2 -translate-y-1/2 text-text-tertiary hover:text-text-primary"
                  >
                    <X className="size-3.5" />
                  </button>
                )}
              </div>
            </div>

            {/* Compact Right View Controls + Unified + Create */}
            <div data-tour="mind-actions" className="flex items-center gap-1.5 shrink-0">

              <button
                type="button"
                onClick={() => setIsCommandOpen(true)}
                title="Command Palette (Ctrl+K)"
                className="hidden sm:inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-secondary-default px-2.5 py-1.5 text-xs font-medium text-text-secondary hover:text-text-primary"
              >
                <Command className="size-3.5" />
                <span className="font-mono text-[10px]">Ctrl+K</span>
              </button>

              {showNotesGrid && (
                <>
                  <SegmentedControl
                    selectedKeys={[layoutMode]}
                    onSelectionChange={(keys) => {
                      const next = Array.from(keys)[0] as 'masonry' | 'list' | undefined;
                      if (next) setLayoutMode(next);
                    }}
                    className="hidden sm:inline-flex"
                  >
                    <SegmentedControlItem id="masonry" aria-label="Grid view">
                      <LayoutGrid className="size-3.5" />
                    </SegmentedControlItem>
                    <SegmentedControlItem id="list" aria-label="List view">
                      <List className="size-3.5" />
                    </SegmentedControlItem>
                  </SegmentedControl>

                  <button
                    type="button"
                    onClick={() => {
                      setIsMultiSelect((v) => !v);
                      setSelectedIds([]);
                    }}
                    className={cx(
                      'rounded-xl border px-2.5 py-1.5 text-xs font-semibold transition-colors',
                      isMultiSelect
                        ? 'border-accent-500 bg-accent-500/15 text-accent-500'
                        : 'border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary',
                    )}
                  >
                    Select
                  </button>
                </>
              )}

              {/* Unified + Create Menu */}
              <div className="relative" ref={createMenuRef}>
                <MagneticButton
                  type="button"
                  onClick={() => setIsCreateMenuOpen((o) => !o)}
                  className="inline-flex items-center gap-1.5 rounded-xl bg-accent-600 px-3.5 py-1.5 text-xs font-semibold text-white shadow-sm hover:bg-accent-500"
                >
                  <Plus className="size-4" />
                  <span>Create</span>
                </MagneticButton>

                {isCreateMenuOpen && (
                  <>
                    <div
                      className="fixed inset-0 z-30"
                      onClick={() => setIsCreateMenuOpen(false)}
                    />
                    <div className="absolute right-0 top-full z-40 mt-2 w-56 rounded-2xl border border-border-button-default bg-background-primary-default p-1.5 shadow-sidebar td-popover-enter">
                      <button
                        type="button"
                        onClick={() => {
                          setIsCreateMenuOpen(false);
                          setKeepModalState({ open: true, note: null, mode: 'note' });
                        }}
                        className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-xs font-medium text-text-primary hover:bg-background-secondary-hover"
                      >
                        <FileText className="size-4 text-amber-500" />
                        <span>Quick Note</span>
                      </button>

                      <button
                        type="button"
                        onClick={() => {
                          setIsCreateMenuOpen(false);
                          setKeepModalState({
                            open: true,
                            note: null,
                            mode: 'checklist',
                          });
                        }}
                        className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-xs font-medium text-text-primary hover:bg-background-secondary-hover"
                      >
                        <CheckSquare className="size-4 text-cyan-500" />
                        <span>Checklist</span>
                      </button>

                      <button
                        type="button"
                        onClick={() => {
                          setIsCreateMenuOpen(false);
                          setStudyStudioState({ open: true, note: null });
                        }}
                        className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-xs font-medium text-text-primary hover:bg-background-secondary-hover"
                      >
                        <PenTool className="size-4 text-indigo-500" />
                        <span>Study Notebook</span>
                      </button>

                      <button
                        type="button"
                        onClick={() => {
                          setIsCreateMenuOpen(false);
                          setIsWhiteboardPickerOpen(true);
                        }}
                        className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-xs font-medium text-text-primary hover:bg-background-secondary-hover"
                      >
                        <Presentation className="size-4 text-blue-500" />
                        <span>Whiteboard</span>
                      </button>

                      <button
                        type="button"
                        disabled={isUploadingPdf}
                        onClick={() => {
                          setIsCreateMenuOpen(false);
                          pdfUploadInputRef.current?.click();
                        }}
                        className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-xs font-medium text-text-primary hover:bg-background-secondary-hover disabled:opacity-50"
                      >
                        {isUploadingPdf ? (
                          <Loader2 className="size-4 animate-spin text-rose-500" />
                        ) : (
                          <FileUp className="size-4 text-rose-500" />
                        )}
                        <span>Upload PDF &amp; Study</span>
                      </button>

                      <div className="my-1 h-px bg-separator-border" />

                      <button
                        type="button"
                        onClick={() => {
                          setIsCreateMenuOpen(false);
                          mind.setActiveView('mcq');
                          setOpenExternalMcqModal(true);
                        }}
                        className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-xs font-medium text-text-primary hover:bg-background-secondary-hover"
                      >
                        <HelpCircle className="size-4 text-emerald-500" />
                        <span>MCQ Set</span>
                      </button>

                      <button
                        type="button"
                        onClick={() => {
                          setIsCreateMenuOpen(false);
                          mind.setActiveView('cards');
                          setOpenExternalCardModal(true);
                        }}
                        className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-xs font-medium text-text-primary hover:bg-background-secondary-hover"
                      >
                        <Layers className="size-4 text-violet-500" />
                        <span>Flashcard</span>
                      </button>
                    </div>
                  </>
                )}
              </div>
            </div>
          </div>

          {/* Clean Rounded Pill Track Navigation */}
          <div className="flex items-center justify-between gap-2 overflow-x-auto pb-0.5 no-scrollbar">
            <div className="inline-flex items-center gap-1 rounded-full border border-separator-border bg-background-secondary-default/70 p-1">
              {(
                [
                  { id: 'all', label: 'All', count: mind.counts.all },
                  { id: 'notes', label: 'Notes', count: mind.counts.notes },
                  { id: 'study', label: 'Study', count: mind.counts.study },
                  { id: 'cards', label: 'Cards', count: mind.counts.dueFlashcards },
                  { id: 'mcq', label: 'MCQ', count: mind.counts.mcqs },
                  { id: 'important', label: 'Important', count: mind.counts.important },
                  { id: 'vault', label: 'Vault', count: 0 },
                  { id: 'pinned', label: 'Pinned', count: mind.counts.pinned },
                  { id: 'archived', label: 'Archive', count: mind.counts.archived },
                  { id: 'trash', label: 'Trash', count: mind.counts.trash },
                ] as const
              ).map((tab) => {
                const active = mind.activeView === tab.id;
                return (
                  <button
                    key={tab.id}
                    type="button"
                    onClick={() => {
                      mind.setActiveView(tab.id as MindView);
                      if (tab.id === 'cards' || tab.id === 'mcq' || tab.id === 'vault') {
                        mind.setActiveFolderId(null);
                      }
                    }}
                    className={cx(
                      'shrink-0 inline-flex items-center gap-1 rounded-full px-3 py-1 text-xs font-semibold transition-all cursor-pointer td-pressable',
                      active
                        ? 'bg-indigo-500/15 border border-indigo-500/30 text-indigo-700 dark:bg-indigo-400/20 dark:text-indigo-200 shadow-2xs'
                        : 'border border-transparent text-text-secondary hover:text-text-primary hover:bg-background-primary-default/60'
                    )}
                  >
                    <span>{tab.label}</span>
                    {tab.count > 0 && (
                      <span className="rounded-full bg-black/8 px-1.5 py-0.2 text-[10px] font-semibold tabular-nums dark:bg-white/10">
                        {tab.count}
                      </span>
                    )}
                  </button>
                );
              })}
            </div>

            {mind.activeView === 'trash' && mind.notes.length > 0 && (
              <button
                type="button"
                onClick={async () => {
                  const res = await mind.emptyTrash.mutateAsync();
                  toast.success(`Emptied ${res.deleted} trashed note(s)`);
                }}
                className="shrink-0 inline-flex items-center gap-1.5 rounded-xl bg-rose-500/12 px-3 py-1.5 text-xs font-semibold text-rose-500 hover:bg-rose-500/20"
              >
                <Trash2 className="size-3.5" />
                <span>Empty Trash</span>
              </button>
            )}
          </div>

          {/* Interactive Study Subject Preset Chips when on Study tab */}
          {mind.activeView === 'study' && (
            <div className="flex flex-wrap items-center gap-1.5 pt-0.5 td-popover-enter">
              <span className="me-1 flex items-center gap-1 text-[11px] font-semibold text-text-tertiary">
                <GraduationCap className="size-3.5 text-indigo-500" />
                Subject:
              </span>
              <button
                type="button"
                onClick={() => mind.setActiveSubject(null)}
                className={cx(
                  'rounded-full px-2.5 py-1 text-[11px] font-semibold transition-colors td-pill-slide',
                  !mind.activeSubject
                    ? 'bg-indigo-600 text-white'
                    : 'bg-background-secondary-default text-text-secondary hover:text-text-primary',
                )}
              >
                All Subjects
              </button>
              {studySubjectChips.map((subj) => {
                const selected =
                  mind.activeSubject?.toLowerCase() === subj.toLowerCase();
                return (
                  <button
                    key={subj}
                    type="button"
                    onClick={() => mind.setActiveSubject(selected ? null : subj)}
                    className={cx(
                      'rounded-full px-2.5 py-1 text-[11px] font-semibold transition-colors td-pill-slide',
                      selected
                        ? 'bg-indigo-600 text-white'
                        : 'bg-background-secondary-default text-text-secondary hover:text-text-primary',
                    )}
                  >
                    {subj}
                  </button>
                );
              })}
            </div>
          )}
        </header>

        {/* Scrollable Workspace Content */}
        <main className="flex-1 overflow-y-auto px-3 py-5 pb-24 sm:px-6 md:pb-10 custom-scrollbar">
          <div className="mx-auto max-w-7xl space-y-6">
            {mind.activeView === 'cards' ? (
              <Suspense fallback={<div className="h-64 animate-pulse rounded-2xl border border-separator-border bg-background-primary-default/60" />}>
                <FlashcardsDeckView
                  flashcards={mind.flashcards}
                  isLoading={mind.isLoadingFlashcards}
                  isCreateModalOpenExternal={openExternalCardModal}
                  onCloseCreateModalExternal={() => setOpenExternalCardModal(false)}
                  onCreateFlashcard={(input) => mind.createFlashcard.mutateAsync(input)}
                  onReviewFlashcard={(id, quality) =>
                    mind.reviewFlashcard.mutateAsync({ id, quality })
                  }
                  onDeleteFlashcard={(id) => mind.deleteFlashcard.mutateAsync(id)}
                />
              </Suspense>
            ) : mind.activeView === 'mcq' ? (
              <Suspense fallback={<div className="h-64 animate-pulse rounded-2xl border border-separator-border bg-background-primary-default/60" />}>
                <McqVaultView
                  mcqs={mind.mcqs}
                  stats={mind.mcqStats}
                  isLoading={mind.isLoadingMcqs}
                  isAddModalOpenExternal={openExternalMcqModal}
                  onCloseAddModalExternal={() => setOpenExternalMcqModal(false)}
                  onCreateMcq={(input) => mind.createMcq.mutateAsync(input)}
                  onImportMcqs={(payload) => mind.importMcqs.mutateAsync(payload)}
                  onToggleImportant={(mcq) =>
                    mind.updateMcq.mutateAsync({
                      id: mcq.id,
                      data: { isImportant: !mcq.isImportant },
                    })
                  }
                  onAttemptMcq={(id, selectedIndex) =>
                    mind.attemptMcq.mutateAsync({ id, selectedIndex })
                  }
                  onDeleteMcq={(id) => mind.deleteMcq.mutateAsync(id)}
                />
              </Suspense>
            ) : mind.activeView === 'vault' ? (
              <Suspense fallback={<div className="h-64 animate-pulse rounded-2xl border border-separator-border bg-background-primary-default/60" />}>
                <PrivateVaultView />
              </Suspense>
            ) : mind.activeView === 'important' ? (
              <Suspense fallback={<div className="h-64 animate-pulse rounded-2xl border border-separator-border bg-background-primary-default/60" />}>
                <ImportantBentoView
                  notes={mind.notes}
                  mcqs={mind.mcqs}
                  onOpenNote={(n) => void openNoteItem(n)}
                  onAttemptMcq={(id, selectedIndex) =>
                    mind.attemptMcq.mutateAsync({ id, selectedIndex })
                  }
                  onToggleMcqImportant={(mcq) =>
                    mind.updateMcq.mutateAsync({
                      id: mcq.id,
                      data: { isImportant: !mcq.isImportant },
                    })
                  }
                />
              </Suspense>
            ) : (
              <>
                {/* Quick Keep Capture Strip on All / Notes / Study */}
                {(mind.activeView === 'all' ||
                  mind.activeView === 'notes' ||
                  mind.activeView === 'study') && (
                  <div className="mx-auto max-w-2xl">
                    <AstryxSurface
                      variant="elevated"
                      className="flex items-center justify-between gap-2 px-4 py-2.5"
                    >
                      <button
                        type="button"
                        onClick={() =>
                          mind.activeView === 'study'
                            ? setStudyStudioState({ open: true, note: null })
                            : setKeepModalState({
                                open: true,
                                note: null,
                                mode: 'note',
                              })
                        }
                        className="min-w-0 flex-1 text-left text-sm text-text-tertiary hover:text-text-primary transition-colors"
                      >
                        {mind.activeView === 'study'
                          ? 'Start a new Cornell or Ruled Study Notebook...'
                          : 'Take a quick note...'}
                      </button>

                      <div className="flex items-center gap-1 shrink-0">
                        <button
                          type="button"
                          title="New Checklist"
                          onClick={() =>
                            setKeepModalState({
                              open: true,
                              note: null,
                              mode: 'checklist',
                            })
                          }
                          className="flex size-8 items-center justify-center rounded-xl text-text-secondary hover:bg-background-secondary-hover hover:text-cyan-500"
                        >
                          <CheckSquare className="size-4" />
                        </button>
                        <button
                          type="button"
                          title="New Study Notebook"
                          onClick={() =>
                            setStudyStudioState({ open: true, note: null })
                          }
                          className="flex size-8 items-center justify-center rounded-xl text-text-secondary hover:bg-background-secondary-hover hover:text-indigo-500"
                        >
                          <PenTool className="size-4" />
                        </button>
                        <button
                          type="button"
                          title="Upload PDF & Study"
                          disabled={isUploadingPdf}
                          onClick={() => pdfUploadInputRef.current?.click()}
                          className="flex size-8 items-center justify-center rounded-xl text-text-secondary hover:bg-background-secondary-hover hover:text-rose-500 disabled:opacity-50"
                        >
                          {isUploadingPdf ? (
                            <Loader2 className="size-4 animate-spin" />
                          ) : (
                            <FileUp className="size-4" />
                          )}
                        </button>
                      </div>
                    </AstryxSurface>
                  </div>
                )}

                {/* Notes Masonry / List Grid */}
                {mind.isLoadingNotes ? (
                  <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
                    {[1, 2, 3, 4].map((i) => (
                      <div
                        key={i}
                        className="h-44 animate-pulse rounded-2xl border border-separator-border bg-background-primary-default/60"
                      />
                    ))}
                  </div>
                ) : mind.notes.length === 0 ? (
                  <AstryxSurface variant="elevated" className="mx-auto max-w-lg p-8 text-center space-y-3">
                    <FolderOpen className="mx-auto size-10 text-indigo-500/80" />
                    <h3 className="text-title-3-semibold text-text-primary">
                      Nothing here yet
                    </h3>
                    <p className="text-body-2-regular text-text-secondary">
                      {mind.activeView === 'trash'
                        ? 'Your trash is clean.'
                        : 'Capture a quick note, checklist, or open a full Saber Study Notebook.'}
                    </p>
                    {mind.activeView !== 'trash' && (
                      <div className="flex flex-wrap items-center justify-center gap-2 pt-1">
                        <button
                          type="button"
                          onClick={() =>
                            setKeepModalState({ open: true, note: null, mode: 'note' })
                          }
                          className="rounded-xl border border-border-button-default bg-background-secondary-default px-3.5 py-2 text-xs font-semibold text-text-primary hover:bg-background-secondary-hover"
                        >
                          + Quick Note
                        </button>
                        <button
                          type="button"
                          onClick={() =>
                            setStudyStudioState({ open: true, note: null })
                          }
                          className="rounded-xl bg-accent-600 px-3.5 py-2 text-xs font-semibold text-white hover:bg-accent-500"
                        >
                          + Study Notebook
                        </button>
                      </div>
                    )}
                  </AstryxSurface>
                ) : (
                  <div className="space-y-6">
                    {pinnedNotes.length > 0 && (
                      <section className="space-y-2.5">
                        <div className="flex items-center gap-1.5 px-1 text-[11px] font-bold uppercase tracking-widest text-text-tertiary">
                          <Pin className="size-3" />
                          <span>Pinned</span>
                        </div>
                        <div
                          className={
                            layoutMode === 'masonry'
                              ? 'columns-1 sm:columns-2 lg:columns-3 xl:columns-4 gap-4'
                              : 'flex flex-col gap-3 max-w-3xl mx-auto'
                          }
                        >
                          {pinnedNotes.map(renderNoteCard)}
                        </div>
                      </section>
                    )}

                    {regularNotes.length > 0 && (
                      <section className="space-y-2.5">
                        {pinnedNotes.length > 0 && (
                          <div className="px-1 text-[11px] font-bold uppercase tracking-widest text-text-tertiary">
                            Others
                          </div>
                        )}
                        <div
                          className={
                            layoutMode === 'masonry'
                              ? 'columns-1 sm:columns-2 lg:columns-3 xl:columns-4 gap-4'
                              : 'flex flex-col gap-3 max-w-3xl mx-auto'
                          }
                        >
                          {regularNotes.map(renderNoteCard)}
                        </div>
                      </section>
                    )}
                  </div>
                )}
              </>
            )}
          </div>
        </main>
      </div>

      {/* Multi-Select Bencho-Styled Batch Dock */}
      <MindBatchDock
        selectedCount={selectedIds.length}
        isTrashView={mind.activeView === 'trash'}
        isArchivedView={mind.activeView === 'archived'}
        isPending={mind.batchNotes.isPending}
        onAction={handleBatchAction}
        onClearSelection={() => {
          setSelectedIds([]);
          setIsMultiSelect(false);
        }}
      />

      {/* Google Keep Note & Checklist Modal */}
      <KeepNoteModal
        isOpen={keepModalState.open}
        note={keepModalState.note}
        initialMode={keepModalState.mode}
        defaultFolderId={mind.activeFolderId}
        onClose={() =>
          setKeepModalState({ open: false, note: null, mode: 'note' })
        }
        onCreate={(input) => mind.createNote.mutateAsync(input)}
        onUpdate={(id, data) => mind.updateNote.mutateAsync({ id, data })}
        onDeleteForever={(id) => mind.deleteNote.mutateAsync(id)}
        onSummarize={(id, extraText) =>
          mind.summarizeNote.mutateAsync({ id, extraText })
        }
      />

      {/* Saber-Inspired Study Canvas Studio (Lazy-loaded on open) */}
      {studyStudioState.open && (
        <Suspense fallback={null}>
          <StudyCanvasStudio
            isOpen={studyStudioState.open}
            note={studyStudioState.note}
            ownerId={user?.id ?? null}
            defaultFolderId={mind.activeFolderId}
            defaultSubject={mind.activeSubject}
            defaultPaperPattern={studyStudioState.defaultPaperPattern}
            defaultTitle={studyStudioState.defaultTitle}
            defaultDarkPaper={studyStudioState.defaultDarkPaper}
            onClose={() => {
              setStudyStudioState({ open: false, note: null });
              navigate(buildMindPath(mind.folders, mind.activeFolderId), { replace: true });
            }}
            onOpenFocusTimer={() => setFocusReopenTrigger((n) => n + 1)}
            onCreateNote={(input) => mind.createNote.mutateAsync(input)}
            onUpdateNote={(id, data) => mind.updateNote.mutateAsync({ id, data })}
            onSummarizeNote={(id, extraText) =>
              mind.summarizeNote.mutateAsync({ id, extraText })
            }
            onCreateFlashcard={(input) => mind.createFlashcard.mutateAsync(input)}
          />
        </Suspense>
      )}

      {/* Whiteboard Design Picker Modal */}
      {isWhiteboardPickerOpen && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/55 p-4 backdrop-blur-xs"
          onClick={() => setIsWhiteboardPickerOpen(false)}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="max-h-[90dvh] w-full max-w-2xl overflow-y-auto rounded-2xl border border-border-button-default bg-background-primary-default p-5 shadow-sidebar space-y-4 td-popover-enter custom-scrollbar"
          >
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2">
                <Presentation className="size-5 text-blue-500" />
                <div>
                  <h3 className="text-title-3-semibold text-text-primary">
                    New Whiteboard
                  </h3>
                  <p className="text-caption-1-regular text-text-secondary">
                    Choose a board design to open directly in Study Studio
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setIsWhiteboardPickerOpen(false)}
                className="rounded-lg p-1 text-text-tertiary hover:text-text-primary"
              >
                <X className="size-4" />
              </button>
            </div>

            <div className="grid grid-cols-2 sm:grid-cols-3 gap-3">
              {WHITEBOARD_TEMPLATES.map((tpl) => (
                <button
                  key={tpl.id}
                  type="button"
                  onClick={() => {
                    setIsWhiteboardPickerOpen(false);
                    setStudyStudioState({
                      open: true,
                      note: null,
                      defaultPaperPattern: tpl.pattern,
                      defaultTitle: tpl.title,
                      defaultDarkPaper: tpl.darkPaper,
                    });
                  }}
                  className="group flex flex-col overflow-hidden rounded-xl border border-border-button-default bg-background-secondary-default/50 text-left transition-all hover:border-blue-500 hover:shadow-md"
                >
                  <div
                    className="h-20 w-full border-b border-separator-border transition-transform duration-200 group-hover:scale-[1.02]"
                    style={getWhiteboardPreviewStyle(tpl.pattern, tpl.darkPaper)}
                  />
                  <div className="p-2.5">
                    <div className="text-xs font-semibold text-text-primary">
                      {tpl.label}
                    </div>
                    <div className="text-[11px] text-text-tertiary">
                      {tpl.subtitle}
                    </div>
                  </div>
                </button>
              ))}
            </div>
          </div>
        </div>
      )}

      {/* Ctrl+K Command Palette */}
      <CommandPalette
        isOpen={isCommandOpen}
        onOpenChange={setIsCommandOpen}
        placeholder="Jump to notes, study sheets, decks, or create..."
        onAction={(key) => {
          const k = String(key);
          if (k === 'create:note') {
            setKeepModalState({ open: true, note: null, mode: 'note' });
          } else if (k === 'create:checklist') {
            setKeepModalState({ open: true, note: null, mode: 'checklist' });
          } else if (k === 'create:study') {
            setStudyStudioState({ open: true, note: null });
          } else if (k === 'create:whiteboard') {
            setIsWhiteboardPickerOpen(true);
          } else if (k === 'create:pdf') {
            pdfUploadInputRef.current?.click();
          } else if (k === 'create:card') {
            mind.setActiveView('cards');
            setOpenExternalCardModal(true);
          } else if (k === 'create:mcq') {
            mind.setActiveView('mcq');
            setOpenExternalMcqModal(true);
          } else if (k.startsWith('view:')) {
            mind.setActiveView(k.replace('view:', '') as MindView);
          } else if (k.startsWith('note:')) {
            const id = k.replace('note:', '');
            const found = mind.notes.find((n) => n.id === id);
            if (found) openNoteItem(found);
          }
        }}
      >
        <CommandPaletteSection title="Create">
          <CommandPaletteItem id="create:note" icon={FileText}>
            New Quick Note
          </CommandPaletteItem>
          <CommandPaletteItem id="create:checklist" icon={CheckSquare}>
            New Checklist
          </CommandPaletteItem>
          <CommandPaletteItem id="create:study" icon={PenTool}>
            New Study Notebook
          </CommandPaletteItem>
          <CommandPaletteItem id="create:whiteboard" icon={Presentation}>
            New Whiteboard
          </CommandPaletteItem>
          <CommandPaletteItem id="create:pdf" icon={FileUp}>
            Upload PDF &amp; Study
          </CommandPaletteItem>
          <CommandPaletteItem id="create:card" icon={Layers}>
            New Flashcard
          </CommandPaletteItem>
          <CommandPaletteItem id="create:mcq" icon={HelpCircle}>
            New MCQ Set
          </CommandPaletteItem>
        </CommandPaletteSection>

        <CommandPaletteSection title="Switch View">
          <CommandPaletteItem id="view:all" icon={Layers}>
            All Mind Items
          </CommandPaletteItem>
          <CommandPaletteItem id="view:study" icon={PenTool}>
            Study Notebooks
          </CommandPaletteItem>
          <CommandPaletteItem id="view:cards" icon={Sparkles}>
            SM-2 Flashcards
          </CommandPaletteItem>
          <CommandPaletteItem id="view:mcq" icon={HelpCircle}>
            MCQ Savings Vault
          </CommandPaletteItem>
          <CommandPaletteItem id="view:important" icon={BookmarkCheck}>
            Important Bento Vault
          </CommandPaletteItem>
          <CommandPaletteItem id="view:vault" icon={Lock}>
            Private Vault
          </CommandPaletteItem>
        </CommandPaletteSection>

        {mind.notes.length > 0 && (
          <CommandPaletteSection title="Notes & Notebooks">
            {mind.notes.slice(0, 12).map((n) => (
              <CommandPaletteItem
                key={n.id}
                id={`note:${n.id}`}
                icon={n.noteType === 'study_canvas' ? PenTool : FileText}
                description={n.studySubject || n.noteType}
              >
                {n.title || 'Untitled Note'}
              </CommandPaletteItem>
            ))}
          </CommandPaletteSection>
        )}
      </CommandPalette>

      <StudyFocusCornerPrompt
        reopenTrigger={focusReopenTrigger}
        studyContext={(() => {
          if (studyStudioState.open) {
            return {
              id: studyStudioState.note?.id ?? null,
              title: studyStudioState.note?.title || studyStudioState.defaultTitle || 'Study Notebook',
              kind: 'canvas',
            } satisfies StudyFocusContextInfo;
          }
          if (keepModalState.open) {
            return {
              id: keepModalState.note?.id ?? null,
              title: keepModalState.note?.title || (keepModalState.mode === 'checklist' ? 'Study Checklist' : 'Study Note'),
              kind: 'note',
            } satisfies StudyFocusContextInfo;
          }
          if (mind.activeView === 'cards') {
            return { id: null, title: 'SM-2 Flashcards Review', kind: 'flashcards' } satisfies StudyFocusContextInfo;
          }
          if (mind.activeView === 'mcq') {
            return { id: null, title: 'MCQ Exam Practice', kind: 'mcq' } satisfies StudyFocusContextInfo;
          }
          return null;
        })()}
      />
    </div>
  );
};
