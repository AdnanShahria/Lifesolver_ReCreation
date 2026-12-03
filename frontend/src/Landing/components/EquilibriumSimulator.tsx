import React, { useState } from 'react';
import { Activity, ArrowRight } from 'lucide-react';
import { cx } from '@/utils/cx';
import { Chip } from '@/components/base/badges/chip';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { FlipCounter, MagneticButton } from '@/components/libraries/obsidian/MagneticButton';

interface SimulatorProps {
  onOpenAuth: () => void;
}

export const EquilibriumSimulator: React.FC<SimulatorProps> = ({ onOpenAuth }) => {
  const [planning, setPlanning] = useState(68);
  const [focus, setFocus] = useState(55);
  const [retention, setRetention] = useState(48);
  const [finance, setFinance] = useState(72);

  const equilibriumScore = Math.round(
    planning * 0.3 + focus * 0.3 + retention * 0.2 + finance * 0.2,
  );

  const getDiagnosis = (score: number) => {
    if (score < 45) {
      return {
        level: 'High cognitive entropy',
        desc: 'Fragmented tools and frequent context switches are leaking focus, recall, and capital.',
        ringColor: '#ef4444',
        chipColor: 'rose' as const,
      };
    }
    if (score < 70) {
      return {
        level: 'Fragmented cadence',
        desc: 'Individual tasks are completed, but cross-module isolation prevents long-term compounding.',
        ringColor: '#f59e0b',
        chipColor: 'yellow' as const,
      };
    }
    if (score < 88) {
      return {
        level: 'Strong operating velocity',
        desc: 'Disciplined personal routines. Unifying into LifeSolver eliminates the remaining administrative drag.',
        ringColor: '#0071e3',
        chipColor: 'blue' as const,
      };
    }
    return {
      level: 'Sovereign mastery',
      desc: 'Peak equilibrium. Full alignment across planning, intellect, focus, and financial clarity.',
      ringColor: '#10b981',
      chipColor: 'lime' as const,
    };
  };

  const diagnosis = getDiagnosis(equilibriumScore);

  const radius = 68;
  const circumference = 2 * Math.PI * radius;
  const strokeDashoffset = circumference - (equilibriumScore / 100) * circumference;

  const hoursLost = Math.max(2, Math.round(18 - equilibriumScore * 0.16));
  const hoursReclaimed = Math.round(equilibriumScore * 0.15 + 6);

  const sliders = [
    {
      label: '1. Daily time-blocking & task discipline',
      value: planning,
      setValue: setPlanning,
      color: '#0071e3',
      textClass: 'text-[#0071e3] dark:text-[#64d2ff]',
    },
    {
      label: '2. Deep work & distraction immunity',
      value: focus,
      setValue: setFocus,
      color: '#f59e0b',
      textClass: 'text-amber-600 dark:text-amber-400',
    },
    {
      label: '3. Second brain retention (SM-2 recall)',
      value: retention,
      setValue: setRetention,
      color: '#6366f1',
      textClass: 'text-indigo-600 dark:text-indigo-400',
    },
    {
      label: '4. Financial runway & cash flow clarity',
      value: finance,
      setValue: setFinance,
      color: '#10b981',
      textClass: 'text-emerald-600 dark:text-emerald-400',
    },
  ];

  return (
    <section id="simulator" className="py-20 sm:py-28 relative">
      <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8">
        {/* Section Header */}
        <div className="text-center max-w-3xl mx-auto mb-14 space-y-4">
          <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-background-secondary-default border border-separator-border text-caption-1-medium text-text-secondary">
            <Activity className="size-3.5 text-[#0071e3] dark:text-[#64d2ff]" strokeWidth={1.75} />
            <span>Diagnostic Calculator</span>
          </div>
          <h2 className="text-3xl sm:text-5xl font-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.1]">
            Simulate your systemic Life Equilibrium.
          </h2>
          <p className="text-base sm:text-lg text-text-secondary leading-relaxed">
            Calibrate your current operational state across four pillars to quantify cognitive drag and projected recovery.
          </p>
        </div>

        {/* Simulator Frame */}
        <AstryxSurface variant="elevated" className="ls-surface-card rounded-[28px] p-6 sm:p-10">
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 lg:gap-10 items-center">
            {/* Left Column: 4 Calibrated Sliders */}
            <div className="lg:col-span-7 space-y-6">
              {sliders.map((slider, idx) => {
                const pct = ((slider.value - 10) / 90) * 100;
                return (
                  <div key={idx} className="space-y-2.5">
                    <div className="flex items-center justify-between text-body-2-medium">
                      <label htmlFor={`eq-slider-${idx}`} className="text-text-primary">
                        {slider.label}
                      </label>
                      <span className={cx('font-mono font-semibold tabular-nums', slider.textClass)}>
                        {slider.value}%
                      </span>
                    </div>
                    <input
                      id={`eq-slider-${idx}`}
                      type="range"
                      min="10"
                      max="100"
                      value={slider.value}
                      onChange={(e) => slider.setValue(Number(e.target.value))}
                      className="ls-slider w-full"
                      style={{
                        color: slider.color,
                        background: `linear-gradient(to right, ${slider.color} ${pct}%, var(--color-border-button-default) ${pct}%)`,
                      }}
                    />
                  </div>
                );
              })}

              {/* Metric Impact Summary */}
              <div className="pt-2 grid grid-cols-1 sm:grid-cols-2 gap-3.5">
                <AstryxSurface variant="inset" className="p-4 space-y-1">
                  <span className="text-caption-1-medium text-text-secondary">
                    Estimated cognitive drag
                  </span>
                  <div className="text-title-2-semibold font-mono text-rose-600 dark:text-rose-400 tabular-nums">
                    ~<FlipCounter value={hoursLost} /> hrs/week
                  </div>
                </AstryxSurface>

                <AstryxSurface variant="inset" className="p-4 space-y-1">
                  <span className="text-caption-1-medium text-text-secondary">
                    Projected weekly recovery
                  </span>
                  <div className="text-title-2-semibold font-mono text-emerald-600 dark:text-emerald-400 tabular-nums">
                    +<FlipCounter value={hoursReclaimed} /> hrs/week
                  </div>
                </AstryxSurface>
              </div>
            </div>

            {/* Right Column: Radial Equilibrium Instrument */}
            <AstryxSurface
              variant="inset"
              className="lg:col-span-5 flex flex-col items-center text-center p-6 sm:p-8 rounded-2xl space-y-5"
            >
              <div className="relative size-44 flex items-center justify-center">
                <svg className="size-full -rotate-90" viewBox="0 0 160 160" aria-hidden="true">
                  <circle
                    cx="80"
                    cy="80"
                    r={radius}
                    className="stroke-border-button-default"
                    strokeWidth="10"
                    fill="transparent"
                  />
                  <circle
                    cx="80"
                    cy="80"
                    r={radius}
                    stroke={diagnosis.ringColor}
                    strokeWidth="10"
                    strokeLinecap="round"
                    strokeDasharray={circumference}
                    strokeDashoffset={strokeDashoffset}
                    fill="transparent"
                    style={{ transition: 'stroke-dashoffset 320ms cubic-bezier(0.16, 1, 0.3, 1), stroke 220ms ease' }}
                  />
                </svg>

                <div className="absolute inset-0 flex flex-col items-center justify-center">
                  <span className="text-4xl font-semibold font-mono text-text-primary tracking-tight tabular-nums">
                    <FlipCounter value={equilibriumScore} />
                  </span>
                  <span className="text-[11px] font-mono text-text-secondary mt-0.5">
                    out of 100
                  </span>
                </div>
              </div>

              <div className="space-y-2.5">
                <Chip variant="subtle" color={diagnosis.chipColor} className="font-mono">
                  {diagnosis.level}
                </Chip>
                <p className="text-body-2-regular text-text-secondary leading-relaxed max-w-xs">
                  {diagnosis.desc}
                </p>
              </div>

              <MagneticButton
                type="button"
                onClick={onOpenAuth}
                className="w-full py-3 px-6 rounded-full bg-[#0071e3] hover:bg-[#0077ed] text-text-white text-body-2-semibold flex items-center justify-center gap-2 transition-colors shadow-sm"
              >
                <span>Calibrate on LifeSolver</span>
                <ArrowRight className="size-4" />
              </MagneticButton>
            </AstryxSurface>
          </div>
        </AstryxSurface>
      </div>
    </section>
  );
};
