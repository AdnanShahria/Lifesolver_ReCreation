import React, { useState, useEffect } from 'react';
import { Link } from 'react-router-dom';
import { motion, AnimatePresence } from 'motion/react';
import {
  RiSparkling2Line,
  RiArrowRightSLine,
  RiArrowDownSLine,
  RiStackLine,
  RiPlayFill,
  RiPauseFill,
  RiRestartLine,
  RiCalendarCheckLine,
  RiWallet3Line,
  RiBookOpenLine,
  RiHeartPulseLine,
  RiFocus3Line,
  RiShieldKeyholeLine,
  RiTeamLine,
  RiLock2Line,
  RiFlashlightLine,
  RiWifiOffLine,
  RiShieldCheckLine,
  RiCheckLine,
  RiCloseLine,
  RiQuestionLine,
  RiCloudLine,
  RiStarFill,
  RiDownloadCloud2Line,
} from '@remixicon/react';
import logoImg from '../../assets/logo-192.png';
import { cx } from '@/utils/cx';
import { Avatar } from '@/components/base/avatar/avatar';
import { Chip } from '@/components/base/badges/chip';
import { StatusDot } from '@/components/base/badges/status-dot';
import { Button } from '@/components/base/buttons/button';
import { IconButton } from '@/components/base/buttons/icon-button';
import { ProgressBar } from '@/components/base/progress/progress';
import { Accordion, AccordionItem } from '@/components/base/accordion/accordion';
import { AgentThinking } from '@/components/application/agent-thinking/agent-thinking';
import { BenchoTaskCheckbox } from '@/components/libraries/bencho/BenchoTaskCheckbox';

interface MobileLandingExperienceProps {
  onGetStarted: () => void;
  onOpenRegister: () => void;
  scrollTo: (id: string) => void;
}

type CockpitTab = 'today' | 'orbit' | 'focus';
type OrbitScenarioId = 'budget' | 'energy' | 'learning';

const COCKPIT_TABS: CockpitTab[] = ['today', 'orbit', 'focus'];
const ORBIT_SCENARIO_KEYS: OrbitScenarioId[] = ['budget', 'energy', 'learning'];

const ORBIT_SCENARIOS: Record<
  OrbitScenarioId,
  {
    label: string;
    verdict: string;
    metrics: { label: string; color: 'lime' | 'blue' | 'purple' }[];
  }
> = {
  budget: {
    label: 'Finances',
    verdict:
      'Your savings are on track for 14 months of cushion, and moving 2 meetings opens 90m for priority work.',
    metrics: [
      { label: '92% On Track', color: 'lime' },
      { label: '14 mo Cushion', color: 'blue' },
    ],
  },
  energy: {
    label: 'Energy',
    verdict:
      'You slept 5.4 hours last night — your morning deep work was shifted by 30m so you can ease in smoothly.',
    metrics: [
      { label: '+30m Recovery', color: 'purple' },
      { label: 'Less Burnout', color: 'lime' },
    ],
  },
  learning: {
    label: 'Study',
    verdict:
      '14 quick review cards were placed into your 11:15 AM break so you stay sharp without extra study hours.',
    metrics: [
      { label: '14 Cards Ready', color: 'blue' },
      { label: '93% Retained', color: 'lime' },
    ],
  },
};

const SERVICES = [
  {
    id: 'planner',
    name: 'Planner',
    title: 'Daily Planner',
    summary: 'Organize tasks, meetings, and priorities in one clear schedule that adjusts with your day.',
    metric: '10/14 done',
    icon: RiCalendarCheckLine,
    tint: 'text-accent-600 bg-accent-500/12',
  },
  {
    id: 'finance',
    name: 'Finance',
    title: 'Money & Budgets',
    summary: 'Track income, spending, savings goals, and monthly cashflow in plain, effortless views.',
    metric: '$24.2k saved',
    icon: RiWallet3Line,
    tint: 'text-status-lime-text bg-status-lime-bg',
  },
  {
    id: 'mind',
    name: 'Notes',
    title: 'Notes & Flashcards',
    summary: 'Capture ideas, meeting notes, and study flashcards that remind you right before you forget.',
    metric: '91% memory',
    icon: RiBookOpenLine,
    tint: 'text-status-purple-text bg-status-purple-bg',
  },
  {
    id: 'health',
    name: 'Health',
    title: 'Habits & Wellness',
    summary: 'Log sleep, workouts, and daily routines so your schedule always matches your energy.',
    metric: '18d streak',
    icon: RiHeartPulseLine,
    tint: 'text-status-rose-text bg-status-rose-bg',
  },
  {
    id: 'focus',
    name: 'Focus',
    title: 'Focus Timer',
    summary: 'Built-in distraction-free focus sessions that automatically log progress on your key tasks.',
    metric: '25m session',
    icon: RiFocus3Line,
    tint: 'text-status-yellow-text bg-status-yellow-bg',
  },
  {
    id: 'vault',
    name: 'Vault',
    title: 'Private Vault',
    summary: 'Keep passports, contracts, private journals, and important files locked safely in one place.',
    metric: 'Locked & Private',
    icon: RiShieldKeyholeLine,
    tint: 'text-accent-600 bg-accent-500/12',
  },
  {
    id: 'network',
    name: 'Contacts',
    title: 'People & Follow-ups',
    summary: 'Remember client details, birthdays, and follow-up dates so important relationships never slip.',
    metric: '3 follow-ups',
    icon: RiTeamLine,
    tint: 'text-status-purple-text bg-status-purple-bg',
  },
  {
    id: 'orbit',
    name: 'Orbit AI',
    title: 'Personal AI Assistant',
    summary: 'One helpful assistant that understands your tasks, finances, and habits to keep you balanced.',
    metric: 'Always ready',
    icon: RiSparkling2Line,
    tint: 'text-accent-600 bg-accent-500/12',
  },
];

