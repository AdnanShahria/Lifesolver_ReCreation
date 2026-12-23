import React from 'react';
import { useSortable } from '@dnd-kit/sortable';
import { CSS } from '@dnd-kit/utilities';
import { ChevronDown, ChevronUp, Menu, Minus, Plus } from 'lucide-react';
import { cx } from '@/utils/cx';
import type { QuickAddOptionId } from '../quickAddOptions';
import { QUICK_ADD_OPTION_META } from '../quickAddOptions';
import { renderOptionGlyph } from './mobileQuickAddHelpers';

export interface SortableOptionRowProps {
  id: QuickAddOptionId;
  mode: 'active' | 'inactive';
  index: number;
  totalCount: number;
  onToggle: (id: QuickAddOptionId) => void;
  onMoveStep: (index: number, delta: -1 | 1) => void;
}

export const SortableOptionRow: React.FC<SortableOptionRowProps> = ({
  id,
  mode,
  index,
  totalCount,
  onToggle,
  onMoveStep
}) => {
  const meta = QUICK_ADD_OPTION_META[id];
  const {
    attributes,
    listeners,
    setNodeRef,
    transform,
    transition,
    isDragging
  } = useSortable({ id });

  const style: React.CSSProperties = {
    transform: CSS.Transform.toString(transform),
    transition
  };

  const isLocked = mode === 'active' && meta.locked;

  return (
    <div
      ref={setNodeRef}
      style={style}
      className={cx(
        'flex min-h-12 items-center justify-between gap-3 px-4 py-2 bg-background-primary-default dark:bg-[#141416]',
        isDragging && 'z-20 rounded-xl shadow-lg ring-1 ring-[#4D6BFE]/40 opacity-95'
      )}
    >
      <div className="flex items-center gap-3 min-w-0">
        <button
          type="button"
          disabled={isLocked}
          onClick={() => onToggle(id)}
          aria-label={
            isLocked
              ? `${meta.label} is locked`
              : mode === 'active'
              ? `Remove ${meta.label} from toolbar`
              : `Add ${meta.label} to toolbar`
          }
          className={cx(
            'flex size-11 -ml-2.5 items-center justify-center rounded-full shrink-0 transition-transform active:scale-90',
            isLocked && 'cursor-not-allowed'
          )}
        >
          {mode === 'active' ? (
            <span
              className={cx(
                'flex size-5 items-center justify-center rounded-full text-white',
                isLocked ? 'bg-zinc-400 dark:bg-zinc-600' : 'bg-[#E03131]'
              )}
            >
              <Minus className="size-3 stroke-[2.75]" />
            </span>
          ) : (
            <span className="flex size-5 items-center justify-center rounded-full bg-emerald-500 text-white">
              <Plus className="size-3 stroke-[2.75]" />
            </span>
          )}
        </button>

        <span className="text-text-secondary shrink-0">
          {renderOptionGlyph(id, 'size-[18px]')}
        </span>

        <span className="text-[15px] font-medium text-text-primary truncate">
          {meta.label}
        </span>
      </div>

      <div className="flex items-center gap-0.5 shrink-0">
        <button
          type="button"
          disabled={index === 0}
          onClick={() => onMoveStep(index, -1)}
          aria-label={`Move ${meta.label} up`}
          className="flex size-9 items-center justify-center rounded-lg text-text-tertiary hover:text-text-primary disabled:opacity-25"
        >
          <ChevronUp className="size-4" />
        </button>
        <button
          type="button"
          disabled={index === totalCount - 1}
          onClick={() => onMoveStep(index, 1)}
          aria-label={`Move ${meta.label} down`}
          className="flex size-9 items-center justify-center rounded-lg text-text-tertiary hover:text-text-primary disabled:opacity-25"
        >
          <ChevronDown className="size-4" />
        </button>
        <button
          type="button"
          aria-label={`Drag to reorder ${meta.label}`}
          className="flex size-11 -mr-2 items-center justify-center rounded-lg text-text-tertiary touch-none cursor-grab active:cursor-grabbing hover:text-text-primary"
          {...attributes}
          {...listeners}
        >
          <Menu className="size-4" />
        </button>
      </div>
    </div>
  );
};

