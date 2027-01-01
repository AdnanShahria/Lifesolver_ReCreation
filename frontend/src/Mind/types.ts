export type NoteType = 'note' | 'checklist' | 'study_canvas';

export type PaperPattern =
  | 'none'
  | 'lined'
  | 'college'
  | 'grid'
  | 'dots'
  | 'cornell'
  | 'staffs';

export type MindView =
  | 'all'
  | 'notes'
  | 'study'
  | 'cards'
  | 'mcq'
  | 'important'
  | 'vault'
  | 'pinned'
  | 'favorites'
  | 'archived'
  | 'trash';

export type NoteColorKey =
  | 'default'
  | 'violet'
  | 'cyan'
  | 'emerald'
  | 'amber'
  | 'rose'
  | 'indigo'
  | 'slate';

export interface ChecklistItem {
  id: string;
  text: string;
  checked: boolean;
}

export interface CanvasPoint {
  x: number;
  y: number;
  pressure?: number;
}

export interface CanvasStroke {
  id: string;
  tool: 'pen' | 'highlighter';
  color: string;
  size: number;
  opacity: number;
  points: CanvasPoint[];
}

export interface CanvasImage {
  id: string;
  x: number;
  y: number;
  width: number;
  height: number;
  dataUrl: string;
  src?: string;
  name?: string;
}

export function resolveCanvasImageSrc(img: Partial<CanvasImage> | null | undefined): string {
  if (!img) return '';
  return (img.dataUrl || img.src || '').trim();
}

export interface CanvasTextBox {
  id: string;
  x: number;
  y: number;
  width: number;
  text: string;
  fontSize: number;
  color: number | string;
  isBold?: boolean;
}

export interface CanvasComment {
  id: string;
  x: number;
  y: number;
  text: string;
  color: string;
  resolved?: boolean;
  createdAt: string;
}

/** Unlimited clickable saved canvas markers pinned anywhere on a PDF/Study page */
export interface CanvasPinMark {
  id: string;
  x: number;
  y: number;
  title: string;
  color: string;
  createdAt: string;
}

export interface PdfLineBox {
  x: number;
  y: number;
  width: number;
  height: number;
}

export interface StudyPageData {
  id: string;
  width: number;
  height: number;
  paperPattern: PaperPattern;
  paperColor: string;
  strokes: CanvasStroke[];
  images: CanvasImage[];
  textBoxes: CanvasTextBox[];
  lineBoxes?: PdfLineBox[];
  isBookmarked?: boolean;
  pdfPageNumber?: number;
  outlineTitle?: string;
  comments?: CanvasComment[];
  canvasPins?: CanvasPinMark[];
}

export interface StudyCanvasData {
  version: number;
  activePageIndex: number;
  darkPaper?: boolean;
  darkBackdrop?: boolean;
  sourcePdfName?: string;
  sourcePdfUrl?: string;
  sourcePdfPageCount?: number;
  thumbnailUrl?: string | null;
  pages: StudyPageData[];
}

export interface NoteItem {
  id: string;
  folderId: string | null;
  title: string;
  content: string;
  noteType: NoteType;
  checklist: ChecklistItem[];
  canvasData: StudyCanvasData | null;
  paperPattern: PaperPattern;
  paperColor: string;
  studySubject: string | null;
  aiSummary: string | null;
  markedSnippet: string | null;
  tags: string[];
  isPinned: boolean;
  isFavorite: boolean;
  isImportant: boolean;
  color: string;
  isArchived: boolean;
  isTrashed: boolean;
  serialNumber?: number;
  lastOpenedAt?: string | null;
  updatedAt: string;
  createdAt: string;
}

export interface NoteFolder {
  id: string;
  name: string;
  parentFolderId: string | null;
  color: string;
  icon: string;
  orderIndex: number;
  isCollapsed: boolean;
  noteCount?: number;
  createdAt: string;
}

export interface FlashcardItem {
  id: string;
  front: string;
  back: string;
  deckName: string;
  repetitions: number;
  interval: number;
  easeFactor: number;
  nextReviewDate: string;
  noteId: string | null;
  isDue: boolean;
  createdAt: string;
}

export interface McqItem {
  id: string;
  partName: string;
  subject: string;
  question: string;
  options: string[];
  correctIndex: number;
  explanation: string;
  isImportant: boolean;
  attemptsCount: number;
  correctCount: number;
  lastResult: 'correct' | 'wrong' | string | null;
  noteId: string | null;
  createdAt: string;
  updatedAt: string;
}

