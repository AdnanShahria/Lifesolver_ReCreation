import React, { useState, useEffect } from 'react';
import {
  Calendar,
  Brain,
  Wallet,
  Activity,
  Play,
  Pause,
  RotateCcw,
  Lock,
  Unlock,
  Clock,
  ShieldCheck,
  Users,
  Sparkles,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { Chip } from '@/components/base/badges/chip';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { ProgressTrack } from '@/components/base/progress/progress';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { BenchoTaskCheckbox } from '@/components/libraries/bencho/BenchoTaskCheckbox';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';

export const VerticalsBento: React.FC = () => {
  // 1. Planner State
  const [plannerTasks, setPlannerTasks] = useState([
    { id: 1, label: 'Review Board Materials', done: false },
    { id: 2, label: 'Finalize Q3 Systems Architecture', done: true },
  ]);

  // 2. Mind State: Flashcard flip
  const [isFlipped, setIsFlipped] = useState(false);

  // 3. Finance State: Ledger toggle
  const [ledgerType, setLedgerType] = useState<'standard' | 'runway'>('standard');

  // 4. Health State: Habits
  const [habit1, setHabit1] = useState(true);
  const [habit2, setHabit2] = useState(false);

  // 5. Focus State: Playable Pomodoro Timer
  const [focusSeconds, setFocusSeconds] = useState(25 * 60);
  const [isFocusRunning, setIsFocusRunning] = useState(false);

  useEffect(() => {
    if (!isFocusRunning) return;
    const interval = setInterval(() => {
      setFocusSeconds((s) => {
        if (s <= 1) {
          setIsFocusRunning(false);
          return 0;
        }
        return s - 1;
      });
    }, 1000);
    return () => clearInterval(interval);
  }, [isFocusRunning]);

  const formatTime = (secs: number) => {
    const m = Math.floor(secs / 60);
    const s = secs % 60;
    return `${m.toString().padStart(2, '0')}:${s.toString().padStart(2, '0')}`;
  };

  // 6. Assets State: Vault lock
  const [isVaultUnlocked, setIsVaultUnlocked] = useState(false);

  // 7. Network State: Follow-up logged
  const [networkAlertSent, setNetworkAlertSent] = useState(false);

  // 8. Copilot State
  const [copilotExecuted, setCopilotExecuted] = useState(false);

  return (
    <section id="features" className="py-20 sm:py-28 relative">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        {/* Section Header */}
        <div className="text-center max-w-3xl mx-auto mb-14 space-y-4">
          <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-background-secondary-default border border-separator-border text-caption-1-medium text-text-secondary">
            <Sparkles className="size-3.5 text-[#0071e3] dark:text-[#64d2ff]" strokeWidth={1.75} />
            <span>The 8 Core Verticals</span>
          </div>
          <h2 className="text-3xl sm:text-5xl font-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.1]">
            Every dimension of life. Unified by design.
          </h2>
          <p className="text-base sm:text-lg text-text-secondary leading-relaxed">
            Interactive, responsive, and relationally synchronized. Test any module below directly.
          </p>
        </div>

        {/* Asymmetric 12-Column Editorial Bento Grid */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-12 gap-5">
          {/* 1. EXECUTIVE PLANNER (lg:col-span-7) */}
          <SpotlightCard
            spotlightColor="rgba(0, 113, 227, 0.08)"
            className="lg:col-span-7 rounded-3xl ls-surface-card p-6 sm:p-7 flex flex-col justify-between gap-5"
          >
            <div className="space-y-2.5">
              <div className="flex items-center justify-between">
                <span className="size-10 rounded-xl bg-[#0071e3]/10 text-[#0071e3] dark:text-[#64d2ff] flex items-center justify-center">
                  <Calendar className="size-5" strokeWidth={1.65} />
                </span>
                <Chip variant="caption" color="blue" className="font-mono">
                  Daily Flow
                </Chip>
              </div>
              <h3 className="text-title-2-semibold text-text-primary">Executive Planner</h3>
              <p className="text-body-regular text-text-secondary max-w-lg leading-relaxed">
                Eisenhower priority matrix and adaptive time-blocking that automatically rebalances downstream slots when your day shifts.
              </p>
            </div>

            <AstryxSurface variant="inset" className="p-3.5 space-y-2">
              {plannerTasks.map((task) => (
                <div
                  key={task.id}
                  onClick={() =>
                    setPlannerTasks((prev) =>
                      prev.map((t) => (t.id === task.id ? { ...t, done: !t.done } : t)),
                    )
                  }
                  className="p-2.5 rounded-xl bg-background-primary-default border border-separator-border flex items-center justify-between gap-3 cursor-pointer hover:border-[#0071e3]/40 transition-colors select-none"
                >
                  <div className="flex items-center gap-2.5 min-w-0">
                    <BenchoTaskCheckbox
                      checked={task.done}
                      completedBgClassName="bg-[#0071e3]"
                      onClick={(e) => {
                        e.stopPropagation();
                        setPlannerTasks((prev) =>
                          prev.map((t) => (t.id === task.id ? { ...t, done: !t.done } : t)),
                        );
                      }}
                    />
                    <span
                      className={cx(
                        'text-body-2-medium truncate',
                        task.done ? 'line-through text-text-tertiary' : 'text-text-primary',
                      )}
                    >
                      {task.label}
                    </span>
                  </div>
                  <span className="text-[11px] font-mono text-[#0071e3] dark:text-[#64d2ff] shrink-0">
                    {task.done ? 'Synced' : 'Tap to complete'}
                  </span>
                </div>
              ))}
            </AstryxSurface>
          </SpotlightCard>

          {/* 2. SOVEREIGN FINANCE (lg:col-span-5) */}
          <SpotlightCard
            spotlightColor="rgba(16, 185, 129, 0.08)"
            className="lg:col-span-5 rounded-3xl ls-surface-card p-6 sm:p-7 flex flex-col justify-between gap-5"
          >
            <div className="space-y-2.5">
              <div className="flex items-center justify-between">
                <span className="size-10 rounded-xl bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 flex items-center justify-center">
                  <Wallet className="size-5" strokeWidth={1.65} />
                </span>
                <Chip variant="caption" color="lime" className="font-mono">
                  Capital
                </Chip>
              </div>
              <h3 className="text-title-2-semibold text-text-primary">Sovereign Finance</h3>
              <p className="text-body-regular text-text-secondary leading-relaxed">
                Dual-ledger cash accounting with live runway countdowns and zero third-party banking aggregator leaks.
              </p>
            </div>

            <AstryxSurface variant="inset" className="p-3.5 space-y-3">
              <div className="flex items-center justify-between gap-2">
                <SegmentedControl
                  aria-label="Ledger view"
                  selectedKeys={[ledgerType]}
                  onSelectionChange={(keys) => {
                    const next = Array.from(keys)[0] as 'standard' | 'runway' | undefined;
                    if (next) setLedgerType(next);
                  }}
                >
                  <SegmentedControlItem id="standard">Standard</SegmentedControlItem>
                  <SegmentedControlItem id="runway">Runway</SegmentedControlItem>
                </SegmentedControl>
                <div className="text-title-2-semibold font-mono text-text-primary tabular-nums">
                  <FlipCounter value={ledgerType === 'standard' ? '$14,250' : '24.2 mo'} />
                </div>
              </div>
              <ProgressTrack
                percentage={ledgerType === 'standard' ? 76 : 88}
                size="sm"
                className="text-emerald-500"
              />
            </AstryxSurface>
          </SpotlightCard>

          {/* 3. MIND & SECOND BRAIN (lg:col-span-4) */}
          <SpotlightCard
            spotlightColor="rgba(99, 102, 241, 0.08)"
            className="lg:col-span-4 rounded-3xl ls-surface-card p-6 flex flex-col justify-between gap-5"
          >
            <div className="space-y-2.5">
              <div className="flex items-center justify-between">
                <span className="size-10 rounded-xl bg-indigo-500/10 text-indigo-600 dark:text-indigo-400 flex items-center justify-center">
                  <Brain className="size-5" strokeWidth={1.65} />
                </span>
                <Chip variant="caption" color="purple" className="font-mono">
                  Intellect
                </Chip>
              </div>
              <h3 className="text-title-3-semibold text-text-primary">Mind & Second Brain</h3>
              <p className="text-body-2-regular text-text-secondary leading-relaxed">
                Bidirectional Markdown notes paired with algorithmic SuperMemo SM-2 spaced repetition.
              </p>
            </div>

            <button
              type="button"
              onClick={() => setIsFlipped(!isFlipped)}
              className="w-full text-left p-3.5 rounded-2xl bg-background-secondary-default border border-border-button-default hover:border-indigo-500/40 transition-colors cursor-pointer space-y-1.5 min-h-19"
            >
              <div className="flex items-center justify-between text-[11px] font-mono">
                <span className="text-indigo-600 dark:text-indigo-400 font-semibold">SM-2 Card</span>
                <span className="text-text-tertiary">Click to flip</span>
              </div>
              <div className="text-caption-1-medium text-text-primary leading-snug">
                {isFlipped
                  ? 'A: Spaced intervals compound recall retention up to 340%.'
                  : 'Q: What is the spacing effect in long-term memory?'}
              </div>
            </button>
          </SpotlightCard>

          {/* 4. HEALTH & HABITS (lg:col-span-4) */}
          <SpotlightCard
            spotlightColor="rgba(244, 63, 94, 0.08)"
            className="lg:col-span-4 rounded-3xl ls-surface-card p-6 flex flex-col justify-between gap-5"
          >
            <div className="space-y-2.5">
              <div className="flex items-center justify-between">
                <span className="size-10 rounded-xl bg-rose-500/10 text-rose-600 dark:text-rose-400 flex items-center justify-center">
                  <Activity className="size-5" strokeWidth={1.65} />
                </span>
                <Chip variant="caption" color="rose" className="font-mono">
                  Vitality
                </Chip>
              </div>
              <h3 className="text-title-3-semibold text-text-primary">Health & Habits</h3>
              <p className="text-body-2-regular text-text-secondary leading-relaxed">
                Circadian alignment, atomic habit streaks, and restorative sleep recovery tracking.
              </p>
            </div>

            <AstryxSurface variant="inset" className="p-2.5 space-y-1.5">
              <div
                onClick={() => setHabit1(!habit1)}
                className="flex items-center justify-between p-2 rounded-xl hover:bg-background-primary-default cursor-pointer transition-colors select-none"
              >
                <div className="flex items-center gap-2.5">
                  <BenchoTaskCheckbox
                    checked={habit1}
                    completedBgClassName="bg-rose-500"
                    onClick={(e) => {
                      e.stopPropagation();
                      setHabit1(!habit1);
                    }}
                  />
                  <span className="text-caption-1-medium text-text-primary">Cardio Protocol</span>
                </div>
                <span className="text-[11px] font-mono text-rose-600 dark:text-rose-400 tabular-nums">
                  {habit1 ? '18d' : '0d'}
                </span>
              </div>

              <div
                onClick={() => setHabit2(!habit2)}
                className="flex items-center justify-between p-2 rounded-xl hover:bg-background-primary-default cursor-pointer transition-colors select-none"
              >
                <div className="flex items-center gap-2.5">
                  <BenchoTaskCheckbox
                    checked={habit2}
                    completedBgClassName="bg-rose-500"
                    onClick={(e) => {
                      e.stopPropagation();
                      setHabit2(!habit2);
                    }}
                  />
                  <span className="text-caption-1-medium text-text-primary">Cold Plunge</span>
                </div>
                <span className="text-[11px] font-mono text-text-tertiary tabular-nums">
                  {habit2 ? '1d' : '0d'}
                </span>
              </div>
            </AstryxSurface>
          </SpotlightCard>

          {/* 5. FOCUS SHIELD (lg:col-span-4) */}
          <SpotlightCard
            spotlightColor="rgba(245, 158, 11, 0.08)"
            className="lg:col-span-4 rounded-3xl ls-surface-card p-6 flex flex-col justify-between gap-5"
          >
            <div className="space-y-2.5">
              <div className="flex items-center justify-between">
                <span className="size-10 rounded-xl bg-amber-500/10 text-amber-600 dark:text-amber-400 flex items-center justify-center">
                  <Clock className="size-5" strokeWidth={1.65} />
                </span>
                <Chip variant="caption" color="yellow" className="font-mono">
                  Attention
                </Chip>
              </div>
              <h3 className="text-title-3-semibold text-text-primary">Focus Shield</h3>
              <p className="text-body-2-regular text-text-secondary leading-relaxed">
                Chrome MV3 extension with Feed Eradicator and strict deep-work interval enforcement.
              </p>
            </div>

            <AstryxSurface variant="inset" className="p-3.5 flex items-center justify-between">
              <div>
                <div className="text-title-2-semibold font-mono text-text-primary tabular-nums">
                  {formatTime(focusSeconds)}
                </div>
                <div className="text-[11px] text-text-secondary font-mono">
                  {isFocusRunning ? 'Flow active' : '25m interval'}
                </div>
              </div>
              <div className="flex items-center gap-1.5">
                <button
                  type="button"
                  onClick={() => setIsFocusRunning(!isFocusRunning)}
                  className="p-2 rounded-lg bg-background-primary-default hover:bg-background-tertiary-default text-amber-600 dark:text-amber-400 border border-border-button-default transition-colors cursor-pointer"
                  aria-label="Toggle focus timer"
                >
                  {isFocusRunning ? <Pause className="size-4" /> : <Play className="size-4" />}
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setIsFocusRunning(false);
                    setFocusSeconds(25 * 60);
                  }}
                  className="p-2 rounded-lg bg-background-primary-default hover:bg-background-tertiary-default text-text-secondary border border-border-button-default transition-colors cursor-pointer"
                  title="Reset timer"
                  aria-label="Reset focus timer"
                >
                  <RotateCcw className="size-4" />
                </button>
              </div>
            </AstryxSurface>
          </SpotlightCard>

          {/* 6. ASSETS & VAULT (lg:col-span-4) */}
          <SpotlightCard
            spotlightColor="rgba(6, 182, 212, 0.08)"
            className="lg:col-span-4 rounded-3xl ls-surface-card p-6 flex flex-col justify-between gap-5"
          >
            <div className="space-y-2.5">
              <div className="flex items-center justify-between">
                <span className="size-10 rounded-xl bg-cyan-500/10 text-cyan-600 dark:text-cyan-400 flex items-center justify-center">
                  <ShieldCheck className="size-5" strokeWidth={1.65} />
                </span>
                <Chip variant="caption" color="cyan" className="font-mono">
                  Enclave
                </Chip>
              </div>
              <h3 className="text-title-3-semibold text-text-primary">Assets & AES-256 Vault</h3>
              <p className="text-body-2-regular text-text-secondary leading-relaxed">
                Client-side encrypted inventory for warranties, hardware keys, and private documents.
              </p>
            </div>

            <button
              type="button"
              onClick={() => setIsVaultUnlocked(!isVaultUnlocked)}
              className="w-full p-3.5 rounded-2xl bg-background-secondary-default border border-border-button-default hover:border-cyan-500/40 flex items-center justify-between transition-colors cursor-pointer"
            >
              <span className="flex items-center gap-2 text-caption-1-medium font-mono text-text-primary">
                {isVaultUnlocked ? (
                  <Unlock className="size-4 text-emerald-500" />
                ) : (
                  <Lock className="size-4 text-cyan-600 dark:text-cyan-400" />
                )}
                <span>{isVaultUnlocked ? 'Vault decrypted' : 'Enclave sealed'}</span>
              </span>
              <span className="text-[11px] font-mono text-text-secondary">
                {isVaultUnlocked ? 'AES OK' : 'PBKDF2'}
              </span>
            </button>
          </SpotlightCard>

          {/* 7. NETWORK INTELLIGENCE (lg:col-span-3) */}
          <SpotlightCard
            spotlightColor="rgba(168, 85, 247, 0.08)"
            className="lg:col-span-3 rounded-3xl ls-surface-card p-6 flex flex-col justify-between gap-5"
          >
            <div className="space-y-2.5">
              <div className="flex items-center justify-between">
                <span className="size-10 rounded-xl bg-purple-500/10 text-purple-600 dark:text-purple-400 flex items-center justify-center">
                  <Users className="size-5" strokeWidth={1.65} />
                </span>
                <Chip variant="caption" color="purple" className="font-mono">
                  Alliances
                </Chip>
              </div>
              <h3 className="text-title-3-semibold text-text-primary">Network Intel</h3>
              <p className="text-body-2-regular text-text-secondary leading-relaxed">
                Relational touchpoint logs and follow-up cadences so key ties never go stale.
              </p>
            </div>

            <button
              type="button"
              onClick={() => setNetworkAlertSent(!networkAlertSent)}
              className="w-full p-3.5 rounded-2xl bg-background-secondary-default border border-border-button-default hover:border-purple-500/40 flex items-center justify-between gap-2 transition-colors cursor-pointer"
            >
              <span className="text-caption-1-medium text-text-primary truncate">
                {networkAlertSent ? 'Touchpoint queued' : 'Investor follow-up'}
              </span>
              <span className="text-[11px] font-mono text-purple-600 dark:text-purple-400 shrink-0">
                {networkAlertSent ? 'Logged' : 'Queue'}
              </span>
            </button>
          </SpotlightCard>

          {/* 8. ORBIT CROSS-MODULE AI (lg:col-span-5) */}
          <SpotlightCard
            spotlightColor="rgba(0, 113, 227, 0.1)"
            className="lg:col-span-5 rounded-3xl ls-surface-card p-6 flex flex-col justify-between gap-5"
          >
            <div className="space-y-2.5">
              <div className="flex items-center justify-between">
                <span className="size-10 rounded-xl bg-[#0071e3]/10 text-[#0071e3] dark:text-[#64d2ff] flex items-center justify-center">
                  <Sparkles className="size-5" strokeWidth={1.65} />
                </span>
                <Chip variant="caption" color="blue" className="font-mono">
                  Copilot
                </Chip>
              </div>
              <h3 className="text-title-3-semibold text-text-primary">Orbit Cross-Module AI</h3>
              <p className="text-body-2-regular text-text-secondary leading-relaxed">
                Multi-intent reasoning engine with explicit action preview cards and human consent gates across all 8 modules.
              </p>
            </div>

            <button
              type="button"
              onClick={() => setCopilotExecuted(!copilotExecuted)}
              className="w-full p-3.5 rounded-2xl bg-[#0071e3]/10 border border-[#0071e3]/25 hover:bg-[#0071e3]/15 flex items-center justify-between gap-2 transition-colors cursor-pointer"
            >
              <span className="flex items-center gap-2 min-w-0">
                <span className="size-2 rounded-full bg-[#0071e3] dark:bg-[#64d2ff] shrink-0" />
                <span className="text-caption-1-medium text-text-primary truncate">
                  {copilotExecuted ? 'Runway & calendar reconciled' : 'Run cross-domain check'}
                </span>
              </span>
              <span className="text-[11px] font-mono font-semibold text-[#0071e3] dark:text-[#64d2ff] shrink-0">
                {copilotExecuted ? 'Verified' : 'Execute'}
              </span>
            </button>
          </SpotlightCard>
        </div>
      </div>
    </section>
  );
};
