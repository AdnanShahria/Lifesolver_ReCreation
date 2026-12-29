import type { CanvasPoint, CanvasStroke, CanvasTextBox } from '../../types';

export function distToSegmentSq(p: CanvasPoint, a: CanvasPoint, b: CanvasPoint): number {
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

export function pointInPolygon(pt: CanvasPoint, poly: CanvasPoint[]): boolean {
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

export function getStrokesBounds(strokes: CanvasStroke[], textBoxes: CanvasTextBox[] = []) {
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

export function snapLineAngle(first: CanvasPoint, last: CanvasPoint): CanvasPoint {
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

export function trySnapShape(stroke: CanvasStroke): CanvasStroke {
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

/**
 * Detects a Katakati / GoodNotes-style rapid back-and-forth or looping scribble
 * stroke inside a compact bounding box. Conservative thresholds prevent false
 * positives on normal handwriting such as 'm', 'w', '3', or cursive loops.
 */
export function isKatakatiScribble(stroke: CanvasStroke): boolean {
  if (stroke.tool !== 'pen') return false;
  const pts = stroke.points;
  if (!pts || pts.length < 12) return false;

  // Resample lightly to ignore micro-jitter segments (< 4px)
  const clean: CanvasPoint[] = [pts[0]];
  let pathLength = 0;
  for (let i = 1; i < pts.length; i++) {
    const prev = clean[clean.length - 1];
    const curr = pts[i];
    const d = Math.hypot(curr.x - prev.x, curr.y - prev.y);
    if (d >= 4) {
      clean.push(curr);
      pathLength += d;
    }
  }
  if (clean.length < 8 || pathLength < 110) return false;

  let minX = Infinity;
  let minY = Infinity;
  let maxX = -Infinity;
  let maxY = -Infinity;
  for (const p of clean) {
    if (p.x < minX) minX = p.x;
    if (p.y < minY) minY = p.y;
    if (p.x > maxX) maxX = p.x;
    if (p.y > maxY) maxY = p.y;
  }

  const bw = maxX - minX;
  const bh = maxY - minY;
  const diag = Math.hypot(bw, bh);
  if (diag < 18) return false;

  // Scribbles pack a long path into a compact bounding box.
  const density = pathLength / diag;
  if (density < 2.8) return false;

  // Count sharp direction reversals (>= 115°) and dominant-axis sign flips.
  let sharpReversals = 0;
  let prevDx = 0;
  let prevDy = 0;
  let axisFlipsX = 0;
  let axisFlipsY = 0;
  let lastSignX = 0;
  let lastSignY = 0;

  for (let i = 1; i < clean.length; i++) {
    const dx = clean[i].x - clean[i - 1].x;
    const dy = clean[i].y - clean[i - 1].y;
    const len = Math.hypot(dx, dy);
    if (len < 4) continue;

    if (prevDx !== 0 || prevDy !== 0) {
      const prevLen = Math.hypot(prevDx, prevDy);
      const cos = (dx * prevDx + dy * prevDy) / (len * prevLen);
      // cos <= -0.4226 corresponds to >= 115° turn
      if (cos <= -0.42) {
        sharpReversals += 1;
      }
    }

    if (Math.abs(dx) >= 3) {
      const s = dx > 0 ? 1 : -1;
      if (lastSignX !== 0 && s !== lastSignX) axisFlipsX += 1;
      lastSignX = s;
    }
    if (Math.abs(dy) >= 3) {
      const s = dy > 0 ? 1 : -1;
      if (lastSignY !== 0 && s !== lastSignY) axisFlipsY += 1;
      lastSignY = s;
    }

    prevDx = dx;
    prevDy = dy;
  }

  const dominantAxisFlips = Math.max(axisFlipsX, axisFlipsY);
  const totalReversals = Math.max(sharpReversals, dominantAxisFlips);

  // Require >= 4 reversals AND either compact area with dense turns or >= 5 sharp reversals
  if (totalReversals >= 4 && density >= 3.1) return true;
  if (sharpReversals >= 4 && density >= 2.8) return true;
  if (axisFlipsX >= 4 && axisFlipsY >= 3 && density >= 2.8) return true;
  return false;
}

/**
 * Returns IDs of existing strokes intersected by a scribble gesture.
 */
export function findScribbleIntersectedStrokeIds(
  scribble: CanvasStroke,
  strokes: CanvasStroke[],
): string[] {
  const sp = scribble.points;
  if (sp.length < 2 || strokes.length === 0) return [];

  const pad = Math.max(10, (scribble.size || 3) * 2.5);
  let sMinX = Infinity;
  let sMinY = Infinity;
  let sMaxX = -Infinity;
  let sMaxY = -Infinity;
  for (const p of sp) {
    if (p.x < sMinX) sMinX = p.x;
    if (p.y < sMinY) sMinY = p.y;
    if (p.x > sMaxX) sMaxX = p.x;
    if (p.y > sMaxY) sMaxY = p.y;
  }
  sMinX -= pad;
  sMinY -= pad;
  sMaxX += pad;
  sMaxY += pad;

  const hitIds: string[] = [];

  for (const target of strokes) {
    if (target.id === scribble.id) continue;
    const tp = target.points;
    if (!tp || tp.length === 0) continue;

    // Quick bounding-box rejection
    let tMinX = Infinity;
    let tMinY = Infinity;
    let tMaxX = -Infinity;
    let tMaxY = -Infinity;
    for (const p of tp) {
      if (p.x < tMinX) tMinX = p.x;
      if (p.y < tMinY) tMinY = p.y;
      if (p.x > tMaxX) tMaxX = p.x;
      if (p.y > tMaxY) tMaxY = p.y;
    }
    if (tMaxX < sMinX || tMinX > sMaxX || tMaxY < sMinY || tMinY > sMaxY) {
      continue;
    }

    const threshold = Math.max(12, ((target.size || 3) + (scribble.size || 3)) * 1.4);
    const thresholdSq = threshold * threshold;
    let intersected = false;

    for (let i = 0; i < tp.length && !intersected; i++) {
      const p = tp[i];
      if (p.x < sMinX || p.x > sMaxX || p.y < sMinY || p.y > sMaxY) continue;
      for (let j = 0; j < sp.length; j += 2) {
        const a = sp[j];
        const b = sp[Math.min(j + 1, sp.length - 1)];
        if (distToSegmentSq(p, a, b) <= thresholdSq) {
          intersected = true;
          break;
        }
      }
    }

    // Fallback: check scribble vertices against target segments (handles long straight lines)
    if (!intersected) {
      for (let j = 0; j < sp.length && !intersected; j += 2) {
        const p = sp[j];
        if (p.x < tMinX - threshold || p.x > tMaxX + threshold || p.y < tMinY - threshold || p.y > tMaxY + threshold) {
          continue;
        }
        for (let i = 0; i < tp.length; i++) {
          const a = tp[i];
          const b = tp[Math.min(i + 1, tp.length - 1)];
          if (distToSegmentSq(p, a, b) <= thresholdSq) {
            intersected = true;
            break;
          }
        }
      }
    }

    if (intersected) {
      hitIds.push(target.id);
    }
  }

  return hitIds;
}
