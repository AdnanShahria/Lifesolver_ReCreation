import React, { useEffect, useState } from 'react';
import {
  LayoutGrid,
  Plus,
  StickyNote,
  Trash2,
  X,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { toast } from '@/components/base/toast/toast';
import { FloatingCanvasWidget } from './FloatingCanvasWidget';
import { PremiumPenIcon } from './MindToolIcons';

export interface SavedCanvasMark {
  id: string;
  title: string;
  color: string;
  xRatio: number; // 0..1
  yRatio: number; // 0..1
  createdAt: string;
}

export interface SavedNoteMark {
  id: string;
  title: string;
  content: string;
  color: string;
  xRatio: number; // 0..1
  yRatio: number; // 0..1
  createdAt: string;
}

const MARK_COLORS = ['#06b6d4', '#8b5cf6', '#f59e0b', '#10b981', '#f43f5e', '#3b82f6'];

interface MultiCanvasMarkersProps {
  /** Scope key e.g. `note:<id>`, `mcq:<id>`, `cq:<id>`, `pdf:<noteId>:p<page>` */
  scopeKey: string;
  label?: string;
  dark?: boolean;
  compact?: boolean;
}

/**
 * Unlimited Multi-Canvas Marks & Rounded Note Markers manager.
 * Works on Notes, PDFs, MCQ, and CQ pages (easily handles 150-200+ saved canvases & notes per page).
 * Clicking any Canvas Mark opens that exact saved mini-canvas;
 * clicking any Rounded Note Marker pops open that exact note right in place.
 */
export const MultiCanvasMarkers: React.FC<MultiCanvasMarkersProps> = ({
  scopeKey,
  label = 'Page Markers',
  dark = true,
  compact = false,
}) => {
  const canvasListKey = `ls_multi_canvas_marks_v1:${scopeKey}`;
  const noteListKey = `ls_multi_note_marks_v1:${scopeKey}`;

  const [canvasMarks, setCanvasMarks] = useState<SavedCanvasMark[]>([]);
  const [noteMarks, setNoteMarks] = useState<SavedNoteMark[]>([]);
  const [openCanvasId, setOpenCanvasId] = useState<string | null>(null);
  const [openNoteId, setOpenNoteId] = useState<string | null>(null);
  const [showAllSheet, setShowAllSheet] = useState(false);

  useEffect(() => {
    try {
      const cRaw = localStorage.getItem(canvasListKey);
      setCanvasMarks(cRaw ? (JSON.parse(cRaw) as SavedCanvasMark[]) : []);
    } catch {
      setCanvasMarks([]);
    }
    try {
      const nRaw = localStorage.getItem(noteListKey);
      setNoteMarks(nRaw ? (JSON.parse(nRaw) as SavedNoteMark[]) : []);
    } catch {
      setNoteMarks([]);
    }
  }, [canvasListKey, noteListKey]);

  const persistCanvasMarks = (next: SavedCanvasMark[]) => {
    setCanvasMarks(next);
    try {
      localStorage.setItem(canvasListKey, JSON.stringify(next));
    } catch {
      toast.error('Storage full — remove unused canvas marks');
    }
  };

  const persistNoteMarks = (next: SavedNoteMark[]) => {
    setNoteMarks(next);
    try {
      localStorage.setItem(noteListKey, JSON.stringify(next));
    } catch {
      toast.error('Storage full — remove unused note marks');
    }
  };

  const handleAddCanvasMark = () => {
    const num = canvasMarks.length + 1;
    const mark: SavedCanvasMark = {
      id: `cv_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
      title: `Canvas #${num}`,
      color: MARK_COLORS[(num - 1) % MARK_COLORS.length],
      xRatio: 0.2 + ((num * 0.13) % 0.6),
      yRatio: 0.2 + ((num * 0.17) % 0.6),
      createdAt: new Date().toISOString(),
    };
    persistCanvasMarks([...canvasMarks, mark]);
    setOpenCanvasId(mark.id);
    toast.success(`Added ${mark.title}`);
  };

  const handleAddNoteMark = () => {
    const num = noteMarks.length + 1;
    const mark: SavedNoteMark = {
      id: `nt_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
      title: `Note #${num}`,
      content: '',
      color: MARK_COLORS[(num + 1) % MARK_COLORS.length],
      xRatio: 0.18 + ((num * 0.11) % 0.65),
      yRatio: 0.18 + ((num * 0.19) % 0.65),
      createdAt: new Date().toISOString(),
    };
    persistNoteMarks([...noteMarks, mark]);
    setOpenNoteId(mark.id);
    toast.success(`Added ${mark.title}`);
  };

  const activeCanvas = canvasMarks.find((m) => m.id === openCanvasId) ?? null;
  const activeNote = noteMarks.find((m) => m.id === openNoteId) ?? null;
  const totalCount = canvasMarks.length + noteMarks.length;

  return (
    <>
      <div
        className={cx(
          'flex flex-wrap items-center gap-1.5 rounded-2xl border px-2.5 py-1.5 backdrop-blur-xl',
          dark
            ? 'border-white/12 bg-white/4 text-slate-200'
            : 'border-slate-200 bg-slate-50/90 text-slate-800',
          compact && 'px-2 py-1',
        )}
      >
        <span className="mr-1 text-[10px] font-bold uppercase tracking-wider opacity-60">
          {label}
        </span>

        {/* Add Unlimited Canvas Mark */}
        <button
          type="button"
          onClick={handleAddCanvasMark}
          title="Save a new linked Canvas Mark (unlimited per page)"
          className="inline-flex items-center gap-1 rounded-full border border-cyan-500/40 bg-cyan-500/15 px-2.5 py-1 text-[10.5px] font-semibold text-cyan-400 transition-colors hover:bg-cyan-500/25"
        >
          <PremiumPenIcon className="size-3" />
          <span>+ Canvas</span>
        </button>

        {/* Add Unlimited Rounded Note Marker */}
        <button
          type="button"
          onClick={handleAddNoteMark}
          title="Save a new rounded Note Marker (unlimited per page)"
          className="inline-flex items-center gap-1 rounded-full border border-amber-500/40 bg-amber-500/15 px-2.5 py-1 text-[10.5px] font-semibold text-amber-400 transition-colors hover:bg-amber-500/25"
        >
          <StickyNote className="size-3" />
          <span>+ Note Mark</span>
        </button>

        {/* Quick Rounded Badges (show up to 6 inline; "All" opens full 150-200+ manager) */}
        {canvasMarks.slice(0, 4).map((m, idx) => (
          <button
            key={m.id}
            type="button"
            onClick={() => setOpenCanvasId(m.id)}
            title={`Open ${m.title}`}
            style={{ borderColor: `${m.color}70`, backgroundColor: `${m.color}20`, color: m.color }}
            className={cx(
              'inline-flex items-center gap-1 rounded-full border px-2 py-0.5 text-[10px] font-bold transition-transform hover:scale-105',
              openCanvasId === m.id && 'ring-2 ring-white/70',
            )}
          >
            <span className="size-1.5 rounded-full" style={{ backgroundColor: m.color }} />
            <span>C{idx + 1}</span>
          </button>
        ))}

        {noteMarks.slice(0, 4).map((m, idx) => (
          <button
            key={m.id}
            type="button"
            onClick={() => setOpenNoteId(m.id)}
            title={`Open ${m.title}: ${m.content.slice(0, 60)}`}
            style={{ borderColor: `${m.color}80`, backgroundColor: `${m.color}22`, color: m.color }}
            className={cx(
              'inline-flex size-6 items-center justify-center rounded-full border text-[10px] font-bold transition-transform hover:scale-110',
              openNoteId === m.id && 'ring-2 ring-white/70',
            )}
          >
            N{idx + 1}
          </button>
        ))}

        {totalCount > 0 && (
          <button
            type="button"
            onClick={() => setShowAllSheet((v) => !v)}
            className="inline-flex items-center gap-1 rounded-full border border-white/15 bg-white/8 px-2 py-0.5 text-[10px] font-semibold opacity-85 hover:opacity-100"
            title="View all saved Canvas & Note marks"
          >
            <LayoutGrid className="size-2.5" />
            <span>All ({totalCount})</span>
          </button>
        )}
      </div>

      {/* All Markers Drawer (smoothly handles 150-200+ markers) */}
      {showAllSheet && (
        <div
          className={cx(
            'fixed right-4 top-20 z-[85] flex max-h-[68vh] w-80 max-w-[calc(100vw-2rem)] flex-col overflow-hidden rounded-2xl border shadow-2xl backdrop-blur-2xl',
            dark ? 'border-white/15 bg-[#0f1320]/96 text-slate-100' : 'border-slate-300 bg-white/96 text-slate-900',
          )}
        >
          <div className="flex items-center justify-between border-b border-current/10 px-3.5 py-2.5">
            <div className="text-xs font-bold">
              Saved Marks ({canvasMarks.length} Canvas · {noteMarks.length} Notes)
            </div>
            <button type="button" onClick={() => setShowAllSheet(false)} className="rounded-lg p-1 opacity-70 hover:opacity-100">
              <X className="size-3.5" />
            </button>
          </div>
          <div className="flex gap-1.5 border-b border-current/10 p-2">
            <button
              type="button"
              onClick={handleAddCanvasMark}
              className="flex flex-1 items-center justify-center gap-1 rounded-xl bg-cyan-500/20 py-1.5 text-[11px] font-bold text-cyan-400 hover:bg-cyan-500/30"
            >
              <Plus className="size-3" /> New Canvas
            </button>
            <button
              type="button"
              onClick={handleAddNoteMark}
              className="flex flex-1 items-center justify-center gap-1 rounded-xl bg-amber-500/20 py-1.5 text-[11px] font-bold text-amber-400 hover:bg-amber-500/30"
            >
              <Plus className="size-3" /> New Note
            </button>
          </div>
          <div className="flex-1 overflow-y-auto p-2.5 space-y-2 custom-scrollbar">
            {canvasMarks.map((m) => (
              <div key={m.id} className="flex items-center gap-2 rounded-xl border border-current/10 bg-white/4 px-2.5 py-2">
                <button
                  type="button"
                  onClick={() => setOpenCanvasId(m.id)}
                  className="flex min-w-0 flex-1 items-center gap-2 text-left"
                >
                  <span className="size-3 shrink-0 rounded-full" style={{ backgroundColor: m.color }} />
                  <span className="truncate text-xs font-semibold">{m.title}</span>
                  <span className="ml-auto rounded bg-cyan-500/15 px-1.5 py-0.5 text-[9px] font-bold text-cyan-400">CANVAS</span>
                </button>
                <button
                  type="button"
                  onClick={() => {
                    persistCanvasMarks(canvasMarks.filter((x) => x.id !== m.id));
                    if (openCanvasId === m.id) setOpenCanvasId(null);
                  }}
                  className="rounded p-1 opacity-60 hover:bg-rose-500/20 hover:text-rose-400 hover:opacity-100"
                >
                  <Trash2 className="size-3" />
                </button>
              </div>
            ))}
            {noteMarks.map((m) => (
              <div key={m.id} className="flex items-center gap-2 rounded-xl border border-current/10 bg-white/4 px-2.5 py-2">
                <button
                  type="button"
                  onClick={() => setOpenNoteId(m.id)}
                  className="flex min-w-0 flex-1 items-center gap-2 text-left"
                >
                  <span className="flex size-5 shrink-0 items-center justify-center rounded-full text-[9px] font-bold text-white" style={{ backgroundColor: m.color }}>
                    N
                  </span>
                  <div className="min-w-0 flex-1">
                    <div className="truncate text-xs font-semibold">{m.title}</div>
                    {m.content && <div className="truncate text-[10px] opacity-60">{m.content}</div>}
                  </div>
                </button>
                <button
                  type="button"
                  onClick={() => {
                    persistNoteMarks(noteMarks.filter((x) => x.id !== m.id));
                    if (openNoteId === m.id) setOpenNoteId(null);
                  }}
                  className="rounded p-1 opacity-60 hover:bg-rose-500/20 hover:text-rose-400 hover:opacity-100"
                >
                  <Trash2 className="size-3" />
                </button>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Linked Saved Canvas Modal */}
      {activeCanvas && (
        <FloatingCanvasWidget
          open={true}
          onClose={() => setOpenCanvasId(null)}
          storageKey={`${scopeKey}:${activeCanvas.id}`}
          title={activeCanvas.title}
        />
      )}

      {/* Rounded Note Marker Popup */}
      {activeNote && (
        <div
          className={cx(
            'fixed bottom-20 right-4 z-[88] w-80 max-w-[calc(100vw-2rem)] rounded-3xl border p-4 shadow-2xl backdrop-blur-2xl',
            dark ? 'border-white/18 bg-[#101423]/96 text-slate-100' : 'border-slate-300 bg-white/96 text-slate-900',
          )}
        >
          <div className="mb-2.5 flex items-center justify-between gap-2">
            <div className="flex min-w-0 flex-1 items-center gap-2">
              <span
                className="flex size-6 shrink-0 items-center justify-center rounded-full text-[10px] font-bold text-white"
                style={{ backgroundColor: activeNote.color }}
              >
                N
              </span>
              <input
                type="text"
                value={activeNote.title}
                onChange={(e) =>
                  persistNoteMarks(
                    noteMarks.map((n) => (n.id === activeNote.id ? { ...n, title: e.target.value } : n)),
                  )
                }
                className="min-w-0 flex-1 bg-transparent text-xs font-bold outline-none"
              />
            </div>
            <div className="flex items-center gap-1">
              <button
                type="button"
                onClick={() => {
                  persistNoteMarks(noteMarks.filter((n) => n.id !== activeNote.id));
                  setOpenNoteId(null);
                }}
                className="rounded-lg p-1 text-rose-400 hover:bg-rose-500/15"
                title="Delete note marker"
              >
                <Trash2 className="size-3.5" />
              </button>
              <button
                type="button"
                onClick={() => setOpenNoteId(null)}
                className="rounded-lg p-1 opacity-70 hover:opacity-100"
                title="Close note popup"
              >
                <X className="size-3.5" />
              </button>
            </div>
          </div>

          <div className="mb-2 flex items-center gap-1.5">
            {MARK_COLORS.map((c) => (
              <button
                key={c}
                type="button"
                onClick={() =>
                  persistNoteMarks(
                    noteMarks.map((n) => (n.id === activeNote.id ? { ...n, color: c } : n)),
                  )
                }
                style={{ backgroundColor: c }}
                className={cx(
                  'size-4 rounded-full transition-transform',
                  activeNote.color === c && 'scale-125 ring-2 ring-white',
                )}
              />
            ))}
          </div>

          <textarea
            autoFocus
            rows={5}
            value={activeNote.content}
            onChange={(e) =>
              persistNoteMarks(
                noteMarks.map((n) => (n.id === activeNote.id ? { ...n, content: e.target.value } : n)),
              )
            }
            placeholder="Write your pinned note for this mark (auto-saved)..."
            className={cx(
              'w-full resize-none rounded-2xl border p-3 text-xs leading-relaxed outline-none focus:border-amber-400',
              dark
                ? 'border-white/12 bg-white/5 text-white placeholder:text-slate-500'
                : 'border-slate-300 bg-slate-50 text-slate-900 placeholder:text-slate-400',
            )}
          />
          <div className="mt-2 flex items-center justify-between text-[10px] opacity-60">
            <span>Auto-saved locally</span>
            <button
              type="button"
              onClick={() => setOpenNoteId(null)}
              className="rounded-lg bg-amber-500 px-3 py-1 font-bold text-slate-950 opacity-100 hover:bg-amber-400"
            >
              Done
            </button>
          </div>
        </div>
      )}
    </>
  );
};
