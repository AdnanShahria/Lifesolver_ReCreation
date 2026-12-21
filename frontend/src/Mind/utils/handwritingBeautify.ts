import type { CanvasPoint, CanvasStroke } from '../types';

/**
 * Pure-math, zero-latency Handwriting Beautification & Ruler-Clean Highlighter utility.
 *
 * 1. Smooths jitter with corner-preserving Laplacian smoothing (keeps sharp vertices
 *    on letters like A, B, E, M, K crisp while removing hand wobble).
 * 2. Detects multi-loop stacked characters (like B, 8, 3) and gently evens out
 *    unbalanced upper vs lower lobe proportions so handwriting looks neater & symmetric.
 * 3. Straightens highlighter strokes cleanly into ruler-straight lines with flat
 *    chisel caps and exact H/V/45° angle snapping.
 */

function dist(a: CanvasPoint, b: CanvasPoint): number {
  return Math.hypot(b.x - a.x, b.y - a.y);
}

/** Corner-preserving Laplacian smoothing so jitter disappears without rounding A/B corners */
export function smoothInkPoints(points: CanvasPoint[], passes = 2): CanvasPoint[] {
  if (points.length < 5) return points;
  let cur = points.map((p) => ({ ...p }));

  for (let pass = 0; pass < passes; pass++) {
    const next: CanvasPoint[] = [cur[0]];
    for (let i = 1; i < cur.length - 1; i++) {
      const prev = cur[i - 1];
      const p = cur[i];
      const nxt = cur[i + 1];

      const v1x = p.x - prev.x;
      const v1y = p.y - prev.y;
      const v2x = nxt.x - p.x;
      const v2y = nxt.y - p.y;
      const len1 = Math.hypot(v1x, v1y);
      const len2 = Math.hypot(v2x, v2y);

      let isCorner = false;
      if (len1 > 0.5 && len2 > 0.5) {
        const cosA = (v1x * v2x + v1y * v2y) / (len1 * len2);
        // Sharp turn (> ~52 deg): preserve vertex cleanly
        if (cosA < 0.62) isCorner = true;
      }

      if (isCorner) {
        next.push(p);
      } else {
        next.push({
          x: prev.x * 0.22 + p.x * 0.56 + nxt.x * 0.22,
          y: prev.y * 0.22 + p.y * 0.56 + nxt.y * 0.22,
          pressure: p.pressure,
        });
      }
    }
    next.push(cur[cur.length - 1]);
    cur = next;
  }

  return cur;
}

/**
 * Balances vertically stacked dual-lobe strokes (like capital 'B', '8', '3', 'S')
 * when one lobe/hole is noticeably larger/wider than the other.
 */
function balanceStackedLobes(points: CanvasPoint[]): CanvasPoint[] {
  if (points.length < 14) return points;

  let minX = Infinity;
  let maxX = -Infinity;
  let minY = Infinity;
  let maxY = -Infinity;
  for (const p of points) {
    if (p.x < minX) minX = p.x;
    if (p.x > maxX) maxX = p.x;
    if (p.y < minY) minY = p.y;
    if (p.y > maxY) maxY = p.y;
  }
  const w = maxX - minX;
  const h = maxY - minY;
  // Tall glyph-like bounding box (aspect height/width between 1.05 and 3.8)
  if (h < 18 || w < 8 || h / w < 1.05 || h / w > 3.8) return points;

  const midY = (minY + maxY) / 2;
  // Detect an interior horizontal cusp/pinch around the middle band (35%..65% height)
  let pinchIdx = -1;
  let pinchScore = Infinity;
  for (let i = Math.floor(points.length * 0.22); i < Math.floor(points.length * 0.78); i++) {
    const p = points[i];
    const normY = (p.y - minY) / h;
    if (normY < 0.34 || normY > 0.66) continue;
    // Leftward pinch relative to maxX indicates a B / 8 / 3 waist
    const distFromLeft = p.x - minX;
    if (distFromLeft < w * 0.52 && distFromLeft < pinchScore) {
      pinchScore = distFromLeft;
      pinchIdx = i;
    }
  }
  if (pinchIdx < 0) return points;

  const pinchY = points[pinchIdx].y;
  const topH = Math.max(4, pinchY - minY);
  const botH = Math.max(4, maxY - pinchY);
  const heightImbalance = Math.abs(topH - botH) / Math.max(topH, botH);

  // Measure horizontal bulge width of top vs bottom lobe
  let topMaxX = minX;
  let botMaxX = minX;
  for (const p of points) {
    if (p.y < pinchY && p.x > topMaxX) topMaxX = p.x;
    if (p.y >= pinchY && p.x > botMaxX) botMaxX = p.x;
  }
  const topW = Math.max(2, topMaxX - minX);
  const botW = Math.max(2, botMaxX - minX);
  const widthImbalance = Math.abs(topW - botW) / Math.max(topW, botW);

  if (heightImbalance < 0.16 && widthImbalance < 0.18) {
    return points; // Already balanced!
  }

  // Gently blend (55%) toward even upper/lower proportions without distorting identity
  const targetTopW = (topW + botW) / 2;
  const targetBotW = (topW + botW) / 2;
  const blend = 0.55;

  return points.map((p) => {
    let nx = p.x;
    let ny = p.y;
    if (p.y < pinchY) {
      const t = (p.y - minY) / topH;
      const evenY = minY + t * (midY - minY);
      ny = p.y * (1 - blend) + evenY * blend;
      const sx = targetTopW / topW;
      if (sx > 0.7 && sx < 1.45) {
        const evenX = minX + (p.x - minX) * sx;
        nx = p.x * (1 - blend) + evenX * blend;
      }
    } else {
      const t = (p.y - pinchY) / botH;
      const evenY = midY + t * (maxY - midY);
      ny = p.y * (1 - blend) + evenY * blend;
      const sx = targetBotW / botW;
      if (sx > 0.7 && sx < 1.45) {
        const evenX = minX + (p.x - minX) * sx;
        nx = p.x * (1 - blend) + evenX * blend;
      }
    }
    return { x: nx, y: ny, pressure: p.pressure };
  });
}

