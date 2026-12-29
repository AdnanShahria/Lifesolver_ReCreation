import React, { useEffect, useMemo, useRef } from 'react';
import { Check, Copy, MessageSquare, Palette, Pin, Star, Trash2, X } from 'lucide-react';
import { cx } from '@/utils/cx';
import {
  resolveCanvasImageSrc,
  type CanvasComment,
  type CanvasPoint,
  type CanvasStroke,
  type StudyPageData,
} from '../../types';
import {
  BASE_DISPLAY_WIDTH,
  COMMENT_COLORS,
  LASSO_RECOLOR_SWATCHES,
  PAGE_HEIGHT,
  PAGE_WIDTH,
  type CanvasInputMode,
  type LaserSegment,
  type StudioTool,
} from './typesAndConstants';
import { drawPaperBackground, drawStroke, drawTextBox } from './canvasDrawing';
import { getStrokesBounds } from './canvasGeometryAndShapes';

export interface StudyPageSheetProps {
  page: StudyPageData;
  pageIndex: number;
  zoomScale: number;
  baseWidth?: number;
  pdfReadOnly?: boolean;
  darkPaper: boolean;
  darkBackdrop: boolean;
  tool: StudioTool;
  isActivePage: boolean;
  imageVersion: number;
  imageCache: Map<string, HTMLImageElement>;
  activeStrokeRef: React.MutableRefObject<{
    pageIndex: number;
    stroke: CanvasStroke;
  } | null>;
  lassoPolygonRef: React.MutableRefObject<{
    pageIndex: number;
    points: CanvasPoint[];
  } | null>;
  laserRef: React.MutableRefObject<LaserSegment[]>;
  selectedStrokeIds: string[];
  selectedTextBoxIds: string[];
  isSelectedPage: boolean;
  isLassoRecolorOpen: boolean;
  editingTextBox: {
    pageIndex: number;
    id: string;
    x: number;
    y: number;
    text: string;
    isNew: boolean;
  } | null;
  activeCommentId: string | null;
  renderTick: number;
  hidePageStrip?: boolean;
  inputMode: CanvasInputMode;
  onRegisterCanvasRef: (pageIndex: number, el: HTMLCanvasElement | null) => void;
  onRegisterContainerRef: (pageIndex: number, el: HTMLDivElement | null) => void;
  onPointerDown: (pageIndex: number, e: React.PointerEvent<HTMLCanvasElement>) => void;
  onPointerMove: (pageIndex: number, e: React.PointerEvent<HTMLCanvasElement>) => void;
  onPointerUp: (pageIndex: number, pointerId: number) => void;
  onToggleBookmark: (pageIndex: number) => void;
  onChangeEditingText: (text: string) => void;
  onMoveEditingText: (x: number, y: number) => void;
  onCancelEditingText: () => void;
  onCommitEditingText: () => void;
  onSelectComment: (pageIndex: number, commentId: string | null) => void;
  onUpdateComment: (
    pageIndex: number,
    commentId: string,
    patch: Partial<CanvasComment>,
  ) => void;
  onDeleteComment: (pageIndex: number, commentId: string) => void;
  onDeleteSelectedStrokes: () => void;
  onDuplicateSelected: () => void;
  onToggleLassoRecolor: () => void;
  onRecolorSelected: (color: string) => void;
  onStartLassoResize: (e: React.PointerEvent<HTMLDivElement>) => void;
  onClearSelection: () => void;
}

