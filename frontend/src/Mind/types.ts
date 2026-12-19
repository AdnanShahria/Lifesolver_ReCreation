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

export interface StudyPageData {
  id: string;
  width: number;
  height: number;
  paperPattern: PaperPattern;
  paperColor: string;
  strokes: CanvasStroke[];
  images: CanvasImage[];
  textBoxes: CanvasTextBox[];
  isBookmarked?: boolean;
  pdfPageNumber?: number;
  outlineTitle?: string;
  comments?: CanvasComment[];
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
      'bg-white/95 dark:bg-gradient-to-br dark:from-[#151a28]/95 dark:to-[#0d111b]/98',
    cardBorder: 'border-slate-200 dark:border-white/12',
    modalBg: 'bg-white dark:bg-[#111521]/98',
    modalBorder: 'border-slate-200 dark:border-white/14',
  },
  violet: {
    label: 'Violet',
    dot: 'bg-violet-500',
    cardBg:
      'bg-gradient-to-br from-violet-50 to-white dark:from-violet-950/75 dark:via-[#17132e]/92 dark:to-[#0f101d]/96',
    cardBorder: 'border-violet-200 dark:border-violet-400/30',
    modalBg:
      'bg-gradient-to-br from-violet-50 via-white to-white dark:from-[#1b1436]/98 dark:via-[#131526]/98 dark:to-[#0e111b]/98',
    modalBorder: 'border-violet-300 dark:border-violet-400/35',
  },
  cyan: {
    label: 'Cyan',
    dot: 'bg-cyan-500',
    cardBg:
      'bg-gradient-to-br from-cyan-50 to-white dark:from-cyan-950/70 dark:via-[#0d1d2a]/92 dark:to-[#0c111d]/96',
    cardBorder: 'border-cyan-200 dark:border-cyan-400/30',
    modalBg:
      'bg-gradient-to-br from-cyan-50 via-white to-white dark:from-[#0f232f]/98 dark:via-[#101826]/98 dark:to-[#0d111b]/98',
    modalBorder: 'border-cyan-300 dark:border-cyan-400/35',
  },
  emerald: {
    label: 'Emerald',
    dot: 'bg-emerald-500',
    cardBg:
      'bg-gradient-to-br from-emerald-50 to-white dark:from-emerald-950/70 dark:via-[#0d221c]/92 dark:to-[#0c111a]/96',
    cardBorder: 'border-emerald-200 dark:border-emerald-400/30',
    modalBg:
      'bg-gradient-to-br from-emerald-50 via-white to-white dark:from-[#0f2620]/98 dark:via-[#101823]/98 dark:to-[#0d111a]/98',
    modalBorder: 'border-emerald-300 dark:border-emerald-400/35',
  },
  amber: {
    label: 'Amber',
    dot: 'bg-amber-500',
    cardBg:
      'bg-gradient-to-br from-amber-50 to-white dark:from-amber-950/65 dark:via-[#23190e]/92 dark:to-[#11121a]/96',
    cardBorder: 'border-amber-200 dark:border-amber-400/30',
    modalBg:
      'bg-gradient-to-br from-amber-50 via-white to-white dark:from-[#261c10]/98 dark:via-[#151521]/98 dark:to-[#0e111a]/98',
    modalBorder: 'border-amber-300 dark:border-amber-400/35',
  },
  rose: {
    label: 'Rose',
    dot: 'bg-rose-500',
    cardBg:
      'bg-gradient-to-br from-rose-50 to-white dark:from-rose-950/65 dark:via-[#26121b]/92 dark:to-[#11121a]/96',
    cardBorder: 'border-rose-200 dark:border-rose-400/30',
    modalBg:
      'bg-gradient-to-br from-rose-50 via-white to-white dark:from-[#28131d]/98 dark:via-[#161321]/98 dark:to-[#0e111a]/98',
    modalBorder: 'border-rose-300 dark:border-rose-400/35',
  },
  indigo: {
    label: 'Indigo',
    dot: 'bg-indigo-500',
    cardBg:
      'bg-gradient-to-br from-indigo-50 to-white dark:from-indigo-950/75 dark:via-[#131833]/92 dark:to-[#0d101c]/96',
    cardBorder: 'border-indigo-200 dark:border-indigo-400/30',
    modalBg:
      'bg-gradient-to-br from-indigo-50 via-white to-white dark:from-[#151a38]/98 dark:via-[#111525]/98 dark:to-[#0d101b]/98',
    modalBorder: 'border-indigo-300 dark:border-indigo-400/35',
  },
  slate: {
    label: 'Slate',
    dot: 'bg-slate-500',
    cardBg:
      'bg-gradient-to-br from-slate-100 to-white dark:from-slate-800/80 dark:via-[#141a26]/94 dark:to-[#0d1118]/97',
    cardBorder: 'border-slate-300 dark:border-slate-400/25',
    modalBg:
      'bg-gradient-to-br from-slate-50 via-white to-white dark:from-[#18202d]/98 dark:via-[#121622]/98 dark:to-[#0d1119]/98',
    modalBorder: 'border-slate-300 dark:border-slate-400/30',
  },
};

export function getNoteColorStyle(color?: string | null) {
  const key = (color || 'default') as NoteColorKey;
  return NOTE_COLOR_STYLES[key] ?? NOTE_COLOR_STYLES.default;
}
