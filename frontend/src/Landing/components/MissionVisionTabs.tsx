import React, { useState } from 'react';
import {
  Compass,
  Target,
  ShieldCheck,
  Layers,
  ArrowRight,
  CheckCircle2,
  Sparkles,
  Zap,
  Lock,
  Binary,
  Activity,
  Cpu,
  TrendingUp,
  RefreshCw,
  Sliders,
  Database,
  EyeOff,
  Flame,
  Calendar,
  Wallet,
  Brain,
  Heart,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { ProgressTrack } from '@/components/base/progress/progress';
import { Chip } from '@/components/base/badges/chip';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';

type TabKey = 'mission' | 'vision' | 'invariants' | 'math';

export const MissionVisionTabs: React.FC = () => {
  const [activeTab, setActiveTab] = useState<TabKey>('mission');
  const [selectedVertical, setSelectedVertical] = useState<number>(0);
  const [isSimulatingStress, setIsSimulatingStress] = useState<boolean>(false);
  const [isVerifyingCrypto, setIsVerifyingCrypto] = useState<boolean>(false);
  const [verifiedTimestamp, setVerifiedTimestamp] = useState<string>('Just now');
  const [activeTriggerIndex, setActiveTriggerIndex] = useState<number>(0);

  const tabs: Array<{ id: TabKey; label: string; icon: React.ComponentType<{ className?: string }> }> = [
    { id: 'mission', label: 'Mission', icon: Target },
    { id: 'vision', label: 'Vision', icon: Sparkles },
    { id: 'invariants', label: 'Architectural Invariants', icon: ShieldCheck },
    { id: 'math', label: 'Relational Math', icon: Binary },
  ];

  const contentMap = {
    mission: {
      tag: 'The mission',
      badgeText: 'Unified Sovereign LifeOS',
      headline: 'The eradication of cognitive fragmentation',
      prose: [
        'Modern operators are trapped in tool fatigue—switching across a dozen disjointed apps for tasks, calendar, notes, expenses, workouts, habits, passwords, and contacts. Every context switch erodes attention and agency.',
        "LifeSolver harmonizes all 8 dimensions of daily execution into one synchronized operating system where an update in one vertical ripples with mathematical clarity across the whole.",
      ],
      stats: [
        { label: 'Hours lost to tool switching', val: '14.2 hrs/wk', context: 'Baseline context-switch drag', progress: 85 },
        { label: 'Separate apps replaced', val: '8 into 1', context: 'Consolidated under one graph', progress: 100 },
        { label: 'Context retention gain', val: '3.8x', context: 'Relational recall continuity', progress: 95 },
      ],
      quote:
        'A human being should be able to organize goals, architect systems, master nutrition, balance ledgers, compose thoughts, and command attention. Specialization is for insects. LifeSolver is for the complete human.',
    },
    vision: {
      tag: 'The vision',
      badgeText: 'Decade-Scale Equilibrium',
      headline: 'Operate with institutional composure',
      prose: [
        'We envision a future where independent builders and professionals wield the operational clarity of a well-run aerospace organization.',
        'Where your second brain directly informs your daily planner, your capital runway shapes your risk envelope, and physical routines guard your focus without administrative overhead.',
      ],
      stats: [
        { label: 'Systemic equilibrium', val: '99.4%', context: 'Target balance across 8 pillars', progress: 99 },
        { label: 'Decision latency', val: '< 50ms', context: 'Real-time tradeoff clarity', progress: 92 },
        { label: 'Planning horizon', val: '10 Years', context: 'Continuous milestone alignment', progress: 100 },
      ],
      quote:
        'Sovereignty is not a talking point; it is an architectural reality. Either you own the operating system of your life, or attention algorithms own you.',
    },
    invariants: {
      tag: 'The 4 invariants',
      badgeText: 'Zero-Knowledge Enclave Laws',
      headline: 'Principles we never compromise',
      prose: [
        'We built LifeSolver with foundational architectural laws that cannot be relaxed for ad revenue, growth hacks, or opaque third-party SDKs.',
        'These invariants are anchored directly into our schema and cryptographic layer: zero telemetry, client-side zero-knowledge encryption, and sub-20ms distributed edge replication.',
      ],
      stats: [
        { label: 'Ad & telemetry tracking', val: '0.00%', context: 'Strict zero-telemetry mandate', progress: 100 },
        { label: 'Encryption grade', val: 'AES-256', context: 'Client-side vault with zero server keys', progress: 100 },
        { label: 'Edge latency', val: '18 ms', context: 'Global Cloudflare D1 SQLite', progress: 96 },
      ],
      quote:
        'When the architecture is uncompromising, trust does not require blind faith—it is verified by mathematics.',
    },
    math: {
      tag: 'Equilibrium dynamics',
      badgeText: 'Thermodynamic State Graph',
      headline: 'Life is a relational system, not isolated buckets',
      prose: [
        'Conventional productivity tools treat your life as disconnected silos. If you overspend on Friday, your task manager does not notice. If you sleep 4 hours, your to-do list still schedules 12 hours of deep work.',
        'LifeSolver models your day as a connected state graph: an expenditure in one pillar updates the boundary conditions of the others.',
      ],
      stats: [
        { label: 'Cross-module triggers', val: '32 Checks', context: 'Active ripple synchronization', progress: 94 },
        { label: 'Entropy reduction', val: '84%', context: 'Reduction in daily planning friction', progress: 84 },
        { label: 'Algorithmic detox', val: '100%', context: 'Zero engagement bait', progress: 100 },
      ],
      quote:
        'True serenity does not come from frantically checking more boxes; it comes from knowing that every element of your life is in equilibrium.',
    },
  };

  const current = contentMap[activeTab];

  const verticalsList = [
    { name: 'Daily Planner', icon: Calendar, status: 'Active sync', detail: 'Dynamic time-blocking & priority gating' },
    { name: 'Financial Ledger', icon: Wallet, status: 'Audited', detail: 'Dual-ledger capital & runway tracker' },
    { name: 'Second Brain', icon: Brain, status: 'Indexed', detail: 'Bidirectional knowledge graph & SM-2 recall' },
    { name: 'Health & Sleep', icon: Heart, status: 'Optimal', detail: 'Circadian rhythm & bio-recovery metrics' },
    { name: 'Habit Engine', icon: Flame, status: '100% streak', detail: 'Consistent cadence tracking' },
    { name: 'Deep Focus', icon: Zap, status: 'Armed', detail: 'Distraction-shielded Pomodoro cockpit' },
    { name: 'Crypto Vault', icon: Lock, status: 'AES-256', detail: 'Client-side zero-knowledge store' },
    { name: 'Orbit Copilot', icon: Sparkles, status: 'Online', detail: 'Autonomous relational life assistant' },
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
    <section id="mission-vision" className="py-20 sm:py-28 relative">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        {/* Section Header */}
        <div className="text-center max-w-3xl mx-auto mb-10 sm:mb-12 space-y-4">
          <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-background-secondary-default border border-separator-border text-caption-1-medium text-text-secondary">
            <Compass className="size-3.5 text-[#0071e3] dark:text-[#64d2ff]" strokeWidth={1.75} />
            <span>The Sovereign Doctrine</span>
          </div>
          <h2 className="text-3xl sm:text-5xl font-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.1]">
            A fragmented mind cannot create a legendary life.
          </h2>
          <p className="text-base sm:text-lg text-text-secondary max-w-2xl mx-auto leading-relaxed">
            Explore the philosophical tenets and architectural laws that govern LifeSolver.
          </p>
        </div>

        {/* BoardUI Segmented Switcher */}
        <div className="flex justify-center mb-10 sm:mb-12">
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
                <SegmentedControlItem key={t.id} id={t.id} className="px-3.5 py-2 rounded-xl">
                  <Icon className="size-3.5 shrink-0" />
                  <span>{t.label}</span>
                </SegmentedControlItem>
              );
            })}
          </SegmentedControl>
        </div>

        {/* Split Bento Grid (7:5) */}
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-stretch">
          {/* Left: Editorial Doctrine Card */}
          <div className="lg:col-span-7 flex flex-col">
            <AstryxSurface
              variant="elevated"
              className="ls-surface-card p-6 sm:p-9 lg:p-10 rounded-[28px] flex flex-col justify-between h-full"
            >
              <div key={activeTab} className="td-popover-enter space-y-6">
                <div className="flex flex-wrap items-center gap-2.5">
                  <Chip variant="caption" color="blue" className="font-mono">
                    {current.tag}
                  </Chip>
                  <span className="text-caption-1-medium font-mono text-text-secondary px-2.5 py-1 rounded-md bg-background-secondary-default border border-separator-border">
                    {current.badgeText}
                  </span>
                </div>

                <h3 className="text-2xl sm:text-3xl lg:text-4xl font-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.15]">
                  {current.headline}
                </h3>

                <div className="space-y-4 text-base text-text-secondary leading-relaxed">
                  {current.prose.map((paragraph, idx) => (
                    <p key={idx}>{paragraph}</p>
                  ))}
                </div>
              </div>

              <blockquote className="mt-8 p-6 rounded-2xl bg-background-secondary-default/80 border border-separator-border border-l-4 border-l-[#0071e3]">
                <p className="font-apple-serif text-base sm:text-lg text-text-primary leading-relaxed">
                  "{current.quote}"
                </p>
                <div className="mt-4 flex items-center gap-2 text-caption-1-medium font-mono text-text-secondary">
                  <span className="w-5 h-px bg-[#0071e3]" />
                  <span>LifeSolver Operating Doctrine</span>
                </div>
              </blockquote>
            </AstryxSurface>
          </div>

          {/* Right: Interactive Telemetry Stack */}
          <div className="lg:col-span-5 flex flex-col gap-5">
            <AstryxSurface variant="elevated" className="ls-surface-card p-6 rounded-[28px]">
              {activeTab === 'mission' && (
                <div className="td-popover-enter space-y-5">
                  <div className="flex items-center justify-between pb-3.5 border-b border-separator-border">
                    <div className="flex items-center gap-2.5">
                      <span className="size-8 rounded-xl bg-[#0071e3]/10 text-[#0071e3] dark:text-[#64d2ff] flex items-center justify-center">
                        <Layers className="size-4" strokeWidth={1.75} />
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
                          key={idx}
                          type="button"
                          onClick={() => setSelectedVertical(idx)}
                          className={cx(
                            'p-2.5 rounded-xl text-left border transition-colors text-caption-1-medium flex flex-col justify-between min-h-17.5 cursor-pointer',
                            isSelected
                              ? 'bg-[#0071e3]/10 border-[#0071e3]/40 text-text-primary'
                              : 'bg-background-secondary-default/70 border-separator-border text-text-secondary hover:text-text-primary',
                          )}
                        >
                          <div className="flex items-center justify-between w-full">
                            <Icon
                              className={cx(
                                'size-3.5',
                                isSelected ? 'text-[#0071e3] dark:text-[#64d2ff]' : 'text-text-tertiary',
                              )}
                            />
                            <CheckCircle2
                              className={cx(
                                'size-3',
                                isSelected ? 'text-[#0071e3] dark:text-[#64d2ff]' : 'text-text-disabled',
                              )}
                            />
                          </div>
                          <div className="font-medium text-[11px] leading-tight mt-1.5 line-clamp-1">
                            {vert.name}
                          </div>
                        </button>
                      );
                    })}
                  </div>

                  <AstryxSurface variant="inset" className="p-3.5 space-y-1">
                    <div className="flex items-center justify-between text-caption-1-medium">
                      <span className="text-text-primary font-semibold">
                        {verticalsList[selectedVertical].name}
                      </span>
                      <span className="font-mono text-[#0071e3] dark:text-[#64d2ff]">
                        {verticalsList[selectedVertical].status}
                      </span>
                    </div>
                    <p className="text-caption-1-regular text-text-secondary">
                      {verticalsList[selectedVertical].detail}
                    </p>
                  </AstryxSurface>
                </div>
              )}

              {activeTab === 'vision' && (
                <div className="td-popover-enter space-y-5">
                  <div className="flex items-center justify-between pb-3.5 border-b border-separator-border">
                    <div className="flex items-center gap-2.5">
                      <span className="size-8 rounded-xl bg-[#0071e3]/10 text-[#0071e3] dark:text-[#64d2ff] flex items-center justify-center">
                        <Activity className="size-4" strokeWidth={1.75} />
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
                    <button
                      type="button"
                      onClick={() => setIsSimulatingStress(!isSimulatingStress)}
                      className="px-2.5 py-1 rounded-full bg-background-secondary-default hover:bg-background-tertiary-default border border-border-button-default text-[11px] font-mono text-text-primary flex items-center gap-1.5 transition-colors cursor-pointer"
                    >
                      <Sliders className="size-3 text-[#0071e3]" />
                      <span>{isSimulatingStress ? 'Reset load' : 'Simulate load'}</span>
                    </button>
                  </div>

                  <div className="flex items-baseline justify-between">
                    <div>
                      <div className="text-4xl font-semibold font-mono tracking-tight text-text-primary tabular-nums">
                        <FlipCounter value={isSimulatingStress ? '98.1%' : '99.4%'} />
                      </div>
                      <div className="text-caption-1-medium text-text-secondary mt-0.5">
                        {isSimulatingStress ? 'Load auto-stabilized' : 'Nominal equilibrium'}
                      </div>
                    </div>
                    <div className="text-right">
                      <div className="inline-flex items-center gap-1 text-emerald-600 dark:text-emerald-400 text-caption-1-semibold font-mono">
                        <TrendingUp className="size-3.5" />
                        <span>+3.2% vs silos</span>
                      </div>
                      <div className="text-[11px] text-text-tertiary font-mono mt-0.5">
                        Latency &lt; 50ms
                      </div>
                    </div>
                  </div>

                  <div className="space-y-3">
                    {[
                      {
                        name: 'Cognitive bandwidth',
                        val: isSimulatingStress ? '97.4%' : '99.8%',
                        width: isSimulatingStress ? 97 : 99,
                        color: 'text-[#0071e3]',
                      },
                      {
                        name: 'Circadian recovery',
                        val: isSimulatingStress ? '96.2%' : '98.9%',
                        width: isSimulatingStress ? 96 : 98,
                        color: 'text-emerald-500',
                      },
                      {
                        name: 'Financial runway buffer',
                        val: '99.5%',
                        width: 99,
                        color: 'text-indigo-500',
                      },
                      {
                        name: '10-year milestone velocity',
                        val: '100.0%',
                        width: 100,
                        color: 'text-violet-500',
                      },
                    ].map((row, idx) => (
                      <div key={idx} className="space-y-1.5">
                        <div className="flex justify-between text-caption-1-medium">
                          <span className="text-text-secondary">{row.name}</span>
                          <span className="font-mono text-text-primary tabular-nums">{row.val}</span>
                        </div>
                        <ProgressTrack percentage={row.width} size="sm" className={row.color} />
                      </div>
                    ))}
                  </div>
                </div>
              )}

              {activeTab === 'invariants' && (
                <div className="td-popover-enter space-y-5">
                  <div className="flex items-center justify-between pb-3.5 border-b border-separator-border">
                    <div className="flex items-center gap-2.5">
                      <span className="size-8 rounded-xl bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 flex items-center justify-center">
                        <ShieldCheck className="size-4" strokeWidth={1.75} />
                      </span>
                      <div>
                        <div className="text-body-medium font-semibold text-text-primary">
                          Cryptographic Vault Integrity
                        </div>
                        <div className="text-caption-1-regular text-text-secondary">
                          AES-256-GCM hardware enclave
                        </div>
                      </div>
                    </div>
                    <Chip variant="caption" color="lime" className="font-mono">
                      Zero-Leak
                    </Chip>
                  </div>

                  <div className="space-y-2.5">
                    <div className="p-3 rounded-xl bg-background-secondary-default border border-separator-border flex items-center justify-between text-caption-1-medium">
                      <span className="flex items-center gap-2 text-text-secondary">
                        <EyeOff className="size-4 text-emerald-500" />
                        <span>Telemetry & ad tracking</span>
                      </span>
                      <span className="font-mono font-semibold text-emerald-600 dark:text-emerald-400">
                        0.00%
                      </span>
                    </div>

                    <div className="p-3 rounded-xl bg-background-secondary-default border border-separator-border flex items-center justify-between text-caption-1-medium">
                      <span className="flex items-center gap-2 text-text-secondary">
                        <Cpu className="size-4 text-[#0071e3]" />
                        <span>Client secret key storage</span>
                      </span>
                      <span className="font-mono font-semibold text-text-primary">Volatile RAM only</span>
                    </div>

                    <div className="p-3 rounded-xl bg-background-secondary-default border border-separator-border flex items-center justify-between text-caption-1-medium">
                      <span className="flex items-center gap-2 text-text-secondary">
                        <Database className="size-4 text-indigo-500" />
                        <span>Edge distributed DB</span>
                      </span>
                      <span className="font-mono font-semibold text-text-primary">Cloudflare D1 (18ms)</span>
                    </div>
                  </div>

                  <button
                    type="button"
                    onClick={handleVerifyCrypto}
                    disabled={isVerifyingCrypto}
                    className="w-full py-2.5 px-3 rounded-xl bg-background-secondary-default hover:bg-background-tertiary-default border border-border-button-default text-caption-1-semibold font-mono text-text-primary flex items-center justify-center gap-2 transition-colors cursor-pointer"
                  >
                    <RefreshCw
                      className={cx('size-3.5 text-emerald-500', isVerifyingCrypto && 'animate-spin')}
                    />
                    <span>
                      {isVerifyingCrypto ? 'Verifying enclave...' : 'Run cryptographic verification'}
                    </span>
                  </button>

                  <div className="text-[11px] font-mono text-text-secondary text-center">
                    Enclave state: <span className="text-emerald-600 dark:text-emerald-400 font-semibold">VERIFIED_SECURE</span> · {verifiedTimestamp}
                  </div>
                </div>
              )}

              {activeTab === 'math' && (
                <div className="td-popover-enter space-y-5">
                  <div className="flex items-center justify-between pb-3.5 border-b border-separator-border">
                    <div className="flex items-center gap-2.5">
                      <span className="size-8 rounded-xl bg-indigo-500/10 text-indigo-600 dark:text-indigo-400 flex items-center justify-center">
                        <Binary className="size-4" strokeWidth={1.75} />
                      </span>
                      <div>
                        <div className="text-body-medium font-semibold text-text-primary">
                          Relational Graph Engine
                        </div>
                        <div className="text-caption-1-regular text-text-secondary">
                          32 cross-pillar equilibrium rules
                        </div>
                      </div>
                    </div>
                    <Chip variant="caption" color="purple" className="font-mono">
                      Active loop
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
                              ? 'bg-indigo-500/10 border-indigo-500/35 text-text-primary'
                              : 'bg-background-secondary-default/70 border-separator-border text-text-secondary hover:text-text-primary',
                          )}
                        >
                          <div className="flex items-center justify-between">
                            <span className="font-mono text-[11px] font-semibold text-indigo-600 dark:text-indigo-400">
                              {trig.pillarA} → {trig.pillarB}
                            </span>
                            {isActiveTrigger && <span className="size-1.5 rounded-full bg-indigo-500" />}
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
            </AstryxSurface>

            {/* 3 Tabular Stat Cards */}
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
              {current.stats.map((s, idx) => (
                <AstryxSurface
                  key={idx}
                  variant="elevated"
                  className="ls-surface-card p-4 rounded-2xl flex flex-col justify-between gap-2.5"
                >
                  <div className="text-title-2-semibold font-mono text-text-primary tracking-tight tabular-nums">
                    {s.val}
                  </div>
                  <div>
                    <div className="text-caption-1-semibold text-text-primary line-clamp-1">
                      {s.label}
                    </div>
                    <div className="text-[11px] text-text-secondary leading-tight mt-0.5">
                      {s.context}
                    </div>
                  </div>
                  <ProgressTrack percentage={s.progress} size="sm" className="text-[#0071e3]" />
                </AstryxSurface>
              ))}
            </div>

            {/* Action Anchor to Architectural Spec */}
            <a
              href="#architecture"
              onClick={scrollToArchitecture}
              className="group flex items-center justify-between w-full p-4 rounded-2xl ls-surface-card"
            >
              <div className="flex items-center gap-3">
                <span className="size-9 rounded-xl bg-[#0071e3]/10 text-[#0071e3] dark:text-[#64d2ff] flex items-center justify-center">
                  <Layers className="size-4" strokeWidth={1.75} />
                </span>
                <div>
                  <div className="text-body-2-semibold text-text-primary group-hover:text-[#0071e3] dark:group-hover:text-[#64d2ff] transition-colors">
                    View complete architectural spec
                  </div>
                  <div className="text-caption-1-regular font-mono text-text-secondary">
                    Zero-Knowledge AES-256 · Cloudflare D1 Edge
                  </div>
                </div>
              </div>
              <span className="inline-flex items-center gap-1 text-caption-1-semibold text-[#0071e3] dark:text-[#64d2ff]">
                <span>Inspect</span>
                <ArrowRight className="size-4 group-hover:translate-x-0.5 transition-transform" />
              </span>
            </a>
          </div>
        </div>
      </div>
    </section>
  );
};
