import * as pdfjsLib from 'pdfjs-dist';
import { MAX_PDF_UPLOAD_BYTES, compressCanvasToOptimalDataUrl } from '../../utils/studyMedia';
import type {
  CanvasPoint,
  CanvasStroke,
  PaperPattern,
  PdfLineBox,
  StudyPageData,
} from '../../types';
import { PAGE_WIDTH, PAGE_HEIGHT } from './typesAndConstants';

export async function extractPdfLineBoxes(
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

export function snapHighlighterToLineBoxes(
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

export function createBlankPage(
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
