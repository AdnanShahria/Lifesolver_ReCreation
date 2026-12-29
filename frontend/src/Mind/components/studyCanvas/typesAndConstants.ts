import type React from 'react';

export type StudioTool =
  | 'pen'
  | 'highlighter'
  | 'eraser'
  | 'text'
  | 'lasso'
  | 'comment'
  | 'laser'
  | 'pan';

export type CanvasInputMode = 'stylus' | 'universal' | 'touch';

export const INPUT_MODE_STORAGE_KEY = 'lifesolver_mind_input_mode';

export type StylusShortcutAction =
  | 'none'
  | 'eraser'
  | 'highlighter'
  | 'pen'
  | 'lasso'
  | 'pan'
  | 'undo'
  | 'redo'
  | 'toggle_toolbar';

export interface StylusShortcutConfig {
  doubleClick: StylusShortcutAction;
  tripleClick: StylusShortcutAction;
}

export const STYLUS_SHORTCUTS_STORAGE_KEY = 'lifesolver_mind_stylus_shortcuts_v1';

export const DEFAULT_STYLUS_SHORTCUTS: StylusShortcutConfig = {
  doubleClick: 'eraser',
  tripleClick: 'highlighter',
};

export const STYLUS_SHORTCUT_OPTIONS: ReadonlyArray<{
  value: StylusShortcutAction;
  label: string;
}> = [
  { value: 'eraser', label: 'Eraser' },
  { value: 'highlighter', label: 'Highlighter' },
  { value: 'pen', label: 'Pen' },
  { value: 'lasso', label: 'Lasso Select' },
  { value: 'pan', label: 'Scroll / Pan' },
  { value: 'undo', label: 'Undo' },
  { value: 'redo', label: 'Redo' },
  { value: 'toggle_toolbar', label: 'Toggle Toolbar' },
  { value: 'none', label: 'Disabled' },
];

export function getTouchPointerMetrics(e: React.PointerEvent<HTMLCanvasElement>) {
  const w = e.width || 0;
  const h = e.height || 0;
  const maxDim = Math.max(w, h);
  const area = Math.PI * (w / 2) * (h / 2);
  const hasDynamicSize =
    w > 1 &&
    h > 1 &&
    !(Math.abs(w - 23) < 0.5 && Math.abs(h - 23) < 0.5);
  return { maxDim, area, hasDynamicSize };
}

export interface LaserSegment {
  pageIndex: number;
  x1: number;
  y1: number;
  x2: number;
  y2: number;
  createdAt: number;
}

export const PAGE_WIDTH = 1000;
export const PAGE_HEIGHT = 1414;
export const BASE_DISPLAY_WIDTH = 820;

export const STUDY_BG_PRESETS = [
  { id: 'white', label: 'White', color: '#FFFFFF', isDark: false },
  { id: 'dark', label: 'Dark', color: '#111318', isDark: true },
  { id: 'grey', label: 'Soft Grey', color: '#E5E7EB', isDark: false },
  { id: 'charcoal', label: 'Charcoal', color: '#2B303A', isDark: true },
  { id: 'cream', label: 'Warm Cream', color: '#FFF9EC', isDark: false },
  { id: 'mint', label: 'Soft Mint', color: '#ECFDF5', isDark: false },
] as const;

export const INFINITE_CANVAS_KEY = 'ls_mind_infinite_canvas';

export const INK_PALETTE = [
  '#0f172a',
  '#4f46e5',
  '#0284c7',
  '#059669',
  '#dc2626',
  '#d97706',
  '#9333ea',
];

export const HIGHLIGHTER_PALETTE = [
  '#fde047',
  '#67e8f9',
  '#86efac',
  '#f9a8d4',
  '#c4b5fd',
];

export const COMMENT_COLORS = ['#f59e0b', '#06b6d4', '#8b5cf6', '#10b981', '#f43f5e'];

export interface StickyQuickNote {
  id: string;
  text: string;
  pinned?: boolean;
  createdAt: string;
}

export interface MindFileAttachment {
  id?: string;
  key?: string;
  name: string;
  mimeType?: string;
  size?: number;
  url?: string;
  createdAt?: string;
}

export const LASSO_RECOLOR_SWATCHES = [
  '#0f172a',
  '#4f46e5',
  '#0284c7',
  '#059669',
  '#dc2626',
  '#d97706',
  '#9333ea',
  '#fde047',
];
