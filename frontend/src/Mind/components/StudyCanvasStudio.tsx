import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import * as pdfjsLib from 'pdfjs-dist';
import pdfWorkerUrl from 'pdfjs-dist/build/pdf.worker.min.mjs?url';
import {
  DndContext,
  KeyboardSensor,
  PointerSensor,
  closestCenter,
  useSensor,
  useSensors,
  type DragEndEvent,
} from '@dnd-kit/core';
import {
  SortableContext,
  arrayMove,
  sortableKeyboardCoordinates,
  useSortable,
  verticalListSortingStrategy,
} from '@dnd-kit/sortable';
import { CSS } from '@dnd-kit/utilities';
import {
  BookmarkCheck,
  Check,
  ChevronLeft,
  ChevronRight,
  Copy,
  Download,
  Eraser,
  ExternalLink,
  FileDown,
  FilePlus2,
  FileUp,
  GripVertical,
  Hand,
  Highlighter,
  ImagePlus,
  Info,
  Lasso,
  Layers,
  Link2,
  ListTree,
  Maximize2,
  MessageSquare,
  MessageSquarePlus,
  Minimize2,
  Minus,
  Moon,
  Palette,
  Paperclip,
  Pen,
  PenTool,
  Pin,
  Plus,
  Quote,
  Redo2,
  Share2,
  Shapes,
  ShieldCheck,
  Sparkles,
  Star,
  StickyNote,
  Sun,
  Timer,
  Trash2,
  Type,
  Undo2,
  Wand2,
  X,
  Zap,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { toast } from '@/components/base/toast/toast';
import { api } from '../../_core/api';
import { uploadStudyFile } from '../hooks/useMind';
import {
  createShareLink,
  exportPagesToPdf,
  shareNoteWithSystemSheet,
} from '../utils/shareUtils';
import { DailyShutdownBanner } from '../../Focus/components/DailyShutdownBanner';
import {
  MAX_PDF_UPLOAD_BYTES,
  compressCanvasToOptimalDataUrl,
  compressImageFile,
  formatBytes,
} from '../utils/studyMedia';
import {
  IDB_MEDIA_PREFIX,
  LOCAL_MEDIA_PREFIX,
  clearStudyDraft,
  dehydrateCanvasForCloud,
  hydrateCanvasPages,
  loadStudyDraft,
  requestPersistentStorage,
  saveStudyDraft,
  type StudyDraftSnapshot,
} from '../utils/studyCache';
import {
  resolveCanvasImageSrc,
  type CanvasComment,
  type CanvasImage,
  type CanvasPoint,
  type CanvasStroke,
  type CanvasTextBox,
  type CreateNoteInput,
  type NoteItem,
  type PaperPattern,
  type PdfLineBox,
  type StudyCanvasData,
  type StudyPageData,
  type UpdateNoteInput,
} from '../types';
import { PAPER_PATTERN_LABELS, STUDY_SUBJECT_PRESETS } from '../types';
import { FloatingCanvasWidget } from './FloatingCanvasWidget';
import { PageStudyItemsPanel } from './PageStudyItemsPanel';
import {
  FountainPenIcon,
  PremiumEraserIcon,
  PremiumHighlighterIcon,
  PremiumPenIcon,
  ThicknessProgressSlider,
} from './MindToolIcons';
import { MultiCanvasMarkers } from './MultiCanvasMarkers';
import {
  beautifyHandwritingStroke,
  straightenHighlighterStroke,
} from '../utils/handwritingBeautify';

pdfjsLib.GlobalWorkerOptions.workerSrc = pdfWorkerUrl;

type StudioTool =
  | 'pen'
  | 'highlighter'
  | 'eraser'
  | 'text'
  | 'lasso'
  | 'comment'
  | 'laser'
  | 'pan';

type CanvasInputMode = 'stylus' | 'universal' | 'touch';

const INPUT_MODE_STORAGE_KEY = 'lifesolver_mind_input_mode';

function getTouchPointerMetrics(e: React.PointerEvent<HTMLCanvasElement>) {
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

interface LaserSegment {
  pageIndex: number;
  x1: number;
  y1: number;
  x2: number;
  y2: number;
  createdAt: number;
}

const PAGE_WIDTH = 1000;
const PAGE_HEIGHT = 1414;
const BASE_DISPLAY_WIDTH = 820;

const STUDY_BG_PRESETS = [
  { id: 'white', label: 'White', color: '#FFFFFF', isDark: false },
  { id: 'dark', label: 'Dark', color: '#111318', isDark: true },
  { id: 'grey', label: 'Soft Grey', color: '#E5E7EB', isDark: false },
  { id: 'charcoal', label: 'Charcoal', color: '#2B303A', isDark: true },
  { id: 'cream', label: 'Warm Cream', color: '#FFF9EC', isDark: false },
  { id: 'mint', label: 'Soft Mint', color: '#ECFDF5', isDark: false },
] as const;

const INFINITE_CANVAS_KEY = 'ls_mind_infinite_canvas';

const INK_PALETTE = [
  '#0f172a',
  '#4f46e5',
  '#0284c7',
  '#059669',
  '#dc2626',
  '#d97706',
  '#9333ea',
];

const HIGHLIGHTER_PALETTE = [
  '#fde047',
  '#67e8f9',
  '#86efac',
  '#f9a8d4',
  '#c4b5fd',
];

const COMMENT_COLORS = ['#f59e0b', '#06b6d4', '#8b5cf6', '#10b981', '#f43f5e'];

interface StickyQuickNote {
  id: string;
  text: string;
  pinned?: boolean;
  createdAt: string;
}

interface MindFileAttachment {
  id?: string;
  key?: string;
  name: string;
  mimeType?: string;
  size?: number;
  url?: string;
  createdAt?: string;
}

async function extractPdfLineBoxes(
  pdfPage: pdfjsLib.PDFPageProxy,
  viewport: pdfjsLib.PageViewport,
  pageW: number,
  pageH: number,
): Promise<PdfLineBox[]> {
  try {
    const textContent = await pdfPage.getTextContent();
    const scaleX = pageW / Math.max(1, viewport.width);
    const scaleY = pageH / Math.max(1, viewport.height);

    const rawItems: Array<{ x1: number; x2: number; y1: number; y2: number; h: number }> = [];
    for (const item of textContent.items) {
      if (!('str' in item) || !item.str || !item.str.trim()) continue;
      if (!Array.isArray(item.transform) || item.transform.length < 6) continue;
      const tx = pdfjsLib.Util.transform(viewport.transform, item.transform);
      const rawH = Math.max(4, Math.hypot(tx[2], tx[3]) || (item.height || 10) * viewport.scale);
      const rawW = Math.max(1, (item.width || 0) * viewport.scale);
      const x1 = tx[4] * scaleX;
      const x2 = (tx[4] + rawW) * scaleX;
      const yBottom = tx[5] * scaleY;
      const h = Math.max(4, rawH * scaleY);
      const y1 = yBottom - h;
      const y2 = yBottom;
      if (!Number.isFinite(x1) || !Number.isFinite(y1) || !Number.isFinite(x2) || !Number.isFinite(y2)) {
        continue;
      }
      rawItems.push({ x1: Math.min(x1, x2), x2: Math.max(x1, x2), y1, y2, h });
    }

    if (!rawItems.length) return [];

    // Sort top-to-bottom, then left-to-right
    rawItems.sort((a, b) => a.y2 - b.y2 || a.x1 - b.x1);

    const lines: Array<{ x1: number; x2: number; y1: number; y2: number; baseline: number; avgH: number; count: number }> = [];
    for (const it of rawItems) {
      const tol = Math.max(5, Math.min(18, it.h * 0.55));
      let matched = false;
      for (let i = lines.length - 1; i >= 0; i--) {
        const line = lines[i];
        if (Math.abs(line.baseline - it.y2) <= Math.max(tol, line.avgH * 0.55)) {
          line.x1 = Math.min(line.x1, it.x1);
          line.x2 = Math.max(line.x2, it.x2);
          line.y1 = Math.min(line.y1, it.y1);
          line.y2 = Math.max(line.y2, it.y2);
          line.baseline = (line.baseline * line.count + it.y2) / (line.count + 1);
          line.avgH = (line.avgH * line.count + it.h) / (line.count + 1);
          line.count += 1;
          matched = true;
          break;
        }
        if (it.y2 - line.baseline > 30) break;
      }
      if (!matched) {
        lines.push({
          x1: it.x1,
          x2: it.x2,
          y1: it.y1,
          y2: it.y2,
          baseline: it.y2,
          avgH: it.h,
          count: 1,
        });
      }
    }

    return lines
      .map((l) => ({
        x: Math.max(0, Math.round(l.x1)),
        y: Math.max(0, Math.round(l.y1)),
        width: Math.max(1, Math.round(l.x2 - l.x1)),
        height: Math.max(6, Math.round(l.y2 - l.y1)),
      }))
      .sort((a, b) => a.y - b.y || a.x - b.x);
  } catch {
    return [];
  }
}

function snapHighlighterToLineBoxes(
  stroke: CanvasStroke,
  lineBoxes?: PdfLineBox[],
): CanvasStroke {
  if (stroke.tool !== 'highlighter' || !lineBoxes || lineBoxes.length === 0) {
    return stroke;
  }
  const pts = stroke.points;
  if (pts.length < 2) return stroke;

  let minX = Infinity;
  let maxX = -Infinity;
  let minY = Infinity;
  let maxY = -Infinity;
  let sumY = 0;
  for (const p of pts) {
    if (p.x < minX) minX = p.x;
    if (p.x > maxX) maxX = p.x;
    if (p.y < minY) minY = p.y;
    if (p.y > maxY) maxY = p.y;
    sumY += p.y;
  }
  const avgY = sumY / pts.length;
  const strokeH = maxY - minY;
  const strokeW = maxX - minX;
  if (strokeW < 10) return stroke;

  // Find best overlapping text line near the stroke's vertical center
  let bestLine: PdfLineBox | null = null;
  let bestDist = Infinity;
  for (const box of lineBoxes) {
    const overlapX = Math.min(maxX, box.x + box.width) - Math.max(minX, box.x);
    if (overlapX <= -18) continue;
    const centerY = box.y + box.height / 2;
    const dist = Math.abs(avgY - centerY);
    const snapTolerance = Math.max(10, box.height * 0.95);
    if (dist <= snapTolerance && dist < bestDist) {
      bestDist = dist;
      bestLine = box;
    }
  }

  if (!bestLine) return stroke;

  // Gently snap single-line (roughly horizontal) highlight strokes
  if (strokeH <= Math.max(24, bestLine.height * 1.45)) {
    const targetY = bestLine.y + bestLine.height * 0.5;
    const targetSize = Math.max(12, Math.min(36, Math.round(bestLine.height * 1.18)));
    const startX = pts[0].x;
    const endX = pts[pts.length - 1].x;
    const clampedStartX = Math.max(bestLine.x - 4, Math.min(bestLine.x + bestLine.width + 4, startX));
    const clampedEndX = Math.max(bestLine.x - 4, Math.min(bestLine.x + bestLine.width + 4, endX));
    const useClamped = Math.abs(clampedEndX - clampedStartX) >= 8;
    return {
      ...stroke,
      size: targetSize,
      points: [
        { x: useClamped ? clampedStartX : startX, y: targetY, pressure: pts[0].pressure },
        { x: useClamped ? clampedEndX : endX, y: targetY, pressure: pts[pts.length - 1].pressure },
      ],
    };
  }

  return stroke;
}

export async function rasterizePdfToStudyPages(
  file: File,
  maxPages = 40,
): Promise<{ pages: StudyPageData[]; totalPages: number }> {
  if (file.size > MAX_PDF_UPLOAD_BYTES) {
    throw new Error('PDF must be 20MB or smaller');
  }
  const arrayBuffer = await file.arrayBuffer();
  const pdf = await pdfjsLib.getDocument({ data: arrayBuffer }).promise;
  const totalPages = pdf.numPages;
  const pageCount = Math.min(totalPages, maxPages);
  const pages: StudyPageData[] = [];

  for (let i = 1; i <= pageCount; i++) {
    const pdfPage = await pdf.getPage(i);
    const baseViewport = pdfPage.getViewport({ scale: 1.6 });
    const renderScale =
      baseViewport.width > 1800 ? (1.6 * 1800) / baseViewport.width : 1.6;
    const viewport =
      renderScale === 1.6 ? baseViewport : pdfPage.getViewport({ scale: renderScale });

    const offscreen = document.createElement('canvas');
    offscreen.width = Math.max(1, Math.round(viewport.width));
    offscreen.height = Math.max(1, Math.round(viewport.height));
    const ctx = offscreen.getContext('2d');
    if (ctx) {
      ctx.fillStyle = '#FFFFFF';
      ctx.fillRect(0, 0, offscreen.width, offscreen.height);
      await pdfPage.render({
        canvas: offscreen,
        canvasContext: ctx,
        viewport,
      }).promise;
    }

    const dataUrl = compressCanvasToOptimalDataUrl(offscreen, {
      maxBytes: 360_000,
      initialQuality: 0.9,
      minQuality: 0.78,
    });
    const pageW = PAGE_WIDTH;
    const pageH = Math.max(
      400,
      Math.round((PAGE_WIDTH * viewport.height) / Math.max(1, viewport.width)),
    );
    const lineBoxes = await extractPdfLineBoxes(pdfPage, viewport, pageW, pageH);

    pages.push({
      id: crypto.randomUUID(),
      width: pageW,
      height: pageH,
      paperPattern: 'none',
      paperColor: '#FFFFFF',
      strokes: [],
      images: [
        {
          id: crypto.randomUUID(),
          x: 0,
          y: 0,
          width: pageW,
          height: pageH,
          dataUrl,
          name: file.name,
        },
      ],
      textBoxes: [],
      lineBoxes: lineBoxes.length > 0 ? lineBoxes : undefined,
      isBookmarked: false,
      pdfPageNumber: i,
      outlineTitle: `Page ${i}`,
      comments: [],
    });
  }

  return { pages, totalPages };
}

function createBlankPage(
  paperPattern: PaperPattern = 'cornell',
  paperColor = '#FFFFFF',
  outlineTitle?: string,
): StudyPageData {
  return {
    id: crypto.randomUUID(),
    width: PAGE_WIDTH,
    height: PAGE_HEIGHT,
    paperPattern,
    paperColor,
    strokes: [],
    images: [],
    textBoxes: [],
    isBookmarked: false,
    outlineTitle,
    comments: [],
  };
}

function normalizeColorValue(color: number | string, darkPaper: boolean): string {
  let hex = '#0f172a';
  if (typeof color === 'number') {
    const rgb = color & 0x00ffffff;
    hex = `#${rgb.toString(16).padStart(6, '0')}`;
  } else if (typeof color === 'string' && color.trim()) {
    hex = color.trim();
  }
  if (!darkPaper) return hex;
  const lower = hex.toLowerCase();
  if (
    lower === '#0f172a' ||
    lower === '#1e293b' ||
    lower === '#000000' ||
    lower === '#111827' ||
    lower === '#18181b'
  ) {
    return '#f1f5f9';
  }
  if (lower === '#4f46e5') return '#818cf8';
  return hex;
}

function drawPaperBackground(
  ctx: CanvasRenderingContext2D,
  page: StudyPageData,
  darkPaper: boolean,
) {
  const w = page.width || PAGE_WIDTH;
  const h = page.height || PAGE_HEIGHT;
  const rawColor = (page.paperColor || '').trim();
  const isCustomDark = rawColor.toLowerCase() === '#2b303a' || rawColor.toLowerCase() === '#111318';
  ctx.fillStyle = darkPaper
    ? isCustomDark
      ? rawColor
      : '#111318'
    : rawColor || '#FFFFFF';
  ctx.fillRect(0, 0, w, h);

  const pattern = page.paperPattern || 'none';
  if (pattern === 'none') return;

  const lineColor = darkPaper ? 'rgba(148, 163, 184, 0.16)' : 'rgba(100, 116, 139, 0.22)';
  const accentColor = darkPaper ? 'rgba(244, 63, 94, 0.32)' : 'rgba(239, 68, 68, 0.35)';
  const dotColor = darkPaper ? 'rgba(148, 163, 184, 0.32)' : 'rgba(100, 116, 139, 0.35)';

  ctx.save();
  ctx.lineWidth = 1;

  if (pattern === 'lined' || pattern === 'college') {
    const spacing = pattern === 'college' ? 32 : 42;
    ctx.strokeStyle = lineColor;
    ctx.beginPath();
    for (let y = 110; y < h - 40; y += spacing) {
      ctx.moveTo(0, y);
      ctx.lineTo(w, y);
    }
    ctx.stroke();
    ctx.strokeStyle = accentColor;
    ctx.beginPath();
    ctx.moveTo(118, 0);
    ctx.lineTo(118, h);
    ctx.stroke();
  } else if (pattern === 'grid') {
    const step = 34;
    ctx.strokeStyle = lineColor;
    ctx.beginPath();
    for (let x = step; x < w; x += step) {
      ctx.moveTo(x, 0);
      ctx.lineTo(x, h);
    }
    for (let y = step; y < h; y += step) {
      ctx.moveTo(0, y);
      ctx.lineTo(w, y);
    }
    ctx.stroke();
  } else if (pattern === 'dots') {
    const step = 34;
    ctx.fillStyle = dotColor;
    for (let x = step; x < w; x += step) {
      for (let y = step; y < h; y += step) {
        ctx.beginPath();
        ctx.arc(x, y, 1.5, 0, Math.PI * 2);
        ctx.fill();
      }
    }
  } else if (pattern === 'cornell') {
    ctx.strokeStyle = accentColor;
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.moveTo(32, 128);
    ctx.lineTo(w - 32, 128);
    ctx.moveTo(335, 128);
    ctx.lineTo(335, h - 220);
    ctx.moveTo(32, h - 220);
    ctx.lineTo(w - 32, h - 220);
    ctx.stroke();

    ctx.strokeStyle = lineColor;
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (let y = 166; y < h - 220; y += 38) {
      ctx.moveTo(345, y);
      ctx.lineTo(w - 32, y);
    }
    for (let y = h - 180; y < h - 36; y += 38) {
      ctx.moveTo(40, y);
      ctx.lineTo(w - 32, y);
    }
    ctx.stroke();

    ctx.fillStyle = darkPaper ? 'rgba(148,163,184,0.45)' : 'rgba(100,116,139,0.5)';
    ctx.font = '600 12px Inter, system-ui, sans-serif';
    ctx.fillText('CUES & QUESTIONS', 48, 152);
    ctx.fillText('NOTES & DIAGRAMS', 356, 152);
    ctx.fillText('SUMMARY', 48, h - 196);
  } else if (pattern === 'staffs') {
    ctx.strokeStyle = darkPaper ? 'rgba(148, 163, 184, 0.28)' : 'rgba(51, 65, 85, 0.32)';
    const staffHeight = 48;
    const gap = 82;
    for (let top = 96; top + staffHeight < h - 60; top += staffHeight + gap) {
      ctx.beginPath();
      for (let i = 0; i < 5; i++) {
        const y = top + i * 12;
        ctx.moveTo(48, y);
        ctx.lineTo(w - 48, y);
      }
      ctx.stroke();
    }
  }

  ctx.restore();
}

function drawStroke(
  ctx: CanvasRenderingContext2D,
  stroke: CanvasStroke,
  darkPaper: boolean,
  isSelected = false,
) {
  const pts = stroke.points;
  if (!pts || pts.length === 0) return;
  ctx.save();
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  const baseColor = normalizeColorValue(stroke.color, darkPaper);
  const baseSize = stroke.size || 3;
  ctx.strokeStyle = baseColor;
  ctx.fillStyle = baseColor;

  if (stroke.tool === 'highlighter') {
    // Keep highlights vividly visible in both light and dark modes (never disappear or turn black)
    ctx.globalAlpha = darkPaper
      ? Math.max(0.38, Math.min(stroke.opacity ?? 0.42, 0.48))
      : Math.min(Math.max(stroke.opacity ?? 0.35, 0.25), 0.42);
    ctx.globalCompositeOperation = darkPaper ? 'source-over' : 'multiply';
  } else {
    ctx.globalAlpha = stroke.opacity ?? 1;
  }

  if (isSelected) {
    ctx.shadowColor = 'rgba(59, 130, 246, 0.7)';
    ctx.shadowBlur = 10;
  }

  if (pts.length === 1) {
    ctx.beginPath();
    ctx.arc(pts[0].x, pts[0].y, baseSize / 2, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
    return;
  }

  // Highlighter or snapped 2-point straight line: crisp uniform ruler stroke
  if (stroke.tool === 'highlighter' || pts.length <= 2) {
    ctx.lineCap = stroke.tool === 'highlighter' ? 'butt' : 'round';
    ctx.lineJoin = 'round';
    ctx.lineWidth = baseSize;
    ctx.beginPath();
    ctx.moveTo(pts[0].x, pts[0].y);
    for (let i = 1; i < pts.length - 1; i++) {
      const midX = (pts[i].x + pts[i + 1].x) / 2;
      const midY = (pts[i].y + pts[i + 1].y) / 2;
      ctx.quadraticCurveTo(pts[i].x, pts[i].y, midX, midY);
    }
    const last = pts[pts.length - 1];
    ctx.lineTo(last.x, last.y);
    ctx.stroke();
    ctx.restore();
    return;
  }

  // Simulated / native pressure sensitivity for pen strokes
  let minP = Infinity;
  let maxP = -Infinity;
  for (const p of pts) {
    const pv = p.pressure ?? 0.5;
    if (pv < minP) minP = pv;
    if (pv > maxP) maxP = pv;
  }
  const hasRealPressure = maxP - minP > 0.08;

  let prevWidth = baseSize * (hasRealPressure ? 0.45 + (pts[0].pressure ?? 0.5) * 1.1 : 0.78);
  let prevMidX = pts[0].x;
  let prevMidY = pts[0].y;

  for (let i = 1; i < pts.length; i++) {
    const prev = pts[i - 1];
    const curr = pts[i];
    const segDist = Math.hypot(curr.x - prev.x, curr.y - prev.y);

    let factor: number;
    if (hasRealPressure) {
      const pr = Math.max(0.1, Math.min(1, curr.pressure ?? 0.5));
      factor = 0.42 + pr * 1.12;
    } else {
      // Velocity-based width simulation for passive stylus / touch / mouse
      const speedFactor = Math.max(0.58, Math.min(1.24, 1.24 - segDist / 28));
      factor = speedFactor;
    }

    // Subtle taper at stroke start and end
    const progress = i / Math.max(1, pts.length - 1);
    const taper =
      progress < 0.08
        ? 0.65 + (progress / 0.08) * 0.35
        : progress > 0.9
          ? 0.6 + ((1 - progress) / 0.1) * 0.4
          : 1;

    const targetWidth = Math.max(0.8, baseSize * factor * taper);
    const smoothWidth = prevWidth * 0.62 + targetWidth * 0.38;
    prevWidth = smoothWidth;

    const midX = i === pts.length - 1 ? curr.x : (prev.x + curr.x) / 2;
    const midY = i === pts.length - 1 ? curr.y : (prev.y + curr.y) / 2;

    ctx.lineWidth = smoothWidth;
    ctx.beginPath();
    ctx.moveTo(prevMidX, prevMidY);
    ctx.quadraticCurveTo(prev.x, prev.y, midX, midY);
    ctx.stroke();

    prevMidX = midX;
    prevMidY = midY;
  }

  ctx.restore();
}

function drawTextBox(
  ctx: CanvasRenderingContext2D,
  box: CanvasTextBox,
  darkPaper: boolean,
) {
  ctx.save();
  const fontSize = box.fontSize || 16;
  const weight = box.isBold ? '700' : '500';
  ctx.font = `${weight} ${fontSize}px Inter, system-ui, sans-serif`;
  ctx.fillStyle = normalizeColorValue(box.color, darkPaper);
  ctx.textBaseline = 'top';

  const maxWidth = box.width || 420;
  const lineHeight = fontSize * 1.42;
  const paragraphs = (box.text || '').split(/\r?\n/);
  let cursorY = box.y;

  for (const para of paragraphs) {
    if (!para) {
      cursorY += lineHeight;
      continue;
    }
    const words = para.split(' ');
    let line = '';
    for (let i = 0; i < words.length; i++) {
      const testLine = line ? `${line} ${words[i]}` : words[i];
      if (ctx.measureText(testLine).width > maxWidth && line) {
        ctx.fillText(line, box.x, cursorY);
        line = words[i];
        cursorY += lineHeight;
      } else {
        line = testLine;
      }
    }
    if (line) {
      ctx.fillText(line, box.x, cursorY);
      cursorY += lineHeight;
    }
  }
  ctx.restore();
}

function distToSegmentSq(p: CanvasPoint, a: CanvasPoint, b: CanvasPoint): number {
  const dx = b.x - a.x;
  const dy = b.y - a.y;
  if (dx === 0 && dy === 0) {
    return (p.x - a.x) ** 2 + (p.y - a.y) ** 2;
  }
  const t = Math.max(
    0,
    Math.min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / (dx * dx + dy * dy)),
  );
  const projX = a.x + t * dx;
  const projY = a.y + t * dy;
  return (p.x - projX) ** 2 + (p.y - projY) ** 2;
}

function pointInPolygon(pt: CanvasPoint, poly: CanvasPoint[]): boolean {
  let inside = false;
  for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    const xi = poly[i].x;
    const yi = poly[i].y;
    const xj = poly[j].x;
    const yj = poly[j].y;
    const intersect =
      yi > pt.y !== yj > pt.y &&
      pt.x < ((xj - xi) * (pt.y - yi)) / (yj - yi + 1e-9) + xi;
    if (intersect) inside = !inside;
  }
  return inside;
}

function getStrokesBounds(strokes: CanvasStroke[], textBoxes: CanvasTextBox[] = []) {
  let minX = Infinity;
  let minY = Infinity;
  let maxX = -Infinity;
  let maxY = -Infinity;
  for (const s of strokes) {
    for (const p of s.points) {
      if (p.x < minX) minX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.x > maxX) maxX = p.x;
      if (p.y > maxY) maxY = p.y;
    }
  }
  for (const tb of textBoxes) {
    const w = tb.width || 240;
    const h = Math.max(30, (tb.fontSize || 16) * 1.6 * Math.max(1, (tb.text || '').split(/\r?\n/).length));
    if (tb.x < minX) minX = tb.x;
    if (tb.y < minY) minY = tb.y;
    if (tb.x + w > maxX) maxX = tb.x + w;
    if (tb.y + h > maxY) maxY = tb.y + h;
  }
  if (!Number.isFinite(minX)) return null;
  return {
    minX: minX - 10,
    minY: minY - 10,
    maxX: maxX + 10,
    maxY: maxY + 10,
  };
}

