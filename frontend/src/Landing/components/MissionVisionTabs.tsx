import React, { useState } from 'react';
import {
  RiCompass3Line,
  RiFocus3Line,
  RiShieldCheckLine,
  RiStackLine,
  RiArrowRightLine,
  RiCheckboxCircleFill,
  RiSparkling2Line,
  RiFlashlightLine,
  RiLock2Line,
  RiTerminalBoxLine,
  RiPulseLine,
  RiCpuLine,
  RiLineChartLine,
  RiRefreshLine,
  RiEqualizerLine,
  RiDatabase2Line,
  RiEyeOffLine,
  RiFireLine,
  RiCalendarLine,
  RiWallet3Line,
  RiBrainLine,
  RiHeartPulseLine,
} from '@remixicon/react';
import { cx } from '@/utils/cx';
import { Chip } from '@/components/base/badges/chip';
import { StatusDot } from '@/components/base/badges/status-dot';
import { Button } from '@/components/base/buttons/button';
import { LinkButton } from '@/components/base/buttons/link-button';
import { Divider } from '@/components/base/divider/divider';
import { Meter } from '@/components/base/meter/meter';
import { ProgressBar } from '@/components/base/progress/progress';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { DirectionalReveal, type ScrollDirection } from './MotionReveal';

type TabKey = 'mission' | 'vision' | 'invariants' | 'math';