export interface MindCounts {
  all: number;
  notes: number;
  study: number;
  pinned: number;
  favorites: number;
  important: number;
  importantNotes: number;
  importantMcqs: number;
  mcqs: number;
  archived: number;
  trash: number;
  dueFlashcards: number;
}

export interface McqStats {
  total: number;
  important: number;
  accuracyPct: number;
}

export interface CreateNoteInput {
  title?: string;
  content?: string;
  noteType?: NoteType;
  folderId?: string | null;
  checklist?: ChecklistItem[];
  canvasData?: StudyCanvasData | null;
  paperPattern?: PaperPattern;
  paperColor?: string;
  studySubject?: string | null;
  aiSummary?: string | null;
  markedSnippet?: string | null;
  tags?: string[];
  color?: string;
  isPinned?: boolean;
  isFavorite?: boolean;
  isImportant?: boolean;
}

export interface UpdateNoteInput {
  title?: string;
  content?: string;
  noteType?: NoteType;
  folderId?: string | null;
  checklist?: ChecklistItem[] | null;
  canvasData?: StudyCanvasData | null;
  paperPattern?: PaperPattern;
  paperColor?: string;
  studySubject?: string | null;
  aiSummary?: string | null;
  markedSnippet?: string | null;
  tags?: string[];
  color?: string;
  isPinned?: boolean;
  isFavorite?: boolean;
  isImportant?: boolean;
  isArchived?: boolean;
  isTrashed?: boolean;
  touchLastOpened?: boolean;
}

export type BatchNoteAction =
  | 'pin'
  | 'unpin'
  | 'important'
  | 'unimportant'
  | 'archive'
  | 'unarchive'
  | 'trash'
  | 'restore'
  | 'delete'
  | 'move'
  | 'color';

export const STUDY_SUBJECT_PRESETS = [
  'MATH 204',
  'CS 402',
  'Physics',
  'Biology',
  'Chemistry',
] as const;

export const PAPER_PATTERN_LABELS: Record<PaperPattern, string> = {
  none: 'Blank',
  lined: 'Ruled',
  college: 'College',
  grid: 'Grid',
  dots: 'Dots',
  cornell: 'Cornell',
  staffs: 'Staffs',
};

export const NOTE_COLOR_STYLES: Record<
  NoteColorKey,
  {
    label: string;
    dot: string;
    cardBg: string;
    cardBorder: string;
    modalBg: string;
    modalBorder: string;
  }