/** Gently corrects slight tilt on near-vertical stems (helps 'A', 'B', 'H', 'I', 'T', 'l') */
function straightenSlant(points: CanvasPoint[]): CanvasPoint[] {
  if (points.length < 4) return points;
  const first = points[0];
  const last = points[points.length - 1];
  const dx = last.x - first.x;
  const dy = last.y - first.y;
  const len = Math.hypot(dx, dy);
  if (len < 16) return points;

  // Check if nearly vertical (within 11 deg) and reasonably straight
  const angleFromVert = Math.abs(Math.atan2(dx, Math.abs(dy)) * (180 / Math.PI));
  if (angleFromVert > 11) return points;

  let maxDev = 0;
  for (const p of points) {
    const num = Math.abs(dy * p.x - dx * p.y + last.x * first.y - last.y * first.x);
    const d = num / len;
    if (d > maxDev) maxDev = d;
  }
  if (maxDev / len > 0.08) return points;

  const targetX = (first.x + last.x) / 2;
  return points.map((p) => ({
    x: p.x * 0.3 + targetX * 0.7,
    y: p.y,
    pressure: p.pressure,
  }));
}

/** Main entry: beautifies handwritten ink stroke without destroying natural feel */
export function beautifyHandwritingStroke(stroke: CanvasStroke): CanvasStroke {
  if (stroke.tool !== 'pen' || stroke.points.length < 5) return stroke;

  let pts = smoothInkPoints(stroke.points, 2);
  pts = straightenSlant(pts);
  pts = balanceStackedLobes(pts);

  return {
    ...stroke,
    points: pts,
  };
}

/**
 * Forces highlighter strokes into crisp, textbook ruler-straight lines when roughly
 * linear, with exact horizontal/vertical/45° snapping and uniform thickness.
 */
export function straightenHighlighterStroke(stroke: CanvasStroke): CanvasStroke {
  if (stroke.tool !== 'highlighter' || stroke.points.length < 3) return stroke;
  const pts = stroke.points;
  const first = pts[0];
  const last = pts[pts.length - 1];
  const chord = dist(first, last);
  if (chord < 18) return stroke;

  let maxDev = 0;
  for (const p of pts) {
    const dx = last.x - first.x;
    const dy = last.y - first.y;
    const d = Math.abs(dy * p.x - dx * p.y + last.x * first.y - last.y * first.x) / chord;
    if (d > maxDev) maxDev = d;
  }

  // Generous ruler tolerance for highlighter so marks always look neat and flat
  if (maxDev > Math.max(12, chord * 0.14)) return stroke;

  const angle = Math.atan2(last.y - first.y, last.x - first.x);
  const deg = angle * (180 / Math.PI);
  const snappedDeg = Math.round(deg / 45) * 45;
  const useSnap = Math.abs(deg - snappedDeg) <= 12;
  const endRad = useSnap ? (snappedDeg * Math.PI) / 180 : angle;

  return {
    ...stroke,
    points: [
      { x: first.x, y: first.y },
      {
        x: first.x + Math.cos(endRad) * chord,
        y: first.y + Math.sin(endRad) * chord,
      },
    ],
  };
}
