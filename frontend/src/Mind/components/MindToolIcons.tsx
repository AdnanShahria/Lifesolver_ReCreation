import React from 'react';
import { Minus, Plus, RotateCcw } from 'lucide-react';
import { cx } from '@/utils/cx';

interface ToolIconProps {
  className?: string;
  active?: boolean;
}

/** Sculpted multi-tone Fountain Pen icon with slit nib & gold breather hole */
export const FountainPenIcon: React.FC<ToolIconProps> = ({ className = 'size-4', active }) => (
  <svg viewBox="0 0 24 24" fill="none" className={className} aria-hidden="true">
    <path
      d="M14.6 3.2L20.8 9.4C21.2 9.8 21.2 10.4 20.8 10.8L18.4 13.2L10.8 5.6L13.2 3.2C13.6 2.8 14.2 2.8 14.6 3.2Z"
      fill={active ? 'rgba(255,255,255,0.92)' : 'url(#fp-cap)'}
      stroke="currentColor"
      strokeWidth="1.2"
      strokeLinejoin="round"
    />
    <path
      d="M10.8 5.6L18.4 13.2L11.4 18.6C10.9 19 10.3 19.2 9.6 19.3L3.6 20.4L4.7 14.4C4.8 13.7 5 13.1 5.4 12.6L10.8 5.6Z"
      fill={active ? 'rgba(255,255,255,0.28)' : 'currentColor'}
      fillOpacity={active ? 1 : 0.14}
      stroke="currentColor"
      strokeWidth="1.35"
      strokeLinejoin="round"
    />
    <path d="M3.6 20.4L9.2 14.8" stroke="currentColor" strokeWidth="1.3" strokeLinecap="round" />
    <circle
      cx="10.4"
      cy="13.6"
      r="1.45"
      fill={active ? '#fde047' : '#f59e0b'}
      stroke="currentColor"
      strokeWidth="0.9"
    />
    <defs>
      <linearGradient id="fp-cap" x1="11" y1="3" x2="21" y2="13" gradientUnits="userSpaceOnUse">
        <stop stopColor="#60a5fa" />
        <stop offset="1" stopColor="#6366f1" />
      </linearGradient>
    </defs>
  </svg>
);

/** Sleek dual-tone Ballpoint Pen icon */
export const PremiumPenIcon: React.FC<ToolIconProps> = ({ className = 'size-4', active }) => (
  <svg viewBox="0 0 24 24" fill="none" className={className} aria-hidden="true">
    <path
      d="M15.8 3.6L20.4 8.2C20.9 8.7 20.9 9.5 20.4 10L9.7 20.7L3.5 21.5L4.3 15.3L14 4.6C14.5 4.1 15.3 3.1 15.8 3.6Z"
      fill={active ? 'rgba(255,255,255,0.2)' : 'url(#pen-body)'}
      fillOpacity={active ? 1 : 0.25}
      stroke="currentColor"
      strokeWidth="1.4"
      strokeLinejoin="round"
    />
    <path
      d="M13.2 6.2L17.8 10.8"
      stroke="currentColor"
      strokeWidth="1.4"
      strokeLinecap="round"
    />
    <path
      d="M4.3 15.3L8.7 19.7"
      stroke={active ? '#ffffff' : '#38bdf8'}
      strokeWidth="1.6"
      strokeLinecap="round"
    />
    <path d="M3.5 21.5L5.8 19.2" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" />
    <defs>
      <linearGradient id="pen-body" x1="4" y1="20" x2="20" y2="4" gradientUnits="userSpaceOnUse">
        <stop stopColor="#38bdf8" />
        <stop offset="1" stopColor="#818cf8" />
      </linearGradient>
    </defs>
  </svg>
);

/** Sculpted Graphite Pencil icon with wooden collar & brass ferrule */
export const PremiumPencilIcon: React.FC<ToolIconProps> = ({ className = 'size-4', active }) => (
  <svg viewBox="0 0 24 24" fill="none" className={className} aria-hidden="true">
    <path
      d="M16.2 3.2L20.8 7.8L18.4 10.2L13.8 5.6L16.2 3.2Z"
      fill={active ? '#fda4af' : '#fb7185'}
      stroke="currentColor"
      strokeWidth="1.2"
      strokeLinejoin="round"
    />
    <path
      d="M13.8 5.6L18.4 10.2L9.4 19.2L4.8 14.6L13.8 5.6Z"
      fill={active ? '#fde047' : '#fbbf24'}
      fillOpacity={active ? 0.92 : 0.85}
      stroke="currentColor"
      strokeWidth="1.25"
      strokeLinejoin="round"
    />
    <path
      d="M4.8 14.6L9.4 19.2L3.5 20.5L4.8 14.6Z"
      fill={active ? '#fef3c7' : '#fed7aa'}
      stroke="currentColor"
      strokeWidth="1.2"
      strokeLinejoin="round"
    />
    <path d="M3.5 20.5L5.5 18.5" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" />
    <path d="M12.6 6.8L17.2 11.4" stroke="currentColor" strokeWidth="1" strokeOpacity="0.4" />
  </svg>
);