> = {
  default: {
    label: 'Obsidian',
    dot: 'bg-zinc-400',
    cardBg:
      'backdrop-blur-xl bg-white/65 dark:bg-gradient-to-br dark:from-[#151a28]/60 dark:to-[#0d111b]/65',
    cardBorder: 'border-white/40 border-b-slate-200/70 dark:border-white/10 dark:border-t-white/20',
    modalBg: 'backdrop-blur-2xl bg-white/90 dark:bg-[#111521]/92',
    modalBorder: 'border-white/50 dark:border-white/14',
  },
  violet: {
    label: 'Violet',
    dot: 'bg-violet-500',
    cardBg:
      'backdrop-blur-xl bg-gradient-to-br from-violet-100/60 via-violet-50/45 to-white/55 dark:from-violet-900/40 dark:via-[#17132e]/50 dark:to-[#0f101d]/60',
    cardBorder: 'border-violet-300/45 border-t-white/60 dark:border-violet-400/25 dark:border-t-violet-300/35',
    modalBg:
      'backdrop-blur-2xl bg-gradient-to-br from-violet-50/95 via-white/90 to-white/92 dark:from-[#1b1436]/94 dark:via-[#131526]/94 dark:to-[#0e111b]/95',
    modalBorder: 'border-violet-300/60 dark:border-violet-400/35',
  },
  cyan: {
    label: 'Cyan',
    dot: 'bg-cyan-500',
    cardBg:
      'backdrop-blur-xl bg-gradient-to-br from-cyan-100/60 via-cyan-50/45 to-white/55 dark:from-cyan-900/38 dark:via-[#0d1d2a]/50 dark:to-[#0c111d]/60',
    cardBorder: 'border-cyan-300/45 border-t-white/60 dark:border-cyan-400/25 dark:border-t-cyan-300/35',
    modalBg:
      'backdrop-blur-2xl bg-gradient-to-br from-cyan-50/95 via-white/90 to-white/92 dark:from-[#0f232f]/94 dark:via-[#101826]/94 dark:to-[#0d111b]/95',
    modalBorder: 'border-cyan-300/60 dark:border-cyan-400/35',
  },
  emerald: {
    label: 'Emerald',
    dot: 'bg-emerald-500',
    cardBg:
      'backdrop-blur-xl bg-gradient-to-br from-emerald-100/60 via-emerald-50/45 to-white/55 dark:from-emerald-900/38 dark:via-[#0d221c]/50 dark:to-[#0c111a]/60',
    cardBorder: 'border-emerald-300/45 border-t-white/60 dark:border-emerald-400/25 dark:border-t-emerald-300/35',
    modalBg:
      'backdrop-blur-2xl bg-gradient-to-br from-emerald-50/95 via-white/90 to-white/92 dark:from-[#0f2620]/94 dark:via-[#101823]/94 dark:to-[#0d111a]/95',
    modalBorder: 'border-emerald-300/60 dark:border-emerald-400/35',
  },
  amber: {
    label: 'Amber',
    dot: 'bg-amber-500',
    cardBg:
      'backdrop-blur-xl bg-gradient-to-br from-amber-100/60 via-amber-50/45 to-white/55 dark:from-amber-900/35 dark:via-[#23190e]/50 dark:to-[#11121a]/60',
    cardBorder: 'border-amber-300/45 border-t-white/60 dark:border-amber-400/25 dark:border-t-amber-300/35',
    modalBg:
      'backdrop-blur-2xl bg-gradient-to-br from-amber-50/95 via-white/90 to-white/92 dark:from-[#261c10]/94 dark:via-[#151521]/94 dark:to-[#0e111a]/95',
    modalBorder: 'border-amber-300/60 dark:border-amber-400/35',
  },
  rose: {
    label: 'Rose',
    dot: 'bg-rose-500',
    cardBg:
      'backdrop-blur-xl bg-gradient-to-br from-rose-100/60 via-rose-50/45 to-white/55 dark:from-rose-900/35 dark:via-[#26121b]/50 dark:to-[#11121a]/60',
    cardBorder: 'border-rose-300/45 border-t-white/60 dark:border-rose-400/25 dark:border-t-rose-300/35',
    modalBg:
      'backdrop-blur-2xl bg-gradient-to-br from-rose-50/95 via-white/90 to-white/92 dark:from-[#28131d]/94 dark:via-[#161321]/94 dark:to-[#0e111a]/95',
    modalBorder: 'border-rose-300/60 dark:border-rose-400/35',
  },
  indigo: {
    label: 'Indigo',
    dot: 'bg-indigo-500',
    cardBg:
      'backdrop-blur-xl bg-gradient-to-br from-indigo-100/60 via-indigo-50/45 to-white/55 dark:from-indigo-900/40 dark:via-[#131833]/52 dark:to-[#0d101c]/62',
    cardBorder: 'border-indigo-300/45 border-t-white/60 dark:border-indigo-400/25 dark:border-t-indigo-300/35',
    modalBg:
      'backdrop-blur-2xl bg-gradient-to-br from-indigo-50/95 via-white/90 to-white/92 dark:from-[#151a38]/94 dark:via-[#111525]/94 dark:to-[#0d101b]/95',
    modalBorder: 'border-indigo-300/60 dark:border-indigo-400/35',
  },
  slate: {
    label: 'Slate',
    dot: 'bg-slate-500',
    cardBg:
      'backdrop-blur-xl bg-gradient-to-br from-slate-200/55 via-slate-100/45 to-white/55 dark:from-slate-800/50 dark:via-[#141a26]/55 dark:to-[#0d1118]/65',
    cardBorder: 'border-white/40 border-b-slate-300/60 dark:border-slate-400/20 dark:border-t-white/20',
    modalBg:
      'backdrop-blur-2xl bg-gradient-to-br from-slate-50/95 via-white/90 to-white/92 dark:from-[#18202d]/94 dark:via-[#121622]/94 dark:to-[#0d1119]/95',
    modalBorder: 'border-slate-300/60 dark:border-slate-400/30',
  },
};

export function getNoteColorStyle(color?: string | null) {
  const key = (color || 'default') as NoteColorKey;
  return NOTE_COLOR_STYLES[key] ?? NOTE_COLOR_STYLES.default;
}
