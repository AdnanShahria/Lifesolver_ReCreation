import React from 'react';
import { AnimatePresence, motion } from 'motion/react';
import {
  Archive,
  ArchiveRestore,
  BookmarkCheck,
  Pin,
  RotateCcw,
  Trash2,
  X,
} from 'lucide-react';
import type { BatchNoteAction } from '../types';

export interface MindBatchDockProps {
  selectedCount: number;
  isTrashView: boolean;
  isArchivedView: boolean;
  isPending?: boolean;
  onAction: (action: BatchNoteAction, data?: Record<string, unknown>) => void;
  onClearSelection: () => void;
}

/**
 * Bencho-style spring-animated floating action dock for Mind multi-note batch operations.
 */
export const MindBatchDock: React.FC<MindBatchDockProps> = ({
  selectedCount,
  isTrashView,
  isArchivedView,
  isPending = false,
  onAction,
  onClearSelection,
}) => {
  return (
    <AnimatePresence>
      {selectedCount > 0 && (
        <motion.div
          initial={{ opacity: 0, y: 28, scale: 0.94, filter: 'blur(4px)' }}
          animate={{ opacity: 1, y: 0, scale: 1, filter: 'blur(0px)' }}
          exit={{ opacity: 0, y: 24, scale: 0.95, filter: 'blur(3px)' }}
          transition={{ type: 'spring', stiffness: 460, damping: 32 }}
          className="fixed bottom-20 left-1/2 z-40 flex w-[calc(100vw-24px)] max-w-2xl -translate-x-1/2 flex-wrap items-center justify-center gap-1.5 rounded-2xl border border-border-button-default bg-background-primary-default/95 px-3 py-2.5 shadow-sidebar backdrop-blur-xl md:bottom-5 sm:w-auto sm:justify-start sm:gap-2"
        >
          <div className="flex items-center gap-2 pe-2 border-e border-separator-border">
            <span className="inline-flex size-6 items-center justify-center rounded-full bg-accent-600 text-caption-1-semibold text-text-white tabular-nums">
              {selectedCount}
            </span>
            <span className="text-body-2-medium text-text-primary whitespace-nowrap">
              selected
            </span>
          </div>

          {!isTrashView ? (
            <>
              <button
                type="button"
                disabled={isPending}
                onClick={() => onAction('pin')}
                className="inline-flex items-center gap-1.5 rounded-xl bg-background-secondary-default px-2.5 py-1.5 text-caption-1-semibold text-text-primary transition-colors hover:bg-background-secondary-hover disabled:opacity-50"
              >
                <Pin className="size-3.5 text-accent-500" />
                <span>Pin</span>
              </button>

              <button
                type="button"
                disabled={isPending}
                onClick={() => onAction('important')}
                className="inline-flex items-center gap-1.5 rounded-xl bg-amber-500/12 px-2.5 py-1.5 text-caption-1-semibold text-amber-600 transition-colors hover:bg-amber-500/20 disabled:opacity-50 dark:text-amber-400"
              >
                <BookmarkCheck className="size-3.5" />
                <span>Important</span>
              </button>

              <button
                type="button"
                disabled={isPending}
                onClick={() => onAction(isArchivedView ? 'unarchive' : 'archive')}
                className="inline-flex items-center gap-1.5 rounded-xl bg-background-secondary-default px-2.5 py-1.5 text-caption-1-semibold text-text-primary transition-colors hover:bg-background-secondary-hover disabled:opacity-50"
              >
                {isArchivedView ? (
                  <ArchiveRestore className="size-3.5 text-sky-500" />
                ) : (
                  <Archive className="size-3.5 text-sky-500" />
                )}
                <span>{isArchivedView ? 'Unarchive' : 'Archive'}</span>
              </button>

              <button
                type="button"
                disabled={isPending}
                onClick={() => onAction('trash')}
                className="inline-flex items-center gap-1.5 rounded-xl bg-rose-500/12 px-2.5 py-1.5 text-caption-1-semibold text-rose-600 transition-colors hover:bg-rose-500/20 disabled:opacity-50 dark:text-rose-400"
              >
                <Trash2 className="size-3.5" />
                <span>Trash</span>
              </button>
            </>
          ) : (
            <>
              <button
                type="button"
                disabled={isPending}
                onClick={() => onAction('restore')}
                className="inline-flex items-center gap-1.5 rounded-xl bg-emerald-500/12 px-2.5 py-1.5 text-caption-1-semibold text-emerald-600 transition-colors hover:bg-emerald-500/20 disabled:opacity-50 dark:text-emerald-400"
              >
                <RotateCcw className="size-3.5" />
                <span>Restore</span>
              </button>

              <button
                type="button"
                disabled={isPending}
                onClick={() => onAction('delete')}
                className="inline-flex items-center gap-1.5 rounded-xl bg-rose-500/12 px-2.5 py-1.5 text-caption-1-semibold text-rose-600 transition-colors hover:bg-rose-500/20 disabled:opacity-50 dark:text-rose-400"
              >
                <Trash2 className="size-3.5" />
                <span>Delete Forever</span>
              </button>
            </>
          )}

          <button
            type="button"
            onClick={onClearSelection}
            title="Clear selection"
            className="ms-1 rounded-full p-1 text-text-tertiary transition-colors hover:bg-background-secondary-default hover:text-text-primary"
          >
            <X className="size-3.5" />
          </button>
        </motion.div>
      )}
    </AnimatePresence>
  );
};
