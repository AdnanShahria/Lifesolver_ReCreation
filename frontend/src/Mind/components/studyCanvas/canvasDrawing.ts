import type { CanvasStroke, CanvasTextBox, PaperPattern, StudyPageData } from '../../types';
import { PAGE_WIDTH, PAGE_HEIGHT } from './typesAndConstants';

export function normalizeColorValue(color: number | string, darkPaper: boolean): string {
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

export function drawPaperBackground(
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

export function drawStroke(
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

export function drawTextBox(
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

