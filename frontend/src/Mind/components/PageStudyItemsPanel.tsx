import React, { useEffect, useState } from 'react';
import { CheckCircle2, Code2, HelpCircle, Layers, Plus, RotateCcw, Trash2, XCircle } from 'lucide-react';
import { cx } from '@/utils/cx';
import { toast } from '@/components/base/toast/toast';

export interface PageMcqItem {
  id: string;
  question: string;
  options: string[];
  answerIndex: number;
  explanation?: string;
  pageNumber: number;
}

export interface PageFlashcardItem {
  id: string;
  front: string;
  back: string;
  pageNumber: number;
}

interface PageStudyItemsPanelProps {
  noteId: string;
  pageNumber: number;
  darkBackdrop?: boolean;
}

const SAMPLE_MCQ_JSON = `[
  {
    "question": "What is the SI unit of force?",
    "options": ["Joule", "Newton", "Watt", "Pascal"],
    "answerIndex": 1,
    "explanation": "Force = mass × acceleration (kg·m/s² = Newton)."
  }
]`;

const SAMPLE_CARD_JSON = `[
  {
    "front": "Newton's Second Law",
    "back": "F = m × a"
  }
]`;

export const PageStudyItemsPanel: React.FC<PageStudyItemsPanelProps> = ({
  noteId,
  pageNumber,
  darkBackdrop = true,
}) => {
  const [subMode, setSubMode] = useState<'mcq' | 'cards'>('mcq');
  const [mcqs, setMcqs] = useState<PageMcqItem[]>([]);
  const [cards, setCards] = useState<PageFlashcardItem[]>([]);
  const [jsonOpen, setJsonOpen] = useState(false);
  const [jsonDraft, setJsonDraft] = useState('');
  const [selectedAnswers, setSelectedAnswers] = useState<Record<string, number>>({});
  const [flippedCards, setFlippedCards] = useState<Record<string, boolean>>({});

  const mcqKey = `ls_page_mcqs_v1:${noteId}`;
  const cardKey = `ls_page_cards_v1:${noteId}`;

  useEffect(() => {
    try {
      const mRaw = localStorage.getItem(mcqKey);
      setMcqs(mRaw ? JSON.parse(mRaw) : []);
      const cRaw = localStorage.getItem(cardKey);
      setCards(cRaw ? JSON.parse(cRaw) : []);
    } catch {
      setMcqs([]);
      setCards([]);
    }
  }, [mcqKey, cardKey]);

  const pageMcqs = mcqs.filter((m) => m.pageNumber === pageNumber);
  const pageCards = cards.filter((c) => c.pageNumber === pageNumber);

  const saveMcqs = (next: PageMcqItem[]) => {
    setMcqs(next);
    try {
      localStorage.setItem(mcqKey, JSON.stringify(next));
    } catch {
      // ignore
    }
  };

  const saveCards = (next: PageFlashcardItem[]) => {
    setCards(next);
    try {
      localStorage.setItem(cardKey, JSON.stringify(next));
    } catch {
      // ignore
    }
  };

  const handleImportJson = () => {
    try {
      const parsed = JSON.parse(jsonDraft);
      const arr = Array.isArray(parsed) ? parsed : [parsed];
      if (subMode === 'mcq') {
        const added: PageMcqItem[] = arr
          .filter((x) => x && typeof x.question === 'string' && Array.isArray(x.options) && x.options.length >= 2)
          .map((x, idx) => ({
            id: `pmcq_${Date.now()}_${idx}`,
            question: String(x.question).trim(),
            options: x.options.map((o: unknown) => String(o)),
            answerIndex: typeof x.answerIndex === 'number' ? x.answerIndex : 0,
            explanation: typeof x.explanation === 'string' ? x.explanation : undefined,
            pageNumber: typeof x.pageNumber === 'number' ? x.pageNumber : pageNumber,
          }));
        if (added.length === 0) {
          toast.error('No valid MCQ entries found in JSON');
          return;
        }
        saveMcqs([...added, ...mcqs]);
        toast.success(`Added ${added.length} MCQ(s) to Page ${pageNumber}`);
      } else {
        const added: PageFlashcardItem[] = arr
          .filter((x) => x && typeof x.front === 'string' && typeof x.back === 'string')
          .map((x, idx) => ({
            id: `pcard_${Date.now()}_${idx}`,
            front: String(x.front).trim(),
            back: String(x.back).trim(),
            pageNumber: typeof x.pageNumber === 'number' ? x.pageNumber : pageNumber,
          }));
        if (added.length === 0) {
          toast.error('No valid flashcard entries found in JSON');
          return;
        }
        saveCards([...added, ...cards]);
        toast.success(`Added ${added.length} Flashcard(s) to Page ${pageNumber}`);
      }
      setJsonDraft('');
      setJsonOpen(false);
    } catch {
      toast.error('Invalid JSON format');
    }
  };

  return (
    <div className="space-y-2.5">
      {/* Page Badge + Sub-Tabs */}
      <div className="flex items-center justify-between gap-2">
        <div className="flex items-center gap-1 rounded-xl bg-black/15 p-0.5">
          <button
            type="button"
            onClick={() => setSubMode('mcq')}
            className={cx(
              'inline-flex items-center gap-1 rounded-lg px-2 py-1 text-[10px] font-bold transition-colors',
              subMode === 'mcq' ? 'bg-violet-500/25 text-violet-300' : 'opacity-65 hover:opacity-100',
            )}
          >
            <HelpCircle className="size-3" />
            <span>MCQ ({pageMcqs.length})</span>
          </button>
          <button
            type="button"
            onClick={() => setSubMode('cards')}
            className={cx(
              'inline-flex items-center gap-1 rounded-lg px-2 py-1 text-[10px] font-bold transition-colors',
              subMode === 'cards' ? 'bg-cyan-500/25 text-cyan-300' : 'opacity-65 hover:opacity-100',
            )}
          >
            <Layers className="size-3" />
            <span>Cards ({pageCards.length})</span>
          </button>
        </div>

        <button
          type="button"
          onClick={() => {
            setJsonOpen((v) => !v);
            if (!jsonDraft.trim()) {
              setJsonDraft(subMode === 'mcq' ? SAMPLE_MCQ_JSON : SAMPLE_CARD_JSON);
            }
          }}
          className="inline-flex items-center gap-1 rounded-lg bg-white/10 px-2 py-1 text-[10px] font-semibold hover:bg-white/20"
        >
          <Code2 className="size-3" />
          <span>+ JSON</span>
        </button>
      </div>

      <div className="text-[10px] opacity-60">
        Showing items for <span className="font-bold opacity-100">Page {pageNumber}</span>
      </div>

      {jsonOpen && (
        <div className="space-y-1.5 rounded-xl border border-white/15 bg-black/20 p-2">
          <textarea
            rows={5}
            value={jsonDraft}
            onChange={(e) => setJsonDraft(e.target.value)}
            placeholder={subMode === 'mcq' ? SAMPLE_MCQ_JSON : SAMPLE_CARD_JSON}
            className={cx(
              'w-full resize-none rounded-lg border p-2 font-mono text-[10px] outline-none focus:border-cyan-400',
              darkBackdrop ? 'border-white/15 bg-slate-950/70 text-cyan-100' : 'border-slate-300 bg-white text-slate-900',
            )}
          />
          <div className="flex items-center justify-end gap-1.5">
            <button
              type="button"
              onClick={() => setJsonOpen(false)}
              className="rounded-lg px-2 py-1 text-[10px] opacity-70 hover:opacity-100"
            >
              Cancel
            </button>
            <button
              type="button"
              onClick={handleImportJson}
              className="inline-flex items-center gap-1 rounded-lg bg-cyan-500 px-2.5 py-1 text-[10px] font-bold text-slate-950 hover:bg-cyan-400"
            >
              <Plus className="size-3" />
              <span>Import to Page {pageNumber}</span>
            </button>
          </div>
        </div>
      )}

      {subMode === 'mcq' ? (
        pageMcqs.length === 0 ? (
          <p className="py-4 text-center text-[11px] opacity-60">
            No MCQs on Page {pageNumber} yet. Click <strong>+ JSON</strong> to add MCQs.
          </p>
        ) : (
          <div className="space-y-2">
            {pageMcqs.map((m, idx) => {
              const picked = selectedAnswers[m.id];
              const isCorrect = picked === m.answerIndex;
              return (
                <div
                  key={m.id}
                  className={cx(
                    'rounded-xl border p-2.5 text-xs space-y-1.5',
                    darkBackdrop ? 'border-white/10 bg-white/5' : 'border-slate-200 bg-white',
                  )}
                >
                  <div className="flex items-start justify-between gap-2">
                    <p className="font-semibold leading-snug">
                      Q{idx + 1}. {m.question}
                    </p>
                    <button
                      type="button"
                      onClick={() => saveMcqs(mcqs.filter((item) => item.id !== m.id))}
                      className="rounded p-0.5 opacity-60 hover:opacity-100 hover:text-rose-400"
                      title="Delete MCQ"
                    >
                      <Trash2 className="size-3" />
                    </button>
                  </div>
                  <div className="space-y-1">
                    {m.options.map((opt, oi) => {
                      const chosen = picked === oi;
                      const correct = oi === m.answerIndex;
                      return (
                        <button
                          key={oi}
                          type="button"
                          onClick={() => setSelectedAnswers((p) => ({ ...p, [m.id]: oi }))}
                          className={cx(
                            'flex w-full items-center justify-between rounded-lg border px-2 py-1 text-left text-[11px] transition-colors',
                            picked === undefined
                              ? 'border-white/10 hover:bg-white/10'
                              : correct
                                ? 'border-emerald-500/60 bg-emerald-500/15 text-emerald-300'
                                : chosen
                                  ? 'border-rose-500/60 bg-rose-500/15 text-rose-300'
                                  : 'border-white/5 opacity-55',
                          )}
                        >
                          <span>{opt}</span>
                          {picked !== undefined && correct && <CheckCircle2 className="size-3.5 text-emerald-400" />}
                          {picked !== undefined && chosen && !correct && <XCircle className="size-3.5 text-rose-400" />}
                        </button>
                      );
                    })}
                  </div>
                  {picked !== undefined && m.explanation && (
                    <p className={cx('text-[10px] rounded-lg px-2 py-1', isCorrect ? 'bg-emerald-500/10 text-emerald-200' : 'bg-amber-500/10 text-amber-200')}>
                      {m.explanation}
                    </p>
                  )}
                </div>
              );
            })}
          </div>
        )
      ) : pageCards.length === 0 ? (
        <p className="py-4 text-center text-[11px] opacity-60">
          No flashcards on Page {pageNumber} yet. Click <strong>+ JSON</strong> to add cards.
        </p>
      ) : (
        <div className="space-y-2">
          {pageCards.map((fc) => {
            const flipped = Boolean(flippedCards[fc.id]);
            return (
              <div
                key={fc.id}
                onClick={() => setFlippedCards((p) => ({ ...p, [fc.id]: !flipped }))}
                className={cx(
                  'cursor-pointer rounded-xl border p-3 text-xs transition-all',
                  flipped
                    ? 'border-cyan-400/45 bg-cyan-500/15'
                    : darkBackdrop
                      ? 'border-white/12 bg-white/6 hover:bg-white/10'
                      : 'border-slate-200 bg-white',
                )}
              >
                <div className="mb-1 flex items-center justify-between text-[10px] opacity-65">
                  <span className="font-bold uppercase tracking-wide">
                    {flipped ? 'Answer' : 'Prompt'}
                  </span>
                  <div className="flex items-center gap-1">
                    <RotateCcw className="size-3" />
                    <button
                      type="button"
                      onClick={(e) => {
                        e.stopPropagation();
                        saveCards(cards.filter((item) => item.id !== fc.id));
                      }}
                      className="rounded p-0.5 hover:text-rose-400"
                      title="Delete card"
                    >
                      <Trash2 className="size-3" />
                    </button>
                  </div>
                </div>
                <p className="whitespace-pre-wrap font-medium leading-relaxed">
                  {flipped ? fc.back : fc.front}
                </p>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
};
