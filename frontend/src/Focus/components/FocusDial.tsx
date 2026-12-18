import React, { useState } from 'react';
import { motion } from 'motion/react';
import { Check, Pencil, Plus, Sparkles } from 'lucide-react';
import { cx } from '@/utils/cx';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { Popover, PopoverTrigger } from '@/components/base/popover/popover';
import { NumberField } from '@/components/base/number-field/number-field';
import { Button } from '@/components/base/buttons/button';
import { focusSfx } from '../audio/focusSfx';
import { formatClock, type FocusMode } from '../types';
import type { EnginePhase } from '../context/FocusContext';
import { FocusAmbientAura } from './FocusPrimitives';

interface FocusDialProps {
  phase: EnginePhase;
  mode: FocusMode;
  displaySeconds: number;
  elapsedSeconds: number;
  plannedMinutes: number;
  progressFraction: number;
  color: string;
  quickPresets: number[];
  onSelectDuration: (minutes: number) => void;
  onUpdatePresets: (presets: number[]) => void;
  size?: number;
}

export const FocusDial: React.FC<FocusDialProps> = ({
  phase,
  mode,
  displaySeconds,
  elapsedSeconds,
  plannedMinutes,
  progressFraction,
  color,
  quickPresets,
  onSelectDuration,
  onUpdatePresets,
  size = 276,
}) => {
  const [presetPopoverOpen, setPresetPopoverOpen] = useState(false);
  const [isEditingCustom, setIsEditingCustom] = useState(false);
  const [customMinutes, setCustomMinutes] = useState<number>(plannedMinutes);

  const isIdle = phase === 'idle';
  const isBreak = phase === 'break';
  const isStopwatch = !isBreak && mode === 'stopwatch';
  const isFlowtime = !isBreak && mode === 'flowtime';
  const activeColor = isBreak ? '#10b981' : color;

  const center = size / 2;
  const radius = size / 2 - 18;
  const circumference = 2 * Math.PI * radius;
  const dashOffset = circumference * (1 - progressFraction);

  // Glowing tip coordinates for smooth Pomo ring
  const angleRad = (progressFraction * 360 - 90) * (Math.PI / 180);
  const tipX = center + radius * Math.cos(angleRad);
  const tipY = center + radius * Math.sin(angleRad);

  const clockStr = formatClock(displaySeconds);
  const earnedBreakMinutes = Math.max(3, Math.round(elapsedSeconds / 60 / 5));

  const handleApplyCustom = () => {
    const safe = Math.min(360, Math.max(1, Math.round(customMinutes || 25)));
    onSelectDuration(safe);
    if (!quickPresets.includes(safe) && quickPresets.length < 6) {
      onUpdatePresets([...quickPresets, safe].sort((a, b) => a - b));
    }
    setIsEditingCustom(false);
    setPresetPopoverOpen(false);
  };

  return (
    <div className="relative flex flex-col items-center justify-center select-none">
      {/* Aceternity Breathing Ambient Aura */}
      <FocusAmbientAura
        color={activeColor}
        active={phase === 'running' || phase === 'break'}
        className="size-72"
      />

      <div className="relative flex items-center justify-center" style={{ width: size, height: size }}>
        <svg width={size} height={size} viewBox={`0 0 ${size} ${size}`} className="overflow-visible">
          <defs>
            <linearGradient id="ls-focus-ring-grad" x1="0%" y1="0%" x2="100%" y2="100%">
              <stop offset="0%" stopColor={activeColor} />
              <stop offset="100%" stopColor={isBreak ? '#34d399' : '#6366f1'} />
            </linearGradient>
          </defs>

          {isStopwatch ? (
            /* 60-Tick Precision Radial Stopwatch Dial */
            <g>
              {Array.from({ length: 60 }, (_, idx) => {
                const tickAngle = (idx / 60) * 360 - 90;
                const rad = tickAngle * (Math.PI / 180);
                const innerR = radius - 8;
                const outerR = idx % 5 === 0 ? radius + 3 : radius;
                const x1 = center + innerR * Math.cos(rad);
                const y1 = center + innerR * Math.sin(rad);
                const x2 = center + outerR * Math.cos(rad);
                const y2 = center + outerR * Math.sin(rad);
                const activeTickCount = phase === 'idle' ? 0 : (elapsedSeconds % 60 || (elapsedSeconds > 0 ? 60 : 0));
                const isLit = idx < activeTickCount;

                return (
                  <line
                    key={idx}
                    x1={x1}
                    y1={y1}
                    x2={x2}
                    y2={y2}
                    stroke={isLit ? activeColor : 'currentColor'}
                    strokeOpacity={isLit ? 1 : idx % 5 === 0 ? 0.25 : 0.12}
                    strokeWidth={idx % 5 === 0 ? 2.4 : 1.7}
                    strokeLinecap="round"
                    className="transition-colors duration-150 text-text-tertiary"
                  />
                );
              })}
            </g>
          ) : (
            /* Continuous Pomodoro / Flowtime Ring */
            <g>
              <circle
                cx={center}
                cy={center}
                r={radius}
                fill="none"
                stroke="currentColor"
                strokeOpacity={0.12}
                strokeWidth={7}
                className="text-text-tertiary"
              />
              {isFlowtime && phase === 'running' && (
                <motion.circle
                  cx={center}
                  cy={center}
                  r={radius + 9}
                  fill="none"
                  stroke={activeColor}
                  strokeWidth={1.5}
                  animate={{ opacity: [0.12, 0.4, 0.12], scale: [0.99, 1.02, 0.99] }}
                  transition={{ duration: 2.8, repeat: Infinity, ease: 'easeInOut' }}
                  style={{ transformOrigin: 'center' }}
                />
              )}
              <motion.circle
                cx={center}
                cy={center}
                r={radius}
                fill="none"
                stroke="url(#ls-focus-ring-grad)"
                strokeWidth={7}
                strokeLinecap="round"
                strokeDasharray={circumference}
                animate={{ strokeDashoffset: dashOffset }}
                transition={{ duration: 0.35, ease: [0.22, 1, 0.36, 1] }}
                transform={`rotate(-90 ${center} ${center})`}
              />
              {progressFraction > 0.01 && (
                <circle
                  cx={tipX}
                  cy={tipY}
                  r={5.5}
                  fill="#ffffff"
                  stroke={activeColor}
                  strokeWidth={3}
                />
              )}
            </g>
          )}
        </svg>

        {/* Center Readout + Quick Preset Popover */}
        <div className="absolute inset-0 flex flex-col items-center justify-center">
          {isIdle && mode === 'pomodoro' ? (
            <PopoverTrigger isOpen={presetPopoverOpen} onOpenChange={(open) => {
              setPresetPopoverOpen(open);
              if (open) focusSfx.playPop(true);
            }}>
              <button
                type="button"
                title="Click to switch focus duration"
                className="group flex flex-col items-center gap-1 rounded-2xl px-4 py-2 transition-transform duration-150 hover:scale-[1.03] active:scale-[0.97] cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring"
              >
                <div className="font-mono text-5xl font-bold tracking-tight text-text-primary tabular-nums">
                  <FlipCounter value={clockStr} />
                </div>
                <span className="inline-flex items-center gap-1 text-[11px] font-medium text-text-tertiary group-hover:text-violet-400 transition-colors">
                  <Pencil className="size-3" />
                  Tap to adjust preset
                </span>
              </button>

              <Popover className="w-[272px] p-3.5 td-popover-enter">
                <div className="flex items-center justify-between mb-2.5">
                  <span className="text-xs font-semibold text-text-primary">Quick Duration</span>
                  <span className="text-[11px] text-text-tertiary">Minutes</span>
                </div>

                {!isEditingCustom ? (
                  <div className="grid grid-cols-2 gap-2">
                    {quickPresets.map((mins) => {
                      const selected = plannedMinutes === mins;
                      return (
                        <button
                          key={mins}
                          type="button"
                          onClick={() => {
                            onSelectDuration(mins);
                            setPresetPopoverOpen(false);
                          }}
                          className={cx(
                            'td-pressable flex items-center justify-center rounded-xl border py-2.5 font-mono text-sm font-semibold tabular-nums cursor-pointer',
                            selected
                              ? 'border-violet-500/60 bg-violet-500/18 text-violet-300'
                              : 'border-border-button-default bg-background-secondary-default text-text-primary hover:bg-background-secondary-hover'
                          )}
                        >
                          {String(mins).padStart(2, '0')}:00
                        </button>
                      );
                    })}
                    <button
                      type="button"
                      onClick={() => {
                        focusSfx.playPop(true);
                        setCustomMinutes(plannedMinutes);
                        setIsEditingCustom(true);
                      }}
                      className="td-pressable col-span-2 flex items-center justify-center gap-1.5 rounded-xl border border-dashed border-border-button-default bg-background-secondary-default/60 py-2 text-xs font-medium text-text-secondary hover:text-text-primary cursor-pointer"
                    >
                      <Plus className="size-3.5" />
                      Custom Duration
                    </button>
                  </div>
                ) : (
                  <div className="flex flex-col gap-3">
                    <NumberField
                      label="Custom Minutes"
                      value={customMinutes}
                      onChange={(val) => {
                        focusSfx.playTick(1100, 0.025);
                        setCustomMinutes(val);
                      }}
                      minValue={1}
                      maxValue={360}
                    />
                    <div className="flex items-center justify-end gap-2">
                      <Button variant="secondary" size="small" onClick={() => setIsEditingCustom(false)}>
                        Back
                      </Button>
                      <Button size="small" onClick={handleApplyCustom}>
                        <Check className="size-3.5 mr-1" />
                        Apply
                      </Button>
                    </div>
                  </div>
                )}
              </Popover>
            </PopoverTrigger>
          ) : (
            <div className="flex flex-col items-center gap-1.5">
              <div className="font-mono text-5xl font-bold tracking-tight text-text-primary tabular-nums">
                <FlipCounter value={clockStr} />
              </div>
              {isBreak ? (
                <span className="td-badge-enter inline-flex items-center gap-1 rounded-full bg-emerald-500/15 border border-emerald-500/30 px-2.5 py-0.5 text-[11px] font-semibold text-emerald-400">
                  Recovery Break
                </span>
              ) : isFlowtime ? (
                <span className="td-badge-enter inline-flex items-center gap-1 rounded-full bg-emerald-500/12 border border-emerald-500/25 px-2.5 py-0.5 text-[11px] font-medium text-emerald-400 tabular-nums">
                  <Sparkles className="size-3" />+{earnedBreakMinutes}m break earned
                </span>
              ) : isStopwatch ? (
                <span className="text-[11px] font-medium text-text-tertiary">
                  Open-ended Stopwatch
                </span>
              ) : (
                <span className="text-[11px] font-medium text-text-tertiary tabular-nums">
                  Target {plannedMinutes}m
                </span>
              )}
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