function snapLineAngle(first: CanvasPoint, last: CanvasPoint): CanvasPoint {
  const dx = last.x - first.x;
  const dy = last.y - first.y;
  const len = Math.hypot(dx, dy);
  if (len < 1) return last;
  const angle = Math.atan2(dy, dx);
  const step = Math.PI / 4; // 0°, ±45°, ±90°, ±135°, 180°
  const nearest = Math.round(angle / step) * step;
  const diffDeg = Math.abs((angle - nearest) * (180 / Math.PI));
  if (diffDeg <= 8) {
    return {
      x: first.x + Math.cos(nearest) * len,
      y: first.y + Math.sin(nearest) * len,
      pressure: last.pressure,
    };
  }
  return { x: last.x, y: last.y, pressure: last.pressure };
}

function trySnapShape(stroke: CanvasStroke): CanvasStroke {
  const pts = stroke.points;
  if ((stroke.tool !== 'pen' && stroke.tool !== 'highlighter') || pts.length < 4) return stroke;

  const first = pts[0];
  const last = pts[pts.length - 1];
  const lineLen = Math.hypot(last.x - first.x, last.y - first.y);

  let minX = Infinity;
  let minY = Infinity;
  let maxX = -Infinity;
  let maxY = -Infinity;
  for (const p of pts) {
    if (p.x < minX) minX = p.x;
    if (p.y < minY) minY = p.y;
    if (p.x > maxX) maxX = p.x;
    if (p.y > maxY) maxY = p.y;
  }
  const bw = maxX - minX;
  const bh = maxY - minY;
  const diag = Math.hypot(bw, bh);

  // 1. Straight line snap (works for both pen & highlighter, incl. H/V/45° angle snap)
  if (lineLen > 24) {
    let maxDevSq = 0;
    for (const p of pts) {
      const dSq = distToSegmentSq(p, first, last);
      if (dSq > maxDevSq) maxDevSq = dSq;
    }
    if (Math.sqrt(maxDevSq) / lineLen < 0.095) {
      const snappedEnd = snapLineAngle(first, last);
      return {
        ...stroke,
        points: [
          { x: first.x, y: first.y, pressure: first.pressure },
          snappedEnd,
        ],
      };
    }
  }

  // Only pen snaps to closed geometric shapes (circle/ellipse/rectangle)
  if (stroke.tool !== 'pen') return stroke;

  // 2. Closed shape (circle/ellipse or rectangle)
  const closeGap = Math.hypot(last.x - first.x, last.y - first.y);
  if (diag > 26 && closeGap < Math.max(36, diag * 0.3)) {
    const cx = (minX + maxX) / 2;
    const cy = (minY + maxY) / 2;
    const rx = Math.max(10, bw / 2);
    const ry = Math.max(10, bh / 2);

    // Check ellipse/circle fit
    let radialErrSum = 0;
    for (const p of pts) {
      const nx = (p.x - cx) / rx;
      const ny = (p.y - cy) / ry;
      radialErrSum += Math.abs(nx * nx + ny * ny - 1);
    }
    const avgRadialErr = radialErrSum / pts.length;
    if (avgRadialErr < 0.25) {
      const isCircle = Math.abs(bw - bh) / Math.max(bw, bh) < 0.18;
      const finalRx = isCircle ? (rx + ry) / 2 : rx;
      const finalRy = isCircle ? (rx + ry) / 2 : ry;
      const snapped: CanvasPoint[] = [];
      const steps = 48;
      for (let i = 0; i <= steps; i++) {
        const theta = (i / steps) * Math.PI * 2;
        snapped.push({
          x: cx + finalRx * Math.cos(theta),
          y: cy + finalRy * Math.sin(theta),
        });
      }
      return { ...stroke, points: snapped };
    }

    // Check rectangle fit
    let edgeDistSum = 0;
    for (const p of pts) {
      const d = Math.min(
        Math.abs(p.x - minX),
        Math.abs(p.x - maxX),
        Math.abs(p.y - minY),
        Math.abs(p.y - maxY),
      );
      edgeDistSum += d;
    }
    if (edgeDistSum / pts.length < Math.max(14, Math.min(bw, bh) * 0.18)) {
      return {
        ...stroke,
        points: [
          { x: minX, y: minY },
          { x: maxX, y: minY },
          { x: maxX, y: maxY },
          { x: minX, y: maxY },
          { x: minX, y: minY },
        ],
      };
    }
  }

  return stroke;
}

const LASSO_RECOLOR_SWATCHES = [
  '#0f172a',
  '#4f46e5',
  '#0284c7',
  '#059669',
  '#dc2626',
  '#d97706',
  '#9333ea',
  '#fde047',
];

interface SortableOutlinePageItemProps {
  page: StudyPageData;
  idx: number;
  isCurr: boolean;
  darkBackdrop: boolean;
  darkPaper: boolean;
  pagesLength: number;
  onSelect: () => void;
  onToggleBookmark: () => void;
  onDuplicate: () => void;
  onDelete: () => void;
}

const SortableOutlinePageItem: React.FC<SortableOutlinePageItemProps> = ({
  page,
  idx,
  isCurr,
  darkBackdrop,
  darkPaper,
  pagesLength,
  onSelect,
  onToggleBookmark,
  onDuplicate,
  onDelete,
}) => {
  const {
    attributes,
    listeners,
    setNodeRef,
    transform,
    transition,
    isDragging,
  } = useSortable({ id: page.id });

  const style: React.CSSProperties = {
    transform: CSS.Transform.toString(transform),
    transition,
    opacity: isDragging ? 0.65 : 1,
    zIndex: isDragging ? 20 : undefined,
  };

  const thumbUrl = page.images[0]?.dataUrl;

  return (
    <div
      ref={setNodeRef}
      style={style}
      onClick={onSelect}
      className={cx(
        'group relative flex items-center gap-2 rounded-xl border p-2 cursor-pointer transition-all',
        isCurr
          ? 'border-[#1d63ff] bg-[#1d63ff]/15 shadow-xs'
          : darkBackdrop
            ? 'border-white/10 bg-white/3 hover:bg-white/8'
            : 'border-slate-200 bg-slate-50 hover:bg-slate-100',
        isDragging && 'shadow-2xl ring-2 ring-blue-500/50',
      )}
    >
      {/* Drag Handle */}
      <button
        type="button"
        {...attributes}
        {...listeners}
        onClick={(e) => e.stopPropagation()}
        title="Drag to reorder page"
        className="flex size-5 shrink-0 cursor-grab items-center justify-center rounded opacity-45 hover:opacity-100 active:cursor-grabbing touch-none"
      >
        <GripVertical className="size-3.5" />
      </button>

      {/* Thumbnail */}
      <div className="relative h-14 w-10 shrink-0 overflow-hidden rounded-md border border-white/15 bg-white">
        {thumbUrl && !thumbUrl.startsWith(IDB_MEDIA_PREFIX) ? (
          <img
            src={thumbUrl}
            alt={`Page ${idx + 1}`}
            className={cx(
              'h-full w-full object-cover',
              darkPaper && page.pdfPageNumber && 'invert hue-rotate-180',
            )}
          />
        ) : (
          <div
            className={cx(
              'flex h-full w-full items-center justify-center text-[10px] font-bold',
              darkPaper ? 'bg-[#111318] text-slate-400' : 'bg-white text-slate-400',
            )}
          >
            {idx + 1}
          </div>
        )}
      </div>

      <div className="min-w-0 flex-1">
        <div className="flex items-center gap-1.5">
          <span className="truncate text-xs font-semibold">
            {page.outlineTitle || `Page ${idx + 1}`}
          </span>
        </div>
        <div className="mt-0.5 flex items-center gap-2 text-[10px] opacity-70 tabular-nums">
          <span>{page.strokes.length} strokes</span>
          {(page.comments?.length ?? 0) > 0 && (
            <span className="inline-flex items-center gap-0.5 text-amber-400">
              <MessageSquare className="size-2.5" />
              {page.comments?.length}
            </span>
          )}
        </div>
      </div>

      {/* Page Quick Actions */}
      <div className="flex flex-col items-center gap-1">
        <button
          type="button"
          title={page.isBookmarked ? 'Unbookmark' : 'Bookmark'}
          onClick={(e) => {
            e.stopPropagation();
            onToggleBookmark();
          }}
          className={cx(
            'rounded p-0.5 transition-colors',
            page.isBookmarked ? 'text-amber-400' : 'opacity-40 hover:opacity-100',
          )}
        >
          <Star className={cx('size-3.5', page.isBookmarked && 'fill-current')} />
        </button>
        <div className="hidden group-hover:flex items-center gap-0.5">
          <button
            type="button"
            title="Duplicate page"
            onClick={(e) => {
              e.stopPropagation();
              onDuplicate();
            }}
            className="rounded p-0.5 opacity-70 hover:opacity-100"
          >
            <Copy className="size-3" />
          </button>
          {pagesLength > 1 && (
            <button
              type="button"
              title="Delete page"
              onClick={(e) => {
                e.stopPropagation();
                onDelete();
              }}
              className="rounded p-0.5 text-rose-400 hover:bg-rose-500/20"
            >
              <Trash2 className="size-3" />
            </button>
          )}
        </div>
      </div>
    </div>
  );
};

interface StudyPageSheetProps {
  page: StudyPageData;
  pageIndex: number;
  zoomScale: number;
  baseWidth?: number;
  pdfReadOnly?: boolean;
  darkPaper: boolean;
  darkBackdrop: boolean;
  tool: StudioTool;
  isActivePage: boolean;
  imageVersion: number;
  imageCache: Map<string, HTMLImageElement>;
  activeStrokeRef: React.MutableRefObject<{
    pageIndex: number;
    stroke: CanvasStroke;
  } | null>;
  lassoPolygonRef: React.MutableRefObject<{
    pageIndex: number;
    points: CanvasPoint[];
  } | null>;
  laserRef: React.MutableRefObject<LaserSegment[]>;
  selectedStrokeIds: string[];
  selectedTextBoxIds: string[];
  isSelectedPage: boolean;
  isLassoRecolorOpen: boolean;
  editingTextBox: {
    pageIndex: number;
    id: string;
    x: number;
    y: number;
    text: string;
    isNew: boolean;
  } | null;
  activeCommentId: string | null;
  renderTick: number;
  hidePageStrip?: boolean;
  inputMode: CanvasInputMode;
  onRegisterCanvasRef: (pageIndex: number, el: HTMLCanvasElement | null) => void;
  onRegisterContainerRef: (pageIndex: number, el: HTMLDivElement | null) => void;
  onPointerDown: (pageIndex: number, e: React.PointerEvent<HTMLCanvasElement>) => void;
  onPointerMove: (pageIndex: number, e: React.PointerEvent<HTMLCanvasElement>) => void;
  onPointerUp: (pageIndex: number, pointerId: number) => void;
  onToggleBookmark: (pageIndex: number) => void;
  onChangeEditingText: (text: string) => void;
  onMoveEditingText: (x: number, y: number) => void;
  onCancelEditingText: () => void;
  onCommitEditingText: () => void;
  onSelectComment: (pageIndex: number, commentId: string | null) => void;
  onUpdateComment: (
    pageIndex: number,
    commentId: string,
    patch: Partial<CanvasComment>,
  ) => void;
  onDeleteComment: (pageIndex: number, commentId: string) => void;
  onDeleteSelectedStrokes: () => void;
  onDuplicateSelected: () => void;
  onToggleLassoRecolor: () => void;
  onRecolorSelected: (color: string) => void;
  onStartLassoResize: (e: React.PointerEvent<HTMLDivElement>) => void;
  onClearSelection: () => void;
}

const StudyPageSheet: React.FC<StudyPageSheetProps> = ({
  page,
  pageIndex,
  zoomScale,
  baseWidth = BASE_DISPLAY_WIDTH,
  pdfReadOnly = false,
  darkPaper,
  darkBackdrop,
  tool,
  isActivePage,
  imageVersion,
  imageCache,
  activeStrokeRef,
  lassoPolygonRef,
  laserRef,
  selectedStrokeIds,
  selectedTextBoxIds,
  isSelectedPage,
  isLassoRecolorOpen,
  editingTextBox,
  activeCommentId,
  renderTick,
  hidePageStrip = false,
  inputMode,
  onRegisterCanvasRef,
  onRegisterContainerRef,
  onPointerDown,
  onPointerMove,
  onPointerUp,
  onToggleBookmark,
  onChangeEditingText,
  onMoveEditingText,
  onCancelEditingText,
  onCommitEditingText,
  onSelectComment,
  onUpdateComment,
  onDeleteComment,
  onDeleteSelectedStrokes,
  onDuplicateSelected,
  onToggleLassoRecolor,
  onRecolorSelected,
  onStartLassoResize,
  onClearSelection,
}) => {
  const localCanvasRef = useRef<HTMLCanvasElement | null>(null);
  const pageW = page.width || PAGE_WIDTH;
  const pageH = page.height || PAGE_HEIGHT;
  const displayW = Math.round(baseWidth * zoomScale);
  const displayH = Math.round((pageH / pageW) * displayW);

  const selectedSet = useMemo(
    () => (isSelectedPage ? new Set(selectedStrokeIds) : new Set<string>()),
    [isSelectedPage, selectedStrokeIds],
  );

  const selectedBoxSet = useMemo(
    () => (isSelectedPage ? new Set(selectedTextBoxIds) : new Set<string>()),
    [isSelectedPage, selectedTextBoxIds],
  );

  const totalSelectedCount = selectedStrokeIds.length + selectedTextBoxIds.length;

  const selectionBounds = useMemo(() => {
    if (!isSelectedPage || totalSelectedCount === 0) return null;
    const selectedStrokes = page.strokes.filter((s) => selectedSet.has(s.id));
    const selectedBoxes = page.textBoxes.filter((tb) => selectedBoxSet.has(tb.id));
    return getStrokesBounds(selectedStrokes, selectedBoxes);
  }, [isSelectedPage, totalSelectedCount, page.strokes, page.textBoxes, selectedSet, selectedBoxSet]);

  useEffect(() => {
    const canvas = localCanvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    const dpr = Math.min(2, Math.max(1, window.devicePixelRatio || 1));
    const targetW = Math.round(pageW * dpr);
    const targetH = Math.round(pageH * dpr);
    if (canvas.width !== targetW || canvas.height !== targetH) {
      canvas.width = targetW;
      canvas.height = targetH;
    }

    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    drawPaperBackground(ctx, page, darkPaper);

    for (const img of page.images) {
      const cached = imageCache.get(img.id);
      if (cached) {
        if (darkPaper && page.pdfPageNumber) {
          ctx.save();
          ctx.filter = 'invert(1) hue-rotate(180deg)';
          ctx.drawImage(cached, img.x, img.y, img.width, img.height);
          ctx.restore();
        } else {
          ctx.drawImage(cached, img.x, img.y, img.width, img.height);
        }
      }
    }

    for (const stroke of page.strokes) {
      drawStroke(ctx, stroke, darkPaper, selectedSet.has(stroke.id));
    }

    if (activeStrokeRef.current?.pageIndex === pageIndex) {
      drawStroke(ctx, activeStrokeRef.current.stroke, darkPaper);
    }

    for (const box of page.textBoxes) {
      drawTextBox(ctx, box, darkPaper);
    }

    // Lasso polygon preview
    if (
      lassoPolygonRef.current?.pageIndex === pageIndex &&
      lassoPolygonRef.current.points.length > 1
    ) {
      const pts = lassoPolygonRef.current.points;
      ctx.save();
      ctx.strokeStyle = '#38bdf8';
      ctx.fillStyle = 'rgba(56, 189, 248, 0.10)';
      ctx.lineWidth = 2;
      ctx.setLineDash([6, 5]);
      ctx.beginPath();
      ctx.moveTo(pts[0].x, pts[0].y);
      for (let i = 1; i < pts.length; i++) {
        ctx.lineTo(pts[i].x, pts[i].y);
      }
      ctx.closePath();
      ctx.fill();
      ctx.stroke();
      ctx.restore();
    }

    // Laser pointer segments for this page
    const now = performance.now();
    const pageLasers = laserRef.current.filter(
      (seg) => seg.pageIndex === pageIndex && now - seg.createdAt < 900,
    );
    if (pageLasers.length > 0) {
      ctx.save();
      ctx.lineCap = 'round';
      for (const seg of pageLasers) {
        const age = (now - seg.createdAt) / 900;
        const alpha = Math.max(0, 1 - age);
        ctx.strokeStyle = `rgba(244, 63, 94, ${alpha})`;
        ctx.lineWidth = 6 * alpha + 2;
        ctx.shadowColor = 'rgba(244, 63, 94, 0.75)';
        ctx.shadowBlur = 12;
        ctx.beginPath();
        ctx.moveTo(seg.x1, seg.y1);
        ctx.lineTo(seg.x2, seg.y2);
        ctx.stroke();
      }
      ctx.restore();
    }
  }, [
    page,
    pageIndex,
    pageW,
    pageH,
    darkPaper,
    imageVersion,
    imageCache,
    selectedSet,
    renderTick,
    activeStrokeRef,
    lassoPolygonRef,
    laserRef,
  ]);

  const comments = page.comments ?? [];

  return (
    <div
      ref={(el) => onRegisterContainerRef(pageIndex, el)}
      className="flex flex-col items-center gap-1.5"
    >
      {/* Subtle Page Strip */}
      {!hidePageStrip && (
        <div
          style={{ width: displayW }}
          className="flex items-center justify-between px-1 text-[11px] font-medium"
        >
          <div className="flex items-center gap-2">
            <span
              className={cx(
                'rounded-md px-2 py-0.5 font-semibold tabular-nums',
                isActivePage
                  ? 'bg-[#1d63ff] text-white'
                  : darkBackdrop
                    ? 'bg-white/10 text-slate-300'
                    : 'bg-slate-300/80 text-slate-700',
              )}
            >
              Page {pageIndex + 1}
            </span>
            {page.pdfPageNumber && (
              <span
                className={cx(
                  'rounded-md px-1.5 py-0.5 text-[10px] font-semibold',
                  darkBackdrop
                    ? 'bg-rose-500/20 text-rose-300 border border-rose-500/30'
                    : 'bg-rose-100 text-rose-700 border border-rose-300',
                )}
              >
                PDF #{page.pdfPageNumber}
              </span>
            )}
            {pdfReadOnly && (
              <span
                className={cx(
                  'rounded-md px-1.5 py-0.5 text-[10px] font-semibold',
                  darkBackdrop
                    ? 'bg-amber-500/20 text-amber-300 border border-amber-500/30'
                    : 'bg-amber-100 text-amber-800 border border-amber-300',
                )}
              >
                Read-Only
              </span>
            )}
            {page.outlineTitle && page.outlineTitle !== `Page ${pageIndex + 1}` && (
              <span
                className={cx(
                  'truncate max-w-xs',
                  darkBackdrop ? 'text-slate-300' : 'text-slate-700',
                )}
              >
                {page.outlineTitle}
              </span>
            )}
          </div>

          <button
            type="button"
            onClick={() => onToggleBookmark(pageIndex)}
            title={page.isBookmarked ? 'Remove bookmark' : 'Bookmark page'}
            className={cx(
              'inline-flex items-center gap-1 rounded-lg px-2 py-0.5 text-[11px] font-semibold transition-colors',
              page.isBookmarked
                ? 'bg-amber-500/20 text-amber-400'
                : darkBackdrop
                  ? 'text-slate-400 hover:bg-white/10 hover:text-slate-200'
                  : 'text-slate-600 hover:bg-slate-300/60 hover:text-slate-900',
            )}
          >
            <Star className={cx('size-3.5', page.isBookmarked && 'fill-current')} />
            <span>{page.isBookmarked ? 'Bookmarked' : 'Bookmark'}</span>
          </button>
        </div>
      )}

      {/* Scaled Paper Sheet Surface */}
      <div
        style={{ width: displayW, height: displayH }}
        className={cx(
          'relative rounded-xl overflow-hidden shadow-2xl border transition-shadow',
          isActivePage
            ? 'ring-2 ring-blue-500/50 border-blue-500/50'
            : darkBackdrop
              ? 'border-white/12'
              : 'border-slate-300',
        )}
      >
        <canvas
          ref={(el) => {
            localCanvasRef.current = el;
            onRegisterCanvasRef(pageIndex, el);
          }}
          onPointerDown={(e) => onPointerDown(pageIndex, e)}
          onPointerMove={(e) => onPointerMove(pageIndex, e)}
          onPointerUp={(e) => onPointerUp(pageIndex, e.pointerId)}
          onPointerCancel={(e) => onPointerUp(pageIndex, e.pointerId)}
          style={{ width: '100%', height: '100%' }}
          className={cx(
            'block select-none',
            pdfReadOnly
              ? 'touch-pan-x touch-pan-y cursor-grab active:cursor-grabbing'
              : tool === 'pan'
                ? 'touch-none cursor-grab active:cursor-grabbing'
                : inputMode === 'stylus'
                  ? 'touch-pan-x touch-pan-y'
                  : 'touch-none',
            pdfReadOnly || tool === 'pan'
              ? ''
              : tool === 'text'
                ? 'cursor-text'
                : tool === 'comment'
                  ? 'cursor-copy'
                  : tool === 'lasso'
                    ? 'cursor-default'
                    : 'cursor-crosshair',
          )}
        />

        {/* Lasso Selection Bounding Box + Upgraded Action Pill + Corner Resize Handle */}
        {selectionBounds && (
          <div
            style={{
              left: `${(selectionBounds.minX / pageW) * 100}%`,
              top: `${(selectionBounds.minY / pageH) * 100}%`,
              width: `${((selectionBounds.maxX - selectionBounds.minX) / pageW) * 100}%`,
              height: `${((selectionBounds.maxY - selectionBounds.minY) / pageH) * 100}%`,
            }}
            className="pointer-events-none absolute z-10 rounded-lg border-2 border-dashed border-sky-400 bg-sky-400/10"
          >
            <div className="pointer-events-auto absolute -top-10 left-0 flex items-center gap-1 rounded-xl border border-white/15 bg-[#111625]/95 px-2.5 py-1 text-[11px] font-semibold text-white shadow-xl backdrop-blur-md whitespace-nowrap">
              <span className="text-sky-300">{totalSelectedCount} selected</span>
              <span className="hidden sm:inline text-slate-400">· Drag to move</span>
              <div className="mx-1 h-3.5 w-px bg-white/15" />
              <button
                type="button"
                onClick={(e) => {
                  e.stopPropagation();
                  onDuplicateSelected();
                }}
                title="Duplicate selection"
                className="inline-flex items-center gap-1 rounded-md bg-white/10 px-1.5 py-0.5 text-slate-100 hover:bg-white/20"
              >
                <Copy className="size-3" />
                <span>Duplicate</span>
              </button>
              <div className="relative">
                <button
                  type="button"
                  onClick={(e) => {
                    e.stopPropagation();
                    onToggleLassoRecolor();
                  }}
                  title="Recolor selection"
                  className={cx(
                    'inline-flex items-center gap-1 rounded-md px-1.5 py-0.5',
                    isLassoRecolorOpen
                      ? 'bg-sky-500/30 text-sky-200'
                      : 'bg-white/10 text-slate-100 hover:bg-white/20',
                  )}
                >
                  <Palette className="size-3" />
                  <span>Recolor</span>
                </button>
                {isLassoRecolorOpen && (
                  <div
                    onClick={(e) => e.stopPropagation()}
                    className="absolute left-0 top-full mt-1.5 flex items-center gap-1.5 rounded-xl border border-white/15 bg-[#111625]/98 p-1.5 shadow-2xl"
                  >
                    {LASSO_RECOLOR_SWATCHES.map((swatch) => (
                      <button
                        key={swatch}
                        type="button"
                        onClick={() => onRecolorSelected(swatch)}
                        style={{ backgroundColor: swatch }}
                        title={`Recolor to ${swatch}`}
                        className="size-4.5 rounded-full border border-white/30 transition-transform hover:scale-125"
                      />
                    ))}
                  </div>
                )}
              </div>
              <button
                type="button"
                onClick={(e) => {
                  e.stopPropagation();
                  onDeleteSelectedStrokes();
                }}
                className="inline-flex items-center gap-1 rounded-md bg-rose-500/20 px-1.5 py-0.5 text-rose-300 hover:bg-rose-500/35"
              >
                <Trash2 className="size-3" />
                <span>Delete</span>
              </button>
              <button
                type="button"
                onClick={(e) => {
                  e.stopPropagation();
                  onClearSelection();
                }}
                className="rounded-md p-0.5 text-slate-400 hover:text-white"
              >
                <X className="size-3" />
              </button>
            </div>

            {/* Bottom-Right Corner Resize Handle */}
            <div
              title="Drag to resize selection"
              onPointerDown={(e) => {
                e.stopPropagation();
                onStartLassoResize(e);
              }}
              className="pointer-events-auto absolute -right-2 -bottom-2 flex size-4.5 cursor-nwse-resize items-center justify-center rounded-full border-2 border-white bg-sky-500 shadow-lg hover:scale-125 transition-transform touch-none"
            />
          </div>
        )}

        {/* Sticky Comment Pins Overlay */}
        {comments.map((comment) => {
          const isOpenComment = activeCommentId === comment.id;
          return (
            <div
              key={comment.id}
              style={{
                left: `${(comment.x / pageW) * 100}%`,
                top: `${(comment.y / pageH) * 100}%`,
              }}
              className="absolute z-20 -translate-x-1/2 -translate-y-1/2"
            >
              <button
                type="button"
                onClick={(e) => {
                  e.stopPropagation();
                  onSelectComment(pageIndex, isOpenComment ? null : comment.id);
                }}
                title={comment.text || 'Sticky Comment'}
                style={{ backgroundColor: comment.color || '#f59e0b' }}
                className={cx(
                  'flex size-7 items-center justify-center rounded-full border-2 border-white text-white shadow-lg transition-transform hover:scale-110',
                  comment.resolved && 'opacity-60',
                  isOpenComment && 'ring-2 ring-blue-400 scale-110',
                )}
              >
                {comment.resolved ? (
                  <Check className="size-3.5 stroke-[2.5]" />
                ) : (
                  <MessageSquare className="size-3.5" />
                )}
              </button>

              {isOpenComment && (
                <div
                  onClick={(e) => e.stopPropagation()}
                  className="absolute left-8 top-0 z-30 w-64 rounded-2xl border border-white/15 bg-[#111522]/98 p-3 text-slate-100 shadow-2xl backdrop-blur-xl td-popover-enter"
                >
                  <div className="mb-2 flex items-center justify-between gap-2">
                    <div className="flex items-center gap-1">
                      {COMMENT_COLORS.map((c) => (
                        <button
                          key={c}
                          type="button"
                          onClick={() =>
                            onUpdateComment(pageIndex, comment.id, { color: c })
                          }
                          style={{ backgroundColor: c }}
                          className={cx(
                            'size-3.5 rounded-full transition-transform',
                            comment.color === c && 'scale-125 ring-2 ring-white',
                          )}
                        />
                      ))}
                    </div>
                    <div className="flex items-center gap-1">
                      <button
                        type="button"
                        onClick={() =>
                          onUpdateComment(pageIndex, comment.id, {
                            resolved: !comment.resolved,
                          })
                        }
                        title={comment.resolved ? 'Reopen' : 'Mark Resolved'}
                        className={cx(
                          'rounded-md px-1.5 py-0.5 text-[10px] font-semibold',
                          comment.resolved
                            ? 'bg-emerald-500/20 text-emerald-300'
                            : 'bg-white/10 text-slate-300 hover:bg-emerald-500/20 hover:text-emerald-300',
                        )}
                      >
                        {comment.resolved ? 'Resolved' : 'Resolve'}
                      </button>
                      <button
                        type="button"
                        onClick={() => onDeleteComment(pageIndex, comment.id)}
                        title="Delete comment"
                        className="rounded-md p-1 text-slate-400 hover:bg-rose-500/20 hover:text-rose-400"
                      >
                        <Trash2 className="size-3" />
                      </button>
                    </div>
                  </div>

                  <textarea
                    autoFocus
                    rows={3}
                    value={comment.text}
                    onChange={(e) =>
                      onUpdateComment(pageIndex, comment.id, { text: e.target.value })
                    }
                    placeholder="Add sticky study note or question..."
                    className="w-full resize-none rounded-xl border border-white/12 bg-white/5 p-2 text-xs text-white outline-none placeholder:text-slate-500 focus:border-blue-400"
                  />

                  <div className="mt-2 flex justify-end">
                    <button
                      type="button"
                      onClick={() => onSelectComment(pageIndex, null)}
                      className="rounded-lg bg-[#1d63ff] px-2.5 py-1 text-[11px] font-semibold text-white hover:bg-blue-500"
                    >
                      Done
                    </button>
                  </div>
                </div>
              )}
            </div>
          );
        })}

        {/* Inline TextBox Editor Overlay with Live X/Y Axis Ratio Controls */}
        {editingTextBox && editingTextBox.pageIndex === pageIndex && (
          <div
            onClick={(e) => e.stopPropagation()}
            style={{
              left: `${Math.min(72, Math.max(2, (editingTextBox.x / pageW) * 100))}%`,
              top: `${Math.min(78, Math.max(2, (editingTextBox.y / pageH) * 100))}%`,
            }}
            className="absolute z-30 w-72 sm:w-80 rounded-2xl border border-blue-500/80 bg-[#0f1322]/96 p-3 text-white shadow-2xl backdrop-blur-xl"
          >
            <div className="mb-2 flex items-center justify-between text-[10px] font-mono text-cyan-300">
              <span>
                X: {Math.round((editingTextBox.x / pageW) * 100)}% · Y:{' '}
                {Math.round((editingTextBox.y / pageH) * 100)}%
              </span>
              <span className="rounded bg-blue-500/20 px-1.5 py-0.5 font-sans font-semibold text-blue-300">
                Position Ratio
              </span>
            </div>
            <textarea
              autoFocus
              rows={3}
              value={editingTextBox.text}
              onChange={(e) => onChangeEditingText(e.target.value)}
              placeholder="Type annotation or equation..."
              className="w-full resize-none rounded-xl border border-white/15 bg-white/5 p-2 text-xs text-white outline-none placeholder:text-slate-400 focus:border-blue-400"
            />
            <div className="mt-2 grid grid-cols-2 gap-2 text-[10px]">
              <label className="flex flex-col gap-0.5">
                <span className="opacity-70">X Axis ({Math.round((editingTextBox.x / pageW) * 100)}%)</span>
                <input
                  type="range"
                  min={0}
                  max={Math.max(0, pageW - 120)}
                  value={Math.round(editingTextBox.x)}
                  onChange={(e) => onMoveEditingText(Number(e.target.value), editingTextBox.y)}
                  className="w-full accent-blue-500 cursor-pointer"
                />
              </label>
              <label className="flex flex-col gap-0.5">
                <span className="opacity-70">Y Axis ({Math.round((editingTextBox.y / pageH) * 100)}%)</span>
                <input
                  type="range"
                  min={0}
                  max={Math.max(0, pageH - 60)}
                  value={Math.round(editingTextBox.y)}
                  onChange={(e) => onMoveEditingText(editingTextBox.x, Number(e.target.value))}
                  className="w-full accent-cyan-400 cursor-pointer"
                />
              </label>
            </div>
            <div className="mt-2 flex items-center justify-end gap-1.5">
              <button
                type="button"
                onClick={onCancelEditingText}
                className="rounded-lg px-2 py-1 text-[11px] text-slate-400 hover:text-white"
              >
                Cancel
              </button>
              <button
                type="button"
                onClick={onCommitEditingText}
                className="rounded-lg bg-[#1d63ff] px-3 py-1 text-[11px] font-semibold text-white hover:bg-blue-500"
              >
                Apply
              </button>
            </div>
          </div>
        )}
      </div>
    </div>
  );
};