const CAPABILITY_MARQUEE = [
  'Daily Planning',
  'Budget & Cashflow',
  'Smart Flashcards',
  'Deep Focus Timer',
  'Private File Vault',
  'Habit Streaks',
  'Client Follow-ups',
  'Works Offline',
  'Personal AI Helper',
];

const COMPARE_ROWS = [
  { label: 'Daily tools', legacy: '8 separate apps', lifesolver: '1 calm workspace' },
  { label: 'Privacy', legacy: 'Ads & tracking', lifesolver: 'Private & locked' },
  { label: 'AI help', legacy: 'Generic replies', lifesolver: 'Knows your goals' },
  { label: 'Travel mode', legacy: 'Needs Wi-Fi', lifesolver: 'Works anywhere' },
];

const TRUST_PILLARS = [
  { icon: RiLock2Line, title: 'Private Vault', spec: 'Only you can read', color: 'text-accent-600' },
  { icon: RiFlashlightLine, title: 'Always Fast', spec: 'Instant on every device', color: 'text-status-lime-text' },
  { icon: RiWifiOffLine, title: 'Works Offline', spec: 'Flights & commutes', color: 'text-status-purple-text' },
  { icon: RiShieldCheckLine, title: 'Ad-Free Forever', spec: 'We never sell data', color: 'text-status-yellow-text' },
];

const OPERATORS = [
  {
    quote: 'Replaced 6 apps in one weekend. I saved at least 15 hours of scattered busywork every week.',
    initials: 'DR',
    color: 'neutral' as const,
    name: 'David Rao',
    role: 'Founder & CEO',
  },
  {
    quote: 'Having my schedule, research notes, and private documents together makes every workday calmer.',
    initials: 'SL',
    color: 'blue' as const,
    name: 'Dr. Sarah Lin',
    role: 'Medical Director',
  },
  {
    quote: 'I plan my entire week on flights without Wi-Fi and everything updates the moment I land.',
    initials: 'MV',
    color: 'pink' as const,
    name: 'Marcus Vance',
    role: 'Product Strategist',
  },
  {
    quote: 'Seeing my budget, sleep, and weekly goals adjust together feels like having a chief of staff.',
    initials: 'AK',
    color: 'lime' as const,
    name: 'Amina Karim',
    role: 'Managing Partner',
  },
];

const FOOTER_GROUPS = [
  {
    id: 'services',
    title: 'What’s Included',
    items: [
      { label: 'Daily Planner & Focus', target: 'm-services' },
      { label: 'Money & Budgets', target: 'm-services' },
      { label: 'Notes & Smart Flashcards', target: 'm-services' },
      { label: 'Habits, Contacts & Vault', target: 'm-services' },
    ],
  },
  {
    id: 'product',
    title: 'Explore',
    items: [
      { label: 'Orbit AI Assistant', target: 'm-orbit' },
      { label: '8 Apps vs LifeSolver', target: 'm-compare' },
      { label: 'Privacy & FAQ', target: 'm-security' },
    ],
  },
];