export const MissionVisionTabs: React.FC<{ scrollDirection?: ScrollDirection }> = ({
  scrollDirection = 'down',
}) => {
  const [activeTab, setActiveTab] = useState<TabKey>('mission');
  const [selectedVertical, setSelectedVertical] = useState<number>(0);
  const [isSimulatingStress, setIsSimulatingStress] = useState<boolean>(false);
  const [isVerifyingCrypto, setIsVerifyingCrypto] = useState<boolean>(false);
  const [verifiedTimestamp, setVerifiedTimestamp] = useState<string>('Just now');
  const [activeTriggerIndex, setActiveTriggerIndex] = useState<number>(0);

  const tabs: Array<{ id: TabKey; label: string; icon: React.ComponentType<{ className?: string }> }> = [
    { id: 'mission', label: 'Why LifeSolver', icon: RiFocus3Line },
    { id: 'vision', label: 'Daily Calm', icon: RiSparkling2Line },
    { id: 'invariants', label: 'Privacy Promise', icon: RiShieldCheckLine },
    { id: 'math', label: 'How It Connects', icon: RiTerminalBoxLine },
  ];

  const contentMap = {
    mission: {
      tag: 'Why LifeSolver',
      badgeText: 'All-in-One Life App',
      headline: 'End the daily chaos of jumping between 8 apps',
      prose: [
        'Busy professionals waste hours every week bouncing between separate apps for tasks, calendars, notes, expenses, workouts, habits, documents, and contacts. Every switch breaks focus and adds stress.',
        'LifeSolver brings all 8 areas of your daily routine into one calm workspace — so when one part of your day changes, everything else adjusts smoothly with it.',
      ],
      stats: [
        { label: 'Time saved weekly', val: '14+ hrs', context: 'Less app switching', progress: 85 },
        { label: 'Apps replaced', val: '8 into 1', context: 'One calm workspace', progress: 100 },
        { label: 'Better memory', val: '3.8x', context: 'Smart notes & recall', progress: 95 },
      ],
      quote:
        'You should be able to plan your week, grow your savings, care for your health, and stay focused — all from one simple home designed around real life.',
    },
    vision: {
      tag: 'Daily calm',
      badgeText: 'Built for Busy People',
      headline: 'Run your work and personal life with effortless clarity',
      prose: [
        'Imagine opening one clean dashboard every morning and instantly seeing your priorities, energy, savings goals, and key follow-ups in complete harmony.',
        'Your notes feed directly into your weekly plans, your budget guides your big decisions, and your health habits protect your focus — with zero extra admin.',
      ],
      stats: [
        { label: 'Daily balance', val: '99%', context: 'Across all 8 tools', progress: 99 },
        { label: 'Clarity speed', val: 'Instant', context: 'Everything in one view', progress: 92 },
        { label: 'Long-term goals', val: '10 Years', context: 'Clear milestone tracking', progress: 100 },
      ],
      quote:
        'Great tools should work quietly in the background for you — giving you back your time, your attention, and your peace of mind.',
    },
    invariants: {
      tag: 'Privacy promise',
      badgeText: 'Your Data Stays Yours',
      headline: 'Promises we never compromise on',
      prose: [
        'LifeSolver was built from day one for people who care deeply about privacy — with zero ads, zero data selling, and zero sneaky tracking.',
        'Your personal notes, financial budgets, and private documents stay locked for your eyes only, and work seamlessly even when you travel offline.',
      ],
      stats: [
        { label: 'Ads & tracking', val: '0%', context: 'Always ad-free', progress: 100 },
        { label: 'Private vault', val: 'Locked', context: 'Bank-grade protection', progress: 100 },
        { label: 'Sync speed', val: 'Instant', context: 'Phone, tablet & desktop', progress: 96 },
      ],
      quote:
        'You should never have to trade your privacy just to stay organized. With LifeSolver, your personal life stays strictly yours.',
    },
    math: {
      tag: 'Smart connections',
      badgeText: 'Everything Talks Together',
      headline: 'Your day is connected — your apps should be too',
      prose: [
        'Ordinary apps treat your life like separate boxes. If you overspend this weekend, your planner doesn’t notice. If you sleep 4 hours, your to-do list still expects a marathon workday.',
        'LifeSolver connects your schedule, budget, habits, and notes automatically — gently rebalancing your plan whenever real life happens.',
      ],
      stats: [
        { label: 'Smart automations', val: '32 Helpers', context: 'Keep your day balanced', progress: 94 },
        { label: 'Less admin work', val: '84%', context: 'Simpler daily planning', progress: 84 },
        { label: 'Distraction-free', val: '100%', context: 'Zero noisy feeds', progress: 100 },
      ],
      quote:
        'True calm does not come from checking more boxes faster — it comes from knowing every part of your life is moving in the right direction.',
    },
  };

  const current = contentMap[activeTab];

  const verticalsList = [
    { name: 'Planner', fullName: 'Daily Planner', icon: RiCalendarLine, status: 'In sync', detail: 'Flexible schedules & clear daily priorities' },
    { name: 'Finance', fullName: 'Money & Budgets', icon: RiWallet3Line, status: 'On track', detail: 'Expenses, savings goals & cashflow clarity' },
    { name: 'Notes', fullName: 'Notes & Flashcards', icon: RiBrainLine, status: 'Organized', detail: 'Connected notes & smart study reminders' },
    { name: 'Health', fullName: 'Health & Sleep', icon: RiHeartPulseLine, status: 'Balanced', detail: 'Sleep, workouts & daily energy check-ins' },
    { name: 'Habits', fullName: 'Habit Tracker', icon: RiFireLine, status: '18d streak', detail: 'Simple streaks that stick long-term' },
    { name: 'Focus', fullName: 'Focus Timer', icon: RiFlashlightLine, status: 'Ready', detail: 'Distraction-free work sessions' },
    { name: 'Vault', fullName: 'Private Vault', icon: RiLock2Line, status: 'Private', detail: 'Safe home for IDs, contracts & journals' },
    { name: 'Orbit AI', fullName: 'Personal AI', icon: RiSparkling2Line, status: 'Helpful', detail: 'Smart assistant across your entire day' },
  ];

  const handleVerifyCrypto = () => {
    setIsVerifyingCrypto(true);
    setTimeout(() => {
      setIsVerifyingCrypto(false);
      setVerifiedTimestamp(
        new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' }),
      );
    }, 520);
  };

  const rippleTriggers = [
    {
      condition: 'Sleep < 6.5 hours logged',
      action: 'Auto-caps deep work blocks to 3 and flags high-friction meetings',
      pillarA: 'Health',
      pillarB: 'Focus & Planner',
    },
    {
      condition: 'Discretionary spend > 80% weekly limit',
      action: 'Suppresses impulse dining alerts and highlights pantry meal prep',
      pillarA: 'Finance',
      pillarB: 'Habits',
    },
    {
      condition: 'Sprint milestone due in < 48 hours',
      action: 'Protects 4-hour morning focus envelopes and defers routine admin',
      pillarA: 'Second Brain',
      pillarB: 'Daily Tasks',
    },
  ];

  const scrollToArchitecture = (e: React.MouseEvent) => {
    e.preventDefault();
    document.getElementById('architecture')?.scrollIntoView({ behavior: 'smooth' });
  };

  return (
    <section id="mission-vision" className="ls-section-rule py-12 sm:py-24 relative">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        {/* Section Header */}
        <DirectionalReveal direction="auto" scrollDirection={scrollDirection} className="text-center max-w-3xl mx-auto mb-8 sm:mb-12 space-y-3 sm:space-y-4">
          <Chip variant="subtle" color="neutral" className="inline-flex items-center gap-1.5 rounded-full px-3">
            <RiCompass3Line className="size-3.5 text-accent-600" aria-hidden />
            <span>Our Philosophy</span>
          </Chip>
          <h2 className="text-title-1-semibold sm:text-display-2-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.12]">
            A scattered day shouldn’t steal your best work.
          </h2>
          <p className="text-body-regular sm:text-headline-regular text-text-secondary max-w-2xl mx-auto leading-relaxed">
            See how LifeSolver simplifies your routine, protects your privacy, and keeps everything in balance.
          </p>
        </DirectionalReveal>

        {/* BoardUI Segmented Switcher */}
        <div className="flex justify-center mb-8 sm:mb-10">
          <SegmentedControl
            aria-label="Sovereign Doctrine tabs"
            selectedKeys={[activeTab]}
            onSelectionChange={(keys) => {
              const next = Array.from(keys)[0] as TabKey | undefined;
              if (next) setActiveTab(next);
            }}
            className="flex-wrap justify-center rounded-2xl p-1.5"
          >
            {tabs.map((t) => {
              const Icon = t.icon;
              return (
                <SegmentedControlItem key={t.id} id={t.id} className="px-3 py-1.5 rounded-xl">
                  <Icon className="size-3.5 shrink-0" aria-hidden />
                  <span>{t.label}</span>
                </SegmentedControlItem>
              );
            })}
          </SegmentedControl>
        </div>

        {/* Split Bento Grid (7:5) */}
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-5 sm:gap-6 items-stretch">
          {/* Left: Editorial Doctrine Card (Clean flat pull-quote, no nested box) */}
          <DirectionalReveal direction="left" scrollDirection={scrollDirection} className="lg:col-span-7 flex flex-col">
            <div className="ls-surface-card p-5 sm:p-8 lg:p-10 rounded-3xl flex flex-col justify-between h-full gap-6">
              <div key={activeTab} className="td-popover-enter space-y-5">
                <div className="flex flex-wrap items-center gap-2">
                  <Chip variant="caption" color="blue" className="font-mono">
                    {current.tag}
                  </Chip>
                  <Chip variant="caption" color="neutral" className="font-mono">
                    {current.badgeText}
                  </Chip>
                </div>

                <h3 className="text-title-1-semibold sm:text-display-3-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.15]">
                  {current.headline}
                </h3>

                <div className="space-y-3.5 text-body-regular sm:text-headline-regular text-text-secondary leading-relaxed">
                  {current.prose.map((paragraph, idx) => (
                    <p key={idx}>{paragraph}</p>
                  ))}
                </div>
              </div>

              <blockquote className="pt-4 border-t border-separator-border">
                <div className="border-l-2 border-accent-500 pl-4 py-0.5 space-y-2.5">
                  <p className="font-apple-serif text-body-regular sm:text-headline-medium text-text-primary leading-relaxed">
                    "{current.quote}"
                  </p>
                  <div className="flex items-center gap-2 text-caption-2-medium text-text-tertiary">
                    <span>The LifeSolver Way</span>
                  </div>
                </div>
              </blockquote>
            </div>
          </DirectionalReveal>

          {/* Right: Interactive BoardUI Telemetry Stack */}
          <DirectionalReveal direction="right" scrollDirection={scrollDirection} delay={0.08} className="lg:col-span-5 flex flex-col gap-4">
            <div className="ls-surface-card p-5 sm:p-6 rounded-3xl">
              {activeTab === 'mission' && (
                <div className="td-popover-enter space-y-5">
                  <div className="flex items-center justify-between pb-3.5 border-b border-separator-border">
                    <div className="flex items-center gap-2.5">
                      <span className="size-8 rounded-xl bg-status-blue-background text-status-blue-text flex items-center justify-center">
                        <RiStackLine className="size-4" aria-hidden />
                      </span>
                      <div>
                        <div className="text-body-medium font-semibold text-text-primary">
                          8 Verticals Harmonized
                        </div>
                        <div className="text-caption-1-regular text-text-secondary">
                          Synchronized relational graph
                        </div>
                      </div>
                    </div>
                    <Chip variant="caption" color="lime" className="font-mono">
                      8/8 Coherent
                    </Chip>
                  </div>

                  <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
                    {verticalsList.map((vert, idx) => {
                      const Icon = vert.icon;
                      const isSelected = selectedVertical === idx;
                      return (
                        <button
                          key={vert.name}
                          type="button"
                          onClick={() => setSelectedVertical(idx)}
                          className={cx(
                            'p-2.5 rounded-xl text-left border transition-colors text-caption-1-medium flex flex-col justify-between min-h-16 cursor-pointer',
                            isSelected
                              ? 'bg-status-blue-background border-accent-500 text-text-primary'
                              : 'bg-background-secondary-default border-separator-border text-text-secondary hover:text-text-primary hover:border-border-button-hover',
                          )}
                        >
                          <div className="flex items-center justify-between w-full">
                            <Icon
                              className={cx(
                                'size-4',
                                isSelected ? 'text-accent-600' : 'text-foreground-icon-secondary',
                              )}
                              aria-hidden
                            />
                            <RiCheckboxCircleFill
                              className={cx(
                                'size-3.5',
                                isSelected ? 'text-accent-600' : 'text-foreground-icon-quaternary',
                              )}
                              aria-hidden
                            />
                          </div>
                          <div className="font-medium text-caption-1-medium mt-2">
                            {vert.name}
                          </div>
                        </button>
                      );
                    })}
                  </div>

                  <div className="rounded-xl bg-background-secondary-default/80 p-3 space-y-1">
                    <div className="flex items-center justify-between text-caption-1-medium">
                      <span className="text-text-primary font-semibold">
                        {verticalsList[selectedVertical].fullName}
                      </span>
                      <span className="font-mono text-accent-600">
                        {verticalsList[selectedVertical].status}
                      </span>
                    </div>
                    <p className="text-caption-1-regular text-text-secondary">
                      {verticalsList[selectedVertical].detail}
                    </p>
                  </div>
                </div>
              )}

              {activeTab === 'vision' && (
                <div className="td-popover-enter space-y-5">
                  <div className="flex items-center justify-between pb-3.5 border-b border-separator-border">
                    <div className="flex items-center gap-2.5">
                      <span className="size-8 rounded-xl bg-status-blue-background text-status-blue-text flex items-center justify-center">
                        <RiPulseLine className="size-4" aria-hidden />
                      </span>
                      <div>
                        <div className="text-body-medium font-semibold text-text-primary">
                          Systemic Equilibrium Index
                        </div>
                        <div className="text-caption-1-regular text-text-secondary">
                          Dynamic entropy mitigation
                        </div>
                      </div>
                    </div>
                    <Button
                      variant="secondary"
                      size="xs"
                      leadingIcon={RiEqualizerLine}
                      onClick={() => setIsSimulatingStress(!isSimulatingStress)}
                      className="rounded-full"
                    >
                      {isSimulatingStress ? 'Reset load' : 'Simulate load'}
                    </Button>
                  </div>

                  <div className="flex items-baseline justify-between">
                    <div>
                      <div className="text-display-3-semibold font-mono text-text-primary tabular-nums">
                        <FlipCounter value={isSimulatingStress ? '98.1%' : '99.4%'} />
                      </div>
                      <div className="text-caption-1-medium text-text-secondary mt-0.5">
                        {isSimulatingStress ? 'Load auto-stabilized' : 'Nominal equilibrium'}
                      </div>
                    </div>
                    <div className="text-right">
                      <Chip variant="caption" color="lime" className="inline-flex items-center gap-1 font-mono">
                        <RiLineChartLine className="size-3.5" aria-hidden />
                        <span>+3.2% vs silos</span>
                      </Chip>
                      <div className="text-caption-2-medium text-text-tertiary font-mono mt-1">
                        Latency &lt; 50ms
                      </div>
                    </div>
                  </div>

                  <div className="space-y-3">
                    <Meter
                      label="Cognitive bandwidth"
                      value={isSimulatingStress ? 97.4 : 99.8}
                      valueLabel={isSimulatingStress ? '97.4%' : '99.8%'}
                      tone="accent"
                      size="sm"
                    />
                    <Meter
                      label="Circadian recovery"
                      value={isSimulatingStress ? 96.2 : 98.9}
                      valueLabel={isSimulatingStress ? '96.2%' : '98.9%'}
                      tone="success"
                      size="sm"
                    />
                    <Meter
                      label="Financial runway buffer"
                      value={99.5}
                      valueLabel="99.5%"
                      tone="accent"
                      size="sm"
                    />
                    <Meter
                      label="10-year milestone velocity"
                      value={100}
                      valueLabel="100.0%"
                      tone="success"
                      size="sm"
                    />
                  </div>
                </div>
              )}

              {activeTab === 'invariants' && (
                <div className="td-popover-enter space-y-5">
                  <div className="flex items-center justify-between pb-3.5 border-b border-separator-border">
                    <div className="flex items-center gap-2.5">
                      <span className="size-8 rounded-xl bg-status-lime-background text-status-lime-text flex items-center justify-center">
                        <RiShieldCheckLine className="size-4" aria-hidden />
                      </span>
                      <div>
                        <div className="text-body-medium font-semibold text-text-primary">
                          Privacy & Peace of Mind
                        </div>
                        <div className="text-caption-1-regular text-text-secondary">
                          Your personal life stays strictly yours
                        </div>
                      </div>
                    </div>
                    <Chip variant="caption" color="lime">
                      Protected
                    </Chip>
                  </div>

                  <div className="space-y-2">
                    <div className="px-3.5 py-2.5 rounded-xl bg-background-secondary-default/80 flex items-center justify-between text-caption-1-medium">
                      <span className="flex items-center gap-2 text-text-secondary">
                        <RiEyeOffLine className="size-4 text-status-lime-text" aria-hidden />
                        <span>Ads & third-party trackers</span>
                      </span>
                      <span className="font-semibold text-status-lime-text">
                        None (0%)
                      </span>
                    </div>

                    <div className="px-3.5 py-2.5 rounded-xl bg-background-secondary-default/80 flex items-center justify-between text-caption-1-medium">
                      <span className="flex items-center gap-2 text-text-secondary">
                        <RiCpuLine className="size-4 text-accent-600" aria-hidden />
                        <span>Private notes & vault access</span>
                      </span>
                      <span className="font-semibold text-text-primary">Only you</span>
                    </div>

                    <div className="px-3.5 py-2.5 rounded-xl bg-background-secondary-default/80 flex items-center justify-between text-caption-1-medium">
                      <span className="flex items-center gap-2 text-text-secondary">
                        <RiDatabase2Line className="size-4 text-status-purple-text" aria-hidden />
                        <span>Offline & cross-device sync</span>
                      </span>
                      <span className="font-semibold text-text-primary">Automatic & instant</span>
                    </div>
                  </div>

                  <Button
                    variant="secondary"
                    size="medium"
                    leadingIcon={RiRefreshLine}
                    onClick={handleVerifyCrypto}
                    disabled={isVerifyingCrypto}
                    className="w-full"
                  >
                    {isVerifyingCrypto ? 'Checking privacy status...' : 'Check privacy guarantee'}
                  </Button>

                  <div className="text-caption-2-medium text-text-secondary flex items-center justify-center gap-2">
                    <StatusDot color="green" />
                    <span>
                      Privacy status: <strong className="text-status-lime-text">100% Private & Ad-Free</strong> · {verifiedTimestamp}
                    </span>
                  </div>
                </div>
              )}

              {activeTab === 'math' && (
                <div className="td-popover-enter space-y-5">
                  <div className="flex items-center justify-between pb-3.5 border-b border-separator-border">
                    <div className="flex items-center gap-2.5">
                      <span className="size-8 rounded-xl bg-status-purple-background text-status-purple-text flex items-center justify-center">
                        <RiTerminalBoxLine className="size-4" aria-hidden />
                      </span>
                      <div>
                        <div className="text-body-medium font-semibold text-text-primary">
                          Smart Everyday Connections
                        </div>
                        <div className="text-caption-1-regular text-text-secondary">
                          Automatic adjustments across your week
                        </div>
                      </div>
                    </div>
                    <Chip variant="caption" color="purple">
                      Always active
                    </Chip>
                  </div>

                  <div className="space-y-2.5">
                    {rippleTriggers.map((trig, idx) => {
                      const isActiveTrigger = activeTriggerIndex === idx;
                      return (
                        <button
                          key={idx}
                          type="button"
                          onClick={() => setActiveTriggerIndex(idx)}
                          className={cx(
                            'w-full text-left p-3.5 rounded-xl border transition-colors cursor-pointer space-y-1',
                            isActiveTrigger
                              ? 'bg-status-blue-background border-accent-500 text-text-primary'
                              : 'bg-background-secondary-default border-separator-border text-text-secondary hover:text-text-primary hover:border-border-button-hover',
                          )}
                        >
                          <div className="flex items-center justify-between">
                            <span className="font-mono text-caption-1-semibold text-accent-600">
                              {trig.pillarA} → {trig.pillarB}
                            </span>
                            {isActiveTrigger && <StatusDot color="indigo" />}
                          </div>
                          <div className="text-caption-1-semibold text-text-primary">
                            If: {trig.condition}
                          </div>
                          <div className="text-caption-1-regular text-text-secondary leading-snug">
                            Then: {trig.action}
                          </div>
                        </button>
                      );
                    })}
                  </div>
                </div>
              )}
            </div>

            {/* 3 Compact Stat Cards */}
            <div className="grid grid-cols-3 gap-2.5 sm:gap-3">
              {current.stats.map((s, idx) => (
                <div
                  key={idx}
                  className="ls-surface-card p-3 sm:p-4 rounded-2xl flex flex-col justify-between gap-2"
                >
                  <div className="text-body-semibold sm:text-title-2-semibold font-mono text-text-primary tabular-nums">
                    {s.val}
                  </div>
                  <div className="text-caption-2-medium text-text-secondary leading-tight">
                    {s.label}
                  </div>
                  <ProgressBar aria-label={s.label} value={s.progress} showValueLabel={false} size="sm" />
                </div>
              ))}
            </div>

            <Divider variant="single" />

            {/* Action Anchor to Architectural Spec */}
            <div className="ls-surface-card p-4 rounded-2xl flex items-center justify-between gap-3">
              <div className="flex items-center gap-3 min-w-0">
                <span className="size-9 rounded-xl bg-status-blue-background text-status-blue-text flex items-center justify-center shrink-0">
                  <RiStackLine className="size-4" aria-hidden />
                </span>
                <div className="min-w-0">
                  <div className="text-body-2-semibold text-text-primary">
                    Learn how we protect your privacy
                  </div>
                  <div className="text-caption-1-regular text-text-secondary truncate">
                    Private vault · Works offline · Ad-free forever
                  </div>
                </div>
              </div>
              <LinkButton
                href="#architecture"
                onClick={scrollToArchitecture}
                variant="primary"
                size="small"
                trailingIcon={RiArrowRightLine}
              >
                Explore
              </LinkButton>
            </div>
          </DirectionalReveal>
        </div>
      </div>
    </section>
  );
};