/** Chisel-tip Highlighter Marker icon with luminous neon tip */
export const PremiumHighlighterIcon: React.FC<ToolIconProps> = ({ className = 'size-4', active }) => (
  <svg viewBox="0 0 24 24" fill="none" className={className} aria-hidden="true">
    <path
      d="M14.2 3.5L20.5 9.8C20.9 10.2 20.9 10.9 20.5 11.3L12.6 18.2L5.8 11.4L12.7 3.5C13.1 3.1 13.8 3.1 14.2 3.5Z"
      fill={active ? 'rgba(255,255,255,0.28)' : 'currentColor'}
      fillOpacity={active ? 1 : 0.14}
      stroke="currentColor"
      strokeWidth="1.35"
      strokeLinejoin="round"
    />
    <path
      d="M5.8 11.4L12.6 18.2L9.4 20.5L3.5 19.5L4.5 14.6L5.8 11.4Z"
      fill={active ? '#fde047' : '#facc15'}
      stroke="currentColor"
      strokeWidth="1.2"
      strokeLinejoin="round"
    />
    <rect
      x="3"
      y="20.4"
      width="12"
      height="2"
      rx="1"
      fill={active ? '#fde047' : '#facc15'}
      fillOpacity="0.7"
    />
  </svg>
);

/** Dual-tone precision Rubber Eraser icon */
export const PremiumEraserIcon: React.FC<ToolIconProps> = ({ className = 'size-4', active }) => (
  <svg viewBox="0 0 24 24" fill="none" className={className} aria-hidden="true">
    <path
      d="M8.5 19.5H19.5"
      stroke="currentColor"
      strokeWidth="1.4"
      strokeLinecap="round"
      strokeOpacity="0.55"
    />
    <path
      d="M12.6 4.4L19.6 11.4C20.3 12.1 20.3 13.2 19.6 13.9L14 19.5H7.2L3.8 16.1C3.1 15.4 3.1 14.3 3.8 13.6L10.1 4.4C10.8 3.7 11.9 3.7 12.6 4.4Z"
      fill={active ? 'rgba(255,255,255,0.22)' : 'currentColor'}
      fillOpacity={active ? 1 : 0.12}
      stroke="currentColor"
      strokeWidth="1.35"
      strokeLinejoin="round"
    />
    <path
      d="M6.4 11L13 17.6L10.9 19.5H7.2L3.8 16.1C3.1 15.4 3.1 14.3 3.8 13.6L6.4 11Z"
      fill={active ? '#fda4af' : '#fb7185'}
      fillOpacity={0.9}
      stroke="currentColor"
      strokeWidth="1.2"
      strokeLinejoin="round"
    />
  </svg>
);

interface ThicknessProgressSliderProps {
  label: string;
  value: number;
  min: number;
  max: number;
  step?: number;
  color: string;
  unit?: string;
  isEraser?: boolean;
  onChange: (next: number) => void;
  dark?: boolean;
}

/**
 * Visual Thickness-Scaled Size Progress Bar Slider.
 * The progress bar itself grows visibly thicker as size goes from 1 -> 2 -> 50 -> 100,
 * paired with a live scaled dot preview so thickness is unmistakably clear.
 */