export const StudyPageSheet: React.FC<StudyPageSheetProps> = ({
  page,
  pageIndex,
  zoomScale,
  baseWidth = BASE_DISPLAY_WIDTH,
  pdfReadOnly = false,
  darkPaper,
  darkBackdrop,
  tool,
  isActivePage,
  imageVersion,
  imageCache,
  activeStrokeRef,
  lassoPolygonRef,
  laserRef,
  selectedStrokeIds,
  selectedTextBoxIds,
  isSelectedPage,
  isLassoRecolorOpen,
  editingTextBox,
  activeCommentId,
  renderTick,
  hidePageStrip = false,
  inputMode,
  onRegisterCanvasRef,
  onRegisterContainerRef,
  onPointerDown,
  onPointerMove,
  onPointerUp,
  onToggleBookmark,
  onChangeEditingText,
  onMoveEditingText,
  onCancelEditingText,
  onCommitEditingText,
  onSelectComment,
  onUpdateComment,
  onDeleteComment,
  onDeleteSelectedStrokes,
  onDuplicateSelected,
  onToggleLassoRecolor,
  onRecolorSelected,
  onStartLassoResize,
  onClearSelection,
}) => {
  const localCanvasRef = useRef<HTMLCanvasElement | null>(null);
  const pageW = page.width || PAGE_WIDTH;
  const pageH = page.height || PAGE_HEIGHT;
  const displayW = Math.round(baseWidth * zoomScale);
  const displayH = Math.round((pageH / pageW) * displayW);

  const selectedSet = useMemo(
    () => (isSelectedPage ? new Set(selectedStrokeIds) : new Set<string>()),
    [isSelectedPage, selectedStrokeIds],
  );

  const selectedBoxSet = useMemo(
    () => (isSelectedPage ? new Set(selectedTextBoxIds) : new Set<string>()),
    [isSelectedPage, selectedTextBoxIds],
  );

  const totalSelectedCount = selectedStrokeIds.length + selectedTextBoxIds.length;

  const selectionBounds = useMemo(() => {
    if (!isSelectedPage || totalSelectedCount === 0) return null;
    const selectedStrokes = page.strokes.filter((s) => selectedSet.has(s.id));
    const selectedBoxes = page.textBoxes.filter((tb) => selectedBoxSet.has(tb.id));
    return getStrokesBounds(selectedStrokes, selectedBoxes);
  }, [isSelectedPage, totalSelectedCount, page.strokes, page.textBoxes, selectedSet, selectedBoxSet]);

  useEffect(() => {
    const canvas = localCanvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    const dpr = Math.min(2, Math.max(1, window.devicePixelRatio || 1));
    const targetW = Math.round(pageW * dpr);
    const targetH = Math.round(pageH * dpr);
    if (canvas.width !== targetW || canvas.height !== targetH) {
      canvas.width = targetW;
      canvas.height = targetH;
    }

    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    drawPaperBackground(ctx, page, darkPaper);

    for (const img of page.images) {
      const cached = imageCache.get(img.id);
      if (cached) {
        if (darkPaper && page.pdfPageNumber) {
          ctx.save();
          ctx.filter = 'invert(1) hue-rotate(180deg)';
          ctx.drawImage(cached, img.x, img.y, img.width, img.height);
          ctx.restore();
        } else {
          ctx.drawImage(cached, img.x, img.y, img.width, img.height);
        }
      }
    }

    for (const stroke of page.strokes) {
      drawStroke(ctx, stroke, darkPaper, selectedSet.has(stroke.id));
    }

    if (activeStrokeRef.current?.pageIndex === pageIndex) {
      drawStroke(ctx, activeStrokeRef.current.stroke, darkPaper);
    }

    for (const box of page.textBoxes) {
      drawTextBox(ctx, box, darkPaper);
    }

    // Lasso polygon preview
    if (
      lassoPolygonRef.current?.pageIndex === pageIndex &&
      lassoPolygonRef.current.points.length > 1
    ) {
      const pts = lassoPolygonRef.current.points;
      ctx.save();
      ctx.strokeStyle = '#38bdf8';
      ctx.fillStyle = 'rgba(56, 189, 248, 0.10)';
      ctx.lineWidth = 2;
      ctx.setLineDash([6, 5]);
      ctx.beginPath();
      ctx.moveTo(pts[0].x, pts[0].y);
      for (let i = 1; i < pts.length; i++) {
        ctx.lineTo(pts[i].x, pts[i].y);
      }
      ctx.closePath();
      ctx.fill();
      ctx.stroke();
      ctx.restore();
    }

    // Laser pointer segments for this page
    const now = performance.now();
    const pageLasers = laserRef.current.filter(
      (seg) => seg.pageIndex === pageIndex && now - seg.createdAt < 900,
    );
    if (pageLasers.length > 0) {
      ctx.save();
      ctx.lineCap = 'round';
      for (const seg of pageLasers) {
        const age = (now - seg.createdAt) / 900;
        const alpha = Math.max(0, 1 - age);
        ctx.strokeStyle = `rgba(244, 63, 94, ${alpha})`;
        ctx.lineWidth = 6 * alpha + 2;
        ctx.shadowColor = 'rgba(244, 63, 94, 0.75)';
        ctx.shadowBlur = 12;
        ctx.beginPath();
        ctx.moveTo(seg.x1, seg.y1);
        ctx.lineTo(seg.x2, seg.y2);
        ctx.stroke();
      }
      ctx.restore();
    }
  }, [
    page,
    pageIndex,
    pageW,
    pageH,
    darkPaper,
    imageVersion,
    imageCache,
    selectedSet,
    renderTick,
    activeStrokeRef,
    lassoPolygonRef,
    laserRef,
  ]);

  const comments = page.comments ?? [];

  return (
    <div
      ref={(el) => onRegisterContainerRef(pageIndex, el)}
      className="flex flex-col items-center gap-1.5"
    >
      {/* Subtle Page Strip */}
      {!hidePageStrip && (
        <div
          style={{ width: displayW }}
          className="flex items-center justify-between px-1 text-[11px] font-medium"
        >
          <div className="flex items-center gap-2">
            <span
              className={cx(
                'rounded-md px-2 py-0.5 font-semibold tabular-nums',
                isActivePage
                  ? 'bg-[#1d63ff] text-white'
                  : darkBackdrop
                    ? 'bg-white/10 text-slate-300'
                    : 'bg-slate-300/80 text-slate-700',
              )}
            >
              Page {pageIndex + 1}
            </span>
            {page.pdfPageNumber && (
              <span
                className={cx(
                  'rounded-md px-1.5 py-0.5 text-[10px] font-semibold',
                  darkBackdrop
                    ? 'bg-rose-500/20 text-rose-300 border border-rose-500/30'
                    : 'bg-rose-100 text-rose-700 border border-rose-300',
                )}
              >
                PDF #{page.pdfPageNumber}
              </span>
            )}
            {pdfReadOnly && (
              <span
                className={cx(
                  'rounded-md px-1.5 py-0.5 text-[10px] font-semibold',
                  darkBackdrop
                    ? 'bg-amber-500/20 text-amber-300 border border-amber-500/30'
                    : 'bg-amber-100 text-amber-800 border border-amber-300',
                )}
              >
                Read-Only
              </span>
            )}
            {page.outlineTitle && page.outlineTitle !== `Page ${pageIndex + 1}` && (
              <span
                className={cx(
                  'truncate max-w-xs',
                  darkBackdrop ? 'text-slate-300' : 'text-slate-700',
                )}
              >
                {page.outlineTitle}
              </span>
            )}
          </div>

          <button
            type="button"
            onClick={() => onToggleBookmark(pageIndex)}
            title={page.isBookmarked ? 'Remove bookmark' : 'Bookmark page'}
            className={cx(
              'inline-flex items-center gap-1 rounded-lg px-2 py-0.5 text-[11px] font-semibold transition-colors',
              page.isBookmarked
                ? 'bg-amber-500/20 text-amber-400'
                : darkBackdrop
                  ? 'text-slate-400 hover:bg-white/10 hover:text-slate-200'
                  : 'text-slate-600 hover:bg-slate-300/60 hover:text-slate-900',
            )}
          >
            <Star className={cx('size-3.5', page.isBookmarked && 'fill-current')} />
            <span>{page.isBookmarked ? 'Bookmarked' : 'Bookmark'}</span>
          </button>
        </div>
      )}

      {/* Scaled Paper Sheet Surface */}
      <div
        style={{ width: displayW, height: displayH }}
        className={cx(
          'relative rounded-xl overflow-hidden shadow-2xl border transition-shadow',
          isActivePage
            ? 'ring-2 ring-blue-500/50 border-blue-500/50'
            : darkBackdrop
              ? 'border-white/12'
              : 'border-slate-300',
        )}
      >
        <canvas
          ref={(el) => {
            localCanvasRef.current = el;
            onRegisterCanvasRef(pageIndex, el);
          }}
          onPointerDown={(e) => onPointerDown(pageIndex, e)}
          onPointerMove={(e) => onPointerMove(pageIndex, e)}
          onPointerUp={(e) => onPointerUp(pageIndex, e.pointerId)}
          onPointerCancel={(e) => onPointerUp(pageIndex, e.pointerId)}
          onContextMenu={(e) => {
            // Prevent browser context menu from interrupting stylus barrel-button shortcuts
            if (e.nativeEvent instanceof PointerEvent && e.nativeEvent.pointerType === 'pen') {
              e.preventDefault();
            }
          }}
          style={{ width: '100%', height: '100%' }}
          className={cx(
            'block select-none',
            pdfReadOnly
              ? 'touch-pan-x touch-pan-y cursor-grab active:cursor-grabbing'
              : tool === 'pan'
                ? 'touch-none cursor-grab active:cursor-grabbing'
                : inputMode === 'stylus'
                  ? 'touch-pan-x touch-pan-y'
                  : 'touch-none',
            pdfReadOnly || tool === 'pan'
              ? ''
              : tool === 'text'
                ? 'cursor-text'
                : tool === 'comment'
                  ? 'cursor-copy'
                  : tool === 'lasso'
                    ? 'cursor-default'
                    : 'cursor-crosshair',
          )}
        />

        {/* Lasso Selection Bounding Box + Upgraded Action Pill + Corner Resize Handle */}
        {selectionBounds && (
          <div
            style={{
              left: `${(selectionBounds.minX / pageW) * 100}%`,
              top: `${(selectionBounds.minY / pageH) * 100}%`,
              width: `${((selectionBounds.maxX - selectionBounds.minX) / pageW) * 100}%`,
              height: `${((selectionBounds.maxY - selectionBounds.minY) / pageH) * 100}%`,
            }}
            className="pointer-events-none absolute z-10 rounded-lg border-2 border-dashed border-sky-400 bg-sky-400/10"
          >
            <div className="pointer-events-auto absolute -top-10 left-0 flex items-center gap-1 rounded-xl border border-white/15 bg-[#111625]/95 px-2.5 py-1 text-[11px] font-semibold text-white shadow-xl backdrop-blur-md whitespace-nowrap">
              <span className="text-sky-300">{totalSelectedCount} selected</span>
              <span className="hidden sm:inline text-slate-400">· Drag to move</span>
              <div className="mx-1 h-3.5 w-px bg-white/15" />
              <button
                type="button"
                onClick={(e) => {
                  e.stopPropagation();
                  onDuplicateSelected();
                }}
                title="Duplicate selection"
                className="inline-flex items-center gap-1 rounded-md bg-white/10 px-1.5 py-0.5 text-slate-100 hover:bg-white/20"
              >
                <Copy className="size-3" />
                <span>Duplicate</span>
              </button>
              <div className="relative">
                <button
                  type="button"
                  onClick={(e) => {
                    e.stopPropagation();
                    onToggleLassoRecolor();
                  }}
                  title="Recolor selection"
                  className={cx(
                    'inline-flex items-center gap-1 rounded-md px-1.5 py-0.5',
                    isLassoRecolorOpen
                      ? 'bg-sky-500/30 text-sky-200'
                      : 'bg-white/10 text-slate-100 hover:bg-white/20',
                  )}
                >
                  <Palette className="size-3" />
                  <span>Recolor</span>
                </button>
                {isLassoRecolorOpen && (
                  <div
                    onClick={(e) => e.stopPropagation()}
                    className="absolute left-0 top-full mt-1.5 flex items-center gap-1.5 rounded-xl border border-white/15 bg-[#111625]/98 p-1.5 shadow-2xl"
                  >
                    {LASSO_RECOLOR_SWATCHES.map((swatch) => (
                      <button
                        key={swatch}
                        type="button"
                        onClick={() => onRecolorSelected(swatch)}
                        style={{ backgroundColor: swatch }}
                        title={`Recolor to ${swatch}`}
                        className="size-4.5 rounded-full border border-white/30 transition-transform hover:scale-125"
                      />
                    ))}
                  </div>
                )}
              </div>
              <button
                type="button"
                onClick={(e) => {
                  e.stopPropagation();
                  onDeleteSelectedStrokes();
                }}
                className="inline-flex items-center gap-1 rounded-md bg-rose-500/20 px-1.5 py-0.5 text-rose-300 hover:bg-rose-500/35"
              >
                <Trash2 className="size-3" />
                <span>Delete</span>
              </button>
              <button
                type="button"
                onClick={(e) => {
                  e.stopPropagation();
                  onClearSelection();
                }}
                className="rounded-md p-0.5 text-slate-400 hover:text-white"
              >
                <X className="size-3" />
              </button>
            </div>

            {/* Bottom-Right Corner Resize Handle */}
            <div
              title="Drag to resize selection"
              onPointerDown={(e) => {
                e.stopPropagation();
                onStartLassoResize(e);
              }}
              className="pointer-events-auto absolute -right-2 -bottom-2 flex size-4.5 cursor-nwse-resize items-center justify-center rounded-full border-2 border-white bg-sky-500 shadow-lg hover:scale-125 transition-transform touch-none"
            />
          </div>
        )}

        {/* Sticky Comment Pins Overlay */}
        {comments.map((comment) => {
          const isOpenComment = activeCommentId === comment.id;
          return (
            <div
              key={comment.id}
              style={{
                left: `${(comment.x / pageW) * 100}%`,
                top: `${(comment.y / pageH) * 100}%`,
              }}
              className="absolute z-20 -translate-x-1/2 -translate-y-1/2"
            >
              <button
                type="button"
                onClick={(e) => {
                  e.stopPropagation();
                  onSelectComment(pageIndex, isOpenComment ? null : comment.id);
                }}
                title={comment.text || 'Sticky Comment'}
                style={{ backgroundColor: comment.color || '#f59e0b' }}
                className={cx(
                  'flex size-7 items-center justify-center rounded-full border-2 border-white text-white shadow-lg transition-transform hover:scale-110',
                  comment.resolved && 'opacity-60',
                  isOpenComment && 'ring-2 ring-blue-400 scale-110',
                )}
              >
                {comment.resolved ? (
                  <Check className="size-3.5 stroke-[2.5]" />
                ) : (
                  <MessageSquare className="size-3.5" />
                )}
              </button>

              {isOpenComment && (
                <div
                  onClick={(e) => e.stopPropagation()}
                  className="absolute left-8 top-0 z-30 w-64 rounded-2xl border border-white/15 bg-[#111522]/98 p-3 text-slate-100 shadow-2xl backdrop-blur-xl td-popover-enter"
                >
                  <div className="mb-2 flex items-center justify-between gap-2">
                    <div className="flex items-center gap-1">
                      {COMMENT_COLORS.map((c) => (
                        <button
                          key={c}
                          type="button"
                          onClick={() =>
                            onUpdateComment(pageIndex, comment.id, { color: c })
                          }
                          style={{ backgroundColor: c }}
                          className={cx(
                            'size-3.5 rounded-full transition-transform',
                            comment.color === c && 'scale-125 ring-2 ring-white',
                          )}
                        />
                      ))}
                    </div>
                    <div className="flex items-center gap-1">
                      <button
                        type="button"
                        onClick={() =>
                          onUpdateComment(pageIndex, comment.id, {
                            resolved: !comment.resolved,
                          })
                        }
                        title={comment.resolved ? 'Reopen' : 'Mark Resolved'}
                        className={cx(
                          'rounded-md px-1.5 py-0.5 text-[10px] font-semibold',
                          comment.resolved
                            ? 'bg-emerald-500/20 text-emerald-300'
                            : 'bg-white/10 text-slate-300 hover:bg-emerald-500/20 hover:text-emerald-300',
                        )}
                      >
                        {comment.resolved ? 'Resolved' : 'Resolve'}
                      </button>
                      <button
                        type="button"
                        onClick={() => onDeleteComment(pageIndex, comment.id)}
                        title="Delete comment"
                        className="rounded-md p-1 text-slate-400 hover:bg-rose-500/20 hover:text-rose-400"
                      >
                        <Trash2 className="size-3" />
                      </button>
                    </div>
                  </div>

                  <textarea
                    autoFocus
                    rows={3}
                    value={comment.text}
                    onChange={(e) =>
                      onUpdateComment(pageIndex, comment.id, { text: e.target.value })
                    }
                    placeholder="Add sticky study note or question..."
                    className="w-full resize-none rounded-xl border border-white/12 bg-white/5 p-2 text-xs text-white outline-none placeholder:text-slate-500 focus:border-blue-400"
                  />

                  <div className="mt-2 flex justify-end">
                    <button
                      type="button"
                      onClick={() => onSelectComment(pageIndex, null)}
                      className="rounded-lg bg-[#1d63ff] px-2.5 py-1 text-[11px] font-semibold text-white hover:bg-blue-500"
                    >
                      Done
                    </button>
                  </div>
                </div>
              )}
            </div>
          );
        })}

        {/* Inline TextBox Editor Overlay with Friendly Position Controls */}
        {editingTextBox && editingTextBox.pageIndex === pageIndex && (
          <div
            onClick={(e) => e.stopPropagation()}
            style={{
              left: `${Math.min(72, Math.max(2, (editingTextBox.x / pageW) * 100))}%`,
              top: `${Math.min(78, Math.max(2, (editingTextBox.y / pageH) * 100))}%`,
            }}
            className="absolute z-30 w-72 sm:w-80 rounded-2xl border border-blue-500/80 bg-[#0f1322]/96 p-3 text-white shadow-2xl backdrop-blur-xl"
          >
            <div className="mb-2 flex items-center justify-between text-[11px] font-medium text-slate-300">
              <span>Text Note</span>
              <span className="rounded-md bg-blue-500/20 px-1.5 py-0.5 text-[10px] font-semibold text-blue-300">
                Page {pageIndex + 1}
              </span>
            </div>
            <textarea
              autoFocus
              rows={3}
              value={editingTextBox.text}
              onChange={(e) => onChangeEditingText(e.target.value)}
              placeholder="Type annotation or equation..."
              className="w-full resize-none rounded-xl border border-white/15 bg-white/5 p-2 text-xs text-white outline-none placeholder:text-slate-400 focus:border-blue-400"
            />
            <div className="mt-2 grid grid-cols-2 gap-2 text-[10px]">
              <label className="flex flex-col gap-0.5">
                <span className="opacity-75">Left / Right</span>
                <input
                  type="range"
                  aria-label="Move text left or right"
                  min={0}
                  max={Math.max(0, pageW - 120)}
                  value={Math.round(editingTextBox.x)}
                  onChange={(e) => onMoveEditingText(Number(e.target.value), editingTextBox.y)}
                  className="w-full accent-blue-500 cursor-pointer"
                />
              </label>
              <label className="flex flex-col gap-0.5">
                <span className="opacity-75">Up / Down</span>
                <input
                  type="range"
                  aria-label="Move text up or down"
                  min={0}
                  max={Math.max(0, pageH - 60)}
                  value={Math.round(editingTextBox.y)}
                  onChange={(e) => onMoveEditingText(editingTextBox.x, Number(e.target.value))}
                  className="w-full accent-cyan-400 cursor-pointer"
                />
              </label>
            </div>
            <div className="mt-2 flex items-center justify-end gap-1.5">
              <button
                type="button"
                onClick={onCancelEditingText}
                className="rounded-lg px-2 py-1 text-[11px] text-slate-400 hover:text-white"
              >
                Cancel
              </button>
              <button
                type="button"
                onClick={onCommitEditingText}
                className="rounded-lg bg-[#1d63ff] px-3 py-1 text-[11px] font-semibold text-white hover:bg-blue-500"
              >
                Apply
              </button>
            </div>
          </div>
        )}
      </div>
    </div>
  );
};
