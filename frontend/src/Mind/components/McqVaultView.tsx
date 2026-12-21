import React, { useMemo, useRef, useState } from 'react';
import {
  BookmarkCheck,
  Check,
  CheckCircle2,
  Copy,
  Download,
  FileJson,
  Plus,
  Search,
  Sparkles,
  Trash2,
  Upload,
  X,
  XCircle,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { Accordion, AccordionItem } from '@/components/base/accordion/accordion';
import { Chip } from '@/components/base/badges/chip';
import { Meter } from '@/components/base/meter/meter';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
import { toast } from '@/components/base/toast/toast';
import type { McqItem, McqStats } from '../types';
import { MultiCanvasMarkers } from './MultiCanvasMarkers';

const SAMPLE_MCQ_JSON = JSON.stringify(
  {
    partName: 'Part 1 - Core Algorithms',
    subject: 'CS 402',
    mcqs: [
      {
        id: 'cs402-p1-q1',
        question: 'Which data structure guarantees O(1) amortized lookup and insertion?',
        options: ['Binary Search Tree', 'Hash Table', 'Linked List', 'Min Heap'],
        correctIndex: 1,
        explanation:
          'Hash tables provide O(1) expected/amortized lookup and insertion using hash buckets.',
        isImportant: true,
      },
      {
        id: 'cs402-p1-q2',
        question: 'Which traversal of a Binary Search Tree yields sorted keys?',
        options: ['Pre-order', 'In-order', 'Post-order', 'Level-order'],
        correctIndex: 1,
        explanation:
          'In-order traversal visits left subtree, root, then right subtree, producing ascending order.',
        isImportant: false,
      },
    ],
  },
  null,
  2,
);

interface McqVaultViewProps {
  mcqs: McqItem[];
  stats: McqStats;
  isLoading: boolean;
  isAddModalOpenExternal?: boolean;
  onCloseAddModalExternal?: () => void;
  onCreateMcq: (input: {
    id?: string;
    partName: string;
    subject: string;
    question: string;
    options: string[];
    correctIndex: number;
    explanation?: string;
    isImportant?: boolean;
  }) => Promise<McqItem>;
  onImportMcqs: (payload: unknown) => Promise<{ imported: number; mcqs: McqItem[] }>;
  onToggleImportant: (mcq: McqItem) => Promise<unknown>;
  onAttemptMcq: (
    id: string,
    selectedIndex: number,
  ) => Promise<{ isCorrect: boolean; mcq: McqItem }>;
  onDeleteMcq: (id: string) => Promise<unknown>;
}

export const McqVaultView: React.FC<McqVaultViewProps> = ({
  mcqs,
  stats,
  isLoading,
  isAddModalOpenExternal = false,
  onCloseAddModalExternal,
  onCreateMcq,
  onImportMcqs,
  onToggleImportant,
  onAttemptMcq,
  onDeleteMcq,
}) => {
  const [search, setSearch] = useState('');
  const [importantOnly, setImportantOnly] = useState(false);
  const [selectedAnswers, setSelectedAnswers] = useState<Record<string, number>>({});

  // Import JSON Modal
  const [isImportOpen, setIsImportOpen] = useState(false);
  const [jsonText, setJsonText] = useState('');
  const [importPart, setImportPart] = useState('Part 1');
  const [importSubject, setImportSubject] = useState('General');
  const [isImporting, setIsImporting] = useState(false);
  const jsonFileInputRef = useRef<HTMLInputElement | null>(null);

  // AI Prompt Generator inside Import JSON Modal
  const [showAiPrompt, setShowAiPrompt] = useState(false);
  const [promptTopic, setPromptTopic] = useState('');
  const [promptCount, setPromptCount] = useState(10);
  const [copiedPrompt, setCopiedPrompt] = useState(false);

  const generatedAiPrompt = useMemo(() => {
    const safeCount = Math.min(50, Math.max(1, Number(promptCount) || 10));
    const partLabel = importPart.trim() || 'Part 1';
    const subjectLabel = importSubject.trim() || 'General';
    const topicBlock = promptTopic.trim()
      ? `Source Topic / Notes:\n${promptTopic.trim()}`
      : `Source Topic / Notes:\n[PASTE YOUR NOTES, CHAPTER, OR TOPIC HERE]`;

    return `Generate ${safeCount} high-yield exam-style multiple-choice questions (MCQs) from the topic/notes below.

Return ONLY valid raw JSON (no markdown code fences, no commentary, no extra text before or after) matching this exact schema:
{
  "partName": ${JSON.stringify(partLabel)},
  "subject": ${JSON.stringify(subjectLabel)},
  "mcqs": [
    {
      "id": "unique-slug-q1",
      "question": "Clear question text",
      "options": ["Option A", "Option B", "Option C", "Option D"],
      "correctIndex": 0,
      "explanation": "Concise 1-2 sentence explanation of why the correct option is right.",
      "isImportant": false
    }
  ]
}

Rules:
- Generate exactly ${safeCount} MCQs inside the "mcqs" array.
- Every MCQ must have exactly 4 strings in "options".
- "correctIndex" must be a 0-based integer (0, 1, 2, or 3).
- Use unique slug IDs (e.g. "${subjectLabel.toLowerCase().replace(/[^a-z0-9]+/g, '-') || 'mcq'}-q1", "...-q2").
- Mark the most exam-critical ~25% of questions with "isImportant": true.

${topicBlock}`;
  }, [promptCount, importPart, importSubject, promptTopic]);

  const handleCopyAiPrompt = async () => {
    try {
      await navigator.clipboard.writeText(generatedAiPrompt);
      setCopiedPrompt(true);
      toast.success('AI prompt copied! Paste it into ChatGPT, Gemini, or Claude.');
      window.setTimeout(() => setCopiedPrompt(false), 2000);
    } catch {
      toast.error('Failed to copy prompt to clipboard');
    }
  };

  // Add Single MCQ Modal
  const [isAddOpen, setIsAddOpen] = useState(false);
  const [customId, setCustomId] = useState('');
  const [partName, setPartName] = useState('Part 1');
  const [subject, setSubject] = useState('General');
  const [question, setQuestion] = useState('');
  const [options, setOptions] = useState<string[]>(['', '', '', '']);
  const [correctIndex, setCorrectIndex] = useState(0);
  const [explanation, setExplanation] = useState('');
  const [isImportantNew, setIsImportantNew] = useState(false);
  const [isSavingSingle, setIsSavingSingle] = useState(false);

  const addModalOpen = isAddOpen || isAddModalOpenExternal;
  const closeAddModal = () => {
    setIsAddOpen(false);
    onCloseAddModalExternal?.();
  };

  const filteredMcqs = useMemo(() => {
    const q = search.trim().toLowerCase();
    return mcqs.filter((m) => {
      if (importantOnly && !m.isImportant) return false;
      if (!q) return true;
      return (
        m.question.toLowerCase().includes(q) ||
        m.partName.toLowerCase().includes(q) ||
        m.subject.toLowerCase().includes(q) ||
        m.id.toLowerCase().includes(q) ||
        m.options.some((o) => o.toLowerCase().includes(q))
      );
    });
  }, [mcqs, search, importantOnly]);

  const groupedByPart = useMemo(() => {
    const map = new Map<string, McqItem[]>();
    for (const m of filteredMcqs) {
      const part = m.partName || 'Part 1';
      const arr = map.get(part) ?? [];
      arr.push(m);
      map.set(part, arr);
    }
    return Array.from(map.entries());
  }, [filteredMcqs]);

  const parsedJsonCount = useMemo(() => {
    if (!jsonText.trim()) return null;
    try {
      const parsed = JSON.parse(jsonText);
      if (Array.isArray(parsed)) return parsed.length;
      if (parsed && typeof parsed === 'object') {
        const obj = parsed as Record<string, unknown>;
        if (Array.isArray(obj.mcqs)) return obj.mcqs.length;
        if (Array.isArray(obj.items)) return obj.items.length;
        if (Array.isArray(obj.questions)) return obj.questions.length;
        if (typeof obj.question === 'string') return 1;
      }
      return 0;
    } catch {
      return -1;
    }
  }, [jsonText]);

  const handleOptionClick = async (mcq: McqItem, optionIdx: number) => {
    setSelectedAnswers((prev) => ({ ...prev, [mcq.id]: optionIdx }));
    try {
      await onAttemptMcq(mcq.id, optionIdx);
    } catch {
      toast.error('Failed to record attempt');
    }
  };

  const handleExportJson = () => {
    const payload = filteredMcqs.map((m) => ({
      id: m.id,
      partName: m.partName,
      subject: m.subject,
      question: m.question,
      options: m.options,
      correctIndex: m.correctIndex,
      explanation: m.explanation,
      isImportant: m.isImportant,
    }));
    const blob = new Blob([JSON.stringify(payload, null, 2)], {
      type: 'application/json',
    });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = `lifesolver-mcqs-${new Date().toISOString().slice(0, 10)}.json`;
    link.click();
    URL.revokeObjectURL(url);
    toast.success(`Exported ${payload.length} MCQ(s) as JSON`);
  };

  const handleImportSubmit = async () => {
    if (!jsonText.trim() || isImporting) return;
    let parsed: unknown;
    try {
      parsed = JSON.parse(jsonText);
    } catch {
      toast.error('Invalid JSON syntax');
      return;
    }

    const payload =
      Array.isArray(parsed)
        ? { partName: importPart.trim() || 'Part 1', subject: importSubject.trim() || 'General', mcqs: parsed }
        : parsed;

    setIsImporting(true);
    try {
      const res = await onImportMcqs(payload);
      toast.success(`Imported ${res.imported} MCQ(s)`);
      setJsonText('');
      setIsImportOpen(false);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'MCQ import failed');
    } finally {
      setIsImporting(false);
    }
  };

  const handleSaveSingleMcq = async (e: React.FormEvent) => {
    e.preventDefault();
    const cleanOptions = options.map((o) => o.trim()).filter(Boolean);
    if (!question.trim() || cleanOptions.length < 2 || isSavingSingle) return;
    setIsSavingSingle(true);
    try {
      await onCreateMcq({
        id: customId.trim() || undefined,
        partName: partName.trim() || 'Part 1',
        subject: subject.trim() || 'General',
        question: question.trim(),
        options: cleanOptions,
        correctIndex: Math.min(correctIndex, cleanOptions.length - 1),
        explanation: explanation.trim(),
        isImportant: isImportantNew,
      });
      toast.success('MCQ saved to vault');
      setCustomId('');
      setQuestion('');
      setOptions(['', '', '', '']);
      setCorrectIndex(0);
      setExplanation('');
      setIsImportantNew(false);
      closeAddModal();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to save MCQ');
    } finally {
      setIsSavingSingle(false);
    }
  };

  return (
    <div className="space-y-5">
      {/* Top Vault Header & Stats */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <AstryxSurface variant="elevated" className="lg:col-span-2 p-4 space-y-3">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="relative min-w-48 flex-1">
              <Search className="pointer-events-none absolute left-3 top-1/2 size-4 -translate-y-1/2 text-text-tertiary" />
              <input
                type="text"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder="Search MCQs by question, JSON ID, part, or subject..."
                className="w-full rounded-xl border border-border-button-default bg-background-secondary-default py-2 ps-9 pe-3 text-xs text-text-primary outline-none focus:border-accent-500"
              />
            </div>

            <div className="flex flex-wrap items-center gap-2">
              <button
                type="button"
                onClick={() => setImportantOnly((v) => !v)}
                className={cx(
                  'inline-flex items-center gap-1.5 rounded-xl border px-3 py-2 text-xs font-semibold transition-colors',
                  importantOnly
                    ? 'border-amber-500/40 bg-amber-500/15 text-amber-500'
                    : 'border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary',
                )}
              >
                <BookmarkCheck className="size-3.5" />
                <span>Important ({stats.important})</span>
              </button>

              <button
                type="button"
                onClick={() => setIsImportOpen(true)}
                className="inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-2 text-xs font-semibold text-text-primary hover:bg-background-secondary-hover"
              >
                <Upload className="size-3.5 text-indigo-500" />
                <span>Import JSON</span>
              </button>

              <button
                type="button"
                disabled={filteredMcqs.length === 0}
                onClick={handleExportJson}
                className="inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-2 text-xs font-semibold text-text-primary hover:bg-background-secondary-hover disabled:opacity-45"
              >
                <Download className="size-3.5 text-cyan-500" />
                <span>Export JSON</span>
              </button>

              <MagneticButton
                type="button"
                onClick={() => setIsAddOpen(true)}
                className="inline-flex items-center gap-1.5 rounded-xl bg-accent-600 px-3.5 py-2 text-xs font-semibold text-white hover:bg-accent-500"
              >
                <Plus className="size-3.5" />
                <span>Add MCQ</span>
              </MagneticButton>
            </div>
          </div>
        </AstryxSurface>

        <AstryxSurface variant="elevated" className="p-4 flex flex-col justify-center">
          <Meter
            label={`Vault Accuracy (${stats.total} MCQs)`}
            value={stats.accuracyPct}
            maxValue={100}
            valueLabel={`${stats.accuracyPct}%`}
            tone={
              stats.accuracyPct >= 75
                ? 'success'
                : stats.accuracyPct >= 45
                  ? 'warning'
                  : 'accent'
            }
          />
        </AstryxSurface>
      </div>

      {/* Part-by-Part Collapsible Accordion */}
      {!isLoading && groupedByPart.length === 0 ? (
        <AstryxSurface variant="elevated" className="p-8 text-center space-y-3">
          <FileJson className="mx-auto size-10 text-indigo-500/80" />
          <h3 className="text-title-3-semibold text-text-primary">
            No MCQs in this view yet
          </h3>
          <p className="mx-auto max-w-md text-body-2-regular text-text-secondary">
            Import a JSON question bank with custom IDs and part names, or add a single MCQ to start tracking accuracy part-by-part.
          </p>
          <div className="flex items-center justify-center gap-2 pt-2">
            <button
              type="button"
              onClick={() => setIsImportOpen(true)}
              className="inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-secondary-default px-4 py-2 text-xs font-semibold text-text-primary hover:bg-background-secondary-hover"
            >
              <Upload className="size-3.5 text-indigo-500" />
              <span>Import JSON</span>
            </button>
            <button
              type="button"
              onClick={() => setIsAddOpen(true)}
              className="inline-flex items-center gap-1.5 rounded-xl bg-accent-600 px-4 py-2 text-xs font-semibold text-white hover:bg-accent-500"
            >
              <Plus className="size-3.5" />
              <span>Add MCQ</span>
            </button>
          </div>
        </AstryxSurface>
      ) : (
        <Accordion
          variant="separated"
          allowsMultipleExpanded
          defaultExpandedKeys={groupedByPart.slice(0, 2).map(([part]) => part)}
        >
          {groupedByPart.map(([part, items]) => {
            const partAttempts = items.reduce((s, m) => s + (m.attemptsCount ?? 0), 0);
            const partCorrect = items.reduce((s, m) => s + (m.correctCount ?? 0), 0);
            const partAcc =
              partAttempts > 0 ? Math.round((partCorrect / partAttempts) * 100) : null;

            return (
              <AccordionItem
                key={part}
                id={part}
                title={
                  <span className="flex flex-wrap items-center gap-2">
                    <span>{part}</span>
                    <Chip variant="caption" color="neutral">
                      {items.length} Qs
                    </Chip>
                    {partAcc !== null && (
                      <Chip
                        variant="caption"
                        color={partAcc >= 75 ? 'lime' : partAcc >= 45 ? 'yellow' : 'rose'}
                      >
                        {partAcc}% Accuracy
                      </Chip>
                    )}
                  </span>
                }
                description={`${items.filter((i) => i.isImportant).length} flagged important`}
              >
                <div className="space-y-3 pt-1">
                  {items.map((mcq, qIndex) => {
                    const selectedIdx = selectedAnswers[mcq.id];
                    const hasAnswered = selectedIdx !== undefined;

                    return (
                      <div
                        key={mcq.id}
                        className="rounded-2xl border border-separator-border bg-background-secondary-default/65 p-4 space-y-3"
                      >
                        <div className="flex items-start justify-between gap-2">
                          <div className="flex flex-wrap items-center gap-1.5">
                            <Chip variant="caption" color="purple" className="font-mono">
                              #{mcq.id.length > 14 ? `${mcq.id.slice(0, 12)}…` : mcq.id}
                            </Chip>
                            <Chip variant="caption" color="blue">
                              {mcq.subject}
                            </Chip>
                            <span className="text-caption-1-medium text-text-tertiary">
                              Q{qIndex + 1}
                            </span>
                          </div>

                          <div className="flex items-center gap-1">
                            <button
                              type="button"
                              onClick={() => onToggleImportant(mcq)}
                              title={
                                mcq.isImportant ? 'Unmark Important' : 'Mark Important'
                              }
                              className={cx(
                                'inline-flex items-center gap-1 rounded-lg px-2 py-1 text-xs font-medium transition-colors',
                                mcq.isImportant
                                  ? 'bg-amber-500/15 text-amber-500'
                                  : 'text-text-tertiary hover:bg-background-primary-default hover:text-text-primary',
                              )}
                            >
                              <BookmarkCheck className="size-3.5" />
                              <span className="hidden sm:inline">
                                {mcq.isImportant ? 'Important' : 'Flag'}
                              </span>
                            </button>
                            <button
                              type="button"
                              onClick={async () => {
                                await onDeleteMcq(mcq.id);
                                toast.success('MCQ deleted');
                              }}
                              title="Delete MCQ"
                              className="rounded-lg p-1.5 text-text-tertiary hover:bg-rose-500/12 hover:text-rose-500"
                            >
                              <Trash2 className="size-3.5" />
                            </button>
                          </div>
                        </div>

                        <p className="text-headline-medium text-text-primary leading-snug">
                          {mcq.question}
                        </p>

                        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                          {mcq.options.map((opt, idx) => {
                            const isThisSelected = selectedIdx === idx;
                            const isCorrectOpt = idx === mcq.correctIndex;
                            const letter = String.fromCharCode(65 + idx);

                            let stateCls =
                              'border-border-button-default bg-background-primary-default text-text-primary hover:border-accent-500/50';
                            if (hasAnswered) {
                              if (isCorrectOpt) {
                                stateCls =
                                  'border-emerald-500/60 bg-emerald-500/15 text-emerald-700 dark:text-emerald-300';
                              } else if (isThisSelected && !isCorrectOpt) {
                                stateCls =
                                  'border-rose-500/60 bg-rose-500/15 text-rose-700 dark:text-rose-300';
                              } else {
                                stateCls =
                                  'border-separator-border bg-background-primary-default/50 text-text-tertiary';
                              }
                            }

                            return (
                              <button
                                key={`${mcq.id}-opt-${idx}`}
                                type="button"
                                onClick={() => handleOptionClick(mcq, idx)}
                                className={cx(
                                  'flex items-center justify-between gap-2 rounded-xl border px-3 py-2.5 text-left text-xs font-medium transition-all td-pressable',
                                  stateCls,
                                )}
                              >
                                <span className="flex items-center gap-2 min-w-0">
                                  <span className="flex size-5 shrink-0 items-center justify-center rounded-md bg-background-secondary-default font-mono text-[11px] font-bold">
                                    {letter}
                                  </span>
                                  <span className="break-words">{opt}</span>
                                </span>
                                {hasAnswered && isCorrectOpt && (
                                  <CheckCircle2 className="size-4 shrink-0 text-emerald-500" />
                                )}
                                {hasAnswered && isThisSelected && !isCorrectOpt && (
                                  <XCircle className="size-4 shrink-0 text-rose-500" />
                                )}
                              </button>
                            );
                          })}
                        </div>

                        {hasAnswered && mcq.explanation && (
                          <div className="rounded-xl border border-indigo-500/20 bg-indigo-500/[0.06] px-3 py-2 text-xs text-text-secondary leading-relaxed td-popover-enter">
                            <span className="font-semibold text-indigo-500">
                              Explanation:{' '}
                            </span>
                            {mcq.explanation}
                          </div>
                        )}

                        {/* Unlimited Canvas Marks & Rounded Note Markers for every MCQ/CQ */}
                        <MultiCanvasMarkers
                          scopeKey={`mcq:${mcq.id}`}
                          label="MCQ Marks"
                          compact
                        />
                      </div>
                    );
                  })}
                </div>
              </AccordionItem>
            );
          })}
        </Accordion>
      )}

      {/* JSON Import Modal */}
      {isImportOpen && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/55 p-4 backdrop-blur-xs"
          onClick={() => setIsImportOpen(false)}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="max-h-[90dvh] w-full max-w-2xl overflow-y-auto rounded-2xl border border-border-button-default bg-background-primary-default p-5 shadow-sidebar space-y-4 td-popover-enter custom-scrollbar"
          >
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2">
                <FileJson className="size-5 text-indigo-500" />
                <h3 className="text-title-3-semibold text-text-primary">
                  Import MCQs from JSON
                </h3>
              </div>
              <button
                type="button"
                onClick={() => setIsImportOpen(false)}
                className="rounded-lg p-1 text-text-tertiary hover:text-text-primary"
              >
                <X className="size-4" />
              </button>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="mb-1 block text-caption-1-semibold text-text-secondary">
                  Default Part Name
                </label>
                <input
                  type="text"
                  value={importPart}
                  onChange={(e) => setImportPart(e.target.value)}
                  className="w-full rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-1.5 text-xs text-text-primary outline-none focus:border-accent-500"
                />
              </div>
              <div>
                <label className="mb-1 block text-caption-1-semibold text-text-secondary">
                  Default Subject
                </label>
                <input
                  type="text"
                  value={importSubject}
                  onChange={(e) => setImportSubject(e.target.value)}
                  className="w-full rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-1.5 text-xs text-text-primary outline-none focus:border-accent-500"
                />
              </div>
            </div>

            <div className="flex flex-wrap items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                <input
                  ref={jsonFileInputRef}
                  type="file"
                  accept=".json,application/json"
                  className="hidden"
                  onChange={(e) => {
                    const file = e.target.files?.[0];
                    e.target.value = '';
                    if (!file) return;
                    const reader = new FileReader();
                    reader.onload = () => setJsonText(String(reader.result || ''));
                    reader.readAsText(file);
                  }}
                />
                <button
                  type="button"
                  onClick={() => jsonFileInputRef.current?.click()}
                  className="inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-1.5 text-xs font-semibold text-text-primary hover:bg-background-secondary-hover"
                >
                  <Upload className="size-3.5" />
                  <span>Upload .json File</span>
                </button>
                <button
                  type="button"
                  onClick={() => setJsonText(SAMPLE_MCQ_JSON)}
                  className="inline-flex items-center gap-1.5 rounded-xl border border-indigo-500/30 bg-indigo-500/10 px-3 py-1.5 text-xs font-semibold text-indigo-500 hover:bg-indigo-500/20"
                >
                  <span>Load Sample JSON</span>
                </button>
                <button
                  type="button"
                  onClick={() => setShowAiPrompt((s) => !s)}
                  className={cx(
                    'inline-flex items-center gap-1.5 rounded-xl border px-3 py-1.5 text-xs font-semibold transition-colors',
                    showAiPrompt
                      ? 'border-cyan-500 bg-cyan-500/15 text-cyan-500 ring-1 ring-cyan-500/40'
                      : 'border-cyan-500/30 bg-cyan-500/10 text-cyan-500 hover:bg-cyan-500/20',
                  )}
                >
                  <Sparkles className="size-3.5" />
                  <span>AI Prompt</span>
                </button>
              </div>

              {parsedJsonCount !== null && (
                <span
                  className={cx(
                    'text-xs font-semibold',
                    parsedJsonCount > 0 ? 'text-emerald-500' : 'text-rose-500',
                  )}
                >
                  {parsedJsonCount === -1
                    ? 'Invalid JSON syntax'
                    : `${parsedJsonCount} item(s) detected`}
                </span>
              )}
            </div>

            {showAiPrompt && (
              <div className="rounded-xl border border-cyan-500/30 bg-cyan-500/5 p-3 space-y-2.5 td-popover-enter">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div className="flex items-center gap-1.5 text-xs font-semibold text-cyan-500">
                    <Sparkles className="size-3.5" />
                    <span>AI MCQ JSON Prompt Builder</span>
                  </div>
                  <button
                    type="button"
                    onClick={handleCopyAiPrompt}
                    className="inline-flex items-center gap-1.5 rounded-lg bg-cyan-600 px-2.5 py-1 text-xs font-semibold text-white hover:bg-cyan-500"
                  >
                    {copiedPrompt ? (
                      <>
                        <Check className="size-3.5" />
                        <span>Copied!</span>
                      </>
                    ) : (
                      <>
                        <Copy className="size-3.5" />
                        <span>Copy Prompt</span>
                      </>
                    )}
                  </button>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-4 gap-2">
                  <input
                    type="text"
                    value={promptTopic}
                    onChange={(e) => setPromptTopic(e.target.value)}
                    placeholder="Optional: topic or paste short notes..."
                    className="sm:col-span-3 rounded-lg border border-border-button-default bg-background-secondary-default px-2.5 py-1.5 text-xs text-text-primary outline-none focus:border-cyan-500"
                  />
                  <div className="flex items-center gap-1.5 rounded-lg border border-border-button-default bg-background-secondary-default px-2.5 py-1.5">
                    <span className="text-[11px] font-medium text-text-tertiary">Qty:</span>
                    <input
                      type="number"
                      min={1}
                      max={50}
                      value={promptCount}
                      onChange={(e) =>
                        setPromptCount(Math.min(50, Math.max(1, Number(e.target.value) || 1)))
                      }
                      className="w-full bg-transparent text-xs font-semibold text-text-primary outline-none tabular-nums"
                    />
                  </div>
                </div>

                <textarea
                  readOnly
                  rows={5}
                  value={generatedAiPrompt}
                  onFocus={(e) => e.currentTarget.select()}
                  className="w-full rounded-lg border border-border-button-default bg-background-primary-default p-2.5 font-mono text-[11px] leading-relaxed text-text-secondary outline-none"
                />

                <p className="text-[11px] text-text-tertiary">
                  Copy this prompt → paste into ChatGPT / Gemini / Claude with your notes → paste the JSON response below.
                </p>
              </div>
            )}

            <textarea
              rows={9}
              value={jsonText}
              onChange={(e) => setJsonText(e.target.value)}
              placeholder='Paste JSON array or { "partName": "Part 1", "mcqs": [...] }'
              className="w-full rounded-xl border border-border-button-default bg-background-secondary-default p-3 font-mono text-xs text-text-primary outline-none focus:border-accent-500"
            />

            <div className="flex items-center justify-end gap-2">
              <button
                type="button"
                onClick={() => setIsImportOpen(false)}
                className="rounded-xl px-3.5 py-2 text-xs font-semibold text-text-secondary hover:text-text-primary"
              >
                Cancel
              </button>
              <button
                type="button"
                disabled={!jsonText.trim() || parsedJsonCount === -1 || isImporting}
                onClick={handleImportSubmit}
                className="rounded-xl bg-accent-600 px-4 py-2 text-xs font-semibold text-white hover:bg-accent-500 disabled:opacity-45"
              >
                {isImporting ? 'Importing...' : 'Import to Vault'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Add Single MCQ Modal */}
      {addModalOpen && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/55 p-4 backdrop-blur-xs"
          onClick={closeAddModal}
        >
          <form
            onSubmit={handleSaveSingleMcq}
            onClick={(e) => e.stopPropagation()}
            className="max-h-[90dvh] w-full max-w-xl overflow-y-auto rounded-2xl border border-border-button-default bg-background-primary-default p-5 shadow-sidebar space-y-3.5 td-popover-enter custom-scrollbar"
          >
            <div className="flex items-center justify-between">
              <h3 className="text-title-3-semibold text-text-primary">
                Add Single MCQ
              </h3>
              <button
                type="button"
                onClick={closeAddModal}
                className="rounded-lg p-1 text-text-tertiary hover:text-text-primary"
              >
                <X className="size-4" />
              </button>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-3 gap-2.5">
              <div>
                <label className="mb-1 block text-caption-1-semibold text-text-secondary">
                  Custom ID (optional)
                </label>
                <input
                  type="text"
                  value={customId}
                  onChange={(e) => setCustomId(e.target.value)}
                  placeholder="e.g. bio-q12"
                  className="w-full rounded-xl border border-border-button-default bg-background-secondary-default px-2.5 py-1.5 font-mono text-xs text-text-primary outline-none focus:border-accent-500"
                />
              </div>
              <div>
                <label className="mb-1 block text-caption-1-semibold text-text-secondary">
                  Part Name
                </label>
                <input
                  type="text"
                  value={partName}
                  onChange={(e) => setPartName(e.target.value)}
                  required
                  className="w-full rounded-xl border border-border-button-default bg-background-secondary-default px-2.5 py-1.5 text-xs text-text-primary outline-none focus:border-accent-500"
                />
              </div>
              <div>
                <label className="mb-1 block text-caption-1-semibold text-text-secondary">
                  Subject
                </label>
                <input
                  type="text"
                  value={subject}
                  onChange={(e) => setSubject(e.target.value)}
                  required
                  className="w-full rounded-xl border border-border-button-default bg-background-secondary-default px-2.5 py-1.5 text-xs text-text-primary outline-none focus:border-accent-500"
                />
              </div>
            </div>

            <div>
              <label className="mb-1 block text-caption-1-semibold text-text-secondary">
                Question
              </label>
              <textarea
                rows={2}
                required
                value={question}
                onChange={(e) => setQuestion(e.target.value)}
                placeholder="Enter the MCQ prompt..."
                className="w-full rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-2 text-xs text-text-primary outline-none focus:border-accent-500"
              />
            </div>

            <div className="space-y-2">
              <div className="flex items-center justify-between">
                <label className="text-caption-1-semibold text-text-secondary">
                  Options (select the correct answer)
                </label>
                {options.length < 6 && (
                  <button
                    type="button"
                    onClick={() => setOptions((prev) => [...prev, ''])}
                    className="text-xs font-semibold text-accent-500 hover:underline"
                  >
                    + Add option
                  </button>
                )}
              </div>
              {options.map((opt, idx) => (
                <div key={idx} className="flex items-center gap-2">
                  <input
                    type="radio"
                    name="correctIndex"
                    checked={correctIndex === idx}
                    onChange={() => setCorrectIndex(idx)}
                    className="accent-emerald-500 cursor-pointer"
                  />
                  <input
                    type="text"
                    value={opt}
                    onChange={(e) =>
                      setOptions((prev) =>
                        prev.map((row, i) => (i === idx ? e.target.value : row)),
                      )
                    }
                    placeholder={`Option ${String.fromCharCode(65 + idx)}`}
                    className="min-w-0 flex-1 rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-1.5 text-xs text-text-primary outline-none focus:border-accent-500"
                  />
                </div>
              ))}
            </div>

            <div>
              <label className="mb-1 block text-caption-1-semibold text-text-secondary">
                Explanation (optional)
              </label>
              <textarea
                rows={2}
                value={explanation}
                onChange={(e) => setExplanation(e.target.value)}
                placeholder="Why is this option correct?"
                className="w-full rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-2 text-xs text-text-primary outline-none focus:border-accent-500"
              />
            </div>

            <div className="flex items-center justify-between pt-1">
              <label className="inline-flex items-center gap-2 text-xs font-medium text-text-primary cursor-pointer">
                <input
                  type="checkbox"
                  checked={isImportantNew}
                  onChange={(e) => setIsImportantNew(e.target.checked)}
                  className="size-4 accent-amber-500"
                />
                <span>Flag as Important</span>
              </label>

              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={closeAddModal}
                  className="rounded-xl px-3 py-2 text-xs font-semibold text-text-secondary hover:text-text-primary"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  disabled={isSavingSingle}
                  className="rounded-xl bg-accent-600 px-4 py-2 text-xs font-semibold text-white hover:bg-accent-500 disabled:opacity-50"
                >
                  {isSavingSingle ? 'Saving...' : 'Save MCQ'}
                </button>
              </div>
            </div>
          </form>
        </div>
      )}
    </div>
  );
};
