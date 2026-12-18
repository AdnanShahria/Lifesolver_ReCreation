import React, { useEffect, useMemo, useState } from 'react';
import {
  ChevronLeft,
  ChevronRight,
  Layers,
  Plus,
  RotateCw,
  Shuffle,
  Sparkles,
  Trash2,
  X,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { Meter } from '@/components/base/meter/meter';
import { Chip } from '@/components/base/badges/chip';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { FlipCounter, MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
import { toast } from '@/components/base/toast/toast';
import type { FlashcardItem } from '../types';
import { STUDY_SUBJECT_PRESETS } from '../types';

interface FlashcardsDeckViewProps {
  flashcards: FlashcardItem[];
  isLoading: boolean;
  isCreateModalOpenExternal?: boolean;
  onCloseCreateModalExternal?: () => void;
  onCreateFlashcard: (input: {
    front: string;
    back: string;
    deckName?: string;
    noteId?: string | null;
  }) => Promise<FlashcardItem>;
  onReviewFlashcard: (id: string, quality: number) => Promise<FlashcardItem>;
  onDeleteFlashcard: (id: string) => Promise<unknown>;
}

export const FlashcardsDeckView: React.FC<FlashcardsDeckViewProps> = ({
  flashcards,
  isLoading,
  isCreateModalOpenExternal = false,
  onCloseCreateModalExternal,
  onCreateFlashcard,
  onReviewFlashcard,
  onDeleteFlashcard,
}) => {
  const [selectedDeck, setSelectedDeck] = useState<string>('ALL');
  const [dueOnly, setDueOnly] = useState(false);
  const [currentIndex, setCurrentIndex] = useState(0);
  const [isFlipped, setIsFlipped] = useState(false);
  const [isReviewing, setIsReviewing] = useState(false);
  const [shuffledOrder, setShuffledOrder] = useState<string[] | null>(null);

  // Showcase interactive preview flip (only used when 0 cards exist)
  const [previewFlipped, setPreviewFlipped] = useState(false);

  // Create Flashcard Modal state
  const [isCreateOpen, setIsCreateOpen] = useState(false);
  const [frontInput, setFrontInput] = useState('');
  const [backInput, setBackInput] = useState('');
  const [deckInput, setDeckInput] = useState('General');
  const [isSaving, setIsSaving] = useState(false);

  const modalOpen = isCreateOpen || isCreateModalOpenExternal;

  const closeCreateModal = () => {
    setIsCreateOpen(false);
    onCloseCreateModalExternal?.();
  };

  const decks = useMemo(() => {
    const set = new Set<string>();
    for (const c of flashcards) {
      set.add(c.deckName || 'General');
    }
    return Array.from(set);
  }, [flashcards]);

  const filteredCards = useMemo(() => {
    let list = flashcards.filter((c) => {
      if (selectedDeck !== 'ALL' && (c.deckName || 'General') !== selectedDeck) {
        return false;
      }
      if (dueOnly && !c.isDue) return false;
      return true;
    });
    if (shuffledOrder) {
      const orderMap = new Map(shuffledOrder.map((id, idx) => [id, idx]));
      list = [...list].sort(
        (a, b) => (orderMap.get(a.id) ?? 9999) - (orderMap.get(b.id) ?? 9999),
      );
    }
    return list;
  }, [flashcards, selectedDeck, dueOnly, shuffledOrder]);

  useEffect(() => {
    setCurrentIndex(0);
    setIsFlipped(false);
  }, [selectedDeck, dueOnly]);

  useEffect(() => {
    if (currentIndex >= filteredCards.length && filteredCards.length > 0) {
      setCurrentIndex(filteredCards.length - 1);
    }
  }, [filteredCards.length, currentIndex]);

  const activeCard = filteredCards[currentIndex] ?? null;

  const masteryStats = useMemo(() => {
    const scoped =
      selectedDeck === 'ALL'
        ? flashcards
        : flashcards.filter((c) => (c.deckName || 'General') === selectedDeck);
    const total = scoped.length;
    const due = scoped.filter((c) => c.isDue).length;
    const mastered = scoped.filter((c) => c.repetitions >= 2 || !c.isDue).length;
    const pct = total > 0 ? Math.round((mastered / total) * 100) : 0;
    return { total, due, mastered, pct };
  }, [flashcards, selectedDeck]);

  const handleSaveNewCard = async (addAnother: boolean) => {
    const front = frontInput.trim();
    const back = backInput.trim();
    if (!front || !back || isSaving) return;
    setIsSaving(true);
    try {
      await onCreateFlashcard({
        front,
        back,
        deckName: deckInput.trim() || 'General',
      });
      toast.success('Flashcard created');
      setFrontInput('');
      setBackInput('');
      if (!addAnother) {
        closeCreateModal();
      }
    } catch {
      toast.error('Failed to create flashcard');
    } finally {
      setIsSaving(false);
    }
  };

  const handleRate = async (quality: number) => {
    if (!activeCard || isReviewing) return;
    setIsReviewing(true);
    try {
      const updated = await onReviewFlashcard(activeCard.id, quality);
      setIsFlipped(false);
      toast.info(`Scheduled next review in ${updated.interval} day(s)`);
      if (filteredCards.length > 1) {
        setCurrentIndex((i) => (i + 1) % filteredCards.length);
      }
    } catch {
      toast.error('Review update failed');
    } finally {
      setIsReviewing(false);
    }
  };

  const handleShuffle = () => {
    const ids = filteredCards.map((c) => c.id);
    for (let i = ids.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [ids[i], ids[j]] = [ids[j], ids[i]];
    }
    setShuffledOrder(ids);
    setCurrentIndex(0);
    setIsFlipped(false);
  };

  return (
    <div className="space-y-5">
      {/* Empty State: Obsidian Split Showcase + ObsidianInteractive CTA (ZERO dummy starter cards) */}
      {!isLoading && flashcards.length === 0 ? (
        <AstryxSurface variant="elevated" className="overflow-hidden p-5 sm:p-8">
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 items-center">
            {/* Left Split: Obsidian Copy & Magnetic CTA */}
            <div className="space-y-4">
              <div className="inline-flex items-center gap-1.5 rounded-full border border-indigo-500/30 bg-indigo-500/10 px-3 py-1 text-caption-1-semibold text-indigo-500">
                <Sparkles className="size-3.5" />
                <span>SM-2 Spaced Repetition</span>
              </div>
              <h2 className="text-title-2-bold text-text-primary tracking-tight">
                Your Active Recall Vault is ready
              </h2>
              <p className="text-body-regular text-text-secondary leading-relaxed">
                Build your own flashcard decks from lecture cues or Study Canvas summaries. Every review adapts intervals automatically with SuperMemo SM-2.
              </p>

              <div className="flex flex-wrap items-center gap-3 pt-1">
                <MagneticButton
                  type="button"
                  onClick={() => setIsCreateOpen(true)}
                  className="inline-flex items-center gap-2 rounded-2xl bg-accent-600 px-5 py-2.5 text-body-medium font-semibold text-white shadow-md hover:bg-accent-500"
                >
                  <Plus className="size-4" />
                  <span>Create First Flashcard</span>
                </MagneticButton>
                <span className="text-caption-1-medium text-text-tertiary">
                  0 cards stored · No starter clutter
                </span>
              </div>
            </div>

            {/* Right Split: ObsidianInteractive Preview Stage */}
            <SpotlightCard
              spotlightColor="rgba(99, 102, 241, 0.2)"
              className="rounded-2xl border border-border-button-default bg-background-secondary-default/80 p-5"
            >
              <div className="mb-3 flex items-center justify-between text-caption-1-medium text-text-tertiary">
                <span>Interactive Flip Preview</span>
                <span className="rounded-md bg-background-primary-default px-2 py-0.5 text-[11px]">
                  Click card to preview
                </span>
              </div>
              <button
                type="button"
                onClick={() => setPreviewFlipped((f) => !f)}
                className="w-full text-left cursor-pointer"
                style={{ perspective: '1000px' }}
              >
                <div
                  className="relative h-44 w-full transition-transform duration-500"
                  style={{
                    transformStyle: 'preserve-3d',
                    transform: previewFlipped ? 'rotateY(180deg)' : 'rotateY(0deg)',
                  }}
                >
                  <div
                    className="absolute inset-0 flex flex-col justify-between rounded-2xl border border-border-button-default bg-background-primary-default p-4 shadow-sm"
                    style={{ backfaceVisibility: 'hidden' }}
                  >
                    <Chip variant="caption" color="purple" className="self-start">
                      Front Cue
                    </Chip>
                    <p className="text-headline-medium text-text-primary">
                      How does SM-2 space out reviews when you rate a card &ldquo;Easy&rdquo;?
                    </p>
                    <span className="text-caption-1-medium text-text-tertiary">
                      Tap to reveal answer →
                    </span>
                  </div>

                  <div
                    className="absolute inset-0 flex flex-col justify-between rounded-2xl border border-indigo-500/35 bg-indigo-500/10 p-4 shadow-sm"
                    style={{
                      backfaceVisibility: 'hidden',
                      transform: 'rotateY(180deg)',
                    }}
                  >
                    <Chip variant="caption" color="blue" className="self-start">
                      Back Answer
                    </Chip>
                    <p className="text-body-regular text-text-primary">
                      It increases your ease factor and multiplies the current interval (1d → 6d → interval × EF), keeping mastery effortless.
                    </p>
                    <span className="text-caption-1-medium text-indigo-500">
                      Tap to flip back
                    </span>
                  </div>
                </div>
              </button>
            </SpotlightCard>
          </div>
        </AstryxSurface>
      ) : (
        <>
          {/* Deck Filter + Mastery Meter Header */}
          <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
            <AstryxSurface variant="elevated" className="lg:col-span-2 p-4 space-y-3">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div className="flex flex-wrap items-center gap-1.5">
                  <button
                    type="button"
                    onClick={() => setSelectedDeck('ALL')}
                    className={cx(
                      'rounded-xl px-3 py-1.5 text-xs font-semibold transition-colors',
                      selectedDeck === 'ALL'
                        ? 'bg-accent-600 text-white'
                        : 'bg-background-secondary-default text-text-secondary hover:text-text-primary',
                    )}
                  >
                    All Decks ({flashcards.length})
                  </button>
                  {decks.map((d) => (
                    <button
                      key={d}
                      type="button"
                      onClick={() => setSelectedDeck(d)}
                      className={cx(
                        'rounded-xl px-3 py-1.5 text-xs font-semibold transition-colors',
                        selectedDeck === d
                          ? 'bg-accent-600 text-white'
                          : 'bg-background-secondary-default text-text-secondary hover:text-text-primary',
                      )}
                    >
                      {d}
                    </button>
                  ))}
                </div>

                <div className="flex items-center gap-2">
                  <button
                    type="button"
                    onClick={() => setDueOnly((v) => !v)}
                    className={cx(
                      'rounded-xl border px-3 py-1.5 text-xs font-semibold transition-colors',
                      dueOnly
                        ? 'border-amber-500/40 bg-amber-500/15 text-amber-500'
                        : 'border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary',
                    )}
                  >
                    Due Today ({masteryStats.due})
                  </button>
                  <MagneticButton
                    type="button"
                    onClick={() => setIsCreateOpen(true)}
                    className="inline-flex items-center gap-1.5 rounded-xl bg-accent-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-accent-500"
                  >
                    <Plus className="size-3.5" />
                    <span>New Card</span>
                  </MagneticButton>
                </div>
              </div>
            </AstryxSurface>

            <AstryxSurface variant="elevated" className="p-4 flex flex-col justify-center">
              <Meter
                label="Deck Mastery"
                value={masteryStats.pct}
                maxValue={100}
                valueLabel={`${masteryStats.mastered} / ${masteryStats.total} (${masteryStats.pct}%)`}
                tone={masteryStats.pct >= 75 ? 'success' : 'accent'}
              />
            </AstryxSurface>
          </div>

          {/* Active Card Stage */}
          {filteredCards.length === 0 ? (
            <AstryxSurface variant="inset" className="p-8 text-center space-y-2">
              <p className="text-headline-medium text-text-primary">
                No cards match this filter
              </p>
              <p className="text-body-2-regular text-text-secondary">
                All due cards in this deck are caught up! Switch off &ldquo;Due Today&rdquo; to review ahead or add a new card.
              </p>
            </AstryxSurface>
          ) : (
            activeCard && (
              <div className="mx-auto max-w-2xl space-y-4">
                {/* Stack Indicator Bar */}
                <div className="flex items-center justify-between px-1">
                  <div className="flex items-center gap-2 text-xs font-semibold text-text-secondary">
                    <Layers className="size-4 text-indigo-500" />
                    <span>
                      Card <FlipCounter value={currentIndex + 1} /> of{' '}
                      {filteredCards.length}
                    </span>
                    <Chip variant="caption" color="purple">
                      {activeCard.deckName}
                    </Chip>
                    {activeCard.isDue && (
                      <Chip variant="caption" color="yellow">
                        Due
                      </Chip>
                    )}
                  </div>

                  <div className="flex items-center gap-1.5">
                    <button
                      type="button"
                      onClick={handleShuffle}
                      title="Shuffle deck"
                      className="flex size-8 items-center justify-center rounded-xl border border-border-button-default bg-background-primary-default text-text-secondary hover:text-text-primary"
                    >
                      <Shuffle className="size-3.5" />
                    </button>
                    <button
                      type="button"
                      onClick={async () => {
                        await onDeleteFlashcard(activeCard.id);
                        toast.success('Flashcard deleted');
                      }}
                      title="Delete card"
                      className="flex size-8 items-center justify-center rounded-xl border border-border-button-default bg-background-primary-default text-text-secondary hover:text-rose-500"
                    >
                      <Trash2 className="size-3.5" />
                    </button>
                  </div>
                </div>

                {/* 3D Flip Stage */}
                <div
                  role="button"
                  tabIndex={0}
                  onClick={() => setIsFlipped((f) => !f)}
                  onKeyDown={(e) => {
                    if (e.key === ' ' || e.key === 'Enter') {
                      e.preventDefault();
                      setIsFlipped((f) => !f);
                    }
                  }}
                  className="cursor-pointer outline-none"
                  style={{ perspective: '1200px' }}
                >
                  <div
                    className="relative min-h-72 w-full transition-transform duration-500"
                    style={{
                      transformStyle: 'preserve-3d',
                      transform: isFlipped ? 'rotateY(180deg)' : 'rotateY(0deg)',
                    }}
                  >
                    {/* Front */}
                    <SpotlightCard
                      spotlightColor="rgba(139, 92, 246, 0.18)"
                      className="absolute inset-0 rounded-3xl border border-border-button-default bg-background-primary-default p-6 sm:p-8 shadow-card"
                      style={{ backfaceVisibility: 'hidden' }}
                    >
                      <div className="flex h-full flex-col justify-between">
                        <div className="flex items-center justify-between">
                          <Chip variant="caption" color="blue">
                            Prompt
                          </Chip>
                          <span className="text-caption-1-medium text-text-tertiary">
                            Interval: {activeCard.interval}d · Ease:{' '}
                            {activeCard.easeFactor.toFixed(2)}
                          </span>
                        </div>
                        <div className="my-4 text-center text-title-2-semibold text-text-primary whitespace-pre-wrap">
                          {activeCard.front}
                        </div>
                        <div className="flex items-center justify-center gap-1.5 text-caption-1-medium text-text-tertiary">
                          <RotateCw className="size-3.5" />
                          <span>Click or press Space to flip</span>
                        </div>
                      </div>
                    </SpotlightCard>

                    {/* Back */}
                    <SpotlightCard
                      spotlightColor="rgba(16, 185, 129, 0.18)"
                      className="absolute inset-0 rounded-3xl border border-indigo-500/35 bg-background-primary-default p-6 sm:p-8 shadow-card"
                      style={{
                        backfaceVisibility: 'hidden',
                        transform: 'rotateY(180deg)',
                      }}
                    >
                      <div className="flex h-full flex-col justify-between">
                        <div className="flex items-center justify-between">
                          <Chip variant="caption" color="lime">
                            Answer
                          </Chip>
                          <span className="text-caption-1-medium text-text-tertiary">
                            Reps: {activeCard.repetitions}
                          </span>
                        </div>
                        <div className="my-4 text-center text-title-3-medium text-text-primary whitespace-pre-wrap leading-relaxed">
                          {activeCard.back}
                        </div>
                        <div className="text-center text-caption-1-medium text-text-tertiary">
                          Rate recall confidence below to schedule next review
                        </div>
                      </div>
                    </SpotlightCard>
                  </div>
                </div>

                {/* Controls + SM-2 Quality Buttons */}
                <div className="flex flex-col sm:flex-row items-center justify-between gap-3">
                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      disabled={filteredCards.length <= 1}
                      onClick={() => {
                        setIsFlipped(false);
                        setCurrentIndex(
                          (i) => (i - 1 + filteredCards.length) % filteredCards.length,
                        );
                      }}
                      className="inline-flex items-center gap-1 rounded-xl border border-border-button-default bg-background-primary-default px-3 py-2 text-xs font-semibold text-text-primary hover:bg-background-secondary-hover disabled:opacity-40"
                    >
                      <ChevronLeft className="size-4" />
                      <span>Prev</span>
                    </button>
                    <button
                      type="button"
                      disabled={filteredCards.length <= 1}
                      onClick={() => {
                        setIsFlipped(false);
                        setCurrentIndex((i) => (i + 1) % filteredCards.length);
                      }}
                      className="inline-flex items-center gap-1 rounded-xl border border-border-button-default bg-background-primary-default px-3 py-2 text-xs font-semibold text-text-primary hover:bg-background-secondary-hover disabled:opacity-40"
                    >
                      <span>Next</span>
                      <ChevronRight className="size-4" />
                    </button>
                  </div>

                  <div className="grid grid-cols-4 gap-2 w-full sm:w-auto">
                    {(
                      [
                        {
                          label: 'Again',
                          sub: '1d',
                          quality: 1,
                          cls: 'bg-rose-500/12 text-rose-500 border-rose-500/25 hover:bg-rose-500/20',
                        },
                        {
                          label: 'Hard',
                          sub: '3',
                          quality: 3,
                          cls: 'bg-amber-500/12 text-amber-500 border-amber-500/25 hover:bg-amber-500/20',
                        },
                        {
                          label: 'Good',
                          sub: '4',
                          quality: 4,
                          cls: 'bg-emerald-500/12 text-emerald-500 border-emerald-500/25 hover:bg-emerald-500/20',
                        },
                        {
                          label: 'Easy',
                          sub: '5',
                          quality: 5,
                          cls: 'bg-indigo-500/12 text-indigo-500 border-indigo-500/25 hover:bg-indigo-500/20',
                        },
                      ] as const
                    ).map((btn) => (
                      <button
                        key={btn.label}
                        type="button"
                        disabled={isReviewing}
                        onClick={() => handleRate(btn.quality)}
                        className={cx(
                          'flex flex-col items-center justify-center rounded-xl border px-3 py-2 text-xs font-semibold transition-colors td-pressable disabled:opacity-50',
                          btn.cls,
                        )}
                      >
                        <span>{btn.label}</span>
                        <span className="text-[10px] opacity-75">q={btn.sub}</span>
                      </button>
                    ))}
                  </div>
                </div>
              </div>
            )
          )}
        </>
      )}

      {/* New Flashcard Modal */}
      {modalOpen && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/55 p-4 backdrop-blur-xs"
          onClick={closeCreateModal}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-lg rounded-2xl border border-border-button-default bg-background-primary-default p-5 shadow-sidebar space-y-4 td-popover-enter"
          >
            <div className="flex items-center justify-between">
              <h3 className="text-title-3-semibold text-text-primary">
                Create Flashcard
              </h3>
              <button
                type="button"
                onClick={closeCreateModal}
                className="rounded-lg p-1 text-text-tertiary hover:text-text-primary"
              >
                <X className="size-4" />
              </button>
            </div>

            <div className="space-y-3">
              <div>
                <label className="mb-1 block text-caption-1-semibold text-text-secondary">
                  Deck
                </label>
                <input
                  type="text"
                  value={deckInput}
                  onChange={(e) => setDeckInput(e.target.value)}
                  placeholder="General, MATH 204, CS 402..."
                  className="w-full rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-2 text-sm text-text-primary outline-none focus:border-accent-500"
                />
                <div className="mt-1.5 flex flex-wrap gap-1.5">
                  {Array.from(new Set(['General', ...decks, ...STUDY_SUBJECT_PRESETS]))
                    .slice(0, 6)
                    .map((d) => (
                      <button
                        key={d}
                        type="button"
                        onClick={() => setDeckInput(d)}
                        className={cx(
                          'rounded-lg border px-2 py-0.5 text-[11px] font-medium transition-colors',
                          deckInput === d
                            ? 'border-accent-500 bg-accent-500/15 text-accent-500'
                            : 'border-border-button-default text-text-tertiary hover:text-text-primary',
                        )}
                      >
                        {d}
                      </button>
                    ))}
                </div>
              </div>

              <div>
                <label className="mb-1 block text-caption-1-semibold text-text-secondary">
                  Front (Question / Cue)
                </label>
                <textarea
                  autoFocus
                  rows={3}
                  value={frontInput}
                  onChange={(e) => setFrontInput(e.target.value)}
                  placeholder="What is the time complexity of QuickSort average case?"
                  className="w-full rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-2 text-sm text-text-primary outline-none focus:border-accent-500"
                />
              </div>

              <div>
                <label className="mb-1 block text-caption-1-semibold text-text-secondary">
                  Back (Answer / Explanation)
                </label>
                <textarea
                  rows={3}
                  value={backInput}
                  onChange={(e) => setBackInput(e.target.value)}
                  placeholder="O(n log n) average, O(n²) worst case."
                  className="w-full rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-2 text-sm text-text-primary outline-none focus:border-accent-500"
                />
              </div>
            </div>

            <div className="flex items-center justify-end gap-2 pt-1">
              <button
                type="button"
                disabled={!frontInput.trim() || !backInput.trim() || isSaving}
                onClick={() => handleSaveNewCard(true)}
                className="rounded-xl border border-border-button-default bg-background-secondary-default px-3.5 py-2 text-xs font-semibold text-text-primary hover:bg-background-secondary-hover disabled:opacity-45"
              >
                Save & Add Another
              </button>
              <button
                type="button"
                disabled={!frontInput.trim() || !backInput.trim() || isSaving}
                onClick={() => handleSaveNewCard(false)}
                className="rounded-xl bg-accent-600 px-4 py-2 text-xs font-semibold text-white hover:bg-accent-500 disabled:opacity-45"
              >
                {isSaving ? 'Saving...' : 'Create Card'}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
