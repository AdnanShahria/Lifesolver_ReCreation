import React, { useMemo, useState } from 'react';
import {
  BookmarkCheck,
  CheckCircle2,
  CheckSquare,
  FileText,
  HelpCircle,
  PenTool,
  Quote,
  Sparkles,
  X,
  XCircle,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { Chip } from '@/components/base/badges/chip';
import {
  SegmentedControl,
  SegmentedControlItem,
} from '@/components/base/segmented-control/segmented-control';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import type { McqItem, NoteItem } from '../types';

type BentoFilter = 'all' | 'notes' | 'study' | 'checklists' | 'mcqs';

interface ImportantBentoViewProps {
  notes: NoteItem[];
  mcqs: McqItem[];
  onOpenNote: (note: NoteItem) => void;
  onAttemptMcq: (
    id: string,
    selectedIndex: number,
  ) => Promise<{ isCorrect: boolean; mcq: McqItem }>;
  onToggleMcqImportant: (mcq: McqItem) => Promise<unknown>;
}

export const ImportantBentoView: React.FC<ImportantBentoViewProps> = ({
  notes,
  mcqs,
  onOpenNote,
  onAttemptMcq,
  onToggleMcqImportant,
}) => {
  const [filter, setFilter] = useState<BentoFilter>('all');
  const [reviewMcq, setReviewMcq] = useState<McqItem | null>(null);
  const [selectedChoice, setSelectedChoice] = useState<number | null>(null);

  const importantNotes = useMemo(
    () => notes.filter((n) => !n.isTrashed && n.isImportant && n.noteType === 'note'),
    [notes],
  );

  const importantChecklists = useMemo(
    () =>
      notes.filter((n) => !n.isTrashed && n.isImportant && n.noteType === 'checklist'),
    [notes],
  );

  const markedStudySheets = useMemo(
    () =>
      notes.filter(
        (n) =>
          !n.isTrashed &&
          n.noteType === 'study_canvas' &&
          (n.isImportant ||
            Boolean(n.markedSnippet?.trim()) ||
            Boolean(n.aiSummary?.trim())),
      ),
    [notes],
  );

  const flaggedMcqs = useMemo(
    () => mcqs.filter((m) => m.isImportant),
    [mcqs],
  );

  const bentoCards = useMemo(() => {
    const items: Array<
      | { kind: 'note'; id: string; note: NoteItem }
      | { kind: 'study'; id: string; note: NoteItem }
      | { kind: 'checklist'; id: string; note: NoteItem }
      | { kind: 'mcq'; id: string; mcq: McqItem }
    > = [];

    if (filter === 'all' || filter === 'study') {
      markedStudySheets.forEach((n) =>
        items.push({ kind: 'study', id: `study-${n.id}`, note: n }),
      );
    }
    if (filter === 'all' || filter === 'notes') {
      importantNotes.forEach((n) =>
        items.push({ kind: 'note', id: `note-${n.id}`, note: n }),
      );
    }
    if (filter === 'all' || filter === 'checklists') {
      importantChecklists.forEach((n) =>
        items.push({ kind: 'checklist', id: `chk-${n.id}`, note: n }),
      );
    }
    if (filter === 'all' || filter === 'mcqs') {
      flaggedMcqs.forEach((m) =>
        items.push({ kind: 'mcq', id: `mcq-${m.id}`, mcq: m }),
      );
    }

    return items;
  }, [filter, markedStudySheets, importantNotes, importantChecklists, flaggedMcqs]);

  return (
    <div className="space-y-5">
      {/* Filter Header */}
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-2">
          <BookmarkCheck className="size-5 text-amber-500" />
          <div>
            <h2 className="text-title-3-semibold text-text-primary">
              Important &amp; Marked Vault
            </h2>
            <p className="text-caption-1-regular text-text-secondary">
              High-priority notes, study canvas highlights, AI summaries, and flagged MCQs
            </p>
          </div>
        </div>

        <SegmentedControl
          selectedKeys={[filter]}
          onSelectionChange={(keys) => {
            const next = Array.from(keys)[0] as BentoFilter | undefined;
            if (next) setFilter(next);
          }}
        >
          <SegmentedControlItem id="all">All</SegmentedControlItem>
          <SegmentedControlItem id="notes">
            Notes ({importantNotes.length})
          </SegmentedControlItem>
          <SegmentedControlItem id="study">
            Study Marks ({markedStudySheets.length})
          </SegmentedControlItem>
          <SegmentedControlItem id="checklists">
            Checklists ({importantChecklists.length})
          </SegmentedControlItem>
          <SegmentedControlItem id="mcqs">
            MCQs ({flaggedMcqs.length})
          </SegmentedControlItem>
        </SegmentedControl>
      </div>

      {/* Aceternity Bento Grid */}
      {bentoCards.length === 0 ? (
        <AstryxSurface variant="elevated" className="p-8 text-center space-y-2">
          <BookmarkCheck className="mx-auto size-9 text-amber-500/80" />
          <h3 className="text-headline-semibold text-text-primary">
            No important items in this filter
          </h3>
          <p className="text-body-2-regular text-text-secondary">
            Mark any note, checklist, study canvas snippet, or MCQ as Important to surface it in this Bento board.
          </p>
        </AstryxSurface>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4 auto-rows-[minmax(170px,auto)]">
          {bentoCards.map((entry, idx) => {
            const isHeroSpan = entry.kind === 'study' && idx % 4 === 0;

            if (entry.kind === 'study') {
              const n = entry.note;
              return (
                <SpotlightCard
                  key={entry.id}
                  onClick={() => onOpenNote(n)}
                  spotlightColor="rgba(99, 102, 241, 0.22)"
                  className={cx(
                    'cursor-pointer rounded-2xl border border-indigo-500/25 bg-background-primary-default/90 p-5 shadow-card td-card-interactive',
                    isHeroSpan && 'md:col-span-2',
                  )}
                >
                  <div className="flex h-full flex-col justify-between gap-3">
                    <div className="flex items-center justify-between gap-2">
                      <div className="flex items-center gap-1.5">
                        <Chip variant="caption" color="purple" className="gap-1">
                          <PenTool className="size-3" />
                          <span>Study Mark</span>
                        </Chip>
                        {n.studySubject && (
                          <Chip variant="caption" color="blue">
                            {n.studySubject}
                          </Chip>
                        )}
                      </div>
                      {n.isImportant && (
                        <BookmarkCheck className="size-4 text-amber-500" />
                      )}
                    </div>

                    <div className="space-y-2">
                      <h3 className="text-headline-semibold text-text-primary">
                        {n.title}
                      </h3>
                      {n.markedSnippet && (
                        <div className="flex items-start gap-2 rounded-xl border border-cyan-500/25 bg-cyan-500/[0.08] p-2.5 text-xs text-text-primary">
                          <Quote className="mt-0.5 size-3.5 shrink-0 text-cyan-500" />
                          <span className="line-clamp-3">{n.markedSnippet}</span>
                        </div>
                      )}
                      {n.aiSummary && (
                        <div className="flex items-start gap-2 rounded-xl border border-indigo-500/20 bg-indigo-500/[0.06] p-2.5 text-xs text-text-secondary">
                          <Sparkles className="mt-0.5 size-3.5 shrink-0 text-indigo-500" />
                          <span className="line-clamp-3 whitespace-pre-wrap">
                            {n.aiSummary}
                          </span>
                        </div>
                      )}
                    </div>

                    <span className="text-caption-1-medium text-indigo-500">
                      Open in Study Studio →
                    </span>
                  </div>
                </SpotlightCard>
              );
            }

            if (entry.kind === 'note' || entry.kind === 'checklist') {
              const n = entry.note;
              return (
                <SpotlightCard
                  key={entry.id}
                  onClick={() => onOpenNote(n)}
                  spotlightColor="rgba(245, 158, 11, 0.18)"
                  className="cursor-pointer rounded-2xl border border-border-button-default bg-background-primary-default/90 p-5 shadow-card td-card-interactive"
                >
                  <div className="flex h-full flex-col justify-between gap-3">
                    <div className="flex items-center justify-between gap-2">
                      <Chip
                        variant="caption"
                        color={entry.kind === 'checklist' ? 'cyan' : 'yellow'}
                        className="gap-1"
                      >
                        {entry.kind === 'checklist' ? (
                          <CheckSquare className="size-3" />
                        ) : (
                          <FileText className="size-3" />
                        )}
                        <span>
                          {entry.kind === 'checklist' ? 'Checklist' : 'Important Note'}
                        </span>
                      </Chip>
                      <BookmarkCheck className="size-4 text-amber-500" />
                    </div>

                    <div className="space-y-2">
                      <h3 className="text-headline-semibold text-text-primary line-clamp-1">
                        {n.title}
                      </h3>
                      {entry.kind === 'checklist' && n.checklist.length > 0 ? (
                        <ul className="space-y-1 text-xs text-text-secondary">
                          {n.checklist.slice(0, 4).map((item) => (
                            <li
                              key={item.id}
                              className={cx(
                                'flex items-center gap-2',
                                item.checked && 'line-through opacity-60',
                              )}
                            >
                              <span
                                className={cx(
                                  'size-3 rounded border',
                                  item.checked
                                    ? 'border-accent-500 bg-accent-500'
                                    : 'border-border-button-default',
                                )}
                              />
                              <span className="truncate">{item.text}</span>
                            </li>
                          ))}
                        </ul>
                      ) : (
                        <p className="text-body-2-regular text-text-secondary line-clamp-4 whitespace-pre-wrap">
                          {n.aiSummary || n.content || 'Empty note'}
                        </p>
                      )}
                    </div>

                    <span className="text-caption-1-medium text-text-tertiary">
                      Click to edit
                    </span>
                  </div>
                </SpotlightCard>
              );
            }

            // Flagged MCQ
            const m = entry.mcq;
            return (
              <SpotlightCard
                key={entry.id}
                onClick={() => {
                  setReviewMcq(m);
                  setSelectedChoice(null);
                }}
                spotlightColor="rgba(16, 185, 129, 0.18)"
                className="cursor-pointer rounded-2xl border border-amber-500/30 bg-background-primary-default/90 p-5 shadow-card td-card-interactive"
              >
                <div className="flex h-full flex-col justify-between gap-3">
                  <div className="flex items-center justify-between gap-2">
                    <div className="flex items-center gap-1.5">
                      <Chip variant="caption" color="orange" className="gap-1">
                        <HelpCircle className="size-3" />
                        <span>Flagged MCQ</span>
                      </Chip>
                      <Chip variant="caption" color="neutral">
                        {m.partName}
                      </Chip>
                    </div>
                    <BookmarkCheck className="size-4 text-amber-500" />
                  </div>

                  <p className="text-headline-medium text-text-primary line-clamp-3">
                    {m.question}
                  </p>

                  <div className="flex items-center justify-between text-caption-1-medium text-text-tertiary">
                    <span>{m.subject}</span>
                    <span className="text-emerald-500">Quick Quiz →</span>
                  </div>
                </div>
              </SpotlightCard>
            );
          })}
        </div>
      )}

      {/* Flagged MCQ Quick Review Modal */}
      {reviewMcq && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/55 p-4 backdrop-blur-xs"
          onClick={() => setReviewMcq(null)}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-lg rounded-2xl border border-border-button-default bg-background-primary-default p-5 shadow-sidebar space-y-4 td-popover-enter"
          >
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                <Chip variant="caption" color="orange">
                  {reviewMcq.partName}
                </Chip>
                <Chip variant="caption" color="blue">
                  {reviewMcq.subject}
                </Chip>
              </div>
              <div className="flex items-center gap-1">
                <button
                  type="button"
                  onClick={async () => {
                    await onToggleMcqImportant(reviewMcq);
                    setReviewMcq(null);
                  }}
                  className="rounded-lg px-2 py-1 text-xs font-semibold text-amber-500 hover:bg-amber-500/12"
                >
                  Unflag
                </button>
                <button
                  type="button"
                  onClick={() => setReviewMcq(null)}
                  className="rounded-lg p-1 text-text-tertiary hover:text-text-primary"
                >
                  <X className="size-4" />
                </button>
              </div>
            </div>

            <p className="text-headline-semibold text-text-primary">
              {reviewMcq.question}
            </p>

            <div className="space-y-2">
              {reviewMcq.options.map((opt, idx) => {
                const answered = selectedChoice !== null;
                const isSelected = selectedChoice === idx;
                const isCorrect = idx === reviewMcq.correctIndex;
                return (
                  <button
                    key={idx}
                    type="button"
                    onClick={async () => {
                      setSelectedChoice(idx);
                      await onAttemptMcq(reviewMcq.id, idx);
                    }}
                    className={cx(
                      'flex w-full items-center justify-between rounded-xl border px-3 py-2.5 text-left text-xs font-medium transition-colors',
                      !answered
                        ? 'border-border-button-default bg-background-secondary-default text-text-primary hover:border-accent-500'
                        : isCorrect
                          ? 'border-emerald-500/60 bg-emerald-500/15 text-emerald-500'
                          : isSelected
                            ? 'border-rose-500/60 bg-rose-500/15 text-rose-500'
                            : 'border-separator-border text-text-tertiary',
                    )}
                  >
                    <span>
                      {String.fromCharCode(65 + idx)}. {opt}
                    </span>
                    {answered && isCorrect && <CheckCircle2 className="size-4" />}
                    {answered && isSelected && !isCorrect && (
                      <XCircle className="size-4" />
                    )}
                  </button>
                );
              })}
            </div>

            {selectedChoice !== null && reviewMcq.explanation && (
              <div className="rounded-xl border border-indigo-500/20 bg-indigo-500/[0.08] p-3 text-xs text-text-secondary">
                <span className="font-semibold text-indigo-500">Explanation: </span>
                {reviewMcq.explanation}
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  );
};
