import React, { useState, useEffect } from 'react';
import {
  RiCalendarLine,
  RiBrainLine,
  RiWallet3Line,
  RiPulseLine,
  RiPlayFill,
  RiPauseFill,
  RiRestartLine,
  RiLock2Line,
  RiLockUnlockLine,
  RiTimeLine,
  RiShieldCheckLine,
  RiTeamLine,
  RiSparkling2Line,
  RiRefreshLine,
} from '@remixicon/react';
import { cx } from '@/utils/cx';
import { Chip } from '@/components/base/badges/chip';
import { Counter } from '@/components/base/badges/counter';
import { StatusDot } from '@/components/base/badges/status-dot';
import { Button } from '@/components/base/buttons/button';
import { IconButton } from '@/components/base/buttons/icon-button';
import { Meter } from '@/components/base/meter/meter';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { Switch } from '@/components/base/switch/switch';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { BenchoTaskCheckbox } from '@/components/libraries/bencho/BenchoTaskCheckbox';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { DirectionalReveal, type ScrollDirection } from './MotionReveal';

export const VerticalsBento: React.FC<{ scrollDirection?: ScrollDirection }> = ({
  scrollDirection = 'down',
}) => {
  // 1. Planner State
  const [plannerTasks, setPlannerTasks] = useState([
    { id: 1, label: 'Prepare quarterly client presentation', done: false },
    { id: 2, label: 'Finalize weekly team priorities', done: true },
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
    <section id="features" className="ls-section-rule py-12 sm:py-24 relative">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        {/* Section Header */}
        <DirectionalReveal direction="auto" scrollDirection={scrollDirection} className="text-center max-w-3xl mx-auto mb-8 sm:mb-14 space-y-3 sm:space-y-4">
          <Chip variant="subtle" color="blue" className="inline-flex items-center gap-1.5 rounded-full px-3">
            <RiSparkling2Line className="size-3.5" aria-hidden />
            <span>8 Everyday Tools</span>
          </Chip>
          <h2 className="text-title-1-semibold sm:text-display-2-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.12]">
            Everything you need. Together in one place.
          </h2>
          <p className="text-body-regular sm:text-headline-regular text-text-secondary leading-relaxed">
            Every part of your day stays effortlessly in sync. Try any tool right below.
          </p>
        </DirectionalReveal>

        {/* Asymmetric 12-Column Editorial Bento Grid (Single-Layer Cards — Zero Nested Boxes) */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-12 gap-3.5 sm:gap-5">
          {/* 1. EXECUTIVE PLANNER (lg:col-span-7) */}
          <DirectionalReveal direction="left" scrollDirection={scrollDirection} className="lg:col-span-7 flex">
            <SpotlightCard
              spotlightColor="rgba(59, 130, 246, 0.08)"
              className="group ls-top-sweep w-full rounded-2xl sm:rounded-3xl ls-surface-card p-5 sm:p-6 flex flex-col justify-between gap-4"
            >
              <div className="space-y-2">
                <div className="flex items-center justify-between">
                  <span className="ls-icon-tile ls-icon-blue size-10 sm:size-11 bg-status-blue-background text-status-blue-text flex items-center justify-center">
                    <RiCalendarLine className="size-5" aria-hidden />
                  </span>
                  <Chip variant="caption" color="blue" className="font-mono">
                    Daily Flow
                  </Chip>
                </div>
                <h3 className="text-title-3-semibold sm:text-title-2-semibold text-text-primary">Daily Planner</h3>
                <p className="text-body-2-regular sm:text-body-regular text-text-secondary max-w-lg leading-relaxed">
                  Smart priorities and flexible time-blocking that automatically shift your schedule whenever unexpected meetings come up.
                </p>
              </div>

              <div className="pt-3 border-t border-separator-border space-y-1.5">
                {plannerTasks.map((task) => (
                  <div
                    key={task.id}
                    onClick={() =>
                      setPlannerTasks((prev) =>
                        prev.map((t) => (t.id === task.id ? { ...t, done: !t.done } : t)),
                      )
                    }
                    className="px-2.5 py-2 rounded-xl bg-background-secondary-default/75 hover:bg-background-secondary-default flex items-center justify-between gap-3 cursor-pointer transition-colors select-none"
                  >
                    <div className="flex items-center gap-2.5 min-w-0">
                      <BenchoTaskCheckbox
                        checked={task.done}
                        completedBgClassName="bg-accent-500"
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
                    <Chip variant="caption" color={task.done ? 'lime' : 'neutral'} className="font-mono shrink-0">
                      {task.done ? 'Synced' : 'Tap'}
                    </Chip>
                  </div>
                ))}
              </div>
            </SpotlightCard>
          </DirectionalReveal>

          {/* 2. SOVEREIGN FINANCE (lg:col-span-5) */}
          <DirectionalReveal direction="right" scrollDirection={scrollDirection} delay={0.06} className="lg:col-span-5 flex">
            <SpotlightCard
              spotlightColor="rgba(132, 204, 22, 0.08)"
              className="group ls-top-sweep w-full rounded-2xl sm:rounded-3xl ls-surface-card p-5 sm:p-6 flex flex-col justify-between gap-4"
            >
              <div className="space-y-2">
                <div className="flex items-center justify-between">
                  <span className="ls-icon-tile ls-icon-emerald size-10 sm:size-11 bg-status-lime-background text-status-lime-text flex items-center justify-center">
                    <RiWallet3Line className="size-5" aria-hidden />
                  </span>
                  <Chip variant="caption" color="lime">
                    Money
                  </Chip>
                </div>
                <h3 className="text-title-3-semibold sm:text-title-2-semibold text-text-primary">Money & Budgets</h3>
                <p className="text-body-2-regular sm:text-body-regular text-text-secondary leading-relaxed">
                  Clear income, spending, and savings tracking with live runway views — without sharing your bank passwords.
                </p>
              </div>

              <div className="pt-3 border-t border-separator-border space-y-3">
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
                <Meter
                  aria-label="Runway health"
                  value={ledgerType === 'standard' ? 76 : 88}
                  tone="success"
                  size="sm"
                />
              </div>
            </SpotlightCard>
          </DirectionalReveal>

          {/* 3. MIND & SECOND BRAIN (lg:col-span-4) */}
          <DirectionalReveal direction="left" scrollDirection={scrollDirection} className="lg:col-span-4 flex">
            <SpotlightCard
              spotlightColor="rgba(168, 85, 247, 0.08)"
              className="group ls-top-sweep w-full rounded-2xl sm:rounded-3xl ls-surface-card p-5 sm:p-6 flex flex-col justify-between gap-4"
            >
              <div className="space-y-2">
                <div className="flex items-center justify-between">
                  <span className="ls-icon-tile ls-icon-purple size-10 sm:size-11 bg-status-purple-background text-status-purple-text flex items-center justify-center">
                    <RiBrainLine className="size-5" aria-hidden />
                  </span>
                  <Chip variant="caption" color="purple">
                    Learning
                  </Chip>
                </div>
                <h3 className="text-title-3-semibold text-text-primary">Notes & Flashcards</h3>
                <p className="text-body-2-regular text-text-secondary leading-relaxed">
                  Organize meeting notes, book highlights, and smart flashcards that remind you right before you forget.
                </p>
              </div>

              <div className="pt-3 border-t border-separator-border space-y-2">
                <div className="flex items-center justify-between">
                  <Chip variant="caption" color="purple">
                    Flashcard
                  </Chip>
                  <Button
                    variant="secondary"
                    size="xs"
                    leadingIcon={RiRefreshLine}
                    onClick={() => setIsFlipped(!isFlipped)}
                  >
                    {isFlipped ? 'Show question' : 'Reveal answer'}
                  </Button>
                </div>
                <p className="text-caption-1-medium text-text-primary leading-snug">
                  {isFlipped
                    ? 'A: Reviewing at timed intervals boosts long-term memory by over 3x.'
                    : 'Q: Why does spaced review help you remember more in less time?'}
                </p>
              </div>
            </SpotlightCard>
          </DirectionalReveal>

          {/* 4. HEALTH & HABITS (lg:col-span-4) */}
          <DirectionalReveal direction="auto" scrollDirection={scrollDirection} delay={0.05} className="lg:col-span-4 flex">
            <SpotlightCard
              spotlightColor="rgba(244, 63, 94, 0.08)"
              className="group ls-top-sweep w-full rounded-2xl sm:rounded-3xl ls-surface-card p-5 sm:p-6 flex flex-col justify-between gap-4"
            >
              <div className="space-y-2">
                <div className="flex items-center justify-between">
                  <span className="ls-icon-tile ls-icon-rose size-10 sm:size-11 bg-status-rose-background text-status-rose-text flex items-center justify-center">
                    <RiPulseLine className="size-5" aria-hidden />
                  </span>
                  <Chip variant="caption" color="rose" className="font-mono">
                    Vitality
                  </Chip>
                </div>
                <h3 className="text-title-3-semibold text-text-primary">Health & Habits</h3>
                <p className="text-body-2-regular text-text-secondary leading-relaxed">
                  Track sleep, workouts, and daily habits so your schedule always works with your natural energy.
                </p>
              </div>

              <div className="pt-3 border-t border-separator-border space-y-1">
                <div
                  onClick={() => setHabit1(!habit1)}
                  className="flex items-center justify-between px-2 py-1.5 rounded-lg hover:bg-background-secondary-default cursor-pointer transition-colors select-none"
                >
                  <div className="flex items-center gap-2.5">
                    <BenchoTaskCheckbox
                      checked={habit1}
                      completedBgClassName="bg-accent-500"
                      onClick={(e) => {
                        e.stopPropagation();
                        setHabit1(!habit1);
                      }}
                    />
                    <span className="text-caption-1-medium text-text-primary">Morning Workout</span>
                  </div>
                  <Counter>{habit1 ? '18d' : '0d'}</Counter>
                </div>

                <div
                  onClick={() => setHabit2(!habit2)}
                  className="flex items-center justify-between px-2 py-1.5 rounded-lg hover:bg-background-secondary-default cursor-pointer transition-colors select-none"
                >
                  <div className="flex items-center gap-2.5">
                    <BenchoTaskCheckbox
                      checked={habit2}
                      completedBgClassName="bg-accent-500"
                      onClick={(e) => {
                        e.stopPropagation();
                        setHabit2(!habit2);
                      }}
                    />
                    <span className="text-caption-1-medium text-text-primary">Evening Walk</span>
                  </div>
                  <Counter>{habit2 ? '1d' : '0d'}</Counter>
                </div>
              </div>
            </SpotlightCard>
          </DirectionalReveal>

          {/* 5. FOCUS TIMER (lg:col-span-4) */}
          <DirectionalReveal direction="right" scrollDirection={scrollDirection} delay={0.1} className="lg:col-span-4 flex">
            <SpotlightCard
              spotlightColor="rgba(234, 179, 8, 0.08)"
              className="group ls-top-sweep w-full rounded-2xl sm:rounded-3xl ls-surface-card p-5 sm:p-6 flex flex-col justify-between gap-4"
            >
              <div className="space-y-2">
                <div className="flex items-center justify-between">
                  <span className="ls-icon-tile ls-icon-amber size-10 sm:size-11 bg-status-yellow-background text-status-yellow-text flex items-center justify-center">
                    <RiTimeLine className="size-5" aria-hidden />
                  </span>
                  <Chip variant="caption" color="yellow">
                    Focus
                  </Chip>
                </div>
                <h3 className="text-title-3-semibold text-text-primary">Focus Shield</h3>
                <p className="text-body-2-regular text-text-secondary leading-relaxed">
                  Built-in distraction blocker and focus timer that helps you finish important work without interruptions.
                </p>
              </div>

              <div className="pt-3 border-t border-separator-border flex items-center justify-between">
                <div>
                  <div className="text-title-2-semibold font-mono text-text-primary tabular-nums">
                    {formatTime(focusSeconds)}
                  </div>
                  <div className="text-caption-2-medium text-text-secondary font-mono flex items-center gap-1.5 mt-0.5">
                    <StatusDot color={isFocusRunning ? 'green' : 'yellow'} />
                    <span>{isFocusRunning ? 'Flow active' : '25m interval'}</span>
                  </div>
                </div>
                <div className="flex items-center gap-1.5">
                  <IconButton
                    size="small"
                    icon={isFocusRunning ? RiPauseFill : RiPlayFill}
                    aria-label="Toggle focus timer"
                    onClick={() => setIsFocusRunning(!isFocusRunning)}
                  />
                  <IconButton
                    size="small"
                    icon={RiRestartLine}
                    aria-label="Reset focus timer"
                    onClick={() => {
                      setIsFocusRunning(false);
                      setFocusSeconds(25 * 60);
                    }}
                  />
                </div>
              </div>
            </SpotlightCard>
          </DirectionalReveal>

          {/* 6. ASSETS & VAULT (lg:col-span-4) */}
          <DirectionalReveal direction="left" scrollDirection={scrollDirection} className="lg:col-span-4 flex">
            <SpotlightCard
              spotlightColor="rgba(6, 182, 212, 0.08)"
              className="group ls-top-sweep w-full rounded-2xl sm:rounded-3xl ls-surface-card p-5 sm:p-6 flex flex-col justify-between gap-4"
            >
              <div className="space-y-2">
                <div className="flex items-center justify-between">
                  <span className="ls-icon-tile ls-icon-cyan size-10 sm:size-11 bg-status-cyan-background text-status-cyan-text flex items-center justify-center">
                    <RiShieldCheckLine className="size-5" aria-hidden />
                  </span>
                  <Chip variant="caption" color="cyan">
                    Private
                  </Chip>
                </div>
                <h3 className="text-title-3-semibold text-text-primary">Private Document Vault</h3>
                <p className="text-body-2-regular text-text-secondary leading-relaxed">
                  Keep passports, receipts, warranties, and confidential documents safely locked in one place.
                </p>
              </div>

              <div className="pt-3 border-t border-separator-border flex items-center justify-between gap-3">
                <div className="flex items-center gap-2.5 min-w-0">
                  {isVaultUnlocked ? (
                    <RiLockUnlockLine className="size-4 text-status-lime-text shrink-0" aria-hidden />
                  ) : (
                    <RiLock2Line className="size-4 text-status-cyan-text shrink-0" aria-hidden />
                  )}
                  <span className="text-caption-1-semibold text-text-primary truncate">
                    {isVaultUnlocked ? 'Vault unlocked' : 'Vault locked'}
                  </span>
                </div>
                <Switch
                  size="sm"
                  aria-label="Toggle private vault lock"
                  isSelected={isVaultUnlocked}
                  onChange={setIsVaultUnlocked}
                />
              </div>
            </SpotlightCard>
          </DirectionalReveal>

          {/* 7. PEOPLE & RELATIONSHIPS (lg:col-span-3) */}
          <DirectionalReveal direction="auto" scrollDirection={scrollDirection} delay={0.05} className="lg:col-span-3 flex">
            <SpotlightCard
              spotlightColor="rgba(168, 85, 247, 0.08)"
              className="group ls-top-sweep w-full rounded-2xl sm:rounded-3xl ls-surface-card p-5 sm:p-6 flex flex-col justify-between gap-4"
            >
              <div className="space-y-2">
                <div className="flex items-center justify-between">
                  <span className="ls-icon-tile ls-icon-purple size-10 sm:size-11 bg-status-purple-background text-status-purple-text flex items-center justify-center">
                    <RiTeamLine className="size-5" aria-hidden />
                  </span>
                  <Chip variant="caption" color="purple">
                    Contacts
                  </Chip>
                </div>
                <h3 className="text-title-3-semibold text-text-primary">People & Follow-ups</h3>
                <p className="text-body-2-regular text-text-secondary leading-relaxed">
                  Remember client context, key dates, and check-in reminders so relationships stay warm.
                </p>
              </div>

              <div className="pt-3 border-t border-separator-border flex items-center justify-between gap-2">
                <span className="text-caption-1-medium text-text-primary truncate">
                  {networkAlertSent ? 'Reminder saved' : 'Client follow-up'}
                </span>
                <Button
                  size="xs"
                  variant={networkAlertSent ? 'ghost' : 'secondary'}
                  onClick={() => setNetworkAlertSent(!networkAlertSent)}
                >
                  {networkAlertSent ? 'Saved' : 'Remind'}
                </Button>
              </div>
            </SpotlightCard>
          </DirectionalReveal>

          {/* 8. ORBIT PERSONAL AI (lg:col-span-5) */}
          <DirectionalReveal direction="right" scrollDirection={scrollDirection} delay={0.1} className="lg:col-span-5 flex">
            <SpotlightCard
              spotlightColor="rgba(59, 130, 246, 0.1)"
              className="group ls-top-sweep w-full rounded-2xl sm:rounded-3xl ls-surface-card p-5 sm:p-6 flex flex-col justify-between gap-4"
            >
              <div className="space-y-2">
                <div className="flex items-center justify-between">
                  <span className="ls-icon-tile ls-icon-blue size-10 sm:size-11 bg-status-blue-background text-status-blue-text flex items-center justify-center">
                    <RiSparkling2Line className="size-5" aria-hidden />
                  </span>
                  <Chip variant="caption" color="blue">
                    Assistant
                  </Chip>
                </div>
                <h3 className="text-title-3-semibold text-text-primary">Orbit Personal AI</h3>
                <p className="text-body-2-regular text-text-secondary leading-relaxed">
                  Smart suggestions that connect your schedule, goals, and budget — always asking your approval first.
                </p>
              </div>

              <div className="pt-3 border-t border-separator-border flex items-center justify-between gap-3">
                <div className="flex items-center gap-2 min-w-0">
                  <StatusDot color={copilotExecuted ? 'green' : 'indigo'} />
                  <span className="text-caption-1-medium text-text-primary truncate">
                    {copilotExecuted ? 'Schedule & budget aligned' : 'Check my week with Orbit'}
                  </span>
                </div>
                <Button
                  size="xs"
                  variant={copilotExecuted ? 'secondary' : 'primary'}
                  onClick={() => setCopilotExecuted(!copilotExecuted)}
                >
                  {copilotExecuted ? 'Done' : 'Preview'}
                </Button>
              </div>
            </SpotlightCard>
          </DirectionalReveal>
        </div>
      </div>
    </section>
  );
};
