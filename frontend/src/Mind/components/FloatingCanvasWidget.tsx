import React, { useCallback, useEffect, useRef, useState } from 'react';
import {
  Download,
  GripHorizontal,
  GripVertical,
  Minus,
  Plus,
  Save,
  Trash2,
  Type,
  Undo2,
  X,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { toast } from '@/components/base/toast/toast';
import {
  CornerZoomPill,
  PremiumEraserIcon,
  PremiumPenIcon,
} from './MindToolIcons';

interface CanvasStroke {
  points: Array<{ x: number; y: number }>;
  color: string;
  size: number;
  eraser?: boolean;
}

interface CanvasTextItem {
  id: string;
  x: number;
  y: number;
  text: string;
  color: string;
}

interface SavedScratchpadData {
  strokes: CanvasStroke[];
  texts: CanvasTextItem[];
  paper: 'plain' | 'grid' | 'dots';
  paperColor?: string;
  savedAt: string;
}

interface FloatingCanvasWidgetProps {
  open: boolean;
  onClose: () => void;
  storageKey: string;
  title?: string;
}

const PEN_COLORS = ['#0f172a', '#2563eb', '#dc2626', '#059669', '#7c3aed', '#f8fafc'];

const CANVAS_BG_PRESETS = [
  { id: 'white', label: 'White', color: '#FFFFFF', isDark: false },
  { id: 'dark', label: 'Dark', color: '#111318', isDark: true },
  { id: 'grey', label: 'Soft Grey', color: '#E5E7EB', isDark: false },
  { id: 'charcoal', label: 'Charcoal', color: '#2B303A', isDark: true },
  { id: 'cream', label: 'Warm Cream', color: '#FFF9EC', isDark: false },
  { id: 'mint', label: 'Soft Mint', color: '#ECFDF5', isDark: false },
] as const;

export const FloatingCanvasWidget: React.FC<FloatingCanvasWidgetProps> = ({
  open,
  onClose,
  storageKey,
  title = 'Floating Scratchpad',
}) => {
  const [winPos, setWinPos] = useState<{ x: number; y: number }>({
    x: Math.max(20, typeof window !== 'undefined' ? window.innerWidth - 520 : 120),
    y: 90,
  });
  const [toolbarPos, setToolbarPos] = useState<{ x: number; y: number }>({ x: 14, y: 54 });
  const [tool, setTool] = useState<'pen' | 'eraser' | 'text'>('pen');
  const [color, setColor] = useState(PEN_COLORS[0]);
  const [size, setSize] = useState(3);
  const [boardZoom, setBoardZoom] = useState(1);
  const [paper, setPaper] = useState<'plain' | 'grid' | 'dots'>('grid');
  const [paperColor, setPaperColor] = useState<string>('#FFFFFF');
  const [strokes, setStrokes] = useState<CanvasStroke[]>([]);
  const [texts, setTexts] = useState<CanvasTextItem[]>([]);
  const [textDraft, setTextDraft] = useState<{ x: number; y: number; value: string } | null>(null);
  const [savedNotice, setSavedNotice] = useState<string | null>(null);

  const isDarkPaper = CANVAS_BG_PRESETS.some((p) => p.color.toLowerCase() === paperColor.toLowerCase() && p.isDark);

  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const activeStrokeRef = useRef<CanvasStroke | null>(null);
  const winDragRef = useRef<{ pid: number; sx: number; sy: number; ox: number; oy: number } | null>(null);
  const tbDragRef = useRef<{ pid: number; sx: number; sy: number; ox: number; oy: number } | null>(null);

  const fullKey = `ls_floating_canvas_v1:${storageKey}`;

  // Hydrate saved scratchpad
  useEffect(() => {
    if (!open) return;
    try {
      const raw = localStorage.getItem(fullKey);
      if (raw) {
        const parsed = JSON.parse(raw) as SavedScratchpadData;
        setStrokes(Array.isArray(parsed.strokes) ? parsed.strokes : []);
        setTexts(Array.isArray(parsed.texts) ? parsed.texts : []);
        if (parsed.paper) setPaper(parsed.paper);
        if (parsed.paperColor) setPaperColor(parsed.paperColor);
      } else {
        setStrokes([]);
        setTexts([]);
      }
    } catch {
      setStrokes([]);
      setTexts([]);
    }
  }, [open, fullKey]);

  const redraw = useCallback(
    (list: CanvasStroke[], current?: CanvasStroke | null) => {
      const canvas = canvasRef.current;
      if (!canvas) return;
      const ctx = canvas.getContext('2d');
      if (!ctx) return;
      ctx.clearRect(0, 0, canvas.width, canvas.height);

      const all = current ? [...list, current] : list;
      for (const s of all) {
        if (s.points.length < 1) continue;
        ctx.save();
        ctx.lineCap = 'round';
        ctx.lineJoin = 'round';
        ctx.lineWidth = s.size;
        if (s.eraser) {
          ctx.globalCompositeOperation = 'destination-out';
          ctx.strokeStyle = 'rgba(0,0,0,1)';
        } else {
          ctx.globalCompositeOperation = 'source-over';
          ctx.strokeStyle = s.color;
        }
        ctx.beginPath();
        ctx.moveTo(s.points[0].x, s.points[0].y);
        for (let i = 1; i < s.points.length; i++) {
          ctx.lineTo(s.points[i].x, s.points[i].y);
        }
        if (s.points.length === 1) {
          ctx.lineTo(s.points[0].x + 0.1, s.points[0].y + 0.1);
        }
        ctx.stroke();
        ctx.restore();
      }
    },
    [],
  );

  useEffect(() => {
    if (open) redraw(strokes);
  }, [open, strokes, redraw]);

  const persistSave = useCallback(() => {
    const payload: SavedScratchpadData = {
      strokes,
      texts,
      paper,
      paperColor,
      savedAt: new Date().toISOString(),
    };
    try {
      localStorage.setItem(fullKey, JSON.stringify(payload));
      setSavedNotice('Saved');
      toast.success('Floating canvas saved');
      window.setTimeout(() => setSavedNotice(null), 1500);
    } catch {
      toast.error('Could not save canvas');
    }
  }, [fullKey, strokes, texts, paper, paperColor]);

  const handleExportPng = () => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const out = document.createElement('canvas');
    out.width = canvas.width;
    out.height = canvas.height;
    const ctx = out.getContext('2d');
    if (!ctx) return;
    ctx.fillStyle = paperColor || '#FFFFFF';
    ctx.fillRect(0, 0, out.width, out.height);
    ctx.drawImage(canvas, 0, 0);
    ctx.font = '15px Inter, system-ui, sans-serif';
    for (const t of texts) {
      ctx.fillStyle = t.color;
      ctx.fillText(t.text, t.x, t.y + 14);
    }
    const a = document.createElement('a');
    a.href = out.toDataURL('image/png');
    a.download = `rough-work-${Date.now()}.png`;
    a.click();
    toast.success('Canvas exported as PNG');
  };

  const getLocalPoint = (e: React.PointerEvent<HTMLCanvasElement>) => {
    const rect = e.currentTarget.getBoundingClientRect();
    return {
      x: ((e.clientX - rect.left) / Math.max(1, rect.width)) * e.currentTarget.width,
      y: ((e.clientY - rect.top) / Math.max(1, rect.height)) * e.currentTarget.height,
    };
  };

  const handleCanvasDown = (e: React.PointerEvent<HTMLCanvasElement>) => {
    const pt = getLocalPoint(e);
    if (tool === 'text') {
      const rect = e.currentTarget.getBoundingClientRect();
      setTextDraft({
        x: Math.max(12, Math.min(rect.width - 140, e.clientX - rect.left)),
        y: Math.max(12, Math.min(rect.height - 40, e.clientY - rect.top)),
        value: '',
      });
      return;
    }
    e.currentTarget.setPointerCapture(e.pointerId);
    activeStrokeRef.current = {
      points: [pt],
      color,
      size: tool === 'eraser' ? Math.max(14, size * 4) : size,
      eraser: tool === 'eraser',
    };
    redraw(strokes, activeStrokeRef.current);
  };

  const handleCanvasMove = (e: React.PointerEvent<HTMLCanvasElement>) => {
    const cur = activeStrokeRef.current;
    if (!cur) return;
    cur.points.push(getLocalPoint(e));
    redraw(strokes, cur);
  };

  const handleCanvasUp = () => {
    const cur = activeStrokeRef.current;
    if (!cur) return;
    activeStrokeRef.current = null;
    setStrokes((prev) => [...prev, cur]);
  };

  const commitTextDraft = () => {
    if (!textDraft) return;
    const trimmed = textDraft.value.trim();
    if (trimmed) {
      setTexts((prev) => [
        ...prev,
        { id: `txt_${Date.now()}`, x: textDraft.x, y: textDraft.y, text: trimmed, color },
      ]);
    }
    setTextDraft(null);
  };

  if (!open) return null;

  const lineRgba = isDarkPaper ? 'rgba(226,232,240,0.12)' : 'rgba(15,23,42,0.07)';
  const dotRgba = isDarkPaper ? 'rgba(226,232,240,0.22)' : 'rgba(15,23,42,0.16)';

  const paperStyle: React.CSSProperties =
    paper === 'grid'
      ? {
          backgroundColor: paperColor,
          backgroundImage:
            `linear-gradient(to right, ${lineRgba} 1px, transparent 1px), linear-gradient(to bottom, ${lineRgba} 1px, transparent 1px)`,
          backgroundSize: '20px 20px',
        }
      : paper === 'dots'
        ? {
            backgroundColor: paperColor,
            backgroundImage: `radial-gradient(${dotRgba} 1.2px, transparent 1.2px)`,
            backgroundSize: '18px 18px',
          }
        : { backgroundColor: paperColor };

  return (
    <div
      style={{ left: winPos.x, top: winPos.y }}
      className="fixed z-[80] flex w-[min(94vw,470px)] h-[min(78vh,490px)] flex-col overflow-hidden rounded-3xl border border-white/25 bg-slate-950/70 backdrop-blur-2xl shadow-[0_24px_64px_rgba(0,0,0,0.48),inset_0_1px_0_rgba(255,255,255,0.22)]"
    >
      {/* Glassmorphic Draggable Header */}
      <div
        onPointerDown={(e) => {
          if ((e.target as HTMLElement).closest('button')) return;
          winDragRef.current = { pid: e.pointerId, sx: e.clientX, sy: e.clientY, ox: winPos.x, oy: winPos.y };
          e.currentTarget.setPointerCapture(e.pointerId);
        }}
        onPointerMove={(e) => {
          const d = winDragRef.current;
          if (!d || d.pid !== e.pointerId) return;
          setWinPos({
            x: Math.max(8, Math.min(window.innerWidth - 180, d.ox + (e.clientX - d.sx))),
            y: Math.max(8, Math.min(window.innerHeight - 100, d.oy + (e.clientY - d.sy))),
          });
        }}
        onPointerUp={() => {
          winDragRef.current = null;
        }}
        className="flex cursor-grab active:cursor-grabbing items-center justify-between border-b border-white/15 bg-white/10 px-3.5 py-2.5 text-white select-none"
      >
        <div className="flex items-center gap-2 min-w-0">
          <GripHorizontal className="size-4 text-white/60 shrink-0" />
          <span className="truncate text-xs font-bold tracking-tight">{title}</span>
          <span className="rounded-full bg-white/15 px-2 py-0.5 text-[10px] font-medium text-white/80">
            Whiteboard
          </span>
        </div>
        <div className="flex items-center gap-1">
          <button
            type="button"
            onClick={() => setPaper((p) => (p === 'grid' ? 'dots' : p === 'dots' ? 'plain' : 'grid'))}
            className="rounded-lg bg-white/10 px-2 py-1 text-[10px] font-semibold text-white/90 hover:bg-white/20"
            title="Switch paper pattern"
          >
            {paper.toUpperCase()}
          </button>
          <button
            type="button"
            onClick={persistSave}
            className="inline-flex items-center gap-1 rounded-lg bg-cyan-500/85 px-2.5 py-1 text-[10px] font-bold text-slate-950 hover:bg-cyan-400"
            title="Save rough work"
          >
            <Save className="size-3" />
            <span>{savedNotice || 'Save'}</span>
          </button>
          <button
            type="button"
            onClick={handleExportPng}
            className="rounded-lg bg-white/10 p-1.5 text-white/90 hover:bg-white/20"
            title="Download PNG"
          >
            <Download className="size-3.5" />
          </button>
          <button
            type="button"
            onClick={onClose}
            className="rounded-lg bg-white/10 p-1.5 text-white/80 hover:bg-rose-500/70 hover:text-white"
            title="Close canvas"
          >
            <X className="size-3.5" />
          </button>
        </div>
      </div>

      {/* Canvas Background Color Preset Strip */}
      <div className="flex items-center justify-between gap-2 border-b border-white/10 bg-slate-900/80 px-3 py-1.5 text-[10px] text-white/75 select-none">
        <span className="font-semibold uppercase tracking-wider shrink-0">Canvas BG</span>
        <div className="flex items-center gap-1.5">
          {CANVAS_BG_PRESETS.map((preset) => {
            const active = paperColor.toLowerCase() === preset.color.toLowerCase();
            return (
              <button
                key={preset.id}
                type="button"
                title={preset.label}
                aria-label={`Canvas background ${preset.label}`}
                onClick={() => {
                  setPaperColor(preset.color);
                  if (preset.isDark && color === '#0f172a') {
                    setColor('#f8fafc');
                  } else if (!preset.isDark && color === '#f8fafc') {
                    setColor('#0f172a');
                  }
                }}
                style={{ backgroundColor: preset.color }}
                className={cx(
                  'size-4.5 rounded-full border transition-transform cursor-pointer',
                  active
                    ? 'scale-115 border-cyan-400 ring-2 ring-cyan-400/50'
                    : 'border-white/30 hover:scale-110',
                )}
              />
            );
          })}
        </div>
      </div>

      {/* Drawing Area + Independently Draggable Glassmorphic Toolbar */}
      <div className="relative flex-1 overflow-auto" style={paperStyle}>
        <div
          className="relative origin-top-left transition-transform duration-100"
          style={{
            width: `${Math.round(boardZoom * 100)}%`,
            height: `${Math.round(boardZoom * 100)}%`,
            minWidth: '100%',
            minHeight: '100%',
          }}
        >
        <canvas
          ref={canvasRef}
          width={900}
          height={900}
          onPointerDown={handleCanvasDown}
          onPointerMove={handleCanvasMove}
          onPointerUp={handleCanvasUp}
          onPointerCancel={handleCanvasUp}
          className={cx(
            'size-full touch-none',
            tool === 'text' ? 'cursor-text' : 'cursor-crosshair',
          )}
        />

        {/* Placed Text Labels */}
        {texts.map((t) => (
          <div
            key={t.id}
            style={{ left: t.x, top: t.y, color: t.color }}
            className="pointer-events-none absolute whitespace-pre-wrap text-sm font-medium leading-snug"
          >
            {t.text}
          </div>
        ))}

        {/* Active Text Input */}
        {textDraft && (
          <input
            autoFocus
            type="text"
            value={textDraft.value}
            onChange={(e) => setTextDraft({ ...textDraft, value: e.target.value })}
            onBlur={commitTextDraft}
            onKeyDown={(e) => {
              if (e.key === 'Enter') commitTextDraft();
              if (e.key === 'Escape') setTextDraft(null);
            }}
            style={{ left: textDraft.x, top: textDraft.y, color }}
            placeholder="Type math/note..."
            className="absolute min-w-36 rounded-lg border border-blue-400/70 bg-white/95 px-2 py-1 text-sm font-medium shadow-lg outline-none"
          />
        )}
        </div>

        {/* Corner Zoom Pill directly on the Board */}
        <CornerZoomPill
          zoom={boardZoom}
          min={0.5}
          max={3}
          step={0.2}
          dark={isDarkPaper}
          onChange={setBoardZoom}
          onFit={() => setBoardZoom(1)}
          className="sticky bottom-2.5 left-2.5 z-20 mb-2 ml-2"
        />

        {/* Draggable Premium Glassmorphic Floating Toolbar */}
        <div
          style={{ left: toolbarPos.x, top: toolbarPos.y }}
          className="absolute z-20 flex flex-wrap items-center gap-1 rounded-2xl border border-slate-900/12 bg-white/75 p-1.5 backdrop-blur-xl shadow-[0_10px_30px_rgba(15,23,42,0.18),inset_0_1px_0_rgba(255,255,255,0.9)] select-none"
        >
          <div
            onPointerDown={(e) => {
              tbDragRef.current = { pid: e.pointerId, sx: e.clientX, sy: e.clientY, ox: toolbarPos.x, oy: toolbarPos.y };
              e.currentTarget.setPointerCapture(e.pointerId);
            }}
            onPointerMove={(e) => {
              const d = tbDragRef.current;
              if (!d || d.pid !== e.pointerId) return;
              setToolbarPos({
                x: Math.max(4, Math.min(340, d.ox + (e.clientX - d.sx))),
                y: Math.max(4, Math.min(360, d.oy + (e.clientY - d.sy))),
              });
            }}
            onPointerUp={() => {
              tbDragRef.current = null;
            }}
            title="Drag toolbar anywhere"
            className="cursor-grab active:cursor-grabbing px-0.5 text-slate-400 hover:text-slate-700"
          >
            <GripVertical className="size-3.5" />
          </div>

          <button
            type="button"
            onClick={() => setTool('pen')}
            className={cx(
              'rounded-xl p-1.5 transition-colors',
              tool === 'pen' ? 'bg-slate-900 text-white' : 'text-slate-700 hover:bg-slate-900/10',
            )}
            title="Pen"
          >
            <PremiumPenIcon className="size-3.5" active={tool === 'pen'} />
          </button>
          <button
            type="button"
            onClick={() => setTool('eraser')}
            className={cx(
              'rounded-xl p-1.5 transition-colors',
              tool === 'eraser' ? 'bg-slate-900 text-white' : 'text-slate-700 hover:bg-slate-900/10',
            )}
            title="Eraser"
          >
            <PremiumEraserIcon className="size-3.5" active={tool === 'eraser'} />
          </button>
          <button
            type="button"
            onClick={() => setTool('text')}
            className={cx(
              'rounded-xl p-1.5 transition-colors',
              tool === 'text' ? 'bg-slate-900 text-white' : 'text-slate-700 hover:bg-slate-900/10',
            )}
            title="Type Text"
          >
            <Type className="size-3.5" />
          </button>

          <div className="mx-0.5 h-4 w-px bg-slate-900/12" />

          {PEN_COLORS.map((c) => (
            <button
              key={c}
              type="button"
              onClick={() => {
                setColor(c);
                if (tool === 'eraser') setTool('pen');
              }}
              style={{ backgroundColor: c }}
              className={cx(
                'size-4 rounded-full transition-transform',
                color === c ? 'ring-2 ring-offset-1 ring-slate-900 scale-110' : 'hover:scale-110',
              )}
              title={`Ink ${c}`}
            />
          ))}

          <div className="mx-0.5 h-4 w-px bg-slate-900/12" />

          <button
            type="button"
            onClick={() => setSize((s) => Math.max(1, s - 1))}
            className="rounded-lg p-1 text-slate-700 hover:bg-slate-900/10"
            title="Thinner stroke"
          >
            <Minus className="size-3" />
          </button>
          <span className="min-w-4 text-center text-[10px] font-bold text-slate-700 tabular-nums">
            {size}
          </span>
          <button
            type="button"
            onClick={() => setSize((s) => Math.min(12, s + 1))}
            className="rounded-lg p-1 text-slate-700 hover:bg-slate-900/10"
            title="Thicker stroke"
          >
            <Plus className="size-3" />
          </button>

          <div className="mx-0.5 h-4 w-px bg-slate-900/12" />

          <button
            type="button"
            onClick={() => setStrokes((prev) => prev.slice(0, -1))}
            className="rounded-lg p-1.5 text-slate-700 hover:bg-slate-900/10"
            title="Undo"
          >
            <Undo2 className="size-3.5" />
          </button>
          <button
            type="button"
            onClick={() => {
              setStrokes([]);
              setTexts([]);
            }}
            className="rounded-lg p-1.5 text-rose-600 hover:bg-rose-500/15"
            title="Clear board"
          >
            <Trash2 className="size-3.5" />
          </button>
        </div>
      </div>
    </div>
  );
};
