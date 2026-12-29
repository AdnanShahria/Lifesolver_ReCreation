import React, { useRef, useState } from 'react';
import { GripHorizontal, Lasso, X } from 'lucide-react';
import { cx } from '@/utils/cx';
import {
  FountainPenIcon,
  PremiumEraserIcon,
  PremiumHighlighterIcon,
} from '../MindToolIcons';
import type { StudioTool } from './typesAndConstants';

const RADIAL_SWATCHES = [
  '#0f172a',
  '#475569',
  '#dc2626',
  '#ea580c',
  '#eab308',
  '#16a34a',
  '#0891b2',
  '#2563eb',
  '#7c3aed',
  '#ec4899',
] as const;

interface SamsungRadialWheelProps {
  open: boolean;
  onClose: () => void;
  tool: StudioTool;
  activeColor: string;
  darkBackdrop: boolean;
  onSelectTool: (tool: StudioTool) => void;
  onSelectColor: (color: string) => void;
}

export const SamsungRadialWheel: React.FC<SamsungRadialWheelProps> = ({
  open,
  onClose,
  tool,
  activeColor,
  darkBackdrop,
  onSelectTool,
  onSelectColor,
}) => {
  const [pos, setPos] = useState<{ x: number; y: number } | null>(null);
  const [dockSide, setDockSide] = useState<'right' | 'left'>('right');
  const dragRef = useRef<{
    pid: number;
    sx: number;
    sy: number;
    ox: number;
    oy: number;
  } | null>(null);
  const customInputRef = useRef<HTMLInputElement | null>(null);

  if (!open) return null;

  const size = 216;
  const center = size / 2;
  const outerR = 84;
  const innerR = 46;

  // 10 curated swatches + 1 custom rainbow picker = 11 outer slots
  const totalOuter = RADIAL_SWATCHES.length + 1;

  const quickTools: ReadonlyArray<{
    id: StudioTool;
    label: string;
    angleDeg: number;
  }> = [
    { id: 'pen', label: 'Pen', angleDeg: -90 },
    { id: 'highlighter', label: 'Highlighter', angleDeg: 0 },
    { id: 'eraser', label: 'Eraser', angleDeg: 90 },
    { id: 'lasso', label: 'Lasso Select', angleDeg: 180 },
  ];

  const handleDragStart = (e: React.PointerEvent<HTMLButtonElement>) => {
    e.stopPropagation();
    const rect = e.currentTarget.closest('[data-radial-wheel]')?.getBoundingClientRect();
    const ox = pos ? pos.x : rect ? rect.left : window.innerWidth - size - 24;
    const oy = pos ? pos.y : rect ? rect.top : window.innerHeight / 2 - size / 2;
    dragRef.current = { pid: e.pointerId, sx: e.clientX, sy: e.clientY, ox, oy };
    e.currentTarget.setPointerCapture(e.pointerId);
  };

  const handleDragMove = (e: React.PointerEvent<HTMLButtonElement>) => {
    const d = dragRef.current;
    if (!d || d.pid !== e.pointerId) return;
    const maxX = Math.max(8, window.innerWidth - size - 8);
    const maxY = Math.max(8, window.innerHeight - size - 8);
    setPos({
      x: Math.round(Math.max(8, Math.min(maxX, d.ox + (e.clientX - d.sx)))),
      y: Math.round(Math.max(8, Math.min(maxY, d.oy + (e.clientY - d.sy)))),
    });
  };

  const handleDragEnd = () => {
    dragRef.current = null;
  };

  const positionStyle: React.CSSProperties = pos
    ? { left: pos.x, top: pos.y }
    : dockSide === 'right'
      ? { right: 20, top: '50%', transform: 'translateY(-50%)' }
      : { left: 20, top: '50%', transform: 'translateY(-50%)' };

  return (
    <div
      data-radial-wheel="true"
      role="dialog"
      aria-label="Quick radial color and tool wheel"
      style={{ width: size, height: size, ...positionStyle }}
      className={cx(
        'fixed z-40 pointer-events-auto select-none rounded-full border backdrop-blur-2xl transition-opacity duration-150 motion-reduce:transition-none',
        darkBackdrop
          ? 'border-white/15 bg-[#121622]/78 text-slate-100 shadow-[0_20px_50px_rgba(0,0,0,0.52),inset_0_1px_0_rgba(255,255,255,0.16)]'
          : 'border-slate-900/12 bg-[#161a26]/82 text-slate-100 shadow-[0_18px_44px_rgba(15,23,42,0.34),inset_0_1px_0_rgba(255,255,255,0.2)]',
      )}
    >
      {/* Subtle concentric hairline rings */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-[34px] rounded-full border border-white/10"
      />
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-[74px] rounded-full border border-white/12 bg-white/[0.04]"
      />

      {/* Outer Ring: Curated Color Swatches + Rainbow Custom Picker */}
      {RADIAL_SWATCHES.map((swatch, idx) => {
        const angle = (idx / totalOuter) * Math.PI * 2 - Math.PI / 2;
        const x = center + Math.cos(angle) * outerR;
        const y = center + Math.sin(angle) * outerR;
        const isActive = activeColor.toLowerCase() === swatch.toLowerCase();
        return (
          <button
            key={swatch}
            type="button"
            aria-label={`Color ${swatch}`}
            aria-pressed={isActive}
            onClick={() => onSelectColor(swatch)}
            style={{
              left: x,
              top: y,
              backgroundColor: swatch,
              transform: `translate(-50%, -50%) ${isActive ? 'scale(1.22)' : ''}`,
            }}
            className={cx(
              'absolute size-6 rounded-full border transition-transform duration-150 motion-reduce:transition-none focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-blue-400',
              isActive
                ? 'border-white ring-2 ring-white/70 shadow-lg'
                : 'border-white/25 hover:scale-110',
            )}
          />
        );
      })}

      {/* Rainbow Custom Color Picker Dot */}
      {(() => {
        const angle = (RADIAL_SWATCHES.length / totalOuter) * Math.PI * 2 - Math.PI / 2;
        const x = center + Math.cos(angle) * outerR;
        const y = center + Math.sin(angle) * outerR;
        return (
          <>
            <input
              ref={customInputRef}
              type="color"
              value={activeColor}
              onChange={(e) => onSelectColor(e.target.value)}
              aria-label="Custom ink color"
              className="sr-only"
            />
            <button
              type="button"
              aria-label="Pick custom color"
              title="Custom color"
              onClick={() => customInputRef.current?.click()}
              style={{
                left: x,
                top: y,
                transform: 'translate(-50%, -50%)',
                background:
                  'conic-gradient(#ef4444, #f59e0b, #eab308, #22c55e, #06b6d4, #3b82f6, #8b5cf6, #ec4899, #ef4444)',
              }}
              className="absolute size-6 rounded-full border border-white/50 shadow hover:scale-110 transition-transform motion-reduce:transition-none focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-blue-400"
            />
          </>
        );
      })()}

      {/* Inner Ring: Quick Tool Buttons */}
      {quickTools.map((item) => {
        const rad = (item.angleDeg * Math.PI) / 180;
        const x = center + Math.cos(rad) * innerR;
        const y = center + Math.sin(rad) * innerR;
        const active = tool === item.id;
        return (
          <button
            key={item.id}
            type="button"
            aria-label={item.label}
            aria-pressed={active}
            title={item.label}
            onClick={() => onSelectTool(item.id)}
            style={{ left: x, top: y, transform: 'translate(-50%, -50%)' }}
            className={cx(
              'absolute flex size-9 items-center justify-center rounded-full transition-colors duration-150 motion-reduce:transition-none focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-blue-400',
              active
                ? 'bg-[#2563eb]/90 text-white shadow-[0_0_0_1px_rgba(255,255,255,0.35)]'
                : 'text-slate-200/90 hover:bg-white/14 hover:text-white',
            )}
          >
            {item.id === 'pen' ? (
              <FountainPenIcon className="size-4" active={active} />
            ) : item.id === 'highlighter' ? (
              <PremiumHighlighterIcon className="size-4" active={active} />
            ) : item.id === 'eraser' ? (
              <PremiumEraserIcon className="size-4" active={active} />
            ) : (
              <Lasso className="size-3.5" />
            )}
          </button>
        );
      })}

      {/* Center Hub: Active Nib Color Preview + Drag Handle */}
      <button
        type="button"
        aria-label="Drag radial wheel"
        title="Drag to move · Double-click to snap side"
        onPointerDown={handleDragStart}
        onPointerMove={handleDragMove}
        onPointerUp={handleDragEnd}
        onPointerCancel={handleDragEnd}
        onDoubleClick={() => {
          setPos(null);
          setDockSide((s) => (s === 'right' ? 'left' : 'right'));
        }}
        className="absolute left-1/2 top-1/2 -translate-x-1/2 -translate-y-1/2 flex size-10 flex-col items-center justify-center rounded-full border border-white/20 bg-white/[0.08] cursor-grab active:cursor-grabbing touch-none hover:bg-white/[0.14] transition-colors motion-reduce:transition-none"
      >
        <span
          aria-hidden="true"
          className="size-3.5 rounded-full border border-white/70 shadow-sm"
          style={{
            backgroundColor: tool === 'eraser' ? '#f43f5e' : activeColor,
          }}
        />
        <GripHorizontal className="mt-0.5 size-2.5 text-white/55" />
      </button>

      {/* Subtle Close Button on top-right rim */}
      <button
        type="button"
        aria-label="Close radial wheel"
        title="Close radial wheel"
        onClick={onClose}
        className="absolute -top-1.5 -right-1.5 flex size-6 items-center justify-center rounded-full border border-white/20 bg-[#1a1f2e]/95 text-slate-200 shadow-md hover:bg-rose-500/90 hover:text-white transition-colors motion-reduce:transition-none"
      >
        <X className="size-3" />
      </button>
    </div>
  );
};