interface StudyCanvasStudioProps {
  isOpen: boolean;
  note: NoteItem | null;
  ownerId?: string | null;
  defaultFolderId?: string | null;
  defaultSubject?: string | null;
  defaultPaperPattern?: PaperPattern;
  defaultTitle?: string;
  defaultDarkPaper?: boolean;
  onClose: () => void;
  onOpenFocusTimer?: () => void;
  onCreateNote: (input: CreateNoteInput) => Promise<NoteItem>;
  onUpdateNote: (id: string, data: UpdateNoteInput) => Promise<NoteItem>;
  onSummarizeNote: (
    id: string,
    extraText?: string,
  ) => Promise<{ summary: string; generatedBy: 'ai' | 'extractive'; note: NoteItem }>;
  onCreateFlashcard: (input: {
    front: string;
    back: string;
    deckName?: string;
    noteId?: string | null;
  }) => Promise<unknown>;
}

export const StudyCanvasStudio: React.FC<StudyCanvasStudioProps> = ({
  isOpen,
  note,
  ownerId = null,
  defaultFolderId = null,
  defaultSubject = null,
  defaultPaperPattern = 'cornell',
  defaultTitle = 'Untitled Study Notebook',
  defaultDarkPaper = false,
  onClose,
  onOpenFocusTimer,
  onCreateNote,
  onUpdateNote,
  onSummarizeNote,
  onCreateFlashcard,
}) => {
  const [noteId, setNoteId] = useState<string | null>(null);
  const [title, setTitle] = useState('Untitled Study Notebook');
  const [studySubject, setStudySubject] = useState('');
  const [isImportant, setIsImportant] = useState(false);
  const [markedSnippet, setMarkedSnippet] = useState('');
  const [aiSummary, setAiSummary] = useState<string | null>(null);
  const [pages, setPages] = useState<StudyPageData[]>([createBlankPage('cornell')]);
  const [activePageIndex, setActivePageIndex] = useState(0);
  const [cacheStatus, setCacheStatus] = useState<
    'idle' | 'cached' | 'synced' | 'offline-saved'
  >('idle');
  const hasHydratedRef = useRef(false);

  // Independent 2-way Paper Sheet vs Outer Surround Dark/Light Toggles
  const [darkPaper, setDarkPaper] = useState(false);
  const [darkBackdrop, setDarkBackdrop] = useState(true);

  // Source PDF metadata
  const [sourcePdfName, setSourcePdfName] = useState<string | undefined>(undefined);
  const [sourcePdfUrl, setSourcePdfUrl] = useState<string | undefined>(undefined);
  const [sourcePdfPageCount, setSourcePdfPageCount] = useState<number | undefined>(
    undefined,
  );

  // Zoom state (inner pages only!)
  const [zoomScale, setZoomScale] = useState(1);
  const zoomScaleRef = useRef(1);
  useEffect(() => {
    zoomScaleRef.current = zoomScale;
  }, [zoomScale]);

  // Drawing tool state
  const [tool, setTool] = useState<StudioTool>('pen');
  const [inputMode, setInputMode] = useState<CanvasInputMode>(() => {
    try {
      const saved = localStorage.getItem(INPUT_MODE_STORAGE_KEY);
      if (saved === 'stylus' || saved === 'universal' || saved === 'touch') {
        return saved;
      }
    } catch {
      // ignore storage errors
    }
    return 'touch';
  });
  const [isInputInfoOpen, setIsInputInfoOpen] = useState(false);
  const [shapeSnap, setShapeSnap] = useState(false);
  const [autoBeautify, setAutoBeautify] = useState(true);
  const [inkColor, setInkColor] = useState('#0f172a');
  const [highlightColor, setHighlightColor] = useState('#fde047');
  const [penSize, setPenSize] = useState(3.5);
  const [highlighterSize, setHighlighterSize] = useState(18);
  const [eraserSize, setEraserSize] = useState(22);

  // Lasso selection state
  const [selectedPageIndex, setSelectedPageIndex] = useState<number | null>(null);
  const [selectedStrokeIds, setSelectedStrokeIds] = useState<string[]>([]);
  const [selectedTextBoxIds, setSelectedTextBoxIds] = useState<string[]>([]);
  const [isLassoRecolorOpen, setIsLassoRecolorOpen] = useState(false);

  const dndSensors = useSensors(
    useSensor(PointerSensor, { activationConstraint: { distance: 5 } }),
    useSensor(KeyboardSensor, { coordinateGetter: sortableKeyboardCoordinates }),
  );

  // Comment popover state
  const [activeCommentId, setActiveCommentId] = useState<string | null>(null);

  // Undo/Redo history per page
  const [undoMap, setUndoMap] = useState<Record<string, StudyPageData[]>>({});
  const [redoMap, setRedoMap] = useState<Record<string, StudyPageData[]>>({});

  // Drawers / Popovers
  const [isOutlineOpen, setIsOutlineOpen] = useState(false);
  const [bookmarkedOnlyFilter, setBookmarkedOnlyFilter] = useState(false);
  const [isSummaryOpen, setIsSummaryOpen] = useState(false);
  const [isSnippetOpen, setIsSnippetOpen] = useState(false);
  const [isStickyPanelOpen, setIsStickyPanelOpen] = useState(false);
  const [stickyTab, setStickyTab] = useState<'notes' | 'quiz' | 'attachments'>('notes');
  const [isFloatingCanvasOpen, setIsFloatingCanvasOpen] = useState(false);
  const [stickyDraft, setStickyDraft] = useState('');
  const [stickyNotes, setStickyNotes] = useState<StickyQuickNote[]>([]);
  const [attachments, setAttachments] = useState<MindFileAttachment[]>([]);
  const [isLoadingAttachments, setIsLoadingAttachments] = useState(false);
  const [attachmentsError, setAttachmentsError] = useState<string | null>(null);
  const [isShareOpen, setIsShareOpen] = useState(false);
  const [isSharingAction, setIsSharingAction] = useState<'link' | 'native' | 'pdf' | null>(null);
  const [lastShareUrl, setLastShareUrl] = useState<string | null>(null);
  const sharePopoverRef = useRef<HTMLDivElement | null>(null);
  const [isSummarizing, setIsSummarizing] = useState(false);
  const [isGeneratingCards, setIsGeneratingCards] = useState(false);
  const [isSaving, setIsSaving] = useState(false);
  const [isImportingPdf, setIsImportingPdf] = useState(false);

  // Focus auto-hide & Fullscreen state
  const [isChromeVisible, setIsChromeVisible] = useState(true);
  const [isFullscreen, setIsFullscreen] = useState(false);
  const [isOutlinePinned, setIsOutlinePinned] = useState(false);

  // Canvas Background Color Picker, Infinite Expandable Mode & Separate PDF/Image Tool Scope
  const [isBgPickerOpen, setIsBgPickerOpen] = useState(false);
  const [isInfiniteCanvas, setIsInfiniteCanvas] = useState<boolean>(() => {
    try {
      return localStorage.getItem(INFINITE_CANVAS_KEY) === 'true';
    } catch {
      return false;
    }
  });
  const [pdfAnnotationEnabled, setPdfAnnotationEnabled] = useState<boolean>(true);
  const [viewportWidth, setViewportWidth] = useState<number>(() =>
    typeof window !== 'undefined' ? window.innerWidth : 1024,
  );

  useEffect(() => {
    const onResize = () => setViewportWidth(window.innerWidth);
    window.addEventListener('resize', onResize);
    return () => window.removeEventListener('resize', onResize);
  }, []);

  const computedBaseWidth = useMemo(() => {
    if (!isInfiniteCanvas) return BASE_DISPLAY_WIDTH;
    return Math.max(BASE_DISPLAY_WIDTH, viewportWidth - (viewportWidth >= 768 ? 88 : 28));
  }, [isInfiniteCanvas, viewportWidth]);

  const extendPageHeight = useCallback((pageIdx: number, delta = 600) => {
    setPages((prev) => {
      const target = prev[pageIdx];
      if (!target || target.pdfPageNumber) return prev;
      const nextHeight = Math.min(12000, (target.height || PAGE_HEIGHT) + delta);
      if (nextHeight === (target.height || PAGE_HEIGHT)) return prev;
      return prev.map((p, i) => (i === pageIdx ? { ...p, height: nextHeight } : p));
    });
  }, []);

  const applyCanvasBgPreset = useCallback(
    (preset: (typeof STUDY_BG_PRESETS)[number]) => {
      setDarkPaper(preset.isDark);
      if (preset.isDark && inkColor === '#0f172a') {
        setInkColor('#f8fafc');
      } else if (!preset.isDark && inkColor === '#f8fafc') {
        setInkColor('#0f172a');
      }
      setPages((prev) =>
        prev.map((p, idx) =>
          idx === activePageIndex ? { ...p, paperColor: preset.color } : p,
        ),
      );
      setIsBgPickerOpen(false);
    },
    [activePageIndex, inkColor],
  );

  // Active inline text editor
  const [editingTextBox, setEditingTextBox] = useState<{
    pageIndex: number;
    id: string;
    x: number;
    y: number;
    text: string;
    isNew: boolean;
  } | null>(null);

  const [renderTick, setRenderTick] = useState(0);
  const [imageVersion, setImageVersion] = useState(0);

  const scrollViewportRef = useRef<HTMLDivElement | null>(null);
  const studioRootRef = useRef<HTMLDivElement | null>(null);
  const headerWrapperRef = useRef<HTMLDivElement | null>(null);
  const hideTimerRef = useRef<number | null>(null);
  const isHoveringChromeRef = useRef(false);
  const mouseMoveTrackRef = useRef<{
    x: number;
    y: number;
    dist: number;
    ts: number;
  } | null>(null);
  const pageContainerRefs = useRef<Record<number, HTMLDivElement | null>>({});
  const canvasRefs = useRef<Record<number, HTMLCanvasElement | null>>({});
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const pdfInputRef = useRef<HTMLInputElement | null>(null);
  const imageCacheRef = useRef<Map<string, HTMLImageElement>>(new Map());
  const lazyPdfFetchedRef = useRef<Set<string>>(new Set());

  const activeStrokeRef = useRef<{
    pageIndex: number;
    stroke: CanvasStroke;
  } | null>(null);
  const lassoPolygonRef = useRef<{
    pageIndex: number;
    points: CanvasPoint[];
  } | null>(null);
  const lassoDragRef = useRef<{
    pageIndex: number;
    lastPt: CanvasPoint;
    originalPage: StudyPageData;
    moved: boolean;
  } | null>(null);
  const lassoResizeRef = useRef<{
    pageIndex: number;
    anchorX: number;
    anchorY: number;
    startW: number;
    startH: number;
    startClientX: number;
    startClientY: number;
    scaleX: number;
    scaleY: number;
    originalPage: StudyPageData;
    selStrokeIds: string[];
    selBoxIds: string[];
  } | null>(null);
  const panDragRef = useRef<{
    pointerId: number;
    startClientX: number;
    startClientY: number;
    startScrollLeft: number;
    startScrollTop: number;
  } | null>(null);
  const isDrawingRef = useRef(false);
  const drawingPageIndexRef = useRef<number>(0);
  const inputModeRef = useRef<CanvasInputMode>(inputMode);
  useEffect(() => {
    inputModeRef.current = inputMode;
  }, [inputMode]);
  const activeDrawingPointerIdRef = useRef<number | null>(null);
  const userPickedModeRef = useRef<boolean>(false);
  const activeTouchesRef = useRef<
    Map<number, { startTs: number; maxDim: number; area: number }>
  >(new Map());
  const activeStrokeStartRef = useRef<{ ts: number; maxDim: number } | null>(
    null,
  );
  const laserRef = useRef<LaserSegment[]>([]);
  const lastLaserPtRef = useRef<CanvasPoint | null>(null);
  const pinchStateRef = useRef<{
    active: boolean;
    startDist: number;
    startScale: number;
    lastMidX: number;
    lastMidY: number;
  } | null>(null);

  // Hydrate when opened (+ restore Hard Cache IndexedDB draft/media)
  useEffect(() => {
    if (!isOpen) {
      hasHydratedRef.current = false;
      if (document.fullscreenElement) {
        document.exitFullscreen?.().catch(() => {});
      }
      return;
    }

    let cancelled = false;
    hasHydratedRef.current = false;
    setCacheStatus('idle');
    void requestPersistentStorage();

    let basePages: StudyPageData[] = [];
    if (note) {
      setNoteId(note.id);
      setTitle(note.title || 'Untitled Study Notebook');
      setStudySubject(note.studySubject || '');
      setIsImportant(Boolean(note.isImportant));
      setMarkedSnippet(note.markedSnippet || '');
      setAiSummary(note.aiSummary || null);
      setSourcePdfName(note.canvasData?.sourcePdfName);
      setSourcePdfUrl(note.canvasData?.sourcePdfUrl);
      setSourcePdfPageCount(note.canvasData?.sourcePdfPageCount);

      const rawPages = note.canvasData?.pages;
      if (Array.isArray(rawPages) && rawPages.length > 0) {
        basePages = rawPages.map((p, idx) => ({
          id: p.id || crypto.randomUUID(),
          width: p.width || PAGE_WIDTH,
          height: p.height || PAGE_HEIGHT,
          paperPattern: p.paperPattern || note.paperPattern || 'lined',
          paperColor: p.paperColor || note.paperColor || '#FFFFFF',
          strokes: Array.isArray(p.strokes) ? p.strokes : [],
          images: Array.isArray(p.images)
            ? p.images.map((im) => {
                const resolved = resolveCanvasImageSrc(im);
                return resolved && !im.dataUrl ? { ...im, dataUrl: resolved } : im;
              })
            : [],
          textBoxes: Array.isArray(p.textBoxes) ? p.textBoxes : [],
          isBookmarked: Boolean(p.isBookmarked),
          pdfPageNumber: p.pdfPageNumber,
          outlineTitle: p.outlineTitle || `Page ${idx + 1}`,
          comments: Array.isArray(p.comments) ? p.comments : [],
        }));
        setPages(basePages);
        const startIdx = Math.min(
          Math.max(0, note.canvasData?.activePageIndex ?? 0),
          rawPages.length - 1,
        );
        setActivePageIndex(startIdx);
        setDarkPaper(Boolean(note.canvasData?.darkPaper));
        setDarkBackdrop(note.canvasData?.darkBackdrop ?? true);
        setIsOutlineOpen(Boolean(note.canvasData?.sourcePdfName));
      } else {
        basePages = [
          createBlankPage(
            note.paperPattern && note.paperPattern !== 'none'
              ? note.paperPattern
              : 'cornell',
            note.paperColor || '#FFFFFF',
            'Page 1',
          ),
        ];
        setPages(basePages);
        setActivePageIndex(0);
        setDarkPaper(false);
        setDarkBackdrop(true);
        setIsOutlineOpen(false);
      }
    } else {
      setNoteId(null);
      setTitle(defaultTitle);
      setStudySubject(defaultSubject || '');
      setIsImportant(false);
      setMarkedSnippet('');
      setAiSummary(null);
      setSourcePdfName(undefined);
      setSourcePdfUrl(undefined);
      setSourcePdfPageCount(undefined);
      basePages = [createBlankPage(defaultPaperPattern, '#FFFFFF', 'Page 1')];
      setPages(basePages);
      setActivePageIndex(0);
      setDarkPaper(Boolean(defaultDarkPaper));
      setDarkBackdrop(true);
      setIsOutlineOpen(false);
    }
    setUndoMap({});
    setRedoMap({});
    setEditingTextBox(null);
    setSelectedStrokeIds([]);
    setSelectedTextBoxIds([]);
    setSelectedPageIndex(null);
    setIsLassoRecolorOpen(false);
    setActiveCommentId(null);
    setZoomScale(1);
    zoomScaleRef.current = 1;
    setIsSummaryOpen(Boolean(note?.aiSummary));
    setIsSnippetOpen(false);
    setBookmarkedOnlyFilter(false);
    setIsChromeVisible(true);
    setIsFullscreen(false);
    setIsOutlinePinned(false);
    setIsInputInfoOpen(false);
    activeTouchesRef.current.clear();
    activeDrawingPointerIdRef.current = null;
    activeStrokeStartRef.current = null;
    isHoveringChromeRef.current = false;
    mouseMoveTrackRef.current = null;

    void (async () => {
      try {
        const draft = await loadStudyDraft(ownerId, note?.id ?? null);
        const noteUpdatedMs = note?.updatedAt ? Date.parse(note.updatedAt) : 0;
        const shouldRestoreDraft =
          Boolean(draft && draft.pages.length > 0) &&
          (!note ||
            Boolean(draft?.pendingCloudSync) ||
            (draft?.savedAt ?? 0) > noteUpdatedMs + 1000);

        if (shouldRestoreDraft && draft) {
          const { pages: restoredPages } = await hydrateCanvasPages(draft.pages);
          if (cancelled) return;
          setTitle(draft.title || defaultTitle);
          setStudySubject(draft.studySubject || '');
          setIsImportant(Boolean(draft.isImportant));
          setMarkedSnippet(draft.markedSnippet || '');
          setPages(restoredPages);
          setActivePageIndex(
            Math.min(
              Math.max(0, draft.activePageIndex || 0),
              restoredPages.length - 1,
            ),
          );
          setDarkPaper(Boolean(draft.darkPaper));
          setDarkBackdrop(draft.darkBackdrop ?? true);
          setSourcePdfName(draft.sourcePdfName);
          setSourcePdfUrl(draft.sourcePdfUrl);
          setSourcePdfPageCount(draft.sourcePdfPageCount);
          if (draft.sourcePdfName) setIsOutlineOpen(true);
          setCacheStatus(draft.pendingCloudSync ? 'cached' : 'synced');
          if (draft.pendingCloudSync) {
            toast.success('Restored locally cached study draft');
          }
        } else if (basePages.length > 0) {
          const { pages: hydrated } = await hydrateCanvasPages(basePages);
          if (cancelled) return;
          setPages(hydrated);
        }
      } finally {
        if (!cancelled) {
          hasHydratedRef.current = true;
        }
      }
    })();

    return () => {
      cancelled = true;
      hasHydratedRef.current = false;
    };
  }, [
    isOpen,
    note,
    ownerId,
    defaultSubject,
    defaultPaperPattern,
    defaultTitle,
    defaultDarkPaper,
  ]);

  const latestDraftRef = useRef<StudyDraftSnapshot>({
    noteId: null,
    title: 'Untitled Study Notebook',
    studySubject: '',
    isImportant: false,
    markedSnippet: '',
    activePageIndex: 0,
    darkPaper: false,
    darkBackdrop: true,
    pages: [],
    savedAt: 0,
    pendingCloudSync: true,
  });

  latestDraftRef.current = {
    noteId,
    title,
    studySubject,
    isImportant,
    markedSnippet,
    activePageIndex,
    darkPaper,
    darkBackdrop,
    sourcePdfName,
    sourcePdfUrl,
    sourcePdfPageCount,
    pages,
    savedAt: Date.now(),
    pendingCloudSync: true,
  };

  const flushLocalDraft = useCallback(
    async (pendingCloudSync = true) => {
      if (!isOpen || !hasHydratedRef.current) return;
      const snap: StudyDraftSnapshot = {
        ...latestDraftRef.current,
        savedAt: Date.now(),
        pendingCloudSync,
      };
      await saveStudyDraft(ownerId, snap.noteId, snap);
      setCacheStatus(pendingCloudSync ? 'cached' : 'synced');
    },
    [isOpen, ownerId],
  );

  // Debounced Hard Cache write after every edit
  useEffect(() => {
    if (!isOpen || !hasHydratedRef.current) return;
    const timer = window.setTimeout(() => {
      void flushLocalDraft(true);
    }, 700);
    return () => window.clearTimeout(timer);
  }, [
    isOpen,
    noteId,
    title,
    studySubject,
    isImportant,
    markedSnippet,
    activePageIndex,
    darkPaper,
    darkBackdrop,
    pages,
    flushLocalDraft,
  ]);

  // Immediate Hard Cache flush on tab hide / background kill / page unload
  useEffect(() => {
    if (!isOpen) return;
    const handleVisibilityChange = () => {
      if (document.visibilityState === 'hidden') {
        void flushLocalDraft(true);
      }
    };
    const handlePageHide = () => {
      void flushLocalDraft(true);
    };
    document.addEventListener('visibilitychange', handleVisibilityChange);
    window.addEventListener('pagehide', handlePageHide);
    window.addEventListener('beforeunload', handlePageHide);
    return () => {
      document.removeEventListener('visibilitychange', handleVisibilityChange);
      window.removeEventListener('pagehide', handlePageHide);
      window.removeEventListener('beforeunload', handlePageHide);
    };
  }, [isOpen, flushLocalDraft]);

  const persistNotebookRef = useRef<(() => Promise<NoteItem | null>) | null>(null);

  // Periodic background batch sync to cloud every 30s + on network reconnect
  useEffect(() => {
    if (!isOpen) return;
    const tryPeriodicCloudSync = () => {
      if (
        !hasHydratedRef.current ||
        isSaving ||
        !noteId ||
        (cacheStatus !== 'cached' && cacheStatus !== 'offline-saved') ||
        (typeof navigator !== 'undefined' && !navigator.onLine)
      ) {
        return;
      }
      void persistNotebookRef.current?.().catch(() => {});
    };

    const intervalId = window.setInterval(tryPeriodicCloudSync, 30_000);
    window.addEventListener('online', tryPeriodicCloudSync);
    return () => {
      window.clearInterval(intervalId);
      window.removeEventListener('online', tryPeriodicCloudSync);
    };
  }, [isOpen, isSaving, noteId, cacheStatus]);

  const abortActiveStroke = useCallback(() => {
    isDrawingRef.current = false;
    activeDrawingPointerIdRef.current = null;
    activeStrokeRef.current = null;
    activeStrokeStartRef.current = null;
    lassoPolygonRef.current = null;
    lassoDragRef.current = null;
    lastLaserPtRef.current = null;
    setRenderTick((t) => t + 1);
  }, []);

  const handleSelectInputMode = useCallback((mode: CanvasInputMode) => {
    userPickedModeRef.current = true;
    setInputMode(mode);
    inputModeRef.current = mode;
    activeTouchesRef.current.clear();
    activeDrawingPointerIdRef.current = null;
    activeStrokeStartRef.current = null;
    try {
      localStorage.setItem(INPUT_MODE_STORAGE_KEY, mode);
    } catch {
      // ignore storage errors
    }
  }, []);

  const CHROME_HIDE_DELAY_MS = 3500;

  const clearHideTimer = useCallback(() => {
    if (hideTimerRef.current !== null) {
      window.clearTimeout(hideTimerRef.current);
      hideTimerRef.current = null;
    }
  }, []);

  const scheduleHideChrome = useCallback(() => {
    clearHideTimer();
    if (!isOpen || isFullscreen) return;
    hideTimerRef.current = window.setTimeout(() => {
      hideTimerRef.current = null;
      if (
        isHoveringChromeRef.current ||
        isDrawingRef.current ||
        editingTextBox !== null ||
        activeCommentId !== null ||
        headerWrapperRef.current?.contains(document.activeElement)
      ) {
        return;
      }
      setIsChromeVisible(false);
    }, CHROME_HIDE_DELAY_MS);
  }, [clearHideTimer, isOpen, isFullscreen, editingTextBox, activeCommentId]);

  const revealChrome = useCallback(() => {
    if (isFullscreen) return;
    setIsChromeVisible(true);
    scheduleHideChrome();
  }, [isFullscreen, scheduleHideChrome]);

  const handleChromeEnter = useCallback(() => {
    isHoveringChromeRef.current = true;
    clearHideTimer();
    if (!isFullscreen) {
      setIsChromeVisible(true);
    }
  }, [clearHideTimer, isFullscreen]);

  const handleChromeLeave = useCallback(() => {
    isHoveringChromeRef.current = false;
    scheduleHideChrome();
  }, [scheduleHideChrome]);

  const handleRootPointerMove = useCallback(
    (e: React.PointerEvent<HTMLDivElement>) => {
      if (isFullscreen || isDrawingRef.current || e.pointerType !== 'mouse') {
        return;
      }
      if (!isChromeVisible) {
        if (e.clientY <= 28) {
          mouseMoveTrackRef.current = null;
          revealChrome();
          return;
        }
        const now = performance.now();
        const prev = mouseMoveTrackRef.current;
        if (!prev || now - prev.ts > 450) {
          mouseMoveTrackRef.current = {
            x: e.clientX,
            y: e.clientY,
            dist: 0,
            ts: now,
          };
          return;
        }
        const nextDist =
          prev.dist + Math.hypot(e.clientX - prev.x, e.clientY - prev.y);
        mouseMoveTrackRef.current = {
          x: e.clientX,
          y: e.clientY,
          dist: nextDist,
          ts: now,
        };
        if (nextDist >= 220) {
          mouseMoveTrackRef.current = null;
          revealChrome();
        }
      } else if (!isHoveringChromeRef.current) {
        mouseMoveTrackRef.current = null;
      }
    },
    [isFullscreen, isChromeVisible, revealChrome],
  );

  useEffect(() => {
    if (
      isOpen &&
      !isFullscreen &&
      editingTextBox === null &&
      activeCommentId === null
    ) {
      scheduleHideChrome();
    } else {
      clearHideTimer();
    }
    return () => {
      clearHideTimer();
    };
  }, [
    isOpen,
    isFullscreen,
    editingTextBox,
    activeCommentId,
    scheduleHideChrome,
    clearHideTimer,
  ]);

  useEffect(() => {
    if (
      isOpen &&
      !isFullscreen &&
      (isOutlineOpen || isSummaryOpen || isSnippetOpen)
    ) {
      revealChrome();
    }
  }, [isOpen, isFullscreen, isOutlineOpen, isSummaryOpen, isSnippetOpen, revealChrome]);

  const enterFullscreen = useCallback(async () => {
    clearHideTimer();
    setIsFullscreen(true);
    setIsChromeVisible(false);
    try {
      await studioRootRef.current?.requestFullscreen?.();
    } catch {
      // Fallback to CSS fixed inset-0 fullscreen when Browser Fullscreen API is unavailable
    }
  }, [clearHideTimer]);

  const exitFullscreen = useCallback(async () => {
    setIsFullscreen(false);
    try {
      if (document.fullscreenElement) {
        await document.exitFullscreen?.();
      }
    } catch {
      // ignore fullscreen exit errors
    }
    setIsChromeVisible(true);
    scheduleHideChrome();
  }, [scheduleHideChrome]);

  const toggleFullscreen = useCallback(() => {
    if (isFullscreen) {
      void exitFullscreen();
    } else {
      void enterFullscreen();
    }
  }, [isFullscreen, enterFullscreen, exitFullscreen]);

  useEffect(() => {
    const onFullscreenChange = () => {
      if (!document.fullscreenElement) {
        setIsFullscreen((prev) => {
          if (prev) {
            setIsChromeVisible(true);
          }
          return false;
        });
      }
    };
    document.addEventListener('fullscreenchange', onFullscreenChange);
    return () =>
      document.removeEventListener('fullscreenchange', onFullscreenChange);
  }, []);

  const currentPage = useMemo(
    () => pages[activePageIndex] ?? pages[0],
    [pages, activePageIndex],
  );

  // Preload all page images into cache (supports both dataUrl and cross-platform src)
  useEffect(() => {
    if (!isOpen) return;
    for (const page of pages) {
      for (const img of page.images) {
        const uri = resolveCanvasImageSrc(img);
        if (
          !imageCacheRef.current.has(img.id) &&
          uri &&
          !uri.startsWith(IDB_MEDIA_PREFIX) &&
          !uri.startsWith(LOCAL_MEDIA_PREFIX)
        ) {
          const el = new Image();
          if (uri.startsWith('http://') || uri.startsWith('https://') || uri.startsWith('/cdn/')) {
            el.crossOrigin = 'anonymous';
          }
          el.onload = () => {
            imageCacheRef.current.set(img.id, el);
            setImageVersion((v) => v + 1);
          };
          el.src = uri;
        }
      }
    }
  }, [isOpen, pages]);

  // Lazy PDF page hydration when sourcePdfUrl exists and pages lack valid remote/data images
  useEffect(() => {
    if (!isOpen || !sourcePdfUrl || !noteId) return;
    const needsPdfHydration = pages.some((p) => {
      if (!p.pdfPageNumber) return false;
      if (p.images.length === 0) return true;
      return p.images.every((im) => {
        const uri = resolveCanvasImageSrc(im);
        return !uri || uri.startsWith(IDB_MEDIA_PREFIX) || uri.startsWith(LOCAL_MEDIA_PREFIX);
      });
    });
    if (!needsPdfHydration) return;
    const guardKey = `${noteId}::${sourcePdfUrl}`;
    if (lazyPdfFetchedRef.current.has(guardKey)) return;
    lazyPdfFetchedRef.current.add(guardKey);

    let cancelled = false;
    void (async () => {
      try {
        const res = await fetch(sourcePdfUrl, { mode: 'cors' });
        if (!res.ok) return;
        const buf = await res.arrayBuffer();
        const pdf = await pdfjsLib.getDocument({ data: buf }).promise;
        if (cancelled) return;

        const updates = new Map<string, string>();
        for (const page of pages) {
          if (cancelled) return;
          const pageNum = page.pdfPageNumber;
          if (!pageNum || pageNum < 1 || pageNum > pdf.numPages) continue;
          const missing =
            page.images.length === 0 ||
            page.images.every((im) => {
              const uri = resolveCanvasImageSrc(im);
              return !uri || uri.startsWith(IDB_MEDIA_PREFIX) || uri.startsWith(LOCAL_MEDIA_PREFIX);
            });
          if (!missing) continue;
          const pdfPage = await pdf.getPage(pageNum);
          const baseVp = pdfPage.getViewport({ scale: 1.5 });
          const renderScale = baseVp.width > 1600 ? (1.5 * 1600) / baseVp.width : 1.5;
          const vp = renderScale === 1.5 ? baseVp : pdfPage.getViewport({ scale: renderScale });
          const off = document.createElement('canvas');
          off.width = Math.max(1, Math.round(vp.width));
          off.height = Math.max(1, Math.round(vp.height));
          const ctx = off.getContext('2d');
          if (!ctx) continue;
          ctx.fillStyle = '#FFFFFF';
          ctx.fillRect(0, 0, off.width, off.height);
          await pdfPage.render({ canvas: off, canvasContext: ctx, viewport: vp }).promise;
          const dataUrl = compressCanvasToOptimalDataUrl(off, {
            maxBytes: 280_000,
            initialQuality: 0.84,
            minQuality: 0.7,
          });
          updates.set(page.id, dataUrl);
        }
        if (cancelled || updates.size === 0) return;
        setPages((prev) =>
          prev.map((page) => {
            const nextUri = updates.get(page.id);
            if (!nextUri) return page;
            if (page.images.length > 0) {
              return {
                ...page,
                images: page.images.map((im, idx) =>
                  idx === 0 ? { ...im, dataUrl: nextUri, src: nextUri } : im,
                ),
              };
            }
            return {
              ...page,
              images: [
                {
                  id: crypto.randomUUID(),
                  x: 0,
                  y: 0,
                  width: page.width || PAGE_WIDTH,
                  height: page.height || PAGE_HEIGHT,
                  dataUrl: nextUri,
                  src: nextUri,
                  name: sourcePdfName,
                },
              ],
            };
          }),
        );
      } catch {
        // Leave pages gracefully if offline or CORS fails
      }
    })();

    return () => {
      cancelled = true;
    };
  }, [isOpen, noteId, pages, sourcePdfName, sourcePdfUrl]);

  // Laser animation loop while trail is active
  useEffect(() => {
    if (!isOpen) return;
    let rafId = 0;
    const tick = () => {
      const now = performance.now();
      const before = laserRef.current.length;
      if (before > 0) {
        laserRef.current = laserRef.current.filter((seg) => now - seg.createdAt < 900);
        setRenderTick((t) => (t + 1) % 100000);
      }
      rafId = requestAnimationFrame(tick);
    };
    rafId = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(rafId);
  }, [isOpen]);

  // Native non-passive wheel listener for Ctrl/Cmd + Wheel or Trackpad Pinch zoom
  useEffect(() => {
    const el = scrollViewportRef.current;
    if (!el || !isOpen) return;

    const handleWheel = (e: WheelEvent) => {
      if (e.ctrlKey || e.metaKey) {
        e.preventDefault();
        e.stopPropagation();
        const rect = el.getBoundingClientRect();
        const cursorX = e.clientX - rect.left;
        const cursorY = e.clientY - rect.top;
        const oldScale = zoomScaleRef.current;
        const factor = Math.exp(-e.deltaY * 0.0045);
        const nextScale = Math.min(
          3.5,
          Math.max(0.45, Number((oldScale * factor).toFixed(3))),
        );
        if (nextScale === oldScale) return;

        const ratio = nextScale / oldScale;
        const contentX = el.scrollLeft + cursorX;
        const contentY = el.scrollTop + cursorY;

        zoomScaleRef.current = nextScale;
        setZoomScale(nextScale);

        requestAnimationFrame(() => {
          el.scrollLeft = contentX * ratio - cursorX;
          el.scrollTop = contentY * ratio - cursorY;
        });
      }
    };

    el.addEventListener('wheel', handleWheel, { passive: false });
    return () => el.removeEventListener('wheel', handleWheel);
  }, [isOpen]);

  // Native non-passive two-finger touch pinch & pan on scrollViewportRef
  useEffect(() => {
    const el = scrollViewportRef.current;
    if (!el || !isOpen) return;

    const getTouchMetrics = (touches: TouchList) => {
      const t0 = touches[0];
      const t1 = touches[1];
      const dist = Math.hypot(t1.clientX - t0.clientX, t1.clientY - t0.clientY);
      const midX = (t0.clientX + t1.clientX) / 2;
      const midY = (t0.clientY + t1.clientY) / 2;
      return { dist, midX, midY };
    };

    const onTouchStart = (e: TouchEvent) => {
      if (e.touches.length >= 2) {
        if (inputModeRef.current === 'universal') {
          const t0 = e.touches[0] as Touch & {
            radiusX?: number;
            radiusY?: number;
          };
          const t1 = e.touches[1] as Touch & {
            radiusX?: number;
            radiusY?: number;
          };
          const d0 = Math.max(t0.radiusX || 0, t0.radiusY || 0) * 2;
          const d1 = Math.max(t1.radiusX || 0, t1.radiusY || 0) * 2;
          if (
            d0 > 2 &&
            d1 > 2 &&
            Math.max(d0, d1) >= 26 &&
            Math.max(d0, d1) >= Math.min(d0, d1) * 1.6
          ) {
            return;
          }
        }

        e.preventDefault();
        // Cancel any accidental 1-finger ink stroke
        isDrawingRef.current = false;
        activeDrawingPointerIdRef.current = null;
        activeStrokeRef.current = null;
        activeStrokeStartRef.current = null;
        lassoPolygonRef.current = null;
        setRenderTick((t) => t + 1);

        const { dist, midX, midY } = getTouchMetrics(e.touches);
        pinchStateRef.current = {
          active: true,
          startDist: Math.max(1, dist),
          startScale: zoomScaleRef.current,
          lastMidX: midX,
          lastMidY: midY,
        };
      }
    };

    const onTouchMove = (e: TouchEvent) => {
      if (e.touches.length >= 2 && pinchStateRef.current?.active) {
        e.preventDefault();
        e.stopPropagation();
        const { dist, midX, midY } = getTouchMetrics(e.touches);
        const state = pinchStateRef.current;
        const oldScale = zoomScaleRef.current;
        const rawScale = state.startScale * (dist / state.startDist);
        const nextScale = Math.min(
          3.5,
          Math.max(0.45, Number(rawScale.toFixed(3))),
        );

        const rect = el.getBoundingClientRect();
        const localMidX = midX - rect.left;
        const localMidY = midY - rect.top;
        const dx = midX - state.lastMidX;
        const dy = midY - state.lastMidY;
        state.lastMidX = midX;
        state.lastMidY = midY;

        const ratio = nextScale / oldScale;
        const contentX = el.scrollLeft + localMidX;
        const contentY = el.scrollTop + localMidY;

        zoomScaleRef.current = nextScale;
        setZoomScale(nextScale);

        requestAnimationFrame(() => {
          el.scrollLeft = contentX * ratio - localMidX - dx;
          el.scrollTop = contentY * ratio - localMidY - dy;
        });
      }
    };

    const onTouchEnd = (e: TouchEvent) => {
      if (e.touches.length < 2 && pinchStateRef.current?.active) {
        pinchStateRef.current = null;
      }
    };

    el.addEventListener('touchstart', onTouchStart, { passive: false });
    el.addEventListener('touchmove', onTouchMove, { passive: false });
    el.addEventListener('touchend', onTouchEnd, { passive: true });
    el.addEventListener('touchcancel', onTouchEnd, { passive: true });
    return () => {
      el.removeEventListener('touchstart', onTouchStart);
      el.removeEventListener('touchmove', onTouchMove);
      el.removeEventListener('touchend', onTouchEnd);
      el.removeEventListener('touchcancel', onTouchEnd);
    };
  }, [isOpen]);

  const pushHistoryAndMutatePage = useCallback(
    (pageIndex: number, mutator: (page: StudyPageData) => StudyPageData) => {
      setPages((prev) => {
        const target = prev[pageIndex];
        if (!target) return prev;
        setUndoMap((u) => ({
          ...u,
          [target.id]: [...(u[target.id] ?? []).slice(-24), target],
        }));
        setRedoMap((r) => ({ ...r, [target.id]: [] }));
        const next = [...prev];
        next[pageIndex] = mutator(target);
        return next;
      });
    },
    [],
  );

  const handleUndo = useCallback(() => {
    if (!currentPage) return;
    const stack = undoMap[currentPage.id] ?? [];
    if (stack.length === 0) return;
    const prevSnapshot = stack[stack.length - 1];
    setUndoMap((u) => ({ ...u, [currentPage.id]: stack.slice(0, -1) }));
    setRedoMap((r) => ({
      ...r,
      [currentPage.id]: [...(r[currentPage.id] ?? []), currentPage],
    }));
    setPages((prev) => {
      const next = [...prev];
      next[activePageIndex] = prevSnapshot;
      return next;
    });
  }, [currentPage, undoMap, activePageIndex]);

  const handleRedo = useCallback(() => {
    if (!currentPage) return;
    const stack = redoMap[currentPage.id] ?? [];
    if (stack.length === 0) return;
    const nextSnapshot = stack[stack.length - 1];
    setRedoMap((r) => ({ ...r, [currentPage.id]: stack.slice(0, -1) }));
    setUndoMap((u) => ({
      ...u,
      [currentPage.id]: [...(u[currentPage.id] ?? []), currentPage],
    }));
    setPages((prev) => {
      const next = [...prev];
      next[activePageIndex] = nextSnapshot;
      return next;
    });
  }, [currentPage, redoMap, activePageIndex]);

  const handleDeleteSelectedStrokes = useCallback(() => {
    if (
      selectedPageIndex === null ||
      (selectedStrokeIds.length === 0 && selectedTextBoxIds.length === 0)
    ) {
      return;
    }
    const delStrokes = new Set(selectedStrokeIds);
    const delBoxes = new Set(selectedTextBoxIds);
    pushHistoryAndMutatePage(selectedPageIndex, (page) => ({
      ...page,
      strokes: page.strokes.filter((s) => !delStrokes.has(s.id)),
      textBoxes: page.textBoxes.filter((tb) => !delBoxes.has(tb.id)),
    }));
    setSelectedStrokeIds([]);
    setSelectedTextBoxIds([]);
    setSelectedPageIndex(null);
    setIsLassoRecolorOpen(false);
  }, [selectedPageIndex, selectedStrokeIds, selectedTextBoxIds, pushHistoryAndMutatePage]);

  const handleDuplicateSelection = useCallback(() => {
    if (
      selectedPageIndex === null ||
      (selectedStrokeIds.length === 0 && selectedTextBoxIds.length === 0)
    ) {
      return;
    }
    const selStrokes = new Set(selectedStrokeIds);
    const selBoxes = new Set(selectedTextBoxIds);
    const offset = 24;
    const newStrokeIds: string[] = [];
    const newBoxIds: string[] = [];
    pushHistoryAndMutatePage(selectedPageIndex, (page) => {
      const clonedStrokes = page.strokes
        .filter((s) => selStrokes.has(s.id))
        .map((s) => {
          const id = crypto.randomUUID();
          newStrokeIds.push(id);
          return {
            ...s,
            id,
            points: s.points.map((p) => ({ ...p, x: p.x + offset, y: p.y + offset })),
          };
        });
      const clonedBoxes = page.textBoxes
        .filter((tb) => selBoxes.has(tb.id))
        .map((tb) => {
          const id = crypto.randomUUID();
          newBoxIds.push(id);
          return { ...tb, id, x: tb.x + offset, y: tb.y + offset };
        });
      return {
        ...page,
        strokes: [...page.strokes, ...clonedStrokes],
        textBoxes: [...page.textBoxes, ...clonedBoxes],
      };
    });
    setSelectedStrokeIds(newStrokeIds);
    setSelectedTextBoxIds(newBoxIds);
    setIsLassoRecolorOpen(false);
  }, [selectedPageIndex, selectedStrokeIds, selectedTextBoxIds, pushHistoryAndMutatePage]);

  const handleRecolorSelection = useCallback(
    (color: string) => {
      if (
        selectedPageIndex === null ||
        (selectedStrokeIds.length === 0 && selectedTextBoxIds.length === 0)
      ) {
        return;
      }
      const selStrokes = new Set(selectedStrokeIds);
      const selBoxes = new Set(selectedTextBoxIds);
      pushHistoryAndMutatePage(selectedPageIndex, (page) => ({
        ...page,
        strokes: page.strokes.map((s) =>
          selStrokes.has(s.id) ? { ...s, color } : s,
        ),
        textBoxes: page.textBoxes.map((tb) =>
          selBoxes.has(tb.id) ? { ...tb, color } : tb,
        ),
      }));
      setIsLassoRecolorOpen(false);
    },
    [selectedPageIndex, selectedStrokeIds, selectedTextBoxIds, pushHistoryAndMutatePage],
  );

  const handleStartLassoResize = useCallback(
    (pageIndex: number, e: React.PointerEvent<HTMLDivElement>) => {
      const page = pages[pageIndex];
      const canvas = canvasRefs.current[pageIndex];
      if (!page || !canvas) return;
      const selStrokes = page.strokes.filter((s) => selectedStrokeIds.includes(s.id));
      const selBoxes = page.textBoxes.filter((tb) => selectedTextBoxIds.includes(tb.id));
      const bounds = getStrokesBounds(selStrokes, selBoxes);
      if (!bounds) return;
      const rect = canvas.getBoundingClientRect();
      const pageW = page.width || PAGE_WIDTH;
      const pageH = page.height || PAGE_HEIGHT;
      lassoResizeRef.current = {
        pageIndex,
        anchorX: bounds.minX,
        anchorY: bounds.minY,
        startW: Math.max(20, bounds.maxX - bounds.minX),
        startH: Math.max(20, bounds.maxY - bounds.minY),
        startClientX: e.clientX,
        startClientY: e.clientY,
        scaleX: pageW / Math.max(1, rect.width),
        scaleY: pageH / Math.max(1, rect.height),
        originalPage: page,
        selStrokeIds: [...selectedStrokeIds],
        selBoxIds: [...selectedTextBoxIds],
      };
    },
    [pages, selectedStrokeIds, selectedTextBoxIds],
  );

  useEffect(() => {
    const onMove = (e: PointerEvent) => {
      const rs = lassoResizeRef.current;
      if (!rs) return;
      const dx = (e.clientX - rs.startClientX) * rs.scaleX;
      const dy = (e.clientY - rs.startClientY) * rs.scaleY;
      const uniform = Math.max(
        0.25,
        Math.min(4, Math.max((rs.startW + dx) / rs.startW, (rs.startH + dy) / rs.startH)),
      );
      const selStrokes = new Set(rs.selStrokeIds);
      const selBoxes = new Set(rs.selBoxIds);
      setPages((prev) => {
        const next = [...prev];
        const orig = rs.originalPage;
        next[rs.pageIndex] = {
          ...orig,
          strokes: orig.strokes.map((s) =>
            selStrokes.has(s.id)
              ? {
                  ...s,
                  size: Math.max(1, (s.size || 3) * uniform),
                  points: s.points.map((p) => ({
                    ...p,
                    x: rs.anchorX + (p.x - rs.anchorX) * uniform,
                    y: rs.anchorY + (p.y - rs.anchorY) * uniform,
                  })),
                }
              : s,
          ),
          textBoxes: orig.textBoxes.map((tb) =>
            selBoxes.has(tb.id)
              ? {
                  ...tb,
                  x: rs.anchorX + (tb.x - rs.anchorX) * uniform,
                  y: rs.anchorY + (tb.y - rs.anchorY) * uniform,
                  width: Math.max(80, (tb.width || 240) * uniform),
                  fontSize: Math.max(10, Math.round((tb.fontSize || 16) * uniform)),
                }
              : tb,
          ),
        };
        return next;
      });
    };
    const onUp = () => {
      const rs = lassoResizeRef.current;
      if (!rs) return;
      lassoResizeRef.current = null;
      setUndoMap((u) => ({
        ...u,
        [rs.originalPage.id]: [
          ...(u[rs.originalPage.id] ?? []).slice(-24),
          rs.originalPage,
        ],
      }));
      setRedoMap((r) => ({ ...r, [rs.originalPage.id]: [] }));
    };
    window.addEventListener('pointermove', onMove);
    window.addEventListener('pointerup', onUp);
    window.addEventListener('pointercancel', onUp);
    return () => {
      window.removeEventListener('pointermove', onMove);
      window.removeEventListener('pointerup', onUp);
      window.removeEventListener('pointercancel', onUp);
    };
  }, []);

  // Keyboard shortcuts for Delete selection, Undo/Redo & Fullscreen
  useEffect(() => {
    if (!isOpen) return;
    const onKeyDown = (e: KeyboardEvent) => {
      const tag = (e.target as HTMLElement | null)?.tagName;
      if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return;
      if (e.key === 'Escape' && isFullscreen) {
        e.preventDefault();
        void exitFullscreen();
        return;
      }
      if (
        (e.key === 'f' || e.key === 'F') &&
        !e.ctrlKey &&
        !e.metaKey &&
        !e.altKey
      ) {
        e.preventDefault();
        toggleFullscreen();
        return;
      }
      if (
        (e.key === 'Delete' || e.key === 'Backspace') &&
        (selectedStrokeIds.length > 0 || selectedTextBoxIds.length > 0)
      ) {
        e.preventDefault();
        handleDeleteSelectedStrokes();
      } else if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'z') {
        e.preventDefault();
        if (e.shiftKey) handleRedo();
        else handleUndo();
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [
    isOpen,
    isFullscreen,
    exitFullscreen,
    toggleFullscreen,
    selectedStrokeIds.length,
    selectedTextBoxIds.length,
    handleDeleteSelectedStrokes,
    handleUndo,
    handleRedo,
  ]);

  const scrollToPage = useCallback((idx: number) => {
    setActivePageIndex(idx);
    const el = pageContainerRefs.current[idx];
    if (el) {
      el.scrollIntoView({ behavior: 'smooth', block: 'start' });
    }
  }, []);

  const handleViewportScroll = useCallback(() => {
    const viewport = scrollViewportRef.current;
    if (!viewport) return;
    const vRect = viewport.getBoundingClientRect();
    const centerY = vRect.top + vRect.height * 0.42;

    let bestIdx = activePageIndex;
    let bestDist = Infinity;
    for (let i = 0; i < pages.length; i++) {
      const el = pageContainerRefs.current[i];
      if (!el) continue;
      const r = el.getBoundingClientRect();
      const pageCenter = (r.top + r.bottom) / 2;
      const dist = Math.abs(pageCenter - centerY);
      if (dist < bestDist) {
        bestDist = dist;
        bestIdx = i;
      }
    }
    if (bestIdx !== activePageIndex) {
      setActivePageIndex(bestIdx);
    }

    // Auto-expand vertical Y-axis space on blank canvas when scrolling near the bottom in Infinite mode
    if (isInfiniteCanvas) {
      const distToBottom = viewport.scrollHeight - (viewport.scrollTop + viewport.clientHeight);
      const lastIdx = pages.length - 1;
      if (distToBottom < 260 && lastIdx >= 0 && !pages[lastIdx]?.pdfPageNumber) {
        extendPageHeight(lastIdx, 600);
      }
    }
  }, [pages, activePageIndex, isInfiniteCanvas, extendPageHeight]);

  const getLogicalPoint = (
    pageIndex: number,
    e: React.PointerEvent<HTMLCanvasElement>,
  ): CanvasPoint => {
    const canvas = canvasRefs.current[pageIndex] ?? e.currentTarget;
    const rect = canvas.getBoundingClientRect();
    const page = pages[pageIndex] ?? currentPage;
    const scaleX = (page?.width || PAGE_WIDTH) / Math.max(1, rect.width);
    const scaleY = (page?.height || PAGE_HEIGHT) / Math.max(1, rect.height);
    return {
      x: (e.clientX - rect.left) * scaleX,
      y: (e.clientY - rect.top) * scaleY,
      pressure: e.pressure || 0.5,
    };
  };

  const eraseAtPoint = (pageIndex: number, pt: CanvasPoint) => {
    const page = pages[pageIndex];
    if (!page) return;
    const thresholdSq = eraserSize * eraserSize;
    const hitStrokeIds = new Set<string>();
    for (const s of page.strokes) {
      for (let i = 0; i < s.points.length; i++) {
        const a = s.points[i];
        const b = s.points[Math.min(i + 1, s.points.length - 1)];
        if (distToSegmentSq(pt, a, b) <= thresholdSq) {
          hitStrokeIds.add(s.id);
          break;
        }
      }
    }
    if (hitStrokeIds.size > 0) {
      pushHistoryAndMutatePage(pageIndex, (p) => ({
        ...p,
        strokes: p.strokes.filter((s) => !hitStrokeIds.has(s.id)),
      }));
    }
  };

  const handlePointerDown = (
    pageIndex: number,
    e: React.PointerEvent<HTMLCanvasElement>,
  ) => {
    if (
      e.pointerType === 'pen' &&
      inputModeRef.current === 'touch' &&
      !userPickedModeRef.current
    ) {
      setInputMode('stylus');
      inputModeRef.current = 'stylus';
      try {
        localStorage.setItem(INPUT_MODE_STORAGE_KEY, 'stylus');
      } catch {
        // ignore storage errors
      }
      toast.success('Native stylus detected — Stylus mode & 1-finger scroll enabled');
    }

    if (pinchStateRef.current?.active) return;
    if (e.button !== 0 && e.pointerType === 'mouse') return;

    // 1-finger / mouse drag panning along both X and Y axes when Pan tool is active
    if (tool === 'pan') {
      const vp = scrollViewportRef.current;
      if (!vp) return;
      e.currentTarget.setPointerCapture(e.pointerId);
      panDragRef.current = {
        pointerId: e.pointerId,
        startClientX: e.clientX,
        startClientY: e.clientY,
        startScrollLeft: vp.scrollLeft,
        startScrollTop: vp.scrollTop,
      };
      return;
    }

    if (inputModeRef.current === 'stylus' && e.pointerType === 'touch') {
      return;
    }

    const { maxDim, area, hasDynamicSize } = getTouchPointerMetrics(e);

    if (inputModeRef.current === 'universal' && e.pointerType === 'touch') {
      activeTouchesRef.current.set(e.pointerId, {
        startTs: performance.now(),
        maxDim,
        area,
      });

      if (hasDynamicSize && (maxDim >= 26 || area >= 480)) {
        return;
      }

      if (activeTouchesRef.current.size >= 2 && hasDynamicSize) {
        let smallestId = e.pointerId;
        let smallestArea = area;
        let smallestDim = maxDim;
        for (const [id, info] of activeTouchesRef.current.entries()) {
          if (
            info.area < smallestArea ||
            (info.area === smallestArea && info.maxDim < smallestDim)
          ) {
            smallestId = id;
            smallestArea = info.area;
            smallestDim = info.maxDim;
          }
        }
        if (smallestId !== e.pointerId) {
          return;
        }
        if (
          activeDrawingPointerIdRef.current !== null &&
          activeDrawingPointerIdRef.current !== e.pointerId
        ) {
          abortActiveStroke();
        }
      }
    }

    if (
      isDrawingRef.current &&
      activeDrawingPointerIdRef.current !== null &&
      activeDrawingPointerIdRef.current !== e.pointerId
    ) {
      if (e.pointerType === 'pen') {
        abortActiveStroke();
      } else {
        return;
      }
    }

    setActivePageIndex(pageIndex);
    setActiveCommentId(null);
    const page = pages[pageIndex];
    if (!page) return;

    // Separate PDF/Image annotation safety lock: allow reading/scrolling without accidental marks
    const isMediaPage = Boolean(page.pdfPageNumber || page.images.length > 0);
    if (isMediaPage && !pdfAnnotationEnabled) {
      return;
    }

    const pt = getLogicalPoint(pageIndex, e);
    const pageW = page.width || PAGE_WIDTH;
    const pageH = page.height || PAGE_HEIGHT;

    if (tool === 'comment') {
      const newComment: CanvasComment = {
        id: crypto.randomUUID(),
        x: Math.min(Math.max(24, pt.x), pageW - 24),
        y: Math.min(Math.max(24, pt.y), pageH - 24),
        text: '',
        color: '#f59e0b',
        resolved: false,
        createdAt: new Date().toISOString(),
      };
      pushHistoryAndMutatePage(pageIndex, (p) => ({
        ...p,
        comments: [...(p.comments ?? []), newComment],
      }));
      setActiveCommentId(newComment.id);
      return;
    }

    if (tool === 'text') {
      const existing = page.textBoxes.find(
        (tb) =>
          pt.x >= tb.x - 10 &&
          pt.x <= tb.x + (tb.width || 300) &&
          pt.y >= tb.y - 10 &&
          pt.y <= tb.y + 80,
      );
      if (existing) {
        setEditingTextBox({
          pageIndex,
          id: existing.id,
          x: existing.x,
          y: existing.y,
          text: existing.text,
          isNew: false,
        });
      } else {
        setEditingTextBox({
          pageIndex,
          id: crypto.randomUUID(),
          x: Math.min(pt.x, pageW - 280),
          y: Math.min(pt.y, pageH - 120),
          text: '',
          isNew: true,
        });
      }
      return;
    }

    e.currentTarget.setPointerCapture(e.pointerId);
    isDrawingRef.current = true;
    drawingPageIndexRef.current = pageIndex;
    activeDrawingPointerIdRef.current = e.pointerId;
    activeStrokeStartRef.current = { ts: performance.now(), maxDim };

    if (tool === 'lasso') {
      // Check if starting inside existing selection bounding box to drag-move
      if (
        selectedPageIndex === pageIndex &&
        (selectedStrokeIds.length > 0 || selectedTextBoxIds.length > 0)
      ) {
        const selSet = new Set(selectedStrokeIds);
        const selBoxSet = new Set(selectedTextBoxIds);
        const bounds = getStrokesBounds(
          page.strokes.filter((s) => selSet.has(s.id)),
          page.textBoxes.filter((tb) => selBoxSet.has(tb.id)),
        );
        if (
          bounds &&
          pt.x >= bounds.minX &&
          pt.x <= bounds.maxX &&
          pt.y >= bounds.minY &&
          pt.y <= bounds.maxY
        ) {
          lassoDragRef.current = {
            pageIndex,
            lastPt: pt,
            originalPage: page,
            moved: false,
          };
          return;
        }
      }

      setSelectedStrokeIds([]);
      setSelectedTextBoxIds([]);
      setSelectedPageIndex(null);
      setIsLassoRecolorOpen(false);
      lassoPolygonRef.current = { pageIndex, points: [pt] };
      setRenderTick((t) => t + 1);
      return;
    }

    if (tool === 'laser') {
      lastLaserPtRef.current = pt;
      return;
    }

    if (tool === 'eraser') {
      eraseAtPoint(pageIndex, pt);
      return;
    }

    activeStrokeRef.current = {
      pageIndex,
      stroke: {
        id: crypto.randomUUID(),
        tool: tool === 'highlighter' ? 'highlighter' : 'pen',
        color: tool === 'highlighter' ? highlightColor : inkColor,
        size: tool === 'highlighter' ? highlighterSize : penSize,
        opacity: tool === 'highlighter' ? 0.35 : 1,
        points: [pt],
      },
    };
    setRenderTick((t) => t + 1);
  };

  const handlePointerMove = (
    pageIndex: number,
    e: React.PointerEvent<HTMLCanvasElement>,
  ) => {
    const { maxDim, area, hasDynamicSize } = getTouchPointerMetrics(e);

    if (e.pointerType === 'touch' && activeTouchesRef.current.has(e.pointerId)) {
      const prevTouch = activeTouchesRef.current.get(e.pointerId)!;
      activeTouchesRef.current.set(e.pointerId, {
        ...prevTouch,
        maxDim,
        area,
      });
    }

    if (tool === 'pan' && panDragRef.current && panDragRef.current.pointerId === e.pointerId) {
      const vp = scrollViewportRef.current;
      if (vp) {
        vp.scrollLeft = panDragRef.current.startScrollLeft - (e.clientX - panDragRef.current.startClientX);
        vp.scrollTop = panDragRef.current.startScrollTop - (e.clientY - panDragRef.current.startClientY);
      }
      return;
    }

    if (!isDrawingRef.current || drawingPageIndexRef.current !== pageIndex) return;
    if (pinchStateRef.current?.active) return;
    if (
      activeDrawingPointerIdRef.current !== null &&
      e.pointerId !== activeDrawingPointerIdRef.current
    ) {
      return;
    }

    if (
      inputModeRef.current === 'universal' &&
      e.pointerType === 'touch' &&
      hasDynamicSize &&
      activeStrokeStartRef.current
    ) {
      const elapsed = performance.now() - activeStrokeStartRef.current.ts;
      const startDim = activeStrokeStartRef.current.maxDim;
      if (
        elapsed <= 120 &&
        (maxDim >= 28 ||
          area >= 520 ||
          (startDim > 4 && maxDim >= startDim * 1.9))
      ) {
        abortActiveStroke();
        return;
      }
    }

    const pt = getLogicalPoint(pageIndex, e);

    if (tool === 'lasso') {
      if (lassoDragRef.current && lassoDragRef.current.pageIndex === pageIndex) {
        const dx = pt.x - lassoDragRef.current.lastPt.x;
        const dy = pt.y - lassoDragRef.current.lastPt.y;
        lassoDragRef.current.lastPt = pt;
        lassoDragRef.current.moved = true;
        const selSet = new Set(selectedStrokeIds);
        const selBoxSet = new Set(selectedTextBoxIds);
        setPages((prev) => {
          const next = [...prev];
          const p = next[pageIndex];
          if (!p) return prev;
          next[pageIndex] = {
            ...p,
            strokes: p.strokes.map((s) =>
              selSet.has(s.id)
                ? {
                    ...s,
                    points: s.points.map((sp) => ({
                      ...sp,
                      x: sp.x + dx,
                      y: sp.y + dy,
                    })),
                  }
                : s,
            ),
            textBoxes: p.textBoxes.map((tb) =>
              selBoxSet.has(tb.id)
                ? { ...tb, x: tb.x + dx, y: tb.y + dy }
                : tb,
            ),
          };
          return next;
        });
        return;
      }

      if (lassoPolygonRef.current?.pageIndex === pageIndex) {
        lassoPolygonRef.current.points.push(pt);
        setRenderTick((t) => t + 1);
      }
      return;
    }

    if (tool === 'laser') {
      const prev = lastLaserPtRef.current ?? pt;
      laserRef.current.push({
        pageIndex,
        x1: prev.x,
        y1: prev.y,
        x2: pt.x,
        y2: pt.y,
        createdAt: performance.now(),
      });
      lastLaserPtRef.current = pt;
      return;
    }

    if (tool === 'eraser') {
      eraseAtPoint(pageIndex, pt);
      return;
    }

    if (activeStrokeRef.current?.pageIndex === pageIndex) {
      activeStrokeRef.current.stroke.points.push(pt);
      setRenderTick((t) => t + 1);
    }
  };

  const handlePointerUp = (pageIndex: number, pointerId: number) => {
    activeTouchesRef.current.delete(pointerId);
    if (panDragRef.current && panDragRef.current.pointerId === pointerId) {
      panDragRef.current = null;
      return;
    }
    if (
      activeDrawingPointerIdRef.current !== null &&
      pointerId !== activeDrawingPointerIdRef.current
    ) {
      return;
    }
    if (!isDrawingRef.current || drawingPageIndexRef.current !== pageIndex) return;
    isDrawingRef.current = false;
    activeDrawingPointerIdRef.current = null;
    activeStrokeStartRef.current = null;
    lastLaserPtRef.current = null;

    if (tool === 'lasso') {
      if (lassoDragRef.current) {
        const drag = lassoDragRef.current;
        lassoDragRef.current = null;
        if (drag.moved) {
          setUndoMap((u) => ({
            ...u,
            [drag.originalPage.id]: [
              ...(u[drag.originalPage.id] ?? []).slice(-24),
              drag.originalPage,
            ],
          }));
          setRedoMap((r) => ({ ...r, [drag.originalPage.id]: [] }));
        }
        return;
      }

      const poly = lassoPolygonRef.current;
      lassoPolygonRef.current = null;
      if (poly && poly.pageIndex === pageIndex && poly.points.length > 2) {
        const page = pages[pageIndex];
        if (page) {
          const hits = page.strokes
            .filter((s) =>
              s.points.some((sp) => pointInPolygon(sp, poly.points)),
            )
            .map((s) => s.id);
          const boxHits = page.textBoxes
            .filter((tb) => {
              const w = tb.width || 220;
              const h = Math.max(24, (tb.fontSize || 16) * 1.4);
              return pointInPolygon({ x: tb.x + w / 2, y: tb.y + h / 2 }, poly.points);
            })
            .map((tb) => tb.id);
          if (hits.length > 0 || boxHits.length > 0) {
            setSelectedStrokeIds(hits);
            setSelectedTextBoxIds(boxHits);
            setSelectedPageIndex(pageIndex);
            setIsLassoRecolorOpen(false);
          }
        }
      }
      setRenderTick((t) => t + 1);
      return;
    }

    if (activeStrokeRef.current?.pageIndex === pageIndex) {
      const raw = activeStrokeRef.current.stroke;
      activeStrokeRef.current = null;
      const baseStroke =
        raw.tool === 'highlighter'
          ? straightenHighlighterStroke(raw)
          : autoBeautify
            ? beautifyHandwritingStroke(raw)
            : raw;
      const shapeAdjusted =
        shapeSnap || baseStroke.tool === 'highlighter'
          ? trySnapShape(baseStroke)
          : baseStroke;
      const finished =
        shapeAdjusted.tool === 'highlighter'
          ? snapHighlighterToLineBoxes(shapeAdjusted, pages[pageIndex]?.lineBoxes)
          : shapeAdjusted;
      pushHistoryAndMutatePage(pageIndex, (page) => ({
        ...page,
        strokes: [...page.strokes, finished],
      }));

      // Auto-expand vertical Y-axis when drawing near the bottom edge in Infinite Canvas mode
      if (isInfiniteCanvas) {
        const curPage = pages[pageIndex];
        const curH = curPage?.height || PAGE_HEIGHT;
        const maxStrokeY = finished.points.reduce((m, pt) => Math.max(m, pt.y), 0);
        if (curPage && !curPage.pdfPageNumber && maxStrokeY >= curH - 180) {
          extendPageHeight(pageIndex, 600);
        }
      }
    }
  };

  const commitTextBox = () => {
    if (!editingTextBox) return;
    const { pageIndex } = editingTextBox;
    const trimmed = editingTextBox.text.trim();
    if (!trimmed) {
      if (!editingTextBox.isNew) {
        pushHistoryAndMutatePage(pageIndex, (page) => ({
          ...page,
          textBoxes: page.textBoxes.filter((tb) => tb.id !== editingTextBox.id),
        }));
      }
      setEditingTextBox(null);
      return;
    }

    pushHistoryAndMutatePage(pageIndex, (page) => {
      const exists = page.textBoxes.some((tb) => tb.id === editingTextBox.id);
      if (exists) {
        return {
          ...page,
          textBoxes: page.textBoxes.map((tb) =>
            tb.id === editingTextBox.id ? { ...tb, text: trimmed } : tb,
          ),
        };
      }
      return {
        ...page,
        textBoxes: [
          ...page.textBoxes,
          {
            id: editingTextBox.id,
            x: editingTextBox.x,
            y: editingTextBox.y,
            width: 360,
            text: trimmed,
            fontSize: 16,
            color: inkColor,
            isBold: false,
          },
        ],
      };
    });
    setEditingTextBox(null);
  };

  const handleUploadImage = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    const targetPageIdx = activePageIndex;
    const targetPage = pages[targetPageIdx] ?? currentPage;
    const pW = targetPage?.width || PAGE_WIDTH;
    const pH = targetPage?.height || PAGE_HEIGHT;

    try {
      const compressed = await compressImageFile(file);
      const img = await new Promise<HTMLImageElement>((resolve, reject) => {
        const el = new Image();
        el.onload = () => resolve(el);
        el.onerror = () => reject(new Error('Failed to load compressed image'));
        el.src = compressed.dataUrl;
      });

      const maxW = pW * 0.72;
      const maxH = pH * 0.55;
      const ratio = Math.min(maxW / img.width, maxH / img.height, 1);
      const w = Math.round(img.width * ratio);
      const h = Math.round(img.height * ratio);
      const item: CanvasImage = {
        id: crypto.randomUUID(),
        x: Math.round((pW - w) / 2),
        y: 160,
        width: w,
        height: h,
        dataUrl: compressed.dataUrl,
        name: file.name,
      };
      imageCacheRef.current.set(item.id, img);
      pushHistoryAndMutatePage(targetPageIdx, (page) => ({
        ...page,
        images: [...page.images, item],
      }));

      if (compressed.finalBytes < compressed.originalBytes) {
        toast.success(
          `Image added (${formatBytes(compressed.originalBytes)} → ${formatBytes(compressed.finalBytes)})`,
        );
      } else {
        toast.success('Slide/image added to page');
      }
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to process image');
    }
  };

  const handleImportPdfInsideStudio = async (
    e: React.ChangeEvent<HTMLInputElement>,
  ) => {
    const file = e.target.files?.[0];
    e.target.value = '';
    if (!file) return;
    setIsImportingPdf(true);
    try {
      const [uploaded, rasterized] = await Promise.all([
        uploadStudyFile(file, {
          folderId: defaultFolderId ?? note?.folderId ?? null,
          noteId,
        }),
        rasterizePdfToStudyPages(file),
      ]);

      if (rasterized.pages.length === 0) {
        toast.error('No pages found in PDF');
        return;
      }

      const isSinglePristineBlank =
        pages.length === 1 &&
        pages[0].strokes.length === 0 &&
        pages[0].images.length === 0 &&
        pages[0].textBoxes.length === 0 &&
        (pages[0].comments?.length ?? 0) === 0;

      if (isSinglePristineBlank) {
        setPages(rasterized.pages);
        setActivePageIndex(0);
        if (title === 'Untitled Study Notebook') {
          setTitle(file.name.replace(/\.pdf$/i, ''));
        }
      } else {
        const startIdx = pages.length;
        setPages((prev) => [...prev, ...rasterized.pages]);
        requestAnimationFrame(() => scrollToPage(startIdx));
      }

      setSourcePdfName(file.name);
      if (uploaded?.url) setSourcePdfUrl(uploaded.url);
      setSourcePdfPageCount(rasterized.totalPages);
      setIsOutlineOpen(true);

      toast.success(
        rasterized.totalPages > rasterized.pages.length
          ? `Imported first ${rasterized.pages.length} of ${rasterized.totalPages} PDF pages`
          : `Imported ${rasterized.pages.length} PDF page(s)`,
      );
    } catch {
      toast.error('Failed to parse PDF file');
    } finally {
      setIsImportingPdf(false);
    }
  };

  const buildCanvasPayload = (): StudyCanvasData => ({
    version: 1,
    activePageIndex,
    darkPaper,
    darkBackdrop,
    sourcePdfName,
    sourcePdfUrl,
    sourcePdfPageCount,
    pages,
  });

  const persistNotebook = async (): Promise<NoteItem | null> => {
    setIsSaving(true);
    try {
      await flushLocalDraft(true);
      const rawCanvasData = buildCanvasPayload();
      const { payload: cloudCanvasData, slimmed } =
        await dehydrateCanvasForCloud(rawCanvasData, {
          uploadImage: async (dataUrl, id) => {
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
              const res = await uploadStudyFile(imgFile, {
                folderId: defaultFolderId ?? note?.folderId ?? null,
                noteId,
              });
              return res?.url || null;
            } catch {
              return null;
            }
          },
        });
      const firstPattern = pages[0]?.paperPattern || 'cornell';
      const cleanTitle = title.trim() || 'Untitled Study Notebook';
      const cleanSubject = studySubject.trim() || null;

      if (!noteId) {
        const created = await onCreateNote({
          title: cleanTitle,
          content: markedSnippet
            ? `Highlight: ${markedSnippet}`
            : sourcePdfName
              ? `PDF Study Notebook: ${sourcePdfName}`
              : 'Study Canvas Notebook',
          noteType: 'study_canvas',
          folderId: defaultFolderId ?? null,
          canvasData: cloudCanvasData,
          paperPattern: firstPattern,
          paperColor: '#FFFFFF',
          studySubject: cleanSubject,
          markedSnippet: markedSnippet.trim() || null,
          isImportant,
          color: 'indigo',
        });
        setNoteId(created.id);
        await clearStudyDraft(ownerId, null);
        await saveStudyDraft(ownerId, created.id, {
          ...latestDraftRef.current,
          noteId: created.id,
          savedAt: Date.now(),
          pendingCloudSync: false,
        });
        setCacheStatus(slimmed ? 'cached' : 'synced');
        if (slimmed) {
          toast.success('Synced to cloud (high-res pages kept in local device cache)');
        }
        return created;
      }

      const updated = await onUpdateNote(noteId, {
        title: cleanTitle,
        canvasData: cloudCanvasData,
        paperPattern: firstPattern,
        studySubject: cleanSubject,
        markedSnippet: markedSnippet.trim() || null,
        isImportant,
        touchLastOpened: true,
      });
      await flushLocalDraft(false);
      setCacheStatus(slimmed ? 'cached' : 'synced');
      if (slimmed) {
        toast.success('Synced to cloud (high-res pages kept in local device cache)');
      }
      return updated;
    } finally {
      setIsSaving(false);
    }
  };

  persistNotebookRef.current = persistNotebook;

  const handleSaveAndClose = async () => {
    try {
      await persistNotebook();
    } catch {
      await flushLocalDraft(true);
      setCacheStatus('offline-saved');
      toast.success('Saved safely to device cache (will sync when online/logged in)');
    }
    if (document.fullscreenElement) {
      await document.exitFullscreen?.().catch(() => {});
    }
    setIsFullscreen(false);
    onClose();
  };

  const handleRunSummarize = async () => {
    if (isSummarizing) return;
    setIsSummarizing(true);
    try {
      const saved = await persistNotebook();
      if (!saved) return;
      const res = await onSummarizeNote(saved.id, markedSnippet.trim() || undefined);
      setAiSummary(res.summary);
      setIsSummaryOpen(true);
      toast.success(
        res.generatedBy === 'ai'
          ? 'AI study summary generated'
          : 'Extractive study summary generated',
      );
    } catch {
      toast.error('Could not summarize study notebook');
    } finally {
      setIsSummarizing(false);
    }
  };

  const handleGenerateFlashcards = async () => {
    if (!aiSummary || isGeneratingCards) return;
    setIsGeneratingCards(true);
    try {
      const lines = aiSummary
        .split(/\r?\n/)
        .map((l) => l.replace(/^[-•*]\s*/, '').trim())
        .filter((l) => l.length > 8);

      const deckName = studySubject.trim() || title.trim() || 'Study Deck';
      const candidates = lines.slice(0, 4);
      if (candidates.length === 0) {
        await onCreateFlashcard({
          front: `Key takeaway from ${title.trim() || 'Study Sheet'}`,
          back: aiSummary,
          deckName,
          noteId,
        });
      } else {
        for (let i = 0; i < candidates.length; i++) {
          const line = candidates[i];
          const colonIdx = line.indexOf(':');
          const front =
            colonIdx > 4 && colonIdx < 60
              ? `${line.slice(0, colonIdx)} (${title.trim() || deckName})`
              : `Recall Cue #${i + 1} — ${title.trim() || deckName}`;
          const back =
            colonIdx > 4 && colonIdx < 60 ? line.slice(colonIdx + 1).trim() : line;
          await onCreateFlashcard({
            front,
            back: back || line,
            deckName,
            noteId,
          });
        }
      }
      toast.success(`Flashcards added to "${deckName}" deck`);
    } catch {
      toast.error('Failed to generate flashcards');
    } finally {
      setIsGeneratingCards(false);
    }
  };

  const handleDownloadPng = () => {
    if (!currentPage) return;
    const offscreen = document.createElement('canvas');
    offscreen.width = currentPage.width || PAGE_WIDTH;
    offscreen.height = currentPage.height || PAGE_HEIGHT;
    const ctx = offscreen.getContext('2d');
    if (!ctx) return;

    drawPaperBackground(ctx, currentPage, darkPaper);
    for (const img of currentPage.images) {
      const cached = imageCacheRef.current.get(img.id);
      if (cached) {
        if (darkPaper && currentPage.pdfPageNumber) {
          ctx.save();
          ctx.filter = 'invert(1) hue-rotate(180deg)';
          ctx.drawImage(cached, img.x, img.y, img.width, img.height);
          ctx.restore();
        } else {
          ctx.drawImage(cached, img.x, img.y, img.width, img.height);
        }
      }
    }
    for (const stroke of currentPage.strokes) {
      drawStroke(ctx, stroke, darkPaper);
    }
    for (const box of currentPage.textBoxes) {
      drawTextBox(ctx, box, darkPaper);
    }

    const link = document.createElement('a');
    const safeName = (title || 'study-notebook')
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-|-$/g, '');
    link.download = `${safeName || 'study-notebook'}-page-${activePageIndex + 1}.png`;
    link.href = offscreen.toDataURL('image/png');
    link.click();
    toast.success('Exported page as PNG');
  };

  // Load/persist per-note quick sticky notes in localStorage (Task 01)
  const stickyStorageKey = `ls_study_sticky_notes_${noteId || 'draft'}`;
  useEffect(() => {
    try {
      const raw = localStorage.getItem(stickyStorageKey);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (Array.isArray(parsed)) {
          setStickyNotes(parsed);
          return;
        }
      }
    } catch {
      // ignore storage errors
    }
    setStickyNotes([]);
  }, [stickyStorageKey]);

  const persistStickyNotes = useCallback(
    (next: StickyQuickNote[]) => {
      setStickyNotes(next);
      try {
        localStorage.setItem(stickyStorageKey, JSON.stringify(next));
      } catch {
        // ignore storage errors
      }
    },
    [stickyStorageKey],
  );

  const handleAddStickyNote = () => {
    const trimmed = stickyDraft.trim();
    if (!trimmed) return;
    const item: StickyQuickNote = {
      id: crypto.randomUUID(),
      text: trimmed,
      pinned: false,
      createdAt: new Date().toISOString(),
    };
    persistStickyNotes([item, ...stickyNotes]);
    setStickyDraft('');
  };

  const handleTogglePinSticky = (id: string) => {
    persistStickyNotes(
      stickyNotes.map((n) => (n.id === id ? { ...n, pinned: !n.pinned } : n)),
    );
  };

  const handleDeleteSticky = (id: string) => {
    persistStickyNotes(stickyNotes.filter((n) => n.id !== id));
  };

  // Fetch attachments for active note from GET /api/mind/files?noteId=<noteId> (Task 01)
  useEffect(() => {
    if (!isStickyPanelOpen || !noteId) {
      if (!noteId) setAttachments([]);
      return;
    }
    let cancelled = false;
    setIsLoadingAttachments(true);
    setAttachmentsError(null);
    api
      .get<
        | MindFileAttachment[]
        | { files?: MindFileAttachment[]; data?: { files?: MindFileAttachment[] } | MindFileAttachment[] }
      >(`/api/mind/files?noteId=${encodeURIComponent(noteId)}`)
      .then((res) => {
        if (cancelled) return;
        let list: MindFileAttachment[] = [];
        if (Array.isArray(res)) {
          list = res;
        } else if (Array.isArray(res?.files)) {
          list = res.files;
        } else if (Array.isArray(res?.data)) {
          list = res.data;
        } else if (res?.data && !Array.isArray(res.data) && Array.isArray(res.data.files)) {
          list = res.data.files;
        }
        setAttachments(list);
      })
      .catch(() => {
        if (cancelled) return;
        setAttachmentsError('Offline or unavailable — attachments could not be loaded.');
      })
      .finally(() => {
        if (!cancelled) setIsLoadingAttachments(false);
      });
    return () => {
      cancelled = true;
    };
  }, [isStickyPanelOpen, noteId]);

  // Close Share popover on outside click or Escape (Task 22)
  useEffect(() => {
    if (!isShareOpen) return;
    const onMouseDown = (e: MouseEvent) => {
      if (sharePopoverRef.current && !sharePopoverRef.current.contains(e.target as Node)) {
        setIsShareOpen(false);
      }
    };
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setIsShareOpen(false);
    };
    window.addEventListener('mousedown', onMouseDown);
    window.addEventListener('keydown', onKeyDown);
    return () => {
      window.removeEventListener('mousedown', onMouseDown);
      window.removeEventListener('keydown', onKeyDown);
    };
  }, [isShareOpen]);

  const handleCopyShareLink = async () => {
    if (!noteId) {
      toast.info('Save this notebook first to generate a share link.');
      return;
    }
    setIsSharingAction('link');
    try {
      const res = await createShareLink(noteId);
      setLastShareUrl(res.shareUrl);
      if (navigator.clipboard?.writeText) {
        await navigator.clipboard.writeText(res.shareUrl);
      }
      toast.success('Expiring share link copied to clipboard');
      setIsShareOpen(false);
    } catch {
      toast.error('Could not create share link. Check your connection.');
    } finally {
      setIsSharingAction(null);
    }
  };

  const handleNativeShare = async () => {
    if (!noteId) {
      toast.info('Save this notebook first to share it.');
      return;
    }
    setIsSharingAction('native');
    try {
      let url = lastShareUrl;
      if (!url) {
        const res = await createShareLink(noteId);
        url = res.shareUrl;
        setLastShareUrl(url);
      }
      const outcome = await shareNoteWithSystemSheet({
        title: title || 'LifeSolver Study Note',
        text: studySubject ? `${title || 'Study Note'} — ${studySubject}` : title || 'Study Note',
        url,
      });
      if (outcome === 'shared') {
        toast.success('Shared note');
        setIsShareOpen(false);
      } else if (outcome === 'copied') {
        toast.success('Share link copied to clipboard');
        setIsShareOpen(false);
      }
    } catch {
      toast.error('Could not open share sheet.');
    } finally {
      setIsSharingAction(null);
    }
  };

  const handleExportAnnotatedPdf = async () => {
    if (!pages.length) return;
    setIsSharingAction('pdf');
    try {
      const rendered = pages.map((pg, idx) => {
        const w = pg.width || PAGE_WIDTH;
        const h = pg.height || PAGE_HEIGHT;
        const offscreen = document.createElement('canvas');
        offscreen.width = w;
        offscreen.height = h;
        const ctx = offscreen.getContext('2d');
        if (ctx) {
          drawPaperBackground(ctx, pg, darkPaper);
          for (const img of pg.images) {
            const cached = imageCacheRef.current.get(img.id);
            if (cached) {
              if (darkPaper && pg.pdfPageNumber) {
                ctx.save();
                ctx.filter = 'invert(1) hue-rotate(180deg)';
                ctx.drawImage(cached, img.x, img.y, img.width, img.height);
                ctx.restore();
              } else {
                ctx.drawImage(cached, img.x, img.y, img.width, img.height);
              }
            }
          }
          for (const stroke of pg.strokes) {
            drawStroke(ctx, stroke, darkPaper);
          }
          for (const box of pg.textBoxes) {
            drawTextBox(ctx, box, darkPaper);
          }
        }
        return {
          title: pg.outlineTitle || `Page ${idx + 1}`,
          dataUrl: offscreen.toDataURL('image/jpeg', 0.9),
          width: w,
          height: h,
        };
      });
      const safeName = (title || 'LifeSolver-Study-Note')
        .replace(/[^a-zA-Z0-9-_ ]+/g, '')
        .trim()
        .replace(/\s+/g, '-');
      await exportPagesToPdf(rendered, `${safeName || 'LifeSolver-Study-Note'}.pdf`);
      toast.success(`Exported ${rendered.length}-page annotated PDF`);
      setIsShareOpen(false);
    } catch {
      toast.error('Failed to export PDF.');
    } finally {
      setIsSharingAction(null);
    }
  };

  const handleAddPage = () => {
    const nextIdx = pages.length;
    const nextPage = createBlankPage(
      currentPage?.paperPattern || 'cornell',
      currentPage?.paperColor || '#FFFFFF',
      `Page ${nextIdx + 1}`,
    );
    setPages((prev) => [...prev, nextPage]);
    requestAnimationFrame(() => scrollToPage(nextIdx));
  };

  const handleDuplicatePage = (idx: number) => {
    const src = pages[idx];
    if (!src) return;
    const copy: StudyPageData = {
      ...src,
      id: crypto.randomUUID(),
      outlineTitle: `${src.outlineTitle || `Page ${idx + 1}`} (Copy)`,
      strokes: src.strokes.map((s) => ({ ...s, id: crypto.randomUUID() })),
      images: src.images.map((im) => ({ ...im, id: crypto.randomUUID() })),
      textBoxes: src.textBoxes.map((tb) => ({ ...tb, id: crypto.randomUUID() })),
      comments: (src.comments ?? []).map((c) => ({ ...c, id: crypto.randomUUID() })),
    };
    setPages((prev) => {
      const next = [...prev];
      next.splice(idx + 1, 0, copy);
      return next;
    });
    requestAnimationFrame(() => scrollToPage(idx + 1));
  };

  const handleDeletePage = (idx: number) => {
    if (pages.length <= 1) return;
    setPages((prev) => prev.filter((_, i) => i !== idx));
    setActivePageIndex((i) => Math.max(0, Math.min(i, pages.length - 2)));
  };

  const handleDragEndPages = useCallback(
    (event: DragEndEvent) => {
      const { active, over } = event;
      if (!over || active.id === over.id) return;
      const oldIndex = pages.findIndex((p) => p.id === active.id);
      const newIndex = pages.findIndex((p) => p.id === over.id);
      if (oldIndex === -1 || newIndex === -1) return;

      const activeId = pages[activePageIndex]?.id;
      const selectedId =
        selectedPageIndex !== null ? pages[selectedPageIndex]?.id : null;
      const reordered = arrayMove(pages, oldIndex, newIndex);
      setPages(reordered);

      if (activeId) {
        const nextActive = reordered.findIndex((p) => p.id === activeId);
        if (nextActive !== -1) setActivePageIndex(nextActive);
      }
      if (selectedId) {
        const nextSel = reordered.findIndex((p) => p.id === selectedId);
        setSelectedPageIndex(nextSel !== -1 ? nextSel : null);
      }
    },
    [pages, activePageIndex, selectedPageIndex],
  );

  const handleFitZoom = () => {
    const viewport = scrollViewportRef.current;
    if (!viewport) {
      setZoomScale(1);
      return;
    }
    const availableW = Math.max(320, viewport.clientWidth - 64);
    const fit = Math.min(
      2.0,
      Math.max(0.45, Number((availableW / computedBaseWidth).toFixed(2))),
    );
    setZoomScale(fit);
  };

  if (!isOpen || !currentPage) return null;

  const canUndo = (undoMap[currentPage.id]?.length ?? 0) > 0;
  const canRedo = (redoMap[currentPage.id]?.length ?? 0) > 0;
  const bookmarkedCount = pages.filter((p) => p.isBookmarked).length;
  const outlinePages = pages
    .map((p, idx) => ({ page: p, idx }))
    .filter(({ page }) => (!bookmarkedOnlyFilter ? true : Boolean(page.isBookmarked)));

  const showChrome = !isFullscreen && isChromeVisible;
  const showOutlineDrawer =
    isOutlineOpen && !isFullscreen && (isChromeVisible || isOutlinePinned);
  const showSummaryDrawer = isSummaryOpen && showChrome;

  // Surface tokens driven cleanly by independent darkBackdrop
  const barSurface = darkBackdrop
    ? 'border-white/10 bg-[#0d111b]/95 text-slate-100'
    : 'border-slate-300/80 bg-white/95 text-slate-900';
  const controlBtn = darkBackdrop
    ? 'border-white/12 bg-white/6 text-slate-200 hover:bg-white/12 hover:text-white'
    : 'border-slate-300 bg-slate-100 text-slate-700 hover:bg-slate-200 hover:text-slate-950';

  return (
    <div
      ref={studioRootRef}
      onPointerMove={handleRootPointerMove}
      onPointerUp={() => {
        if (!isFullscreen && isChromeVisible && !isHoveringChromeRef.current) {
          scheduleHideChrome();
        }
      }}
      className={cx(
        'fixed inset-0 z-50 flex flex-col overflow-hidden transition-colors duration-200',
        darkBackdrop ? 'bg-[#090B10] text-slate-100' : 'bg-[#E6EBF3] text-slate-900',
      )}
    >
      {/* Hidden PDF Import Input */}
      <input
        ref={pdfInputRef}
        type="file"
        accept="application/pdf,.pdf"
        onChange={handleImportPdfInsideStudio}
        className="hidden"
      />

      {/* Edge Reveal Hot-Zones when auto-hidden */}
      {!showChrome && !isFullscreen && (
        <>
          <div
            aria-hidden="true"
            onMouseEnter={revealChrome}
            onPointerDown={revealChrome}
            className="absolute top-0 inset-x-0 z-50 h-5"
          />
          {isOutlineOpen && !showOutlineDrawer && (
            <div
              aria-hidden="true"
              onMouseEnter={revealChrome}
              onPointerDown={revealChrome}
              className="absolute inset-y-0 left-0 z-30 w-4"
            />
          )}
          {isSummaryOpen && (
            <div
              aria-hidden="true"
              onMouseEnter={revealChrome}
              onPointerDown={revealChrome}
              className="absolute inset-y-0 right-0 z-30 w-4"
            />
          )}
          <div
            aria-hidden="true"
            onMouseEnter={revealChrome}
            onPointerDown={revealChrome}
            className="absolute bottom-0 right-0 z-30 h-12 w-24"
          />
        </>
      )}

      {/* Floating Exit Fullscreen Control */}
      {isFullscreen && (
        <button
          type="button"
          onClick={() => void exitFullscreen()}
          title="Exit Fullscreen (Esc or F)"
          className={cx(
            'fixed top-3 right-3 z-50 inline-flex h-8 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-semibold shadow-2xl backdrop-blur-xl opacity-70 hover:opacity-100 transition-opacity',
            barSurface,
          )}
        >
          <Minimize2 className="size-3.5" />
          <span>Exit Fullscreen</span>
        </button>
      )}

      {/* ── Top Studio Bar & Optional Snippet Bar (Auto-Hiding Overlay) ── */}
      <div
        ref={headerWrapperRef}
        onMouseEnter={handleChromeEnter}
        onMouseLeave={handleChromeLeave}
        onFocusCapture={clearHideTimer}
        onBlurCapture={() => scheduleHideChrome()}
        className={cx(
          'absolute top-0 inset-x-0 z-40 transition-all duration-300 ease-out',
          showChrome
            ? 'translate-y-0 opacity-100'
            : '-translate-y-full opacity-0 pointer-events-none',
        )}
      >
        <header
          className={cx(
            'flex flex-wrap items-center justify-between gap-2 border-b px-3 py-2.5 backdrop-blur-xl sm:px-4',
            barSurface,
          )}
        >
        <div className="flex min-w-0 flex-1 items-center gap-2 sm:gap-2.5">
          <button
            type="button"
            onClick={handleSaveAndClose}
            title="Save & Return"
            className={cx(
              'flex size-8 shrink-0 items-center justify-center rounded-xl border transition-colors',
              controlBtn,
            )}
          >
            <ChevronLeft className="size-4" />
          </button>

          {/* Outline Drawer Toggle */}
          <button
            type="button"
            onClick={() => setIsOutlineOpen((o) => !o)}
            title="Page Outline & Bookmarks"
            className={cx(
              'inline-flex h-8 shrink-0 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-semibold transition-colors',
              isOutlineOpen
                ? 'border-[#1d63ff] bg-[#1d63ff] text-white shadow-sm shadow-blue-600/25'
                : controlBtn,
            )}
          >
            <ListTree className="size-3.5" />
            <span className="hidden sm:inline">Outline</span>
            <span
              className={cx(
                'rounded px-1 text-[10px] tabular-nums',
                isOutlineOpen ? 'bg-white/20 text-white' : 'opacity-70',
              )}
            >
              {pages.length}
            </span>
          </button>

          <input
            type="text"
            value={title}
            onChange={(e) => setTitle(e.target.value)}
            placeholder="Notebook title..."
            className={cx(
              'min-w-0 max-w-xs flex-1 rounded-lg bg-transparent px-1.5 py-1 text-sm sm:text-base font-semibold outline-none',
              darkBackdrop
                ? 'text-white focus:bg-white/5 placeholder:text-slate-500'
                : 'text-slate-900 focus:bg-slate-100 placeholder:text-slate-400',
            )}
          />

          <div className="hidden xl:flex items-center gap-1.5">
            <input
              list="mind-study-subjects"
              type="text"
              value={studySubject}
              onChange={(e) => setStudySubject(e.target.value)}
              placeholder="Subject (e.g. CS 402)"
              className={cx(
                'w-32 rounded-xl border px-2.5 py-1 text-xs outline-none focus:border-blue-500',
                controlBtn,
              )}
            />
            <datalist id="mind-study-subjects">
              {STUDY_SUBJECT_PRESETS.map((s) => (
                <option key={s} value={s} />
              ))}
            </datalist>
          </div>
        </div>

        {/* Center/Right Controls */}
        <div className="flex flex-wrap items-center gap-1.5">
          {/* Paper Pattern Picker */}
          <select
            aria-label="Paper pattern"
            value={currentPage.paperPattern}
            onChange={(e) => {
              const nextPattern = e.target.value as PaperPattern;
              pushHistoryAndMutatePage(activePageIndex, (page) => ({
                ...page,
                paperPattern: nextPattern,
              }));
            }}
            className={cx(
              'h-8 rounded-xl border px-2 text-xs font-medium outline-none focus:border-blue-500',
              darkBackdrop
                ? 'border-white/12 bg-[#161b29] text-slate-100'
                : 'border-slate-300 bg-white text-slate-900',
            )}
          >
            {(Object.keys(PAPER_PATTERN_LABELS) as PaperPattern[]).map((p) => (
              <option key={p} value={p}>
                {PAPER_PATTERN_LABELS[p]} Paper
              </option>
            ))}
          </select>

          {/* Canvas Background Color Preset Picker */}
          <div className="relative">
            <button
              type="button"
              onClick={() => setIsBgPickerOpen((v) => !v)}
              title="Canvas background color presets"
              className={cx(
                'inline-flex h-8 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-semibold transition-colors',
                darkPaper
                  ? 'border-indigo-400/40 bg-indigo-500/20 text-indigo-300'
                  : 'border-amber-400/40 bg-amber-500/15 text-amber-700 dark:text-amber-300',
              )}
            >
              <span
                className="size-3.5 rounded-full border border-black/20 dark:border-white/30"
                style={{
                  backgroundColor: currentPage?.paperColor || (darkPaper ? '#111318' : '#FFFFFF'),
                }}
              />
              <span className="hidden sm:inline">Paper Color</span>
            </button>

            {isBgPickerOpen && (
              <div
                className={cx(
                  'absolute right-0 top-10 z-50 w-52 rounded-2xl border p-3 shadow-2xl backdrop-blur-2xl td-popover-enter space-y-2.5',
                  barSurface,
                )}
              >
                <div className="flex items-center justify-between text-[11px] font-bold">
                  <span>Canvas Background</span>
                  <button
                    type="button"
                    onClick={() => setIsBgPickerOpen(false)}
                    className="opacity-60 hover:opacity-100"
                  >
                    <X className="size-3.5" />
                  </button>
                </div>
                <div className="grid grid-cols-3 gap-2">
                  {STUDY_BG_PRESETS.map((preset) => {
                    const currentHex = (currentPage?.paperColor || (darkPaper ? '#111318' : '#FFFFFF')).toLowerCase();
                    const active = currentHex === preset.color.toLowerCase();
                    return (
                      <button
                        key={preset.id}
                        type="button"
                        onClick={() => applyCanvasBgPreset(preset)}
                        className={cx(
                          'flex flex-col items-center gap-1 rounded-xl border p-1.5 text-[10px] font-medium transition-all',
                          active
                            ? 'border-blue-500 ring-2 ring-blue-500/35'
                            : 'border-current/15 hover:border-current/40',
                        )}
                      >
                        <span
                          className="size-6 rounded-full border border-black/15"
                          style={{ backgroundColor: preset.color }}
                        />
                        <span className="truncate max-w-full">{preset.label}</span>
                      </button>
                    );
                  })}
                </div>
              </div>
            )}
          </div>

          {/* Infinite / Expandable Canvas Toggle (Full-Width X + Auto-Grow Y) */}
          <button
            type="button"
            onClick={() => {
              setIsInfiniteCanvas((prev) => {
                const next = !prev;
                try {
                  localStorage.setItem(INFINITE_CANVAS_KEY, String(next));
                } catch {
                  // ignore
                }
                toast.success(
                  next
                    ? 'Infinite expandable canvas enabled (full width + auto vertical grow)'
                    : 'Standard page framing enabled',
                );
                return next;
              });
            }}
            title="Toggle Expandable Infinite Canvas (Full-width X & auto-growing Y axis)"
            className={cx(
              'inline-flex h-8 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-semibold transition-colors',
              isInfiniteCanvas
                ? 'border-cyan-400/50 bg-cyan-500/20 text-cyan-700 dark:text-cyan-300'
                : controlBtn,
            )}
          >
            <Maximize2 className="size-3.5" />
            <span className="hidden lg:inline">
              {isInfiniteCanvas ? 'Infinite' : 'Paged'}
            </span>
          </button>

          {/* Independent PDF/Image Annotation Scope Toggle */}
          <button
            type="button"
            onClick={() => {
              setPdfAnnotationEnabled((prev) => {
                const next = !prev;
                toast.success(
                  next
                    ? 'PDF & image annotation unlocked'
                    : 'PDF & image read-only (free canvas still writable)',
                );
                return next;
              });
            }}
            title="Toggle PDF / Image Annotation separately from free canvas writing"
            className={cx(
              'inline-flex h-8 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-semibold transition-colors',
              pdfAnnotationEnabled
                ? 'border-emerald-400/45 bg-emerald-500/15 text-emerald-700 dark:text-emerald-300'
                : 'border-amber-400/50 bg-amber-500/20 text-amber-700 dark:text-amber-300',
            )}
          >
            <Pen className="size-3.5" />
            <span className="hidden lg:inline">
              {pdfAnnotationEnabled ? 'PDF Draw On' : 'PDF Locked'}
            </span>
          </button>

          {/* Independent Control 2: Studio Surround (Dark Surround vs Light Surround) */}
          <button
            type="button"
            onClick={() => setDarkBackdrop((b) => !b)}
            title="Toggle Studio Surround (Dark Surround vs Light Surround)"
            className={cx(
              'inline-flex h-8 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-semibold transition-colors',
              darkBackdrop
                ? 'border-white/15 bg-slate-800/80 text-slate-200 hover:bg-slate-700'
                : 'border-slate-300 bg-slate-200/80 text-slate-800 hover:bg-slate-300',
            )}
          >
            {darkBackdrop ? (
              <Moon className="size-3.5 text-cyan-400" />
            ) : (
              <Sun className="size-3.5 text-amber-600" />
            )}
            <span className="hidden md:inline">
              {darkBackdrop ? 'Dark Surround' : 'Light Surround'}
            </span>
          </button>

          {/* Import PDF */}
          <button
            type="button"
            disabled={isImportingPdf}
            onClick={() => pdfInputRef.current?.click()}
            title="Import PDF into Notebook"
            className={cx(
              'inline-flex h-8 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-semibold transition-colors disabled:opacity-50',
              darkBackdrop
                ? 'border-rose-500/35 bg-rose-500/15 text-rose-300 hover:bg-rose-500/25'
                : 'border-rose-300 bg-rose-50 text-rose-700 hover:bg-rose-100',
            )}
          >
            <FileUp className="size-3.5" />
            <span className="hidden lg:inline">
              {isImportingPdf ? 'Importing...' : 'Import PDF'}
            </span>
          </button>

          {/* Marked Snippet Button */}
          <button
            type="button"
            onClick={() => setIsSnippetOpen((o) => !o)}
            title="Add Highlighted Snippet Mark"
            className={cx(
              'inline-flex h-8 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-medium transition-colors',
              markedSnippet.trim()
                ? 'border-cyan-500/40 bg-cyan-500/15 text-cyan-400'
                : controlBtn,
            )}
          >
            <Quote className="size-3.5" />
            <span className="hidden xl:inline">Snippet</span>
          </button>

          {/* Mark Important Toggle */}
          <button
            type="button"
            onClick={() => setIsImportant((v) => !v)}
            title="Mark Important"
            className={cx(
              'inline-flex h-8 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-medium transition-colors',
              isImportant
                ? 'border-amber-500/40 bg-amber-500/20 text-amber-400'
                : controlBtn,
            )}
          >
            <BookmarkCheck className="size-3.5" />
            <span className="hidden xl:inline">Important</span>
          </button>

          {/* One-Tap AI Summarize */}
          <button
            type="button"
            disabled={isSummarizing}
            onClick={handleRunSummarize}
            className="inline-flex h-8 items-center gap-1.5 rounded-xl bg-indigo-600 px-2.5 text-xs font-semibold text-white shadow-xs hover:bg-indigo-500 disabled:opacity-50"
          >
            <Sparkles className={cx('size-3.5', isSummarizing && 'animate-spin')} />
            <span className="hidden sm:inline">
              {isSummarizing ? 'Summarizing...' : 'AI Summarize'}
            </span>
          </button>

          {/* Focus Timer Reopen Button */}
          {onOpenFocusTimer && (
            <button
              type="button"
              onClick={onOpenFocusTimer}
              title="Open / Restore Focus Timer"
              className={cx(
                'inline-flex h-8 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-medium transition-colors',
                controlBtn,
              )}
            >
              <Timer className="size-3.5 text-violet-400" />
              <span className="hidden xl:inline">Timer</span>
            </button>
          )}

          {/* Fullscreen Mode Toggle */}
          <button
            type="button"
            onClick={toggleFullscreen}
            title="Fullscreen Focus Mode (F)"
            className={cx(
              'inline-flex h-8 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-medium transition-colors',
              controlBtn,
            )}
          >
            <Maximize2 className="size-3.5" />
            <span className="hidden xl:inline">Fullscreen</span>
          </button>

          {/* Floating White Canvas (Rough Work / Math Scratchpad) Toggle */}
          <button
            type="button"
            onClick={() => setIsFloatingCanvasOpen((o) => !o)}
            title="Open Floating White Canvas (Math / Rough Work)"
            className={cx(
              'inline-flex h-8 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-medium transition-colors',
              isFloatingCanvasOpen
                ? 'border-cyan-400/60 bg-cyan-500/20 text-cyan-200'
                : controlBtn,
            )}
          >
            <PenTool className="size-3.5 text-cyan-400" />
            <span className="hidden xl:inline">Canvas</span>
          </button>

          {/* Floating Sticky Notes, Page MCQ/Cards & Attachments Panel Toggle (Task 01) */}
          <button
            type="button"
            onClick={() => setIsStickyPanelOpen((o) => !o)}
            title="Quick Sticky Notes & Attachments"
            className={cx(
              'inline-flex h-8 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-medium transition-colors',
              isStickyPanelOpen
                ? 'border-amber-500/50 bg-amber-500/20 text-amber-300'
                : controlBtn,
            )}
          >
            <StickyNote className="size-3.5 text-amber-400" />
            <span className="hidden xl:inline">Sticky</span>
            {stickyNotes.length > 0 && (
              <span className="rounded px-1 text-[10px] tabular-nums bg-amber-500/20 text-amber-300">
                {stickyNotes.length}
              </span>
            )}
          </button>

          {/* Share Popover Button (Task 22) */}
          <div ref={sharePopoverRef} className="relative">
            <button
              type="button"
              onClick={() => setIsShareOpen((o) => !o)}
              title="Share or Export PDF"
              className={cx(
                'inline-flex h-8 items-center gap-1.5 rounded-xl border px-2.5 text-xs font-medium transition-colors',
                isShareOpen
                  ? 'border-[#1d63ff] bg-[#1d63ff] text-white shadow-sm shadow-blue-600/25'
                  : controlBtn,
              )}
            >
              <Share2 className="size-3.5" />
              <span className="hidden lg:inline">Share</span>
            </button>

            {isShareOpen && (
              <div
                className={cx(
                  'absolute right-0 top-10 z-50 w-60 rounded-2xl border p-1.5 shadow-2xl backdrop-blur-2xl td-popover-enter',
                  barSurface,
                )}
              >
                <button
                  type="button"
                  disabled={isSharingAction !== null}
                  onClick={() => void handleCopyShareLink()}
                  className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-xs font-medium transition-colors hover:bg-blue-500/15 disabled:opacity-50"
                >
                  <Link2 className="size-3.5 shrink-0 text-blue-400" />
                  <span className="flex-1">
                    {isSharingAction === 'link'
                      ? 'Creating link...'
                      : 'Copy Expiring Share Link'}
                  </span>
                </button>
                <button
                  type="button"
                  disabled={isSharingAction !== null}
                  onClick={() => void handleNativeShare()}
                  className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-xs font-medium transition-colors hover:bg-cyan-500/15 disabled:opacity-50"
                >
                  <Share2 className="size-3.5 shrink-0 text-cyan-400" />
                  <span className="flex-1">
                    {isSharingAction === 'native'
                      ? 'Preparing share...'
                      : 'Native Share Sheet'}
                  </span>
                </button>
                <div className="my-1 h-px bg-current opacity-10" />
                <button
                  type="button"
                  disabled={isSharingAction !== null}
                  onClick={() => void handleExportAnnotatedPdf()}
                  className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2 text-left text-xs font-medium transition-colors hover:bg-rose-500/15 disabled:opacity-50"
                >
                  <FileDown className="size-3.5 shrink-0 text-rose-400" />
                  <span className="flex-1">
                    {isSharingAction === 'pdf'
                      ? 'Exporting PDF...'
                      : 'Export Annotated PDF'}
                  </span>
                </button>
              </div>
            )}
          </div>

          {/* PNG Download */}
          <button
            type="button"
            onClick={handleDownloadPng}
            title="Download Active Page as PNG"
            className={cx(
              'flex size-8 items-center justify-center rounded-xl border',
              controlBtn,
            )}
          >
            <Download className="size-3.5" />
          </button>

          {/* Hard Cache Status Indicator */}
          {cacheStatus !== 'idle' && (
            <span
              title="Hard Cache active — auto-saved to this device (survives logout & app close)"
              className={cx(
                'hidden sm:inline-flex h-8 items-center gap-1.5 rounded-xl border px-2 text-[10px] font-semibold',
                controlBtn,
              )}
            >
              <span
                className={cx(
                  'size-1.5 rounded-full',
                  cacheStatus === 'synced'
                    ? 'bg-emerald-500'
                    : cacheStatus === 'offline-saved'
                      ? 'bg-amber-500'
                      : 'bg-cyan-400',
                )}
              />
              <span>
                {cacheStatus === 'synced'
                  ? 'Synced'
                  : cacheStatus === 'offline-saved'
                    ? 'Local'
                    : 'Cached'}
              </span>
            </span>
          )}

          {/* Save & Done */}
          <button
            type="button"
            disabled={isSaving}
            onClick={handleSaveAndClose}
            className="inline-flex h-8 items-center gap-1 rounded-xl bg-[#1d63ff] px-3 text-xs font-semibold text-white shadow-md shadow-blue-600/25 hover:bg-blue-500 disabled:opacity-50"
          >
            <span>{isSaving ? 'Saving...' : 'Save'}</span>
          </button>
        </div>
      </header>

      {/* Optional Marked Snippet Bar */}
      {isSnippetOpen && (
        <div
          className={cx(
            'flex items-center gap-2 border-b px-4 py-2 td-popover-enter',
            darkBackdrop
              ? 'border-white/10 bg-cyan-950/30 text-slate-100'
              : 'border-slate-300 bg-cyan-50 text-slate-900',
          )}
        >
          <Quote className="size-4 shrink-0 text-cyan-500" />
          <input
            type="text"
            value={markedSnippet}
            onChange={(e) => setMarkedSnippet(e.target.value)}
            placeholder="Pin a key formula, theorem, or highlighted snippet..."
            className="min-w-0 flex-1 bg-transparent text-xs outline-none placeholder:opacity-60"
          />
          <button
            type="button"
            onClick={() => setIsSnippetOpen(false)}
            className="rounded-lg p-1 opacity-70 hover:opacity-100"
          >
            <X className="size-3.5" />
          </button>
        </div>
      )}
      </div>

      {/* ── Main Studio Workspace ── */}
      <div className="relative flex min-h-0 flex-1 overflow-hidden">
        {/* Page Outline & Bookmarks Drawer (Auto-Hiding Overlay unless Pinned) */}
        {isOutlineOpen && !isFullscreen && (
          <aside
            onMouseEnter={handleChromeEnter}
            onMouseLeave={handleChromeLeave}
            className={cx(
              'absolute inset-y-0 left-0 z-30 flex w-64 sm:w-72 shrink-0 flex-col border-r backdrop-blur-xl shadow-2xl transition-all duration-300 ease-out',
              showChrome && 'pt-14',
              showOutlineDrawer
                ? 'translate-x-0 opacity-100'
                : '-translate-x-full opacity-0 pointer-events-none',
              barSurface,
            )}
          >
            <div className="flex items-center justify-between border-b border-inherit px-3.5 py-3">
              <div className="flex items-center gap-2">
                <ListTree className="size-4 text-blue-500" />
                <span className="text-xs font-bold uppercase tracking-wider">
                  Pages &amp; Bookmarks
                </span>
              </div>
              <div className="flex items-center gap-1">
                <button
                  type="button"
                  onClick={() => setIsOutlinePinned((p) => !p)}
                  title={
                    isOutlinePinned
                      ? 'Unpin sidebar (allow auto-hide)'
                      : 'Pin sidebar (keep visible)'
                  }
                  className={cx(
                    'rounded-lg p-1 transition-colors',
                    isOutlinePinned
                      ? 'bg-blue-500/15 text-blue-500'
                      : 'opacity-70 hover:opacity-100',
                  )}
                >
                  <Pin className={cx('size-3.5', isOutlinePinned && 'fill-current')} />
                </button>
                <button
                  type="button"
                  onClick={() => setIsOutlineOpen(false)}
                  className="rounded-lg p-1 opacity-70 hover:opacity-100"
                >
                  <X className="size-4" />
                </button>
              </div>
            </div>

            {/* Filter All vs Bookmarked Only */}
            <div className="flex items-center gap-1.5 border-b border-inherit px-3 py-2">
              <button
                type="button"
                onClick={() => setBookmarkedOnlyFilter(false)}
                className={cx(
                  'flex-1 rounded-lg px-2 py-1 text-[11px] font-semibold transition-colors',
                  !bookmarkedOnlyFilter
                    ? 'bg-[#1d63ff] text-white'
                    : 'opacity-75 hover:opacity-100',
                )}
              >
                All ({pages.length})
              </button>
              <button
                type="button"
                onClick={() => setBookmarkedOnlyFilter(true)}
                className={cx(
                  'flex-1 inline-flex items-center justify-center gap-1 rounded-lg px-2 py-1 text-[11px] font-semibold transition-colors',
                  bookmarkedOnlyFilter
                    ? 'bg-amber-500 text-white'
                    : 'opacity-75 hover:opacity-100',
                )}
              >
                <Star className="size-3 fill-current" />
                <span>Bookmarked ({bookmarkedCount})</span>
              </button>
            </div>

            {/* Miniature Page Cards (Drag-and-Drop Reorderable) */}
            <div className="flex-1 overflow-y-auto p-2.5 space-y-2 custom-scrollbar">
              {outlinePages.length === 0 ? (
                <div className="rounded-xl border border-dashed border-inherit p-4 text-center text-xs opacity-65">
                  No bookmarked pages yet. Click the star on any page to bookmark it.
                </div>
              ) : (
                <DndContext
                  sensors={dndSensors}
                  collisionDetection={closestCenter}
                  onDragEnd={handleDragEndPages}
                >
                  <SortableContext
                    items={outlinePages.map(({ page }) => page.id)}
                    strategy={verticalListSortingStrategy}
                  >
                    <div className="space-y-2">
                      {outlinePages.map(({ page, idx }) => (
                        <SortableOutlinePageItem
                          key={page.id}
                          page={page}
                          idx={idx}
                          isCurr={idx === activePageIndex}
                          darkBackdrop={darkBackdrop}
                          darkPaper={darkPaper}
                          pagesLength={pages.length}
                          onSelect={() => scrollToPage(idx)}
                          onToggleBookmark={() =>
                            pushHistoryAndMutatePage(idx, (p) => ({
                              ...p,
                              isBookmarked: !p.isBookmarked,
                            }))
                          }
                          onDuplicate={() => handleDuplicatePage(idx)}
                          onDelete={() => handleDeletePage(idx)}
                        />
                      ))}
                    </div>
                  </SortableContext>
                </DndContext>
              )}
            </div>

            <div className="border-t border-inherit p-2.5">
              <button
                type="button"
                onClick={handleAddPage}
                className="flex w-full items-center justify-center gap-1.5 rounded-xl bg-[#1d63ff] px-3 py-2 text-xs font-semibold text-white shadow-sm hover:bg-blue-500"
              >
                <FilePlus2 className="size-3.5" />
                <span>Add Study Page</span>
              </button>
            </div>
          </aside>
        )}

        {/* Edge Floating Stylus Dock (Left on md+, Bottom on mobile) — Always Visible */}
        <aside
          className={cx(
            'fixed bottom-3 left-1/2 z-30 -translate-x-1/2 max-w-[calc(100vw-20px)] md:max-w-none md:absolute md:bottom-auto md:top-1/2 md:-translate-y-1/2 md:translate-x-0 md:flex md:flex-col md:justify-center pointer-events-none transition-all duration-300 ease-out',
            showOutlineDrawer ? 'md:left-75' : 'md:left-3',
          )}
        >
          <div
            className={cx(
              'pointer-events-auto flex md:flex-col items-center gap-1 overflow-x-auto max-w-[calc(100vw-20px)] no-scrollbar [scrollbar-width:none] [&::-webkit-scrollbar]:hidden md:overflow-visible md:max-w-none rounded-2xl border p-1.5 shadow-2xl backdrop-blur-xl',
              darkBackdrop
                ? 'border-white/14 bg-[#111522]/92 text-slate-200'
                : 'border-slate-300 bg-white/92 text-slate-700',
            )}
          >
            {(
              [
                { id: 'pen', label: 'Fountain / Pen', icon: 'fountain' },
                { id: 'highlighter', label: 'Ruler Highlighter', icon: 'highlighter' },
                { id: 'eraser', label: 'Eraser', icon: 'eraser' },
                { id: 'text', label: 'Text Box (X/Y Ratio)', icon: Type },
                { id: 'lasso', label: 'Lasso Select (Circle to Move/Edit)', icon: Lasso },
                { id: 'pan', label: 'Pan / Hand', icon: Hand },
                { id: 'comment', label: 'Rounded Note Marker', icon: MessageSquarePlus },
                { id: 'laser', label: 'Laser Pointer', icon: Zap },
              ] as const
            ).map((item) => {
              const active = tool === item.id;
              return (
                <button
                  key={item.id}
                  type="button"
                  title={item.label}
                  onClick={() => {
                    setTool(item.id);
                    if (item.id !== 'lasso') {
                      setSelectedStrokeIds([]);
                      setSelectedTextBoxIds([]);
                      setSelectedPageIndex(null);
                      setIsLassoRecolorOpen(false);
                    }
                  }}
                  className={cx(
                    'flex size-9 shrink-0 items-center justify-center rounded-xl transition-all',
                    active
                      ? 'bg-[#1d63ff] text-white shadow-md shadow-blue-600/25'
                      : darkBackdrop
                        ? 'text-slate-300 hover:bg-white/10 hover:text-white'
                        : 'text-slate-600 hover:bg-slate-100 hover:text-slate-950',
                  )}
                >
                  {item.icon === 'fountain' ? (
                    <FountainPenIcon className="size-4.5" active={active} />
                  ) : item.icon === 'highlighter' ? (
                    <PremiumHighlighterIcon className="size-4.5" active={active} />
                  ) : item.icon === 'eraser' ? (
                    <PremiumEraserIcon className="size-4.5" active={active} />
                  ) : (
                    <item.icon className="size-4" />
                  )}
                </button>
              );
            })}

            {/* Handwriting Auto-Refine / Beautify Toggle */}
            <button
              type="button"
              title="Auto-Refine Handwriting (smooths jitter & balances letter loops like B, 8, A)"
              onClick={() => setAutoBeautify((v) => !v)}
              className={cx(
                'flex size-9 shrink-0 items-center justify-center rounded-xl transition-all',
                autoBeautify
                  ? 'bg-violet-500/20 text-violet-300 ring-1 ring-violet-400/50'
                  : darkBackdrop
                    ? 'text-slate-300 hover:bg-white/10 hover:text-white'
                    : 'text-slate-600 hover:bg-slate-100 hover:text-slate-950',
              )}
            >
              <Sparkles className="size-4" />
            </button>

            {/* Shape Snap Toggle */}
            <button
              type="button"
              title="Shape Snap (Auto-snap lines, circles & rectangles)"
              onClick={() => setShapeSnap((s) => !s)}
              className={cx(
                'flex size-9 items-center justify-center rounded-xl transition-all',
                shapeSnap
                  ? 'bg-emerald-500/20 text-emerald-400 ring-1 ring-emerald-400/50'
                  : darkBackdrop
                    ? 'text-slate-300 hover:bg-white/10 hover:text-white'
                    : 'text-slate-600 hover:bg-slate-100 hover:text-slate-950',
              )}
            >
              <Shapes className="size-4" />
            </button>

            <div
              className={cx(
                'h-6 w-px md:h-px md:w-6 mx-0.5 md:my-0.5',
                darkBackdrop ? 'bg-white/12' : 'bg-slate-300',
              )}
            />

            {/* Image / Slide Upload */}
            <input
              ref={fileInputRef}
              type="file"
              accept="image/*"
              onChange={handleUploadImage}
              className="hidden"
            />
            <button
              type="button"
              title="Upload Image / Slide"
              onClick={() => fileInputRef.current?.click()}
              className={cx(
                'flex size-9 items-center justify-center rounded-xl transition-colors',
                darkBackdrop
                  ? 'text-slate-300 hover:bg-white/10 hover:text-white'
                  : 'text-slate-600 hover:bg-slate-100 hover:text-slate-950',
              )}
            >
              <ImagePlus className="size-4" />
            </button>

            <button
              type="button"
              disabled={!canUndo}
              onClick={handleUndo}
              title="Undo (Ctrl+Z)"
              className="flex size-9 items-center justify-center rounded-xl transition-colors disabled:opacity-35 hover:bg-white/10"
            >
              <Undo2 className="size-4" />
            </button>
            <button
              type="button"
              disabled={!canRedo}
              onClick={handleRedo}
              title="Redo (Ctrl+Shift+Z)"
              className="flex size-9 items-center justify-center rounded-xl transition-colors disabled:opacity-35 hover:bg-white/10"
            >
              <Redo2 className="size-4" />
            </button>
          </div>

          {/* Mobile Visual Thickness-Scaled Size Slider (Pen, Highlighter, Eraser 1..100) */}
          {(tool === 'eraser' || tool === 'pen' || tool === 'highlighter') && (
            <div
              className={cx(
                'pointer-events-auto mb-2 flex md:hidden items-center justify-center rounded-2xl border px-3 py-2 shadow-2xl backdrop-blur-xl mx-auto w-[min(92vw,310px)]',
                darkBackdrop
                  ? 'border-white/14 bg-[#111522]/94 text-slate-200'
                  : 'border-slate-300 bg-white/94 text-slate-800',
              )}
            >
              <ThicknessProgressSlider
                label={tool === 'eraser' ? 'Eraser Size' : tool === 'highlighter' ? 'Highlighter Size' : 'Pen Size'}
                value={tool === 'eraser' ? eraserSize : tool === 'highlighter' ? highlighterSize : penSize}
                min={1}
                max={100}
                step={1}
                unit="px"
                isEraser={tool === 'eraser'}
                color={tool === 'highlighter' ? highlightColor : inkColor}
                dark={darkBackdrop}
                onChange={(val) => {
                  if (tool === 'eraser') setEraserSize(val);
                  else if (tool === 'highlighter') setHighlighterSize(val);
                  else setPenSize(val);
                }}
              />
            </div>
          )}

          {/* Desktop Color & Visual Thickness-Scaled Progress Slider */}
          {(tool === 'pen' || tool === 'highlighter' || tool === 'text' || tool === 'eraser') && (
            <div
              className={cx(
                'pointer-events-auto mt-2 hidden md:flex flex-col items-center gap-2 rounded-2xl border p-2.5 shadow-2xl backdrop-blur-xl',
                darkBackdrop
                  ? 'border-white/14 bg-[#111522]/94 text-slate-100'
                  : 'border-slate-300 bg-white/94 text-slate-900',
                tool !== 'text' && 'w-52',
              )}
            >
              {tool === 'eraser' ? (
                <ThicknessProgressSlider
                  label="Eraser Size"
                  value={eraserSize}
                  min={1}
                  max={100}
                  step={1}
                  unit="px"
                  isEraser={true}
                  color="#f43f5e"
                  dark={darkBackdrop}
                  onChange={setEraserSize}
                />
              ) : (
                <>
                  <div className="flex flex-wrap justify-center gap-1.5">
                    {(tool === 'highlighter' ? HIGHLIGHTER_PALETTE : INK_PALETTE).map((c) => {
                      const selected =
                        tool === 'highlighter' ? highlightColor === c : inkColor === c;
                      return (
                        <button
                          key={c}
                          type="button"
                          onClick={() =>
                            tool === 'highlighter' ? setHighlightColor(c) : setInkColor(c)
                          }
                          className={cx(
                            'size-5 rounded-full border border-white/25 transition-transform',
                            selected && 'scale-115 ring-2 ring-blue-500 ring-offset-2 ring-offset-[#111522]',
                          )}
                          style={{ backgroundColor: c }}
                        />
                      );
                    })}
                  </div>

                  {tool !== 'text' && (
                    <div className="w-full border-t border-current/12 pt-2">
                      <ThicknessProgressSlider
                        label={tool === 'highlighter' ? 'Highlight Thickness' : 'Pen Thickness'}
                        value={tool === 'highlighter' ? highlighterSize : penSize}
                        min={1}
                        max={100}
                        step={tool === 'highlighter' ? 1 : 0.5}
                        unit="px"
                        color={tool === 'highlighter' ? highlightColor : inkColor}
                        dark={darkBackdrop}
                        onChange={(val) =>
                          tool === 'highlighter' ? setHighlighterSize(val) : setPenSize(val)
                        }
                      />
                    </div>
                  )}
                </>
              )}
            </div>
          )}
        </aside>

        {/* Scrollable Multi-Page Vertical Viewport */}
        <main
          ref={scrollViewportRef}
          onScroll={handleViewportScroll}
          className={cx(
            'flex-1 overflow-auto p-3 pb-28 sm:p-6 md:pb-16 custom-scrollbar transition-[padding] duration-300',
            isFullscreen ? 'pt-4 sm:pt-4' : 'pt-16 sm:pt-17',
          )}
        >
          <div className="w-max min-w-full mx-auto flex flex-col items-center gap-6">
            {/* Compact Top Page Indicator Pill */}
            <div
              onMouseEnter={handleChromeEnter}
              onMouseLeave={handleChromeLeave}
              className={cx(
                'sticky top-0 z-20 flex flex-wrap items-center justify-center gap-2 rounded-2xl border px-3 py-1.5 shadow-lg backdrop-blur-xl transition-all duration-300 ease-out',
                showChrome
                  ? 'translate-y-0 opacity-100'
                  : '-translate-y-4 opacity-0 pointer-events-none',
                barSurface,
              )}
            >
              <button
                type="button"
                disabled={activePageIndex === 0}
                onClick={() => scrollToPage(Math.max(0, activePageIndex - 1))}
                className="flex size-7 items-center justify-center rounded-lg opacity-80 hover:opacity-100 disabled:opacity-30"
              >
                <ChevronLeft className="size-4" />
              </button>
              <span className="flex items-center gap-1.5 text-xs font-semibold tabular-nums">
                <Layers className="size-3.5 text-blue-500" />
                Page {activePageIndex + 1} / {pages.length}
              </span>
              <button
                type="button"
                disabled={activePageIndex >= pages.length - 1}
                onClick={() =>
                  scrollToPage(Math.min(pages.length - 1, activePageIndex + 1))
                }
                className="flex size-7 items-center justify-center rounded-lg opacity-80 hover:opacity-100 disabled:opacity-30"
              >
                <ChevronRight className="size-4" />
              </button>

              <div className="h-4 w-px bg-current opacity-15" />

              <button
                type="button"
                onClick={handleAddPage}
                className="inline-flex items-center gap-1 rounded-lg px-2 py-1 text-xs font-semibold text-blue-500 hover:bg-blue-500/12"
              >
                <FilePlus2 className="size-3.5" />
                <span>Add Page</span>
              </button>

              {pages.length > 1 && (
                <button
                  type="button"
                  onClick={() => handleDeletePage(activePageIndex)}
                  className="inline-flex items-center gap-1 rounded-lg px-2 py-1 text-xs font-medium text-rose-500 hover:bg-rose-500/12"
                >
                  <Trash2 className="size-3" />
                  <span>Delete Page</span>
                </button>
              )}

              <div className="h-4 w-px bg-current opacity-15" />

              {/* Unlimited Saved Canvas Marks & Rounded Note Markers for this PDF/Study page */}
              <MultiCanvasMarkers
                scopeKey={`pdf:${note?.id || 'draft'}:p${activePageIndex + 1}`}
                label={`P${activePageIndex + 1}`}
                dark={darkBackdrop}
                compact
              />
            </div>

            {/* Vertical Continuous Page Stack */}
            {pages.map((page, idx) => (
              <StudyPageSheet
                key={page.id}
                page={page}
                pageIndex={idx}
                zoomScale={zoomScale}
                baseWidth={computedBaseWidth}
                pdfReadOnly={Boolean(page.pdfPageNumber || page.images.length > 0) && !pdfAnnotationEnabled}
                darkPaper={darkPaper}
                darkBackdrop={darkBackdrop}
                tool={tool}
                isActivePage={idx === activePageIndex}
                imageVersion={imageVersion}
                imageCache={imageCacheRef.current}
                activeStrokeRef={activeStrokeRef}
                lassoPolygonRef={lassoPolygonRef}
                laserRef={laserRef}
                selectedStrokeIds={selectedStrokeIds}
                selectedTextBoxIds={selectedTextBoxIds}
                isSelectedPage={selectedPageIndex === idx}
                isLassoRecolorOpen={isLassoRecolorOpen}
                editingTextBox={editingTextBox}
                activeCommentId={activeCommentId}
                renderTick={renderTick}
                hidePageStrip={isFullscreen}
                inputMode={inputMode}
                onRegisterCanvasRef={(i, el) => {
                  canvasRefs.current[i] = el;
                }}
                onRegisterContainerRef={(i, el) => {
                  pageContainerRefs.current[i] = el;
                }}
                onPointerDown={handlePointerDown}
                onPointerMove={handlePointerMove}
                onPointerUp={handlePointerUp}
                onToggleBookmark={(i) =>
                  pushHistoryAndMutatePage(i, (p) => ({
                    ...p,
                    isBookmarked: !p.isBookmarked,
                  }))
                }
                onChangeEditingText={(text) =>
                  setEditingTextBox((prev) => (prev ? { ...prev, text } : null))
                }
                onMoveEditingText={(x, y) =>
                  setEditingTextBox((prev) => (prev ? { ...prev, x, y } : null))
                }
                onCancelEditingText={() => setEditingTextBox(null)}
                onCommitEditingText={commitTextBox}
                onSelectComment={(_i, cid) => setActiveCommentId(cid)}
                onUpdateComment={(i, cid, patch) =>
                  pushHistoryAndMutatePage(i, (p) => ({
                    ...p,
                    comments: (p.comments ?? []).map((c) =>
                      c.id === cid ? { ...c, ...patch } : c,
                    ),
                  }))
                }
                onDeleteComment={(i, cid) => {
                  pushHistoryAndMutatePage(i, (p) => ({
                    ...p,
                    comments: (p.comments ?? []).filter((c) => c.id !== cid),
                  }));
                  setActiveCommentId(null);
                }}
                onDeleteSelectedStrokes={handleDeleteSelectedStrokes}
                onDuplicateSelected={handleDuplicateSelection}
                onToggleLassoRecolor={() => setIsLassoRecolorOpen((v) => !v)}
                onRecolorSelected={handleRecolorSelection}
                onStartLassoResize={(e) => handleStartLassoResize(idx, e)}
                onClearSelection={() => {
                  setSelectedStrokeIds([]);
                  setSelectedTextBoxIds([]);
                  setSelectedPageIndex(null);
                  setIsLassoRecolorOpen(false);
                }}
              />
            ))}

            {/* Inline + Add Study Page Card below the last page */}
            <button
              type="button"
              onClick={handleAddPage}
              style={{ width: Math.round(computedBaseWidth * zoomScale) }}
              className={cx(
                'flex items-center justify-center gap-2 rounded-2xl border-2 border-dashed py-6 text-sm font-semibold transition-all',
                darkBackdrop
                  ? 'border-white/15 bg-white/3 text-slate-300 hover:border-blue-400/50 hover:bg-blue-500/10 hover:text-white'
                  : 'border-slate-300 bg-white/60 text-slate-700 hover:border-blue-500 hover:bg-blue-50 hover:text-blue-700',
              )}
            >
              <Plus className="size-4" />
              <span>Add Study Page</span>
            </button>
          </div>
        </main>

        {/* Floating Bottom-Center Input / Palm Rejection Mode Pill + Info Popover */}
        <div
          className={cx(
            'fixed bottom-16 left-4 md:bottom-5 md:left-1/2 md:-translate-x-1/2 z-30 flex items-center gap-1 rounded-2xl border p-1 shadow-2xl backdrop-blur-xl transition-all duration-300 ease-out',
            isFullscreen
              ? 'translate-y-2 opacity-0 pointer-events-none'
              : 'translate-y-0 opacity-95 hover:opacity-100',
            barSurface,
          )}
        >
          {(
            [
              {
                id: 'stylus',
                label: 'Stylus',
                icon: PenTool,
                title:
                  'Native Stylus (Apple Pencil / S Pen) — Ignores palm/touch & enables 1-finger scroll',
              },
              {
                id: 'universal',
                label: 'Universal',
                icon: ShieldCheck,
                title:
                  'Universal Palm Guard — Smart contact-size & multi-touch palm filter for passive styluses',
              },
              {
                id: 'touch',
                label: 'Hand Draw',
                icon: Hand,
                title: 'Hand Drawing — Draw freely with finger or stylus',
              },
            ] as const
          ).map((mode) => {
            const Icon = mode.icon;
            const active = inputMode === mode.id;
            return (
              <button
                key={mode.id}
                type="button"
                title={mode.title}
                onClick={() => handleSelectInputMode(mode.id)}
                className={cx(
                  'inline-flex h-7 items-center gap-1.5 rounded-xl px-2.5 text-[11px] font-semibold transition-all',
                  active
                    ? 'bg-[#1d63ff] text-white shadow-sm shadow-blue-600/25'
                    : darkBackdrop
                      ? 'text-slate-300 hover:bg-white/10 hover:text-white'
                      : 'text-slate-700 hover:bg-slate-200/70 hover:text-slate-950',
                )}
              >
                <Icon className="size-3.5" />
                <span className="hidden sm:inline">{mode.label}</span>
              </button>
            );
          })}

          <div className="h-4 w-px bg-current opacity-15 mx-0.5" />

          <button
            type="button"
            aria-label="How palm rejection modes work"
            aria-expanded={isInputInfoOpen}
            title="How Palm Rejection Modes Work"
            onClick={() => setIsInputInfoOpen((o) => !o)}
            className={cx(
              'flex size-7 items-center justify-center rounded-xl transition-colors',
              isInputInfoOpen
                ? 'bg-cyan-500/20 text-cyan-400'
                : darkBackdrop
                  ? 'text-slate-300 hover:bg-white/10 hover:text-white'
                  : 'text-slate-700 hover:bg-slate-200/70 hover:text-slate-950',
            )}
          >
            <Info className="size-3.5" />
          </button>

          {isInputInfoOpen && !isFullscreen && (
            <div
              className={cx(
                'absolute bottom-full left-0 md:left-1/2 md:-translate-x-1/2 mb-2.5 w-80 sm:w-96 rounded-2xl border p-4 shadow-2xl backdrop-blur-xl td-popover-enter',
                barSurface,
              )}
            >
              <div className="flex items-center justify-between mb-2.5">
                <div className="flex items-center gap-1.5 text-xs font-bold">
                  <Info className="size-4 text-cyan-500" />
                  <span>Input &amp; Palm Rejection Modes</span>
                </div>
                <button
                  type="button"
                  onClick={() => setIsInputInfoOpen(false)}
                  className="rounded-lg p-1 opacity-70 hover:opacity-100"
                >
                  <X className="size-3.5" />
                </button>
              </div>

              <div className="space-y-2.5 text-[11px] leading-relaxed">
                <div className="rounded-xl border border-current/10 p-2.5">
                  <div className="flex items-center gap-1.5 font-semibold text-blue-500 mb-0.5">
                    <PenTool className="size-3.5" />
                    <span>1. Native Stylus (Apple Pencil / S Pen)</span>
                  </div>
                  <p className="opacity-80">
                    Draws only from active stylus signals (<code className="font-mono">pen</code>).
                    Palm &amp; finger touches never leave marks and let you scroll with 1 finger
                    or pinch-zoom with 2 fingers right on the PDF.
                  </p>
                </div>

                <div className="rounded-xl border border-current/10 p-2.5">
                  <div className="flex items-center gap-1.5 font-semibold text-emerald-500 mb-0.5">
                    <ShieldCheck className="size-3.5" />
                    <span>2. Universal Palm Guard (Passive Styluses)</span>
                  </div>
                  <p className="opacity-80">
                    Built for universal capacitive pens that browsers see as touch. Filters out
                    wide palm contacts (<code className="font-mono">&ge;26px</code>), picks the
                    smaller tip when 2 touches overlap, and cancels settling palm blobs within 120ms.
                    Works best on Android Chrome &amp; Windows touch; iPad Safari often hides exact
                    contact size so accuracy varies there.
                  </p>
                </div>

                <div className="rounded-xl border border-current/10 p-2.5">
                  <div className="flex items-center gap-1.5 font-semibold text-amber-500 mb-0.5">
                    <Hand className="size-3.5" />
                    <span>3. Hand Draw (Finger / Touch)</span>
                  </div>
                  <p className="opacity-80">
                    Allows drawing freely with your finger, mouse, or any stylus. Use 2 fingers
                    together to pinch-zoom and pan.
                  </p>
                </div>
              </div>
            </div>
          )}
        </div>

        {/* Floating Bottom-Right Inner-Page Zoom Pill (ALWAYS accessible in Normal & Fullscreen Focus modes) */}
        <div
          onMouseEnter={handleChromeEnter}
          onMouseLeave={handleChromeLeave}
          className={cx(
            'fixed bottom-16 right-4 md:bottom-5 md:right-5 z-40 flex items-center gap-1 rounded-2xl border px-2 py-1 shadow-2xl backdrop-blur-xl transition-all duration-300 ease-out',
            showSummaryDrawer && 'md:right-100',
            showChrome || isFullscreen
              ? 'translate-y-0 opacity-95 hover:opacity-100'
              : 'translate-y-2 opacity-0 pointer-events-none',
            barSurface,
          )}
        >
          <button
            type="button"
            onClick={() =>
              setZoomScale((z) =>
                Math.max(0.45, Number((z - 0.15).toFixed(2))),
              )
            }
            title="Zoom out"
            className="flex size-7 items-center justify-center rounded-lg hover:bg-white/10"
          >
            <Minus className="size-3.5" />
          </button>
          <button
            type="button"
            onClick={() => setZoomScale(1)}
            title="Reset zoom to 100%"
            className="min-w-[3.2rem] rounded-lg px-1.5 py-1 text-center text-xs font-semibold tabular-nums hover:bg-white/10"
          >
            {Math.round(zoomScale * 100)}%
          </button>
          <button
            type="button"
            onClick={() =>
              setZoomScale((z) =>
                Math.min(3.5, Number((z + 0.15).toFixed(2))),
              )
            }
            title="Zoom in"
            className="flex size-7 items-center justify-center rounded-lg hover:bg-white/10"
          >
            <Plus className="size-3.5" />
          </button>
          <div className="h-4 w-px bg-current opacity-15 mx-0.5" />
          <button
            type="button"
            onClick={handleFitZoom}
            title="Fit page width"
            className="rounded-lg px-2 py-1 text-[11px] font-semibold text-blue-500 hover:bg-blue-500/12"
          >
            Fit
          </button>
        </div>

        {/* Secondary Floating Sticky Notes & Attachments Panel (Task 01) */}
        {isStickyPanelOpen && (
          <aside
            onMouseEnter={handleChromeEnter}
            onMouseLeave={handleChromeLeave}
            className={cx(
              'fixed top-16 right-4 z-40 flex max-h-[70vh] w-80 max-w-[calc(100vw-2rem)] flex-col overflow-hidden rounded-2xl border shadow-2xl backdrop-blur-2xl td-popover-enter',
              showSummaryDrawer && 'md:right-100',
              barSurface,
            )}
          >
            <div className="flex items-center justify-between border-b border-inherit px-3.5 py-2.5">
              <div className="flex items-center gap-2">
                <StickyNote className="size-4 text-amber-400" />
                <span className="text-xs font-semibold">Sticky Notes &amp; Files</span>
              </div>
              <button
                type="button"
                onClick={() => setIsStickyPanelOpen(false)}
                className="rounded-lg p-1 opacity-70 hover:opacity-100"
                title="Close panel"
              >
                <X className="size-3.5" />
              </button>
            </div>

            <div className="flex gap-1 border-b border-inherit p-1.5">
              <button
                type="button"
                onClick={() => setStickyTab('notes')}
                className={cx(
                  'flex flex-1 items-center justify-center gap-1.5 rounded-xl px-2 py-1.5 text-[11px] font-semibold transition-colors',
                  stickyTab === 'notes'
                    ? 'bg-amber-500/20 text-amber-400'
                    : 'opacity-70 hover:opacity-100',
                )}
              >
                <StickyNote className="size-3" />
                <span>Notes ({stickyNotes.length})</span>
              </button>
              <button
                type="button"
                onClick={() => setStickyTab('quiz')}
                className={cx(
                  'flex flex-1 items-center justify-center gap-1.5 rounded-xl px-2 py-1.5 text-[11px] font-semibold transition-colors',
                  stickyTab === 'quiz'
                    ? 'bg-violet-500/20 text-violet-300'
                    : 'opacity-70 hover:opacity-100',
                )}
              >
                <Sparkles className="size-3" />
                <span>MCQ/Cards</span>
              </button>
              <button
                type="button"
                onClick={() => setStickyTab('attachments')}
                className={cx(
                  'flex flex-1 items-center justify-center gap-1.5 rounded-xl px-2 py-1.5 text-[11px] font-semibold transition-colors',
                  stickyTab === 'attachments'
                    ? 'bg-blue-500/20 text-blue-400'
                    : 'opacity-70 hover:opacity-100',
                )}
              >
                <Paperclip className="size-3" />
                <span>Attachments ({attachments.length})</span>
              </button>
            </div>

            <div className="flex-1 overflow-y-auto p-3 space-y-2.5 custom-scrollbar">
              {stickyTab === 'notes' ? (
                <>
                  {markedSnippet.trim() && (
                    <div className="rounded-xl border border-cyan-500/30 bg-cyan-500/10 p-2.5 text-[11px] leading-relaxed">
                      <div className="mb-1 flex items-center gap-1 text-[10px] font-semibold uppercase tracking-wide text-cyan-400">
                        <Star className="size-3" />
                        <span>Featured Snippet</span>
                      </div>
                      <p className="opacity-90">{markedSnippet}</p>
                    </div>
                  )}

                  <div className="space-y-1.5">
                    <textarea
                      rows={2}
                      value={stickyDraft}
                      onChange={(e) => setStickyDraft(e.target.value)}
                      onKeyDown={(e) => {
                        if (e.key === 'Enter' && (e.metaKey || e.ctrlKey)) {
                          e.preventDefault();
                          handleAddStickyNote();
                        }
                      }}
                      placeholder="Add a quick sticky note or reminder..."
                      className={cx(
                        'w-full resize-none rounded-xl border p-2 text-xs outline-none focus:border-amber-400',
                        darkBackdrop
                          ? 'border-white/12 bg-white/5 text-white placeholder:text-slate-400'
                          : 'border-slate-300 bg-white text-slate-900 placeholder:text-slate-400',
                      )}
                    />
                    <button
                      type="button"
                      disabled={!stickyDraft.trim()}
                      onClick={handleAddStickyNote}
                      className="inline-flex w-full items-center justify-center gap-1.5 rounded-xl bg-amber-500 px-3 py-1.5 text-xs font-semibold text-slate-950 transition-colors hover:bg-amber-400 disabled:opacity-40"
                    >
                      <Plus className="size-3.5" />
                      <span>Add Sticky Note</span>
                    </button>
                  </div>

                  {stickyNotes.length === 0 ? (
                    <p className="py-4 text-center text-[11px] opacity-60">
                      No sticky notes yet. Capture quick key formulas or questions here.
                    </p>
                  ) : (
                    <div className="space-y-2">
                      {[...stickyNotes]
                        .sort((a, b) => Number(Boolean(b.pinned)) - Number(Boolean(a.pinned)))
                        .map((sn) => (
                          <div
                            key={sn.id}
                            className={cx(
                              'rounded-xl border p-2.5 text-xs leading-relaxed',
                              sn.pinned
                                ? 'border-amber-400/50 bg-amber-500/15'
                                : darkBackdrop
                                  ? 'border-white/10 bg-white/5'
                                  : 'border-slate-200 bg-amber-50/70',
                            )}
                          >
                            <p className="whitespace-pre-wrap break-words">{sn.text}</p>
                            <div className="mt-2 flex items-center justify-between text-[10px] opacity-65">
                              <span>
                                {new Date(sn.createdAt).toLocaleTimeString([], {
                                  hour: 'numeric',
                                  minute: '2-digit',
                                })}
                              </span>
                              <div className="flex items-center gap-1">
                                <button
                                  type="button"
                                  onClick={() => handleTogglePinSticky(sn.id)}
                                  title={sn.pinned ? 'Unpin note' : 'Pin note'}
                                  className={cx(
                                    'rounded p-1 hover:bg-white/15',
                                    sn.pinned && 'text-amber-400 opacity-100',
                                  )}
                                >
                                  <Pin className="size-3" />
                                </button>
                                <button
                                  type="button"
                                  onClick={() => handleDeleteSticky(sn.id)}
                                  title="Delete sticky note"
                                  className="rounded p-1 hover:bg-rose-500/20 hover:text-rose-400"
                                >
                                  <Trash2 className="size-3" />
                                </button>
                              </div>
                            </div>
                          </div>
                        ))}
                    </div>
                  )}
                </>
              ) : stickyTab === 'quiz' ? (
                <PageStudyItemsPanel
                  noteId={noteId || note?.id || 'draft'}
                  pageNumber={activePageIndex + 1}
                  darkBackdrop={darkBackdrop}
                />
              ) : isLoadingAttachments ? (
                <p className="py-6 text-center text-xs opacity-70">Loading attachments...</p>
              ) : !noteId ? (
                <p className="py-6 text-center text-xs opacity-70">
                  Save this notebook first to view linked attachments.
                </p>
              ) : attachmentsError ? (
                <p className="py-6 text-center text-xs text-amber-400">{attachmentsError}</p>
              ) : attachments.length === 0 ? (
                <p className="py-6 text-center text-xs opacity-60">
                  No attachments linked to this note yet.
                </p>
              ) : (
                <div className="space-y-2">
                  {attachments.map((att, idx) => (
                    <div
                      key={att.id || att.key || `${att.name}-${idx}`}
                      className={cx(
                        'flex items-center gap-2.5 rounded-xl border p-2.5 text-xs',
                        darkBackdrop
                          ? 'border-white/10 bg-white/5'
                          : 'border-slate-200 bg-slate-50',
                      )}
                    >
                      <Paperclip className="size-3.5 shrink-0 text-blue-400" />
                      <div className="min-w-0 flex-1">
                        <p className="truncate font-medium">{att.name}</p>
                        {typeof att.size === 'number' && (
                          <p className="text-[10px] opacity-60">{formatBytes(att.size)}</p>
                        )}
                      </div>
                      {att.url && (
                        <a
                          href={att.url}
                          target="_blank"
                          rel="noopener noreferrer"
                          title="Open attachment"
                          className="shrink-0 rounded-lg p-1 text-blue-400 hover:bg-blue-500/15"
                        >
                          <ExternalLink className="size-3.5" />
                        </a>
                      )}
                    </div>
                  ))}
                </div>
              )}
            </div>
          </aside>
        )}

        {/* Floating White Canvas (Math / Rough Work Scratchpad with Draggable Glassmorphic Toolbar) */}
        <FloatingCanvasWidget
          open={isFloatingCanvasOpen}
          onClose={() => setIsFloatingCanvasOpen(false)}
          storageKey={`${noteId || note?.id || 'draft'}:p${activePageIndex + 1}`}
          title={`Rough Work · Page ${activePageIndex + 1}`}
        />

        {/* Daily Shutdown Curfew Banner (Task 17) */}
        <div className="pointer-events-auto fixed bottom-4 left-1/2 z-50 w-[min(92vw,30rem)] -translate-x-1/2">
          <DailyShutdownBanner compact />
        </div>

        {/* AI Summary Side Drawer */}
        {isSummaryOpen && !isFullscreen && (
          <aside
            onMouseEnter={handleChromeEnter}
            onMouseLeave={handleChromeLeave}
            className={cx(
              'absolute inset-y-0 right-0 z-30 w-80 sm:w-96 border-s backdrop-blur-xl shadow-2xl flex flex-col transition-all duration-300 ease-out',
              showChrome && 'pt-14',
              showSummaryDrawer
                ? 'translate-x-0 opacity-100'
                : 'translate-x-full opacity-0 pointer-events-none',
              barSurface,
            )}
          >
            <div className="flex items-center justify-between border-b border-inherit px-4 py-3">
              <div className="flex items-center gap-2">
                <Sparkles className="size-4 text-indigo-400" />
                <span className="text-sm font-semibold">AI Study Summary</span>
              </div>
              <button
                type="button"
                onClick={() => setIsSummaryOpen(false)}
                className="rounded-lg p-1 opacity-70 hover:opacity-100"
              >
                <X className="size-4" />
              </button>
            </div>

            <div className="flex-1 overflow-y-auto p-4 space-y-4 custom-scrollbar">
              {aiSummary ? (
                <div className="rounded-2xl border border-indigo-400/25 bg-indigo-500/10 p-3.5 text-xs whitespace-pre-wrap leading-relaxed">
                  {aiSummary}
                </div>
              ) : (
                <div className="rounded-2xl border border-dashed border-inherit p-4 text-center text-xs opacity-70">
                  Run AI Summarize to distill your handwritten strokes, text boxes, and highlights into active-recall cues.
                </div>
              )}

              {aiSummary && (
                <button
                  type="button"
                  disabled={isGeneratingCards}
                  onClick={handleGenerateFlashcards}
                  className="flex w-full items-center justify-center gap-2 rounded-xl bg-[#1d63ff] px-3.5 py-2.5 text-xs font-semibold text-white shadow-xs hover:bg-blue-500 disabled:opacity-50"
                >
                  <Wand2 className="size-3.5" />
                  <span>
                    {isGeneratingCards
                      ? 'Generating Cards...'
                      : 'Generate Flashcards from Summary'}
                  </span>
                </button>
              )}
            </div>
          </aside>
        )}
      </div>
    </div>
  );
};
