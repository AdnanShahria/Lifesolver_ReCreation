import React from 'react';
import { useSortable } from '@dnd-kit/sortable';
import { CSS } from '@dnd-kit/utilities';
import { Copy, GripVertical, MessageSquare, Star, Trash2 } from 'lucide-react';
import { cx } from '@/utils/cx';
import { IDB_MEDIA_PREFIX } from '../../utils/studyCache';
import type { StudyPageData } from '../../types';

export interface SortableOutlinePageItemProps {
  page: StudyPageData;
  idx: number;
  isCurr: boolean;
  darkBackdrop: boolean;
  darkPaper: boolean;
  pagesLength: number;
  onSelect: () => void;
  onToggleBookmark: () => void;
  onDuplicate: () => void;
  onDelete: () => void;
}

export const SortableOutlinePageItem: React.FC<SortableOutlinePageItemProps> = ({
  page,
  idx,
  isCurr,
  darkBackdrop,
  darkPaper,
  pagesLength,
  onSelect,
  onToggleBookmark,
  onDuplicate,
  onDelete,
}) => {
  const {
    attributes,
    listeners,
    setNodeRef,
    transform,
    transition,
    isDragging,
  } = useSortable({ id: page.id });

  const style: React.CSSProperties = {
    transform: CSS.Transform.toString(transform),
    transition,
    opacity: isDragging ? 0.65 : 1,
    zIndex: isDragging ? 20 : undefined,
  };

  const thumbUrl = page.images[0]?.dataUrl;

  return (
    <div
      ref={setNodeRef}
      style={style}
      onClick={onSelect}
      className={cx(
        'group relative flex items-center gap-2 rounded-xl border p-2 cursor-pointer transition-all',
        isCurr
          ? 'border-[#1d63ff] bg-[#1d63ff]/15 shadow-xs'
          : darkBackdrop
            ? 'border-white/10 bg-white/3 hover:bg-white/8'
            : 'border-slate-200 bg-slate-50 hover:bg-slate-100',
        isDragging && 'shadow-2xl ring-2 ring-blue-500/50',
      )}
    >
      {/* Drag Handle */}
      <button
        type="button"
        {...attributes}
        {...listeners}
        onClick={(e) => e.stopPropagation()}
        title="Drag to reorder page"
        className="flex size-5 shrink-0 cursor-grab items-center justify-center rounded opacity-45 hover:opacity-100 active:cursor-grabbing touch-none"
      >
        <GripVertical className="size-3.5" />
      </button>

      {/* Thumbnail */}
      <div className="relative h-14 w-10 shrink-0 overflow-hidden rounded-md border border-white/15 bg-white">
        {thumbUrl && !thumbUrl.startsWith(IDB_MEDIA_PREFIX) ? (
          <img
            src={thumbUrl}
            alt={`Page ${idx + 1}`}
            className={cx(
              'h-full w-full object-cover',
              darkPaper && page.pdfPageNumber && 'invert hue-rotate-180',
            )}
          />
        ) : (
          <div
            className={cx(
              'flex h-full w-full items-center justify-center text-[10px] font-bold',
              darkPaper ? 'bg-[#111318] text-slate-400' : 'bg-white text-slate-400',
            )}
          >
            {idx + 1}
          </div>
        )}
      </div>

      <div className="min-w-0 flex-1">
        <div className="flex items-center gap-1.5">
          <span className="truncate text-xs font-semibold">
            {page.outlineTitle || `Page ${idx + 1}`}
          </span>
        </div>
        <div className="mt-0.5 flex items-center gap-2 text-[10px] opacity-70 tabular-nums">
          <span>{page.strokes.length} strokes</span>
          {(page.comments?.length ?? 0) > 0 && (
            <span className="inline-flex items-center gap-0.5 text-amber-400">
              <MessageSquare className="size-2.5" />
              {page.comments?.length}
            </span>
          )}
        </div>
      </div>

      {/* Page Quick Actions */}
      <div className="flex flex-col items-center gap-1">
        <button
          type="button"
          title={page.isBookmarked ? 'Unbookmark' : 'Bookmark'}
          onClick={(e) => {
            e.stopPropagation();
            onToggleBookmark();
          }}
          className={cx(
            'rounded p-0.5 transition-colors',
            page.isBookmarked ? 'text-amber-400' : 'opacity-40 hover:opacity-100',
          )}
        >
          <Star className={cx('size-3.5', page.isBookmarked && 'fill-current')} />
        </button>
        <div className="hidden group-hover:flex items-center gap-0.5">
          <button
            type="button"
            title="Duplicate page"
            onClick={(e) => {
              e.stopPropagation();
              onDuplicate();
            }}
            className="rounded p-0.5 opacity-70 hover:opacity-100"
          >
            <Copy className="size-3" />
          </button>
          {pagesLength > 1 && (
            <button
              type="button"
              title="Delete page"
              onClick={(e) => {
                e.stopPropagation();
                onDelete();
              }}
              className="rounded p-0.5 text-rose-400 hover:bg-rose-500/20"
            >
              <Trash2 className="size-3" />
            </button>
          )}
        </div>
      </div>
    </div>
  );
};
