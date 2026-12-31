import React, { useState } from 'react';
import { RiPulseLine, RiArrowRightLine } from '@remixicon/react';
import { Chip } from '@/components/base/badges/chip';
import { Button } from '@/components/base/buttons/button';
import { Slider } from '@/components/base/slider/slider';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { DirectionalReveal, type ScrollDirection } from './MotionReveal';

interface SimulatorProps {
  onOpenAuth: () => void;
  scrollDirection?: ScrollDirection;
}

export const EquilibriumSimulator: React.FC<SimulatorProps> = ({
  onOpenAuth,
  scrollDirection = 'down',
}) => {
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
        level: 'Scattered routine',
        desc: 'Jumping between too many separate apps is quietly costing you hours and mental energy every week.',
        strokeClass: 'stroke-status-rose-text',
        chipColor: 'rose' as const,
      };
    }
    if (score < 70) {
      return {
        level: 'Room to simplify',
        desc: 'You get things done, but keeping tasks, notes, and money in separate places slows you down.',
        strokeClass: 'stroke-status-yellow-text',
        chipColor: 'yellow' as const,
      };
    }
    if (score < 88) {
      return {
        level: 'Strong momentum',
        desc: 'You have solid habits already. Bringing everything into LifeSolver frees up your remaining admin time.',
        strokeClass: 'stroke-accent-500',
        chipColor: 'blue' as const,
      };
    }
    return {
      level: 'Calm & in control',
      desc: 'Everything is working together smoothly — your schedule, focus, goals, and finances are aligned.',
      strokeClass: 'stroke-status-lime-text',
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
      label: '1. Daily planning & staying on top of tasks',
      value: planning,
      setValue: setPlanning,
    },
    {
      label: '2. Focused work without distractions',
      value: focus,
      setValue: setFocus,
    },
    {
      label: '3. Remembering what you read & learn',
      value: retention,
      setValue: setRetention,
    },
    {
      label: '4. Clarity over spending & savings goals',
      value: finance,
      setValue: setFinance,
    },
  ];

  return (
    <section id="simulator" className="ls-section-rule py-12 sm:py-24 relative">
      <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8">
        {/* Section Header */}
        <DirectionalReveal direction="auto" scrollDirection={scrollDirection} className="text-center max-w-3xl mx-auto mb-8 sm:mb-14 space-y-3 sm:space-y-4">
          <Chip variant="subtle" color="blue" className="inline-flex items-center gap-1.5 rounded-full px-3">
            <RiPulseLine className="size-3.5" aria-hidden />
            <span>Time-Saved Calculator</span>
          </Chip>
          <h2 className="text-title-1-semibold sm:text-display-2-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.12]">
            See how much time you can win back.
          </h2>
          <p className="text-body-regular sm:text-headline-regular text-text-secondary leading-relaxed">
            Adjust the sliders to match your current week and estimate your balance score and hours saved.
          </p>
        </DirectionalReveal>

        {/* Unified Single-Layer Simulator Panel */}
        <div className="ls-surface-card rounded-3xl p-5 sm:p-8 lg:p-10">
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 lg:gap-8 items-center">
            {/* Left Column: 4 BoardUI Sliders */}
            <DirectionalReveal direction="left" scrollDirection={scrollDirection} className="lg:col-span-7 space-y-4 sm:space-y-5">
              {sliders.map((slider, idx) => (
                <Slider
                  key={idx}
                  label={slider.label}
                  minValue={10}
                  maxValue={100}
                  value={slider.value}
                  onChange={slider.setValue}
                  formatValue={(v) => `${v}%`}
                  showTooltip
                />
              ))}

              <div className="grid grid-cols-2 gap-3 pt-4 border-t border-separator-border">
                <div className="rounded-xl bg-background-secondary-default/75 p-3.5 space-y-1">
                  <span className="text-caption-2-medium sm:text-caption-1-medium text-text-secondary">
                    Time lost switching apps
                  </span>
                  <div className="text-headline-semibold sm:text-title-2-semibold font-mono text-status-rose-text tabular-nums">
                    ~<FlipCounter value={hoursLost} /> hrs/wk
                  </div>
                </div>

                <div className="rounded-xl bg-background-secondary-default/75 p-3.5 space-y-1">
                  <span className="text-caption-2-medium sm:text-caption-1-medium text-text-secondary">
                    Hours saved weekly
                  </span>
                  <div className="text-headline-semibold sm:text-title-2-semibold font-mono text-status-lime-text tabular-nums">
                    +<FlipCounter value={hoursReclaimed} /> hrs/wk
                  </div>
                </div>
              </div>
            </DirectionalReveal>

            {/* Right Column: Radial Equilibrium Instrument (Clean divider, zero nested box) */}
            <DirectionalReveal
              direction="right"
              scrollDirection={scrollDirection}
              delay={0.08}
              className="lg:col-span-5 pt-6 lg:pt-0 border-t lg:border-t-0 lg:border-l border-separator-border lg:pl-8"
            >
              <div className="flex flex-col items-center text-center space-y-4">
                <div className="relative size-40 sm:size-44 flex items-center justify-center">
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
                      className={diagnosis.strokeClass}
                      strokeWidth="10"
                      strokeLinecap="round"
                      strokeDasharray={circumference}
                      strokeDashoffset={strokeDashoffset}
                      fill="transparent"
                      style={{ transition: 'stroke-dashoffset 320ms cubic-bezier(0.16, 1, 0.3, 1)' }}
                    />
                  </svg>

                  <div className="absolute inset-0 flex flex-col items-center justify-center">
                    <span className="text-display-3-semibold font-mono text-text-primary tabular-nums">
                      <FlipCounter value={equilibriumScore} />
                    </span>
                    <span className="text-caption-2-medium font-mono text-text-secondary mt-0.5">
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

                <Button
                  variant="primary"
                  size="medium"
                  trailingIcon={RiArrowRightLine}
                  onClick={onOpenAuth}
                  className="w-full rounded-full"
                >
                  Calibrate on LifeSolver
                </Button>
              </div>
            </DirectionalReveal>
          </div>
        </div>
      </div>
    </section>
  );
};