export const ThicknessProgressSlider: React.FC<ThicknessProgressSliderProps> = ({
  label,
  value,
  min,
  max,
  step = 1,
  color,
  unit = '',
  isEraser = false,
  onChange,
  dark = true,
}) => {
  const ratio = Math.max(0, Math.min(1, (value - min) / Math.max(0.001, max - min)));
  // Visual track height scales smoothly from 2px (thin hairline at 1) to 20px (chunky at 100)
  const barThickness = Math.max(2, Math.round(2 + Math.pow(ratio, 0.85) * 18));
  const previewDot = Math.max(3, Math.min(34, Math.round(3 + ratio * 31)));

  return (
    <div className="w-full space-y-2">
      <div className="flex items-center justify-between gap-2 text-[11px]">
        <span className="font-semibold opacity-85">{label}</span>
        <span className="rounded-md bg-white/10 px-1.5 py-0.5 font-mono text-[10px] font-bold tabular-nums">
          {Number.isInteger(step) ? Math.round(value) : value.toFixed(1)}
          {unit}
        </span>
      </div>

      {/* Live Scaled Visual Progress Wedge + Interactive Slider */}
      <div className="flex items-center gap-2.5">
        <div
          className={cx(
            'flex size-9 shrink-0 items-center justify-center rounded-xl border',
            dark ? 'border-white/10 bg-white/5' : 'border-slate-300 bg-slate-100',
          )}
          title={`Exact visual preview (${Math.round(value)}${unit})`}
        >
          <span
            className={cx(
              'rounded-full transition-all duration-100',
              isEraser && 'border-2 border-rose-400 bg-rose-400/25',
            )}
            style={{
              width: previewDot,
              height: previewDot,
              backgroundColor: isEraser ? undefined : color,
              boxShadow: isEraser ? undefined : `0 0 8px ${color}55`,
            }}
          />
        </div>

        <div className="relative flex h-7 flex-1 items-center">
          {/* Tapered background track showing 1 -> 100 thickness ramp */}
          <svg
            viewBox="0 0 120 24"
            preserveAspectRatio="none"
            className="pointer-events-none absolute inset-x-0 h-6 w-full"
          >
            <path
              d="M0 11 L120 2 L120 22 L0 13 Z"
              fill={dark ? 'rgba(255,255,255,0.12)' : 'rgba(15,23,42,0.12)'}
            />
            <clipPath id={`thick-clip-${label.replace(/\s+/g, '')}`}>
              <rect x="0" y="0" width={Math.max(1, ratio * 120)} height="24" />
            </clipPath>
            <path
              d="M0 11 L120 2 L120 22 L0 13 Z"
              fill={isEraser ? '#fb7185' : color}
              clipPath={`url(#thick-clip-${label.replace(/\s+/g, '')})`}
            />
          </svg>

          {/* Dynamic solid fill bar indicating exact thickness at current value */}
          <div
            className="pointer-events-none absolute left-0 rounded-full transition-all duration-75"
            style={{
              width: `${Math.max(3, ratio * 100)}%`,
              height: `${barThickness}px`,
              backgroundColor: isEraser ? '#f43f5e' : color,
              opacity: 0.92,
              boxShadow: `0 0 10px ${isEraser ? 'rgba(244,63,94,0.45)' : `${color}66`}`,
            }}
          />

          <input
            type="range"
            min={min}
            max={max}
            step={step}
            value={value}
            onChange={(e) => onChange(Number(e.target.value))}
            aria-label={label}
            className="relative z-10 h-7 w-full cursor-pointer opacity-0"
          />

          {/* Tactile knob */}
          <span
            className="pointer-events-none absolute top-1/2 -translate-x-1/2 -translate-y-1/2 rounded-full border-2 border-white shadow-lg transition-all duration-75"
            style={{
              left: `${ratio * 100}%`,
              width: `${Math.max(12, Math.min(22, barThickness + 6))}px`,
              height: `${Math.max(12, Math.min(22, barThickness + 6))}px`,
              backgroundColor: isEraser ? '#f43f5e' : color,
            }}
          />
        </div>
      </div>

      {/* Reference thickness ticks: 1 / 25 / 50 / 100 */}
      <div className="flex items-center justify-between px-11 text-[9px] font-mono opacity-50">
        <span>{min}</span>
        <span>{Math.round(min + (max - min) * 0.25)}</span>
        <span>{Math.round(min + (max - min) * 0.5)}</span>
        <span>{max}</span>
      </div>
    </div>
  );
};

interface CornerZoomPillProps {
  zoom: number;
  min?: number;
  max?: number;
  step?: number;
  onChange: (next: number) => void;
  onFit?: () => void;
  dark?: boolean;
  className?: string;
}

/** Accessible corner Zoom pill for Study Canvas, Note Editor, and Floating Board */
export const CornerZoomPill: React.FC<CornerZoomPillProps> = ({
  zoom,
  min = 0.5,
  max = 3.0,
  step = 0.15,
  onChange,
  onFit,
  dark = true,
  className,
}) => (
  <div
    className={cx(
      'inline-flex items-center gap-0.5 rounded-2xl border px-1.5 py-1 shadow-xl backdrop-blur-xl',
      dark
        ? 'border-white/15 bg-[#0f1320]/90 text-slate-100'
        : 'border-slate-300/90 bg-white/92 text-slate-900',
      className,
    )}
  >
    <button
      type="button"
      onClick={() => onChange(Math.max(min, Number((zoom - step).toFixed(2))))}
      title="Zoom out"
      className="flex size-6 items-center justify-center rounded-lg transition-colors hover:bg-white/15"
    >
      <Minus className="size-3" />
    </button>
    <button
      type="button"
      onClick={() => onChange(1)}
      title="Reset to 100%"
      className="min-w-11 rounded-lg px-1 py-0.5 text-center font-mono text-[11px] font-bold tabular-nums hover:bg-white/15"
    >
      {Math.round(zoom * 100)}%
    </button>
    <button
      type="button"
      onClick={() => onChange(Math.min(max, Number((zoom + step).toFixed(2))))}
      title="Zoom in"
      className="flex size-6 items-center justify-center rounded-lg transition-colors hover:bg-white/15"
    >
      <Plus className="size-3" />
    </button>
    {onFit && (
      <>
        <div className="mx-0.5 h-3.5 w-px bg-current opacity-15" />
        <button
          type="button"
          onClick={onFit}
          title="Fit / Reset Zoom"
          className="inline-flex items-center gap-1 rounded-lg px-1.5 py-0.5 text-[10px] font-bold text-blue-400 hover:bg-blue-500/15"
        >
          <RotateCcw className="size-2.5" />
          <span>Fit</span>
        </button>
      </>
    )}
  </div>
);
