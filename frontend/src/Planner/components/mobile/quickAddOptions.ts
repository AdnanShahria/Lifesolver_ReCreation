export type QuickAddOptionId =
  | 'date'
  | 'priority'
  | 'tag'
  | 'list'
  | 'image'
  | 'template'
  | 'convert_note'
  | 'fullscreen';

export interface QuickAddOptionMeta {
  id: QuickAddOptionId;
  label: string;
  locked: boolean;
}

export interface QuickAddMobileConfig {
  active: QuickAddOptionId[];
  inactive: QuickAddOptionId[];
}

export const QUICK_ADD_MOBILE_STORAGE_KEY = 'lifesolver.planner.mobile.quickadd.options';

export const DEFAULT_ACTIVE_OPTIONS: QuickAddOptionId[] = [
  'date',
  'priority',
  'tag',
  'list'
];

export const DEFAULT_INACTIVE_OPTIONS: QuickAddOptionId[] = [
  'image',
  'template',
  'convert_note',
  'fullscreen'
];

export const QUICK_ADD_OPTION_META: Record<QuickAddOptionId, QuickAddOptionMeta> = {
  date: { id: 'date', label: 'Date', locked: true },
  priority: { id: 'priority', label: 'Priority', locked: false },
  tag: { id: 'tag', label: 'Tag', locked: false },
  list: { id: 'list', label: 'List', locked: false },
  image: { id: 'image', label: 'Image', locked: false },
  template: { id: 'template', label: 'Template', locked: false },
  convert_note: { id: 'convert_note', label: 'Convert to Note', locked: false },
  fullscreen: { id: 'fullscreen', label: 'Full-Screen', locked: false }
};

const ALL_OPTION_IDS: QuickAddOptionId[] = [
  ...DEFAULT_ACTIVE_OPTIONS,
  ...DEFAULT_INACTIVE_OPTIONS
];

function isQuickAddOptionId(val: unknown): val is QuickAddOptionId {
  return typeof val === 'string' && ALL_OPTION_IDS.includes(val as QuickAddOptionId);
}

function getDefaultConfig(): QuickAddMobileConfig {
  return {
    active: [...DEFAULT_ACTIVE_OPTIONS],
    inactive: [...DEFAULT_INACTIVE_OPTIONS]
  };
}

/**
 * Loads persisted mobile quick-add toolbar configuration from localStorage,
 * ensuring locked options remain active and all known options appear once.
 */
export function loadQuickAddMobileConfig(): QuickAddMobileConfig {
  try {
    const raw = localStorage.getItem(QUICK_ADD_MOBILE_STORAGE_KEY);
    if (!raw) return getDefaultConfig();
    const parsed = JSON.parse(raw) as { active?: unknown; inactive?: unknown };
    const seen = new Set<QuickAddOptionId>();

    const active: QuickAddOptionId[] = [];
    if (Array.isArray(parsed?.active)) {
      for (const item of parsed.active) {
        if (isQuickAddOptionId(item) && !seen.has(item)) {
          seen.add(item);
          active.push(item);
        }
      }
    }

    // Enforce locked 'date' option in active list
    if (!seen.has('date')) {
      seen.add('date');
      active.unshift('date');
    }

    const inactive: QuickAddOptionId[] = [];
    if (Array.isArray(parsed?.inactive)) {
      for (const item of parsed.inactive) {
        if (isQuickAddOptionId(item) && !seen.has(item)) {
          seen.add(item);
          inactive.push(item);
        }
      }
    }

    // Append any newly introduced options that were missing from storage
    for (const id of ALL_OPTION_IDS) {
      if (!seen.has(id)) {
        seen.add(id);
        inactive.push(id);
      }
    }

    return { active, inactive };
  } catch {
    return getDefaultConfig();
  }
}

export function saveQuickAddMobileConfig(config: QuickAddMobileConfig): void {
  try {
    localStorage.setItem(QUICK_ADD_MOBILE_STORAGE_KEY, JSON.stringify(config));
  } catch {
    // Ignore storage quota or private browsing errors
  }
}

/**
 * Moves an option between active and inactive lists unless it is locked.
 */
export function toggleQuickAddOption(
  config: QuickAddMobileConfig,
  id: QuickAddOptionId
): QuickAddMobileConfig {
  const meta = QUICK_ADD_OPTION_META[id];
  if (config.active.includes(id)) {
    if (meta.locked) return config;
    return {
      active: config.active.filter((item) => item !== id),
      inactive: [...config.inactive, id]
    };
  }
  if (config.inactive.includes(id)) {
    return {
      active: [...config.active, id],
      inactive: config.inactive.filter((item) => item !== id)
    };
  }
  return config;
}

/**
 * Reorders an item within either the active or inactive quick-add list.
 */
export function reorderQuickAddOption(
  config: QuickAddMobileConfig,
  list: 'active' | 'inactive',
  fromIndex: number,
  toIndex: number
): QuickAddMobileConfig {
  const source = [...config[list]];
  if (
    fromIndex < 0 ||
    toIndex < 0 ||
    fromIndex >= source.length ||
    toIndex >= source.length ||
    fromIndex === toIndex
  ) {
    return config;
  }
  const [moved] = source.splice(fromIndex, 1);
  source.splice(toIndex, 0, moved);
  return {
    ...config,
    [list]: source
  };
}

// ── Calendar & Sanitization Helpers ───────────────────────────────

export function parseIsoDateLocal(iso: string): Date {
  const parts = iso.split('-').map((n) => parseInt(n, 10));
  if (parts.length === 3 && !parts.some(Number.isNaN)) {
    return new Date(parts[0], parts[1] - 1, parts[2]);
  }
  return new Date();
}

export function formatIsoDateLocal(date: Date): string {
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

export function shiftIsoDate(iso: string, days: number): string {
  const d = parseIsoDateLocal(iso);
  d.setDate(d.getDate() + days);
  return formatIsoDateLocal(d);
}

export interface WeekDayCell {
  iso: string;
  dayShort: string;
  dayNum: number;
  monthName: string;
  isToday: boolean;
}

export function getWeekDays(anchorDate: string): WeekDayCell[] {
  const anchor = parseIsoDateLocal(anchorDate);
  const sunday = new Date(anchor);
  sunday.setDate(anchor.getDate() - anchor.getDay());

  const todayIso = formatIsoDateLocal(new Date());
  const cells: WeekDayCell[] = [];

  for (let i = 0; i < 7; i++) {
    const d = new Date(sunday);
    d.setDate(sunday.getDate() + i);
    const iso = formatIsoDateLocal(d);
    cells.push({
      iso,
      dayShort: d.toLocaleDateString('en-US', { weekday: 'short' }),
      dayNum: d.getDate(),
      monthName: d.toLocaleDateString('en-US', { month: 'long' }),
      isToday: iso === todayIso
    });
  }

  return cells;
}

export function getMonthTitle(iso: string): string {
  const d = parseIsoDateLocal(iso);
  return d.toLocaleDateString('en-US', { month: 'long' });
}

/**
 * Validates and normalizes an external image URL, allowing only http/https schemes.
 */
export function sanitizeImageUrl(raw: string): string | null {
  const trimmed = raw.trim();
  if (!trimmed) return null;
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') {
      return null;
    }
    return parsed.toString();
  } catch {
    return null;
  }
}
