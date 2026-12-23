import React from 'react';
import {
  Calendar,
  Flag,
  Tag,
  Inbox,
  MoreHorizontal,
  SendHorizontal,
  Image as ImageIcon,
  FileCode2,
  StickyNote,
  Maximize2,
  Settings2,
  Mic,
  Check,
  X,
  Plus,
  Minus,
} from 'lucide-react';
import type { PriorityLevel } from '../../../types';
import { getIsoDate } from '../../../hooks/usePlanner';
import type { QuickAddOptionId } from '../quickAddOptions';

export type ActivePopover =
  | 'date'
  | 'priority'
  | 'tag'
  | 'list'
  | 'image'
  | 'template'
  | 'more'
  | null;

export const PRIORITY_MENU_ITEMS: Array<{
  id: PriorityLevel;
  label: string;
  colorHex: string;
}> = [
  { id: 'urgent', label: 'High Priority', colorHex: '#E03131' },
  { id: 'high', label: 'Medium Priority', colorHex: '#FFB000' },
  { id: 'low', label: 'Low Priority', colorHex: '#4D6BFE' },
  { id: 'none', label: 'No Priority', colorHex: '#71717A' }
];

export function getPriorityColor(priority: PriorityLevel): string {
  if (priority === 'urgent') return '#E03131';
  if (priority === 'high') return '#FFB000';
  if (priority === 'low' || priority === 'medium') return '#4D6BFE';
  return '#71717A';
}

export function formatDateChipLabel(isoDate: string): string {
  if (!isoDate) return '';
  const today = getIsoDate(0);
  const tomorrow = getIsoDate(1);
  if (isoDate === today) return 'Today';
  if (isoDate === tomorrow) return 'Tomorrow';
  try {
    const parts = isoDate.split('-').map((n) => parseInt(n, 10));
    if (parts.length === 3 && !parts.some(Number.isNaN)) {
      const d = new Date(parts[0], parts[1] - 1, parts[2]);
      return d.toLocaleDateString('en-US', { month: 'short', day: 'numeric' });
    }
  } catch {
    // fallback
  }
  return isoDate;
}

export function renderOptionGlyph(
  id: QuickAddOptionId,
  className = 'size-[18px]',
  color?: string
) {
  switch (id) {
    case 'date':
      return <Calendar className={className} style={color ? { color } : undefined} />;
    case 'priority':
      return (
        <Flag
          className={className}
          style={color ? { color, fill: color !== '#71717A' ? color : 'transparent' } : undefined}
        />
      );
    case 'tag':
      return <Tag className={className} />;
    case 'list':
      return <Inbox className={className} />;
    case 'image':
      return <ImageIcon className={className} />;
    case 'template':
      return <FileCode2 className={className} />;
    case 'convert_note':
      return <StickyNote className={className} />;
    case 'fullscreen':
      return <Maximize2 className={className} />;
  }
}

