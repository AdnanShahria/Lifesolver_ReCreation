import type { PriorityLevel, TaskStatus } from '../../types';
import { formatDueDateLabel, getIsoDate } from '../../hooks/usePlanner';

export interface StatusColumnConfig {
  id: TaskStatus;
  title: string;
  dotColor: string;
}

export const STATUS_COLUMNS: StatusColumnConfig[] = [
  { id: 'todo', title: 'To Do', dotColor: 'bg-slate-400' },
  { id: 'in_progress', title: 'In Progress', dotColor: 'bg-sky-500' },
  { id: 'done', title: 'Done', dotColor: 'bg-emerald-500' },
  { id: 'wont_do', title: "Won't Do", dotColor: 'bg-slate-500' }
];

export function formatShortCardDate(dateStr?: string): {
  label: string;
  isOverdue: boolean;
  isToday: boolean;
} {
  if (!dateStr) return { label: '', isOverdue: false, isToday: false };
  const meta = formatDueDateLabel(dateStr);
  try {
    const parts = dateStr.split('-');
    if (parts.length === 3 && meta.isOverdue) {
      const d = new Date(
        parseInt(parts[0], 10),
        parseInt(parts[1], 10) - 1,
        parseInt(parts[2], 10)
      );
      return {
        label: d.toLocaleDateString('en-US', { month: 'short', day: 'numeric' }),
        isOverdue: true,
        isToday: false
      };
    }
  } catch {
    // fallback
  }
  return { label: meta.label, isOverdue: meta.isOverdue, isToday: meta.isToday };
}

export const getPriorityStyle = (priority: PriorityLevel) => {
  switch (priority) {
    case 'urgent':
      return {
        border: 'border-l-[#E03131]',
        badge: 'bg-status-rose-background text-status-rose-text',
        completedBg: 'bg-[#E03131]',
        ring: 'border-[#E03131] hover:bg-red-500/10'
      };
    case 'high':
      return {
        border: 'border-l-[#FFB000]',
        badge: 'bg-status-orange-background text-status-orange-text',
        completedBg: 'bg-[#FFB000]',
        ring: 'border-[#FFB000] hover:bg-amber-500/10'
      };
    case 'medium':
      return {
        border: 'border-l-[#4772FA]',
        badge: 'bg-status-blue-background text-status-blue-text',
        completedBg: 'bg-[#4772FA]',
        ring: 'border-[#4772FA] hover:bg-blue-500/10'
      };
    case 'low':
      return {
        border: 'border-l-sky-400',
        badge: 'bg-status-blue-background text-status-blue-text',
        completedBg: 'bg-sky-500',
        ring: 'border-sky-400 hover:bg-sky-500/10'
      };
    case 'none':
    default:
      return {
        border: 'border-l-transparent',
        badge: 'bg-background-tertiary-default text-text-secondary',
        completedBg: 'bg-accent-600',
        ring: 'border-border-checkbox-default hover:border-border-checkbox-hover'
      };
  }
};
