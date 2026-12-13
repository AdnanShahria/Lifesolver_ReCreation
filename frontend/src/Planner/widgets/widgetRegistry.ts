export type PlannerWidgetId =
  | 'running-focus'
  | 'task-pulse'
  | 'eisenhower-mini'
  | 'seven-day-load'
  | 'orbitmail-digest';

export type PlannerWidgetCategory = 'running' | 'architecture' | 'analytics' | 'orbitmail';

export interface PlannerWidgetDefinition {
  id: PlannerWidgetId;
  title: string;
  description: string;
  category: PlannerWidgetCategory;
  defaultEnabled: boolean;
}

export const PLANNER_WIDGET_REGISTRY: PlannerWidgetDefinition[] = [
  {
    id: 'running-focus',
    title: 'Running Focus Timer',
    description: 'Non-blocking Pomodoro timer synced to any active task.',
    category: 'running',
    defaultEnabled: true
  },
  {
    id: 'task-pulse',
    title: 'Architecture Pulse',
    description: 'Live counters across Pending, Overdue, Today, Tomorrow, 7-Day & Inbox.',
    category: 'architecture',
    defaultEnabled: true
  },
  {
    id: 'eisenhower-mini',
    title: 'Eisenhower Radar',
    description: '2×2 urgency-importance heatmap with 1-click Matrix jump.',
    category: 'analytics',
    defaultEnabled: true
  },
  {
    id: 'seven-day-load',
    title: 'Next 7 Days Load',
    description: '7-day workload bars; click any day to filter tasks.',
    category: 'analytics',
    defaultEnabled: true
  },
  {
    id: 'orbitmail-digest',
    title: 'OrbitMail Integration',
    description: 'Provider status, alert queue & 1-click digest dispatch.',
    category: 'orbitmail',
    defaultEnabled: true
  }
];

const WIDGETS_STORAGE_KEY = 'lifesolver.planner.widgets.enabled';

export function loadEnabledWidgetIds(): PlannerWidgetId[] {
  const defaults = PLANNER_WIDGET_REGISTRY.filter((w) => w.defaultEnabled).map((w) => w.id);
  try {
    const raw = localStorage.getItem(WIDGETS_STORAGE_KEY);
    if (!raw) return defaults;
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return defaults;
    const valid = new Set(PLANNER_WIDGET_REGISTRY.map((w) => w.id));
    return parsed.filter((id): id is PlannerWidgetId => valid.has(id));
  } catch {
    return defaults;
  }
}

export function saveEnabledWidgetIds(ids: PlannerWidgetId[]): void {
  try {
    localStorage.setItem(WIDGETS_STORAGE_KEY, JSON.stringify(ids));
  } catch {
    // ignore storage errors
  }
}