export const MobileLandingExperience: React.FC<MobileLandingExperienceProps> = ({
  onGetStarted,
  onOpenRegister,
  scrollTo,
}) => {
  // Cockpit compact state + automatic smooth rotation (pauses when user interacts)
  const [cockpitTab, setCockpitTab] = useState<CockpitTab>('today');
  const [cockpitPaused, setCockpitPaused] = useState(false);
  const [tasks, setTasks] = useState([
    { id: '1', title: 'Prepare Q3 client deck', tag: 'Planner', done: true },
    { id: '2', title: 'Review monthly savings goal', tag: 'Finance', done: false },
  ]);
  const [cockpitOrbitPrompt, setCockpitOrbitPrompt] = useState<'optimize' | 'budget'>('optimize');
  const [focusSeconds, setFocusSeconds] = useState(25 * 60);
  const [focusRunning, setFocusRunning] = useState(false);

  // Orbit Engine compact state + automatic smooth rotation (pauses when user interacts)
  const [orbitScenario, setOrbitScenario] = useState<OrbitScenarioId>('budget');
  const [orbitPaused, setOrbitPaused] = useState(false);
  const [orbitThinking, setOrbitThinking] = useState(false);

  // Animated 8-Services auto-cycler
  const [serviceIndex, setServiceIndex] = useState(0);
  const [servicePaused, setServicePaused] = useState(false);

  // Collapsible footer state (collapsed by default)
  const [openFooterGroup, setOpenFooterGroup] = useState<string | null>(null);

  // Auto-cycle Cockpit tabs (Today -> Orbit -> Focus)
  useEffect(() => {
    if (cockpitPaused || focusRunning) return;
    const id = window.setInterval(() => {
      setCockpitTab((prev) => {
        const nextIdx = (COCKPIT_TABS.indexOf(prev) + 1) % COCKPIT_TABS.length;
        return COCKPIT_TABS[nextIdx];
      });
    }, 3800);
    return () => window.clearInterval(id);
  }, [cockpitPaused, focusRunning]);

  // Auto-cycle Orbit AI scenarios (Finances -> Energy -> Study)
  useEffect(() => {
    if (orbitPaused) return;
    const id = window.setInterval(() => {
      setOrbitThinking(true);
      window.setTimeout(() => {
        setOrbitScenario((prev) => {
          const nextIdx = (ORBIT_SCENARIO_KEYS.indexOf(prev) + 1) % ORBIT_SCENARIO_KEYS.length;
          return ORBIT_SCENARIO_KEYS[nextIdx];
        });
        setOrbitThinking(false);
      }, 320);
    }, 3600);
    return () => window.clearInterval(id);
  }, [orbitPaused]);

  // Focus timer countdown
  useEffect(() => {
    if (!focusRunning) return;
    const id = window.setInterval(() => {
      setFocusSeconds((prev) => (prev > 0 ? prev - 1 : 25 * 60));
    }, 1000);
    return () => window.clearInterval(id);
  }, [focusRunning]);

  // Auto-cycle 8 Services dock
  useEffect(() => {
    if (servicePaused) return;
    const id = window.setInterval(() => {
      setServiceIndex((prev) => (prev + 1) % SERVICES.length);
    }, 3200);
    return () => window.clearInterval(id);
  }, [servicePaused]);

  const handleOrbitSelect = (next: OrbitScenarioId) => {
    setOrbitPaused(true);
    if (next === orbitScenario) return;
    setOrbitScenario(next);
    setOrbitThinking(true);
    window.setTimeout(() => setOrbitThinking(false), 320);
  };

  const toggleTask = (id: string) => {
    setCockpitPaused(true);
    setTasks((prev) => prev.map((t) => (t.id === id ? { ...t, done: !t.done } : t)));
  };

  const activeService = SERVICES[serviceIndex];
  const ActiveServiceIcon = activeService.icon;
  const doneCount = tasks.filter((t) => t.done).length;
  const focusFormatted = `${String(Math.floor(focusSeconds / 60)).padStart(2, '0')}:${String(
    focusSeconds % 60,
  ).padStart(2, '0')}`;

  return (
    <main className="relative z-10 pb-2">
      {/* ── 1. COMPACT MOBILE HERO + AUTO-ANIMATED FLAT COCKPIT ── */}
      <section id="m-cockpit" className="pt-22 pb-8 px-4">
        <motion.div
          initial={{ opacity: 0, y: 12 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.45, ease: [0.22, 1, 0.36, 1] }}
          className="text-center space-y-3.5 max-w-md mx-auto"
        >
          <div className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-background-secondary-default border border-separator-border text-caption-2-medium text-text-secondary">
            <RiStackLine className="size-3.5 text-accent-600" aria-hidden />
            <span>All-in-One Life Workspace</span>
          </div>

          <h1 className="text-display-2-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.04]">
            LifeSolver
          </h1>

          <p className="text-body-regular text-text-secondary leading-snug max-w-xs mx-auto">
            One calm workspace for your schedule, money, notes, and goals.
          </p>

          {/* Single Primary CTA Button */}
          <motion.div whileTap={{ scale: 0.97 }} className="pt-1">
            <Button
              variant="primary"
              size="medium"
              trailingIcon={RiArrowRightSLine}
              onClick={onGetStarted}
              className="w-full rounded-full h-11"
            >
              Get Started Free
            </Button>
          </motion.div>

          <div className="flex items-center justify-center gap-1.5 text-caption-2-medium text-text-tertiary">
            <StatusDot color="green" />
            <span>Private & ad-free · Works offline · Free to start</span>
          </div>
        </motion.div>

        {/* Ultra-Compact Auto-Cycling Cockpit Dock (NO nested cards) */}
        <motion.div
          initial={{ opacity: 0, y: 18, scale: 0.98 }}
          animate={{ opacity: 1, y: 0, scale: 1 }}
          transition={{ duration: 0.5, delay: 0.08, ease: [0.22, 1, 0.36, 1] }}
          className="mt-5 max-w-md mx-auto ls-surface-card rounded-3xl overflow-hidden"
        >
          {/* Minimal Chrome + Animated Segmented Pill Bar */}
          <div className="px-3.5 py-2.5 border-b border-separator-border flex items-center justify-between gap-2 bg-background-secondary-default/55">
            <div className="flex items-center gap-1.5">
              <span className="size-2 rounded-full bg-status-rose-text/75" />
              <span className="size-2 rounded-full bg-status-yellow-text/75" />
              <span className="size-2 rounded-full bg-status-lime-text/75" />
              <span className="ml-1 text-caption-2-semibold text-text-primary">
                Daily Hub
              </span>
            </div>

            <div className="flex items-center gap-0.5 p-0.5 rounded-full bg-background-primary-default/80 border border-separator-border">
              {(
                [
                  { id: 'today', label: 'Today' },
                  { id: 'orbit', label: 'Orbit' },
                  { id: 'focus', label: 'Focus' },
                ] as const
              ).map((tab) => {
                const active = cockpitTab === tab.id;
                return (
                  <button
                    key={tab.id}
                    type="button"
                    onClick={() => {
                      setCockpitTab(tab.id);
                      setCockpitPaused(true);
                    }}
                    className={cx(
                      'relative px-2.5 py-1 text-caption-2-semibold rounded-full transition-colors cursor-pointer',
                      active ? 'text-text-white' : 'text-text-secondary',
                    )}
                  >
                    {active && (
                      <motion.span
                        layoutId="m-cockpit-pill"
                        transition={{ type: 'spring', stiffness: 420, damping: 32 }}
                        className="absolute inset-0 rounded-full bg-accent-600"
                      />
                    )}
                    <span className="relative z-10">{tab.label}</span>
                  </button>
                );
              })}
            </div>
          </div>

          {/* Subtle Auto-Cycle Progress Hairline */}
          {!cockpitPaused && !focusRunning && (
            <div className="h-0.5 w-full bg-background-secondary-default overflow-hidden">
              <motion.div
                key={cockpitTab}
                initial={{ scaleX: 0 }}
                animate={{ scaleX: 1 }}
                transition={{ duration: 3.8, ease: 'linear' }}
                style={{ transformOrigin: 'left' }}
                className="h-full bg-accent-600/75"
              />
            </div>
          )}

          {/* Compact Animated Body */}
          <div className="p-3.5 min-h-40 flex flex-col justify-center">
            <AnimatePresence mode="wait">
              {cockpitTab === 'today' && (
                <motion.div
                  key="today"
                  initial={{ opacity: 0, x: -10 }}
                  animate={{ opacity: 1, x: 0 }}
                  exit={{ opacity: 0, x: 10 }}
                  transition={{ duration: 0.24 }}
                  className="space-y-3"
                >
                  {/* 3 Inline Metrics — Hairline dividers only, NO inner cards */}
                  <div className="grid grid-cols-3 divide-x divide-separator-border text-center py-0.5">
                    <div>
                      <div className="text-caption-2-medium text-text-tertiary">Tasks</div>
                      <div className="text-body-2-semibold text-text-primary">
                        {8 + doneCount}/10
                      </div>
                    </div>
                    <div>
                      <div className="text-caption-2-medium text-text-tertiary">Savings</div>
                      <div className="text-body-2-semibold text-status-lime-text">
                        $24.2k
                      </div>
                    </div>
                    <div>
                      <div className="text-caption-2-medium text-text-tertiary">Habit</div>
                      <div className="text-body-2-semibold text-accent-600">18 days</div>
                    </div>
                  </div>

                  <div className="border-t border-separator-border pt-2.5 space-y-1.5">
                    {tasks.map((task) => (
                      <div
                        key={task.id}
                        className="flex items-center justify-between gap-2 py-0.5"
                      >
                        <div className="flex items-center gap-2 min-w-0">
                          <BenchoTaskCheckbox
                            checked={task.done}
                            onClick={() => toggleTask(task.id)}
                            title={task.title}
                          />
                          <button
                            type="button"
                            onClick={() => toggleTask(task.id)}
                            className={cx(
                              'text-left text-caption-1-medium truncate cursor-pointer transition-colors',
                              task.done
                                ? 'line-through text-text-tertiary'
                                : 'text-text-primary',
                            )}
                          >
                            {task.title}
                          </button>
                        </div>
                        <span className="text-caption-2-medium text-text-tertiary shrink-0">
                          {task.tag}
                        </span>
                      </div>
                    ))}
                  </div>

                  <ProgressBar
                    label="Today's progress"
                    value={76 + doneCount * 10}
                    valueLabel={`${76 + doneCount * 10}%`}
                    size="sm"
                  />
                </motion.div>
              )}

              {cockpitTab === 'orbit' && (
                <motion.div
                  key="orbit"
                  initial={{ opacity: 0, x: -10 }}
                  animate={{ opacity: 1, x: 0 }}
                  exit={{ opacity: 0, x: 10 }}
                  transition={{ duration: 0.24 }}
                  className="space-y-2.5"
                >
                  <div className="flex items-center gap-1.5">
                    <button
                      type="button"
                      onClick={() => {
                        setCockpitPaused(true);
                        setCockpitOrbitPrompt('optimize');
                      }}
                      className={cx(
                        'px-2.5 py-1 rounded-full text-caption-2-semibold transition-colors cursor-pointer',
                        cockpitOrbitPrompt === 'optimize'
                          ? 'bg-accent-600 text-text-white'
                          : 'bg-background-secondary-default text-text-secondary',
                      )}
                    >
                      Plan my day
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        setCockpitPaused(true);
                        setCockpitOrbitPrompt('budget');
                      }}
                      className={cx(
                        'px-2.5 py-1 rounded-full text-caption-2-semibold transition-colors cursor-pointer',
                        cockpitOrbitPrompt === 'budget'
                          ? 'bg-accent-600 text-text-white'
                          : 'bg-background-secondary-default text-text-secondary',
                      )}
                    >
                      Check budget
                    </button>
                  </div>

                  <div className="rounded-2xl bg-background-secondary-default/75 px-3 py-2.5 text-caption-1-regular text-text-primary leading-relaxed">
                    <span className="text-accent-600 font-semibold mr-1">Orbit AI:</span>
                    {cockpitOrbitPrompt === 'optimize'
                      ? 'Since you slept 5.4h, I moved your heavy work to 10:30 AM and saved a 30-minute recharge break.'
                      : 'Your savings cushion is $24.2k (14 months covered). All recurring bills look healthy this month.'}
                  </div>
                </motion.div>
              )}

              {cockpitTab === 'focus' && (
                <motion.div
                  key="focus"
                  initial={{ opacity: 0, x: -10 }}
                  animate={{ opacity: 1, x: 0 }}
                  exit={{ opacity: 0, x: 10 }}
                  transition={{ duration: 0.24 }}
                  className="flex items-center justify-between gap-3 py-2"
                >
                  <div>
                    <div className="text-caption-2-medium text-text-tertiary">
                      Deep Focus Session
                    </div>
                    <div className="text-title-1-semibold font-mono text-text-primary tracking-tight">
                      {focusFormatted}
                    </div>
                  </div>
                  <div className="flex items-center gap-2">
                    <Button
                      size="small"
                      variant={focusRunning ? 'secondary' : 'primary'}
                      onClick={() => {
                        setCockpitPaused(true);
                        setFocusRunning((r) => !r);
                      }}
                      className="rounded-full px-4"
                    >
                      {focusRunning ? (
                        <span className="inline-flex items-center gap-1">
                          <RiPauseFill className="size-4" aria-hidden />
                          Pause
                        </span>
                      ) : (
                        <span className="inline-flex items-center gap-1">
                          <RiPlayFill className="size-4" aria-hidden />
                          Start
                        </span>
                      )}
                    </Button>
                    <IconButton
                      size="small"
                      icon={RiRestartLine}
                      aria-label="Reset focus timer"
                      onClick={() => {
                        setFocusRunning(false);
                        setFocusSeconds(25 * 60);
                      }}
                    />
                  </div>
                </motion.div>
              )}
            </AnimatePresence>
          </div>
        </motion.div>
      </section>

      {/* ── 2. ULTRA-COMPACT AUTO-CYCLING ORBIT AI ASSISTANT ── */}
      <section id="m-orbit" className="py-7 px-4">
        <motion.div
          initial={{ opacity: 0, y: 18 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, amount: 0.25 }}
          transition={{ duration: 0.45, ease: [0.22, 1, 0.36, 1] }}
          className="max-w-md mx-auto ls-surface-card rounded-3xl p-4 space-y-3"
        >
          <div className="flex items-center justify-between gap-2">
            <div className="flex items-center gap-2">
              <div className="size-7 rounded-xl bg-accent-600/15 text-accent-600 flex items-center justify-center">
                <RiSparkling2Line className="size-4" aria-hidden />
              </div>
              <div>
                <h2 className="text-body-1-semibold text-text-primary leading-tight">
                  Meet Orbit AI
                </h2>
                <p className="text-caption-2-regular text-text-secondary">
                  Your assistant across tasks, money, and habits.
                </p>
              </div>
            </div>
            <Chip variant="caption" color="blue">
              Smart AI
            </Chip>
          </div>

          {/* 3 Compact Auto-Cycling Scenario Chips */}
          <div className="grid grid-cols-3 gap-1.5">
            {ORBIT_SCENARIO_KEYS.map((key) => {
              const active = orbitScenario === key;
              return (
                <button
                  key={key}
                  type="button"
                  onClick={() => handleOrbitSelect(key)}
                  className={cx(
                    'relative overflow-hidden py-1.5 rounded-xl text-caption-1-semibold transition-colors cursor-pointer',
                    active ? 'text-text-white' : 'text-text-secondary bg-background-secondary-default/70',
                  )}
                >
                  {active && (
                    <motion.span
                      layoutId="m-orbit-chip"
                      transition={{ type: 'spring', stiffness: 420, damping: 32 }}
                      className="absolute inset-0 rounded-xl bg-accent-600"
                    />
                  )}
                  <span className="relative z-10">{ORBIT_SCENARIOS[key].label}</span>
                </button>
              );
            })}
          </div>

          {/* Single Borderless Tinted Insight Box */}
          <div className="rounded-2xl bg-background-secondary-default/80 p-3 min-h-22 flex flex-col justify-between gap-2">
            {orbitThinking ? (
              <AgentThinking
                variant="stars"
                shimmer
                label="Checking your day..."
                className="py-1"
              />
            ) : (
              <AnimatePresence mode="wait">
                <motion.div
                  key={orbitScenario}
                  initial={{ opacity: 0, y: 6, filter: 'blur(3px)' }}
                  animate={{ opacity: 1, y: 0, filter: 'blur(0px)' }}
                  exit={{ opacity: 0, y: -4 }}
                  transition={{ duration: 0.24 }}
                  className="space-y-2"
                >
                  <p className="text-caption-1-medium text-text-primary leading-relaxed">
                    {ORBIT_SCENARIOS[orbitScenario].verdict}
                  </p>
                  <div className="flex flex-wrap items-center gap-1.5">
                    {ORBIT_SCENARIOS[orbitScenario].metrics.map((m) => (
                      <Chip key={m.label} variant="caption" color={m.color}>
                        {m.label}
                      </Chip>
                    ))}
                  </div>
                </motion.div>
              </AnimatePresence>
            )}
          </div>
        </motion.div>
      </section>

      {/* ── 3. HIGHLY ANIMATED "8 TOOLS. ONE APP." SHOWCASE ── */}
      <section id="m-services" className="py-7">
        <div className="px-4 max-w-md mx-auto space-y-3.5">
          <div className="flex items-end justify-between gap-2">
            <div>
              <div className="text-caption-2-semibold uppercase tracking-wider text-accent-600">
                Everything Included
              </div>
              <h2 className="text-title-2-semibold font-apple-display tracking-apple-tight text-text-primary">
                8 Tools. One App.
              </h2>
            </div>
            <span className="text-caption-2-medium text-text-tertiary">
              Tap to explore
            </span>
          </div>

          {/* 4x2 Interactive Animated Dock */}
          <div className="grid grid-cols-4 gap-1.5">
            {SERVICES.map((svc, idx) => {
              const Icon = svc.icon;
              const isActive = idx === serviceIndex;
              return (
                <button
                  key={svc.id}
                  type="button"
                  onClick={() => {
                    setServiceIndex(idx);
                    setServicePaused(true);
                  }}
                  className={cx(
                    'relative overflow-hidden rounded-2xl py-2.5 px-1.5 flex flex-col items-center gap-1 transition-colors cursor-pointer',
                    isActive
                      ? 'ls-surface-card text-text-primary'
                      : 'bg-background-secondary-default/55 text-text-secondary',
                  )}
                >
                  <Icon
                    className={cx('size-4', isActive ? 'text-accent-600' : 'text-text-tertiary')}
                    aria-hidden
                  />
                  <span className="text-[11px] font-medium leading-none truncate max-w-full">
                    {svc.name}
                  </span>
                  {isActive && (
                    <motion.span
                      key={`bar-${svc.id}-${servicePaused}`}
                      initial={{ scaleX: 0 }}
                      animate={{ scaleX: 1 }}
                      transition={{ duration: servicePaused ? 0.25 : 3.2, ease: 'linear' }}
                      style={{ transformOrigin: 'left' }}
                      className="absolute bottom-0 inset-x-0 h-0.5 bg-accent-600"
                    />
                  )}
                </button>
              );
            })}
          </div>

          {/* Animated Live Preview Stage */}
          <div className="ls-surface-card rounded-3xl p-4 overflow-hidden">
            <AnimatePresence mode="wait">
              <motion.div
                key={activeService.id}
                initial={{ opacity: 0, x: 16, filter: 'blur(4px)' }}
                animate={{ opacity: 1, x: 0, filter: 'blur(0px)' }}
                exit={{ opacity: 0, x: -16, filter: 'blur(4px)' }}
                transition={{ duration: 0.26, ease: [0.22, 1, 0.36, 1] }}
                className="flex items-start gap-3"
              >
                <div
                  className={cx(
                    'size-10 rounded-2xl flex items-center justify-center shrink-0',
                    activeService.tint,
                  )}
                >
                  <ActiveServiceIcon className="size-5" aria-hidden />
                </div>
                <div className="min-w-0 flex-1 space-y-1">
                  <div className="flex items-center justify-between gap-2">
                    <h3 className="text-body-1-semibold text-text-primary truncate">
                      {activeService.title}
                    </h3>
                    <span className="text-caption-2-semibold text-accent-600 shrink-0">
                      {activeService.metric}
                    </span>
                  </div>
                  <p className="text-caption-1-regular text-text-secondary leading-relaxed">
                    {activeService.summary}
                  </p>
                </div>
              </motion.div>
            </AnimatePresence>
          </div>
        </div>

        {/* Continuous Capability Marquee Ribbon */}
        <div className="mt-4 ls-marquee-mask">
          <div className="ls-marquee-track gap-2 pr-2">
            {[...CAPABILITY_MARQUEE, ...CAPABILITY_MARQUEE].map((item, i) => (
              <span
                key={`${item}-${i}`}
                className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-background-secondary-default/80 border border-separator-border text-caption-2-medium text-text-secondary shrink-0"
              >
                <span className="size-1.5 rounded-full bg-accent-600/80" />
                {item}
              </span>
            ))}
          </div>
        </div>
      </section>

      {/* ── 4. COMPACT VISUAL COMPARISON CHART (OTHERS VS LIFESOLVER) ── */}
      <section id="m-compare" className="py-7 px-4">
        <motion.div
          initial={{ opacity: 0, y: 18 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, amount: 0.25 }}
          transition={{ duration: 0.45, ease: [0.22, 1, 0.36, 1] }}
          className="max-w-md mx-auto ls-surface-card rounded-3xl p-4 space-y-4"
        >
          <div className="flex items-center justify-between gap-2">
            <h2 className="text-title-3-semibold font-apple-display tracking-apple-tight text-text-primary">
              8 Apps vs. LifeSolver
            </h2>
            <Chip variant="caption" color="lime">
              Save 13+ hrs/wk
            </Chip>
          </div>

          {/* Animated Visual Bar Comparison */}
          <div className="space-y-3">
            <div className="space-y-1.5">
              <div className="flex items-center justify-between text-caption-2-medium">
                <span className="text-text-secondary">Time lost switching apps weekly</span>
                <span className="text-status-lime-text font-semibold">
                  14.2h → 0.8h
                </span>
              </div>
              <div className="space-y-1">
                <div className="h-2 rounded-full bg-background-secondary-default overflow-hidden">
                  <motion.div
                    initial={{ width: 0 }}
                    whileInView={{ width: '88%' }}
                    viewport={{ once: true }}
                    transition={{ duration: 0.7, ease: [0.22, 1, 0.36, 1] }}
                    className="h-full rounded-full bg-status-rose-text/75"
                  />
                </div>
                <div className="h-2 rounded-full bg-background-secondary-default overflow-hidden">
                  <motion.div
                    initial={{ width: 0 }}
                    whileInView={{ width: '11%' }}
                    viewport={{ once: true }}
                    transition={{ duration: 0.7, delay: 0.12, ease: [0.22, 1, 0.36, 1] }}
                    className="h-full rounded-full bg-accent-600"
                  />
                </div>
              </div>
            </div>

            <div className="space-y-1.5">
              <div className="flex items-center justify-between text-caption-2-medium">
                <span className="text-text-secondary">Monthly app subscriptions</span>
                <span className="text-status-lime-text font-semibold">$64 → $0</span>
              </div>
              <div className="space-y-1">
                <div className="h-2 rounded-full bg-background-secondary-default overflow-hidden">
                  <motion.div
                    initial={{ width: 0 }}
                    whileInView={{ width: '82%' }}
                    viewport={{ once: true }}
                    transition={{ duration: 0.7, delay: 0.08, ease: [0.22, 1, 0.36, 1] }}
                    className="h-full rounded-full bg-status-rose-text/75"
                  />
                </div>
                <div className="h-2 rounded-full bg-background-secondary-default overflow-hidden">
                  <motion.div
                    initial={{ width: 0 }}
                    whileInView={{ width: '8%' }}
                    viewport={{ once: true }}
                    transition={{ duration: 0.7, delay: 0.2, ease: [0.22, 1, 0.36, 1] }}
                    className="h-full rounded-full bg-status-lime-text"
                  />
                </div>
              </div>
            </div>
          </div>

          {/* Ultra-Compact 4-Row Diff List */}
          <div className="pt-3 border-t border-separator-border divide-y divide-separator-border">
            {COMPARE_ROWS.map((row) => (
              <div
                key={row.label}
                className="py-2 first:pt-0 last:pb-0 flex items-center justify-between gap-2 text-caption-2-medium"
              >
                <span className="text-text-tertiary shrink-0 w-20">{row.label}</span>
                <span className="inline-flex items-center gap-1 text-text-tertiary line-through truncate">
                  <RiCloseLine className="size-3 text-status-rose-text shrink-0" aria-hidden />
                  {row.legacy}
                </span>
                <span className="inline-flex items-center gap-1 text-text-primary font-semibold shrink-0">
                  <RiCheckLine className="size-3 text-status-lime-text shrink-0" aria-hidden />
                  {row.lifesolver}
                </span>
              </div>
            ))}
          </div>
        </motion.div>
      </section>

      {/* ── 5. USER-FRIENDLY PRIVACY & RELIABILITY ── */}
      <section id="m-security" className="py-7 px-4">
        <motion.div
          initial={{ opacity: 0, y: 18 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, amount: 0.2 }}
          transition={{ duration: 0.45, ease: [0.22, 1, 0.36, 1] }}
          className="max-w-md mx-auto space-y-3"
        >
          <div className="flex items-center justify-between gap-2">
            <h2 className="text-title-2-semibold font-apple-display tracking-apple-tight text-text-primary">
              Private & Effortless
            </h2>
            <Chip variant="caption" color="lime">
              Built for You
            </Chip>
          </div>

          {/* 2x2 Borderless Compact Promise Grid */}
          <div className="grid grid-cols-2 gap-2">
            {TRUST_PILLARS.map((item) => {
              const Icon = item.icon;
              return (
                <div
                  key={item.title}
                  className="rounded-2xl bg-background-secondary-default/80 px-3 py-2.5 flex items-center gap-2.5"
                >
                  <Icon className={cx('size-4 shrink-0', item.color)} aria-hidden />
                  <div className="min-w-0">
                    <div className="text-caption-1-semibold text-text-primary leading-tight truncate">
                      {item.title}
                    </div>
                    <div className="text-caption-2-medium text-text-tertiary truncate">
                      {item.spec}
                    </div>
                  </div>
                </div>
              );
            })}
          </div>

          {/* Collapsed-by-default Everyday User FAQ */}
          <Accordion variant="contained" indicator="plus" defaultExpandedKeys={[]}>
            <AccordionItem
              id="m-privacy"
              icon={RiQuestionLine}
              title="Is my personal & financial data safe?"
            >
              <p className="text-caption-1-regular leading-relaxed">
                Yes. Your notes, finances, and private files are locked with bank-grade encryption so only you can view them — we never sell your data or show ads.
              </p>
            </AccordionItem>
            <AccordionItem
              id="m-offline"
              icon={RiCloudLine}
              title="Can I use it on flights or without Wi-Fi?"
            >
              <p className="text-caption-1-regular leading-relaxed">
                Yes. Check off tasks, log expenses, and take notes anywhere — everything updates across your devices automatically once you reconnect.
              </p>
            </AccordionItem>
          </Accordion>
        </motion.div>
      </section>

      {/* ── 6. SINGLE-ROW HORIZONTAL MARQUEE: REAL STORIES ── */}
      <section className="py-7">
        <div className="px-4 max-w-md mx-auto mb-3 flex items-center justify-between">
          <div className="inline-flex items-center gap-1.5 text-caption-1-semibold text-text-primary">
            <RiStarFill className="size-3.5 text-accent-600" aria-hidden />
            <span>Loved by Busy Professionals</span>
          </div>
          <span className="text-caption-2-medium text-text-tertiary">4.9 ★</span>
        </div>

        <div className="ls-marquee-mask">
          <div className="ls-marquee-track-slow gap-3 pr-3">
            {[...OPERATORS, ...OPERATORS].map((op, idx) => (
              <div
                key={`${op.name}-${idx}`}
                className="w-66 shrink-0 ls-surface-card rounded-2xl p-3.5 flex flex-col justify-between gap-3"
              >
                <p className="font-apple-serif text-caption-1-regular text-text-primary leading-relaxed">
                  &ldquo;{op.quote}&rdquo;
                </p>
                <div className="flex items-center gap-2.5 pt-2 border-t border-separator-border">
                  <Avatar size="sm" color={op.color} initials={op.initials} />
                  <div className="min-w-0">
                    <div className="text-caption-1-semibold text-text-primary truncate">
                      {op.name}
                    </div>
                    <div className="text-caption-2-medium text-text-tertiary truncate">
                      {op.role}
                    </div>
                  </div>
                </div>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* ── 7. MINIMAL FINAL CTA ── */}
      <section className="py-8 px-4">
        <motion.div
          initial={{ opacity: 0, scale: 0.97 }}
          whileInView={{ opacity: 1, scale: 1 }}
          viewport={{ once: true, amount: 0.3 }}
          transition={{ duration: 0.4, ease: [0.22, 1, 0.36, 1] }}
          className="max-w-md mx-auto ls-surface-card rounded-3xl p-5 text-center space-y-3"
        >
          <h2 className="text-title-2-semibold font-apple-display tracking-apple-tight text-text-primary leading-tight">
            Bring calm and clarity to every single day.
          </h2>
          <motion.div whileTap={{ scale: 0.97 }}>
            <Button
              variant="primary"
              size="medium"
              trailingIcon={RiArrowRightSLine}
              onClick={onOpenRegister}
              className="w-full rounded-full h-11"
            >
              Create Free Account
            </Button>
          </motion.div>
          <div className="text-caption-2-medium text-text-tertiary">
            Works offline · Free to start · No credit card needed
          </div>
        </motion.div>
      </section>

      {/* ── 8. ULTRA-MINIMAL COLLAPSIBLE MOBILE FOOTER ── */}
      <footer className="mt-4 border-t border-separator-border bg-background-secondary-default/55 px-4 py-6">
        <div className="max-w-md mx-auto space-y-4">
          {/* Compact Brand Bar */}
          <div className="flex items-center justify-between gap-2">
            <div className="flex items-center gap-2">
              <img
                src={logoImg}
                alt="LifeSolver"
                className="size-7 rounded-lg object-cover border border-border-button-default"
              />
              <span className="text-body-2-semibold font-apple-display text-text-primary">
                LifeSolver
              </span>
            </div>
            <span className="text-caption-2-medium text-text-tertiary">
              Your All-in-One Life App
            </span>
          </div>

          {/* Expand / Collapse Dropdown Footer Sections */}
          <div className="divide-y divide-separator-border border-y border-separator-border">
            {FOOTER_GROUPS.map((group) => {
              const isOpen = openFooterGroup === group.id;
              return (
                <div key={group.id}>
                  <button
                    type="button"
                    onClick={() => setOpenFooterGroup(isOpen ? null : group.id)}
                    aria-expanded={isOpen}
                    className="w-full py-2.5 flex items-center justify-between text-caption-1-semibold text-text-primary cursor-pointer"
                  >
                    <span>{group.title}</span>
                    <RiArrowDownSLine
                      className={cx(
                        'size-4 text-text-tertiary transition-transform duration-200',
                        isOpen && 'rotate-180 text-accent-600',
                      )}
                      aria-hidden
                    />
                  </button>
                  <AnimatePresence initial={false}>
                    {isOpen && (
                      <motion.div
                        initial={{ height: 0, opacity: 0 }}
                        animate={{ height: 'auto', opacity: 1 }}
                        exit={{ height: 0, opacity: 0 }}
                        transition={{ duration: 0.22, ease: [0.22, 1, 0.36, 1] }}
                        className="overflow-hidden"
                      >
                        <div className="pb-3 flex flex-col gap-1.5">
                          {group.items.map((item) => (
                            <button
                              key={item.label}
                              type="button"
                              onClick={() => scrollTo(item.target)}
                              className="text-left text-caption-1-regular text-text-secondary hover:text-text-primary py-0.5 cursor-pointer"
                            >
                              {item.label}
                            </button>
                          ))}
                        </div>
                      </motion.div>
                    )}
                  </AnimatePresence>
                </div>
              );
            })}

            {/* Account Links Accordion */}
            <div>
              <button
                type="button"
                onClick={() =>
                  setOpenFooterGroup(openFooterGroup === 'account' ? null : 'account')
                }
                aria-expanded={openFooterGroup === 'account'}
                className="w-full py-2.5 flex items-center justify-between text-caption-1-semibold text-text-primary cursor-pointer"
              >
                <span>Account</span>
                <RiArrowDownSLine
                  className={cx(
                    'size-4 text-text-tertiary transition-transform duration-200',
                    openFooterGroup === 'account' && 'rotate-180 text-accent-600',
                  )}
                  aria-hidden
                />
              </button>
              <AnimatePresence initial={false}>
                {openFooterGroup === 'account' && (
                  <motion.div
                    initial={{ height: 0, opacity: 0 }}
                    animate={{ height: 'auto', opacity: 1 }}
                    exit={{ height: 0, opacity: 0 }}
                    transition={{ duration: 0.22, ease: [0.22, 1, 0.36, 1] }}
                    className="overflow-hidden"
                  >
                    <div className="pb-3 flex flex-col gap-1.5 text-caption-1-regular">
                      <Link
                        to="/auth?mode=login"
                        className="text-accent-600 font-semibold py-0.5"
                      >
                        Sign In →
                      </Link>
                      <Link
                        to="/auth?mode=register"
                        className="text-text-secondary hover:text-text-primary py-0.5"
                      >
                        Create Free Account →
                      </Link>
                    </div>
                  </motion.div>
                )}
              </AnimatePresence>
            </div>
          </div>

          {/* Download Android APK CTA */}
          <a
            href="/api/system/download-apk"
            download="LifeSolver-latest.apk"
            className="w-full flex items-center justify-center gap-2 rounded-2xl border border-border-button-default bg-background-primary-default px-4 py-2.5 text-caption-1-semibold text-text-primary shadow-xs hover:bg-background-secondary-default transition-colors"
          >
            <RiDownloadCloud2Line className="size-4 text-accent-600 shrink-0" aria-hidden />
            <span>Download Android APK</span>
            <span className="px-1.5 py-0.5 rounded bg-accent-600/12 text-accent-600 text-[10px] font-semibold">
              Latest
            </span>
          </a>

          {/* Slim Single-Line Copyright */}
          <div className="flex items-center justify-between text-[11px] text-text-tertiary">
            <span>© {new Date().getFullYear()} LifeSolver</span>
            <a
              href="https://orbitsaas.cloud"
              target="_blank"
              rel="noopener noreferrer"
              className="hover:text-text-primary underline underline-offset-2"
            >
              orbitsaas.cloud
            </a>
          </div>
        </div>
      </footer>
    </main>
  );
};
