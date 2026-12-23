const ISO_DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

// ── Date Helpers ─────────────────────────────────────
export function resolveTodayIso(raw?: string | null): string {
  if (raw && ISO_DATE_RE.test(raw.trim())) {
    return raw.trim();
  }
  return new Date().toISOString().slice(0, 10);
}

export function addDaysToIso(isoDate: string, days: number): string {
  const clean = isoDate.slice(0, 10);
  if (!ISO_DATE_RE.test(clean)) {
    const d = new Date();
    d.setUTCDate(d.getUTCDate() + days);
    return d.toISOString().slice(0, 10);
  }
  const [year, month, day] = clean.split('-').map(Number);
  const utc = new Date(Date.UTC(year, month - 1, day + days));
  return utc.toISOString().slice(0, 10);
}

export function computeNextOccurrenceDate(baseIso: string, rule: string): string | null {
  const cleanBase = baseIso.slice(0, 10);
  if (!ISO_DATE_RE.test(cleanBase)) return null;

  const normalizedRule = rule.trim().toLowerCase();
  if (!normalizedRule || normalizedRule === 'none') return null;

  const [year, month, day] = cleanBase.split('-').map(Number);

  switch (normalizedRule) {
    case 'daily':
      return addDaysToIso(cleanBase, 1);

    case 'weekdays': {
      let offset = 1;
      while (offset <= 7) {
        const candidate = addDaysToIso(cleanBase, offset);
        const [cy, cm, cd] = candidate.split('-').map(Number);
        const dow = new Date(Date.UTC(cy, cm - 1, cd)).getUTCDay();
        if (dow !== 0 && dow !== 6) {
          return candidate;
        }
        offset++;
      }
      return addDaysToIso(cleanBase, 1);
    }

    case 'weekly':
      return addDaysToIso(cleanBase, 7);

    case 'biweekly':
      return addDaysToIso(cleanBase, 14);

    case 'monthly': {
      // month is 1-based; month index for next month is `month`
      const lastDayOfTargetMonth = new Date(Date.UTC(year, month + 1, 0)).getUTCDate();
      const clampedDay = Math.min(day, lastDayOfTargetMonth);
      return new Date(Date.UTC(year, month, clampedDay)).toISOString().slice(0, 10);
    }

    case 'yearly': {
      const lastDayOfTargetMonth = new Date(Date.UTC(year + 1, month, 0)).getUTCDate();
      const clampedDay = Math.min(day, lastDayOfTargetMonth);
      return new Date(Date.UTC(year + 1, month - 1, clampedDay)).toISOString().slice(0, 10);
    }

    default:
      return null;
  }
}
