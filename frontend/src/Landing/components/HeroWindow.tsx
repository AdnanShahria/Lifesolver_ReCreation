import React, { useState, useRef, useEffect } from 'react';
import {
  RiCheckDoubleLine,
  RiWallet3Line,
  RiBookOpenLine,
  RiFireLine,
  RiSparkling2Line,
  RiSendPlane2Line,
  RiPlayFill,
  RiPauseFill,
  RiRestartLine,
  RiCloseCircleLine,
  RiCheckboxCircleFill,
  RiShieldCheckLine,
} from '@remixicon/react';
import { cx } from '@/utils/cx';
import { StatCards, type Stat } from '@/components/application/dashboard/stat-cards';
import { AgentThinking } from '@/components/application/agent-thinking/agent-thinking';
import { Chip } from '@/components/base/badges/chip';
import { Counter } from '@/components/base/badges/counter';
import { StatusDot } from '@/components/base/badges/status-dot';
import { Button } from '@/components/base/buttons/button';
import { IconButton } from '@/components/base/buttons/icon-button';
import { Input } from '@/components/base/input/input';
import { Meter } from '@/components/base/meter/meter';
import { ProgressBar } from '@/components/base/progress/progress';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { Switch } from '@/components/base/switch/switch';
import { BenchoTaskCheckbox } from '@/components/libraries/bencho/BenchoTaskCheckbox';

type TabKey = 'cockpit' | 'orbit' | 'focus' | 'compare';

interface CockpitTask {
  id: number;
  title: string;
  done: boolean;
  tag: string;
  chipColor: 'lime' | 'purple' | 'rose' | 'cyan';
}

export const HeroWindow: React.FC = () => {
  const cardRef = useRef<HTMLDivElement>(null);
  const [tilt, setTilt] = useState({ x: 0, y: 0 });

  const handleMouseMove = (e: React.MouseEvent<HTMLDivElement>) => {
    if (!cardRef.current) return;
    const rect = cardRef.current.getBoundingClientRect();
    const xPct = (e.clientX - rect.left) / rect.width - 0.5;
    const yPct = (e.clientY - rect.top) / rect.height - 0.5;
    setTilt({ x: -yPct * 3.5, y: xPct * 4 });
  };

  const handleMouseLeave = () => {
    setTilt({ x: 0, y: 0 });
  };

  const [activeTab, setActiveTab] = useState<TabKey>('cockpit');
  const [autoCyclePaused, setAutoCyclePaused] = useState(false);
  const [compareArch, setCompareArch] = useState<'legacy' | 'lifesolver'>('lifesolver');
  const [shieldEnabled, setShieldEnabled] = useState(true);

  const [tasks, setTasks] = useState<CockpitTask[]>([
    { id: 1, title: 'Review Q3 business financials & cash cushion', done: true, tag: 'Finance', chipColor: 'lime' },
    { id: 2, title: 'Deep focus: Finalize product strategy deck', done: true, tag: 'Notes', chipColor: 'purple' },
    { id: 3, title: 'Afternoon gym & cardio session (45m)', done: false, tag: 'Health', chipColor: 'rose' },
    { id: 4, title: 'Update travel insurance & key documents', done: false, tag: 'Vault', chipColor: 'cyan' },
  ]);

  const completedInList = tasks.filter((t) => t.done).length;
  const tasksDone = 16 + completedInList;
  const tasksTotal = 24;
  const executionRatio = Math.round((tasksDone / tasksTotal) * 100);

  const toggleTask = (id: number) => {
    setAutoCyclePaused(true);
    setTasks((prev) => prev.map((t) => (t.id === id ? { ...t, done: !t.done } : t)));
  };

  const cockpitStats: Stat[] = [
    {
      id: 'tasks',
      icon: RiCheckDoubleLine,
      label: 'Tasks done',
      value: `${tasksDone}/${tasksTotal}`,
      delta: `${executionRatio}%`,
      deltaColor: 'lime',
    },
    {
      id: 'buffer',
      icon: RiWallet3Line,
      label: 'Savings cushion',
      value: '$14.3k',
      delta: '24 mo',
      deltaColor: 'lime',
    },
    {
      id: 'retention',
      icon: RiBookOpenLine,
      label: 'Study focus',
      value: '9.2h',
      delta: '93% kept',
      deltaColor: 'neutral',
    },
    {
      id: 'streak',
      icon: RiFireLine,
      label: 'Habit streak',
      value: '18 days',
      delta: '+4d',
      deltaColor: 'lime',
    },
  ];

  // Focus Pomodoro Timer (25:00)
  const totalFocusSeconds = 25 * 60;
  const [focusSeconds, setFocusSeconds] = useState(totalFocusSeconds);
  const [isFocusActive, setIsFocusActive] = useState(false);

  // Gentle auto-cycle between Today -> Orbit -> Focus -> Compare until user interacts
  useEffect(() => {
    if (autoCyclePaused || isFocusActive) return;
    const order: TabKey[] = ['cockpit', 'orbit', 'focus', 'compare'];
    const id = window.setInterval(() => {
      setActiveTab((prev) => order[(order.indexOf(prev) + 1) % order.length]);
    }, 5200);
    return () => window.clearInterval(id);
  }, [autoCyclePaused, isFocusActive]);

  useEffect(() => {
    if (!isFocusActive) return;
    const timer = setInterval(() => {
      setFocusSeconds((s) => {
        if (s <= 1) {
          setIsFocusActive(false);
          return 0;
        }
        return s - 1;
      });
    }, 1000);
    return () => clearInterval(timer);
  }, [isFocusActive]);

  const formatTimer = (s: number) => {
    const mins = Math.floor(s / 60);
    const secs = s % 60;
    return `${mins.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`;
  };

  const focusProgress = ((totalFocusSeconds - focusSeconds) / totalFocusSeconds) * 100;
  const focusRadius = 56;
  const focusCircumference = 2 * Math.PI * focusRadius;
  const focusDashOffset = focusCircumference - (focusProgress / 100) * focusCircumference;

  // Orbit AI Interactive Chat State
  const [chatMessages, setChatMessages] = useState<
    Array<{ sender: 'user' | 'orbit'; text: string; pill?: string; action?: string }>
  >([
    {
      sender: 'user',
      text: 'Orbit, can I afford to hire a new team member next month without hurting our savings?',
    },
    {
      sender: 'orbit',
      text: 'With an estimated $6,500/mo cost, your business runway shifts from 24 months to 19.8 months — still comfortably above your safety goal.',
      pill: 'Safe to Hire',
      action: 'Checked against your budget',
    },
  ]);
  const [inputPrompt, setInputPrompt] = useState('');
  const [isOrbitThinking, setIsOrbitThinking] = useState(false);

  const quickPrompts = [
    'Move workout after focus time',
    'How much free time do I have today?',
    'Summarize my study cards',
  ];

  const handleSendMessage = (textToSend?: string) => {
    const query = (textToSend || inputPrompt).trim();
    if (!query || isOrbitThinking) return;
    setAutoCyclePaused(true);
    setInputPrompt('');
    setChatMessages((prev) => [...prev, { sender: 'user', text: query }]);
    setIsOrbitThinking(true);
    setTimeout(() => {
      setChatMessages((prev) => [
        ...prev,
        {
          sender: 'orbit',
          text: `Done! I updated "${query}" across your calendar, habits, and budget with zero scheduling conflicts.`,
          pill: 'Updated',
          action: 'All tools aligned',
        },
      ]);
      setIsOrbitThinking(false);
    }, 650);
  };

  const legacyApps = [
    { app: 'To-Do Apps', role: 'Tasks', friction: 'No idea how tired or busy you really are' },
    { app: 'Note Apps', role: 'Notes', friction: 'Great ideas get buried and forgotten' },
    { app: 'Spreadsheets', role: 'Money', friction: 'Manual tracking usually stops after 2 weeks' },
    { app: 'Generic Chat', role: 'AI', friction: 'Forgets your goals every time you close the tab' },
  ];

  return (
    <div
      className="relative w-full mx-auto"
      style={{ perspective: '1400px' }}
      onMouseMove={handleMouseMove}
      onMouseLeave={handleMouseLeave}
    >
      <div
        ref={cardRef}
        style={{
          transform: `rotateX(${tilt.x}deg) rotateY(${tilt.y}deg)`,
          transformStyle: 'preserve-3d',
          transition: 'transform 220ms cubic-bezier(0.16, 1, 0.3, 1)',
        }}
      >
        <div className="w-full rounded-3xl border border-border-button-default bg-background-primary-default p-4 sm:p-5 lg:p-6 shadow-waitlist sm:min-h-132 flex flex-col justify-between gap-4">
          {/* Window Chrome Bar */}
          <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between pb-3 border-b border-separator-border gap-2.5 shrink-0">
            <div className="flex items-center justify-between sm:justify-start gap-2.5">
              <div className="flex items-center gap-2">
                <div className="flex items-center gap-1.5" aria-hidden="true">
                  <span className="size-2.5 rounded-full bg-rose-500/80" />
                  <span className="size-2.5 rounded-full bg-amber-400/85" />
                  <span className="size-2.5 rounded-full bg-emerald-500/85" />
                </div>
                <span className="text-body-2-semibold text-text-primary">
                  LifeSolver Hub
                </span>
              </div>
              <Chip variant="caption" color="lime" className="inline-flex sm:hidden items-center gap-1.5">
                <StatusDot color="green" />
                <span>Live</span>
              </Chip>
            </div>

            <div className="w-full sm:w-auto overflow-x-auto">
              <SegmentedControl
                aria-label="Cockpit view switcher"
                selectedKeys={[activeTab]}
                onSelectionChange={(keys) => {
                  const next = Array.from(keys)[0] as TabKey | undefined;
                  if (next) {
                    setAutoCyclePaused(true);
                    setActiveTab(next);
                  }
                }}
                className="w-full sm:w-auto justify-between sm:justify-start"
              >
                <SegmentedControlItem id="cockpit" className="flex-1 sm:flex-none px-2 sm:px-2.5">
                  Today
                </SegmentedControlItem>
                <SegmentedControlItem id="orbit" className="flex-1 sm:flex-none px-2 sm:px-2.5">
                  <RiSparkling2Line className="size-3.5 text-accent-600 hidden sm:inline" aria-hidden />
                  <span>Orbit</span>
                </SegmentedControlItem>
                <SegmentedControlItem id="focus" className="flex-1 sm:flex-none px-2 sm:px-2.5">
                  Focus
                </SegmentedControlItem>
                <SegmentedControlItem id="compare" className="flex-1 sm:flex-none px-2 sm:px-2.5">
                  Compare
                </SegmentedControlItem>
              </SegmentedControl>
            </div>

            <Chip variant="caption" color="lime" className="hidden sm:inline-flex items-center gap-1.5">
              <StatusDot color="green" />
              <span>All Synced</span>
            </Chip>
          </div>

          {/* ── TAB 1: EXECUTIVE COCKPIT (BOARDUI STATCARDS + METERS + BENCHO TASKS) ── */}
          {activeTab === 'cockpit' && (
            <div className="td-popover-enter flex-1 flex flex-col justify-between min-h-0 gap-3.5">
              <StatCards
                variant="plain"
                columns={2}
                stats={cockpitStats}
                className="lg:grid-cols-2 xl:grid-cols-4 gap-2.5"
              />

              {/* Interactive High-Leverage Task List (Flat tray — zero nested card borders) */}
              <div className="rounded-2xl bg-background-secondary-default/70 p-3 sm:p-3.5 space-y-2">
                <div className="flex items-center justify-between px-0.5">
                  <span className="text-body-2-semibold text-text-primary">
                    High-leverage tasks
                  </span>
                  <Counter>{completedInList}/{tasks.length}</Counter>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-1 xl:grid-cols-2 gap-1.5">
                  {tasks.map((t) => (
                    <div
                      key={t.id}
                      onClick={() => toggleTask(t.id)}
                      className={cx(
                        'px-2.5 py-2 rounded-xl cursor-pointer transition-colors duration-150 flex items-center justify-between gap-2 select-none',
                        t.done
                          ? 'bg-background-primary-default/55 text-text-tertiary'
                          : 'bg-background-primary-default text-text-primary hover:bg-background-primary-hover',
                      )}
                    >
                      <div className="flex items-center gap-2.5 min-w-0">
                        <BenchoTaskCheckbox
                          checked={t.done}
                          completedBgClassName="bg-accent-500"
                          title={t.done ? 'Mark incomplete' : 'Mark complete'}
                          onClick={(e) => {
                            e.stopPropagation();
                            toggleTask(t.id);
                          }}
                        />
                        <span
                          className={cx(
                            'truncate text-caption-1-medium',
                            t.done ? 'line-through text-text-tertiary' : 'text-text-primary',
                          )}
                        >
                          {t.title}
                        </span>
                      </div>
                      <Chip variant="caption" color={t.chipColor} className="shrink-0 font-mono">
                        {t.tag}
                      </Chip>
                    </div>
                  ))}
                </div>
              </div>

              {/* BoardUI Progress & Meter Row (Hairline separator, no extra card boxes) */}
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 pt-2.5 border-t border-separator-border">
                <ProgressBar
                  label="Weekly execution ratio"
                  value={executionRatio}
                  size="sm"
                />
                <Meter
                  label="Financial runway buffer"
                  value={84}
                  valueLabel="24.2 mo"
                  tone="success"
                  size="sm"
                />
              </div>
            </div>
          )}

          {/* ── TAB 2: ORBIT AI INTELLIGENCE ── */}
          {activeTab === 'orbit' && (
            <div className="td-popover-enter flex-1 flex flex-col justify-between min-h-0 gap-3">
              <div className="flex-1 overflow-y-auto min-h-56 max-h-72 pr-1 space-y-2.5">
                {chatMessages.map((msg, i) => (
                  <div
                    key={i}
                    className={cx('flex', msg.sender === 'user' ? 'justify-end' : 'justify-start')}
                  >
                    <div
                      className={cx(
                        'max-w-[88%] rounded-2xl px-3.5 py-2.5 text-body-2-regular leading-relaxed',
                        msg.sender === 'user'
                          ? 'bg-accent-500 text-text-white rounded-br-sm'
                          : 'bg-background-secondary-default border border-separator-border text-text-primary rounded-bl-sm space-y-2',
                      )}
                    >
                      <div>{msg.text}</div>
                      {msg.pill && (
                        <div className="pt-2 border-t border-separator-border flex items-center justify-between gap-3 text-caption-1-medium font-mono text-text-secondary">
                          <Chip variant="caption" color="blue">
                            {msg.pill}
                          </Chip>
                          <span>{msg.action}</span>
                        </div>
                      )}
                    </div>
                  </div>
                ))}

                {isOrbitThinking && (
                  <div className="flex justify-start">
                    <div className="rounded-2xl rounded-bl-sm bg-background-secondary-default border border-separator-border px-3.5 py-2.5">
                      <AgentThinking
                        variant="stars"
                        tone="accent"
                        label="Querying 8 relational pillars"
                        showTimer
                      />
                    </div>
                  </div>
                )}
              </div>

              <div className="space-y-2.5 pt-1 shrink-0">
                <div className="flex flex-wrap gap-1.5">
                  {quickPrompts.map((p, idx) => (
                    <Button
                      key={idx}
                      variant="secondary"
                      size="xs"
                      onClick={() => handleSendMessage(p)}
                      className="rounded-full"
                    >
                      {p}
                    </Button>
                  ))}
                </div>

                <form
                  onSubmit={(e) => {
                    e.preventDefault();
                    handleSendMessage();
                  }}
                  className="flex items-center gap-2"
                >
                  <Input
                    aria-label="Ask Orbit to synthesize your day"
                    value={inputPrompt}
                    onChange={setInputPrompt}
                    placeholder="Ask Orbit to synthesize your day"
                    leadingIcon={RiSparkling2Line}
                    className="flex-1"
                  />
                  <IconButton
                    type="submit"
                    icon={RiSendPlane2Line}
                    aria-label="Send prompt to Orbit"
                    disabled={!inputPrompt.trim() || isOrbitThinking}
                  />
                </form>
              </div>
            </div>
          )}

          {/* ── TAB 3: DEEP WORK ENCLAVE (POMODORO + FEED SHIELD SWITCH) ── */}
          {activeTab === 'focus' && (
            <div className="td-popover-enter flex-1 flex flex-col items-center justify-between text-center gap-4 py-2 min-h-0">
              <div className="relative size-36 flex items-center justify-center shrink-0 my-auto">
                <svg className="size-full -rotate-90" viewBox="0 0 140 140" aria-hidden="true">
                  <circle
                    cx="70"
                    cy="70"
                    r={focusRadius}
                    fill="none"
                    strokeWidth="6"
                    className="stroke-border-button-default"
                  />
                  <circle
                    cx="70"
                    cy="70"
                    r={focusRadius}
                    fill="none"
                    strokeWidth="6"
                    strokeLinecap="round"
                    strokeDasharray={focusCircumference}
                    strokeDashoffset={focusDashOffset}
                    className="stroke-accent-500 transition-[stroke-dashoffset] duration-300 ease-out"
                  />
                </svg>
                <div className="absolute inset-0 flex flex-col items-center justify-center">
                  <div className="text-display-4-semibold text-text-primary font-mono tabular-nums">
                    {formatTimer(focusSeconds)}
                  </div>
                  <div className="text-caption-1-medium text-text-secondary font-mono">
                    {isFocusActive ? 'Deep work active' : 'Session paused'}
                  </div>
                </div>
              </div>

              <div className="flex items-center gap-2.5 shrink-0">
                <Button
                  variant="primary"
                  size="medium"
                  leadingIcon={isFocusActive ? RiPauseFill : RiPlayFill}
                  onClick={() => setIsFocusActive(!isFocusActive)}
                  className="rounded-full px-5"
                >
                  {isFocusActive ? 'Pause flow' : 'Initiate focus'}
                </Button>
                <IconButton
                  icon={RiRestartLine}
                  aria-label="Reset focus session"
                  onClick={() => {
                    setIsFocusActive(false);
                    setFocusSeconds(totalFocusSeconds);
                  }}
                />
              </div>

              <div className="w-full rounded-xl border border-separator-border bg-background-secondary-default px-4 py-3 flex items-center justify-between gap-4 text-left">
                <div className="min-w-0">
                  <div className="text-body-2-semibold text-text-primary">
                    Feed Eradicator & Planner Lock
                  </div>
                  <div className="text-caption-1-regular text-text-secondary truncate">
                    Suppresses algorithmic feeds and syncs deep-work blocks
                  </div>
                </div>
                <Switch
                  aria-label="Toggle Feed Eradicator"
                  isSelected={shieldEnabled}
                  onChange={setShieldEnabled}
                />
              </div>
            </div>
          )}

          {/* ── TAB 4: CONVENTIONAL STACK VS LIFESOLVER OMNISCIENT OS ── */}
          {activeTab === 'compare' && (
            <div className="td-popover-enter flex-1 flex flex-col justify-between min-h-0 gap-3.5">
              <div className="flex flex-wrap items-center justify-between gap-2 pb-2.5 border-b border-separator-border">
                <div className="flex items-center gap-2">
                  <StatusDot color={compareArch === 'lifesolver' ? 'green' : 'yellow'} />
                  <span className="text-body-2-semibold text-text-primary">
                    {compareArch === 'lifesolver'
                      ? 'LifeSolver All-in-One Workspace'
                      : '8 Separate Apps'}
                  </span>
                </div>
                <SegmentedControl
                  aria-label="Comparison view"
                  selectedKeys={[compareArch]}
                  onSelectionChange={(keys) => {
                    const next = Array.from(keys)[0] as 'legacy' | 'lifesolver' | undefined;
                    if (next) {
                      setAutoCyclePaused(true);
                      setCompareArch(next);
                    }
                  }}
                >
                  <SegmentedControlItem id="legacy">8 Separate Apps</SegmentedControlItem>
                  <SegmentedControlItem id="lifesolver">LifeSolver</SegmentedControlItem>
                </SegmentedControl>
              </div>

              {compareArch === 'legacy' ? (
                <div className="space-y-3 flex-1 flex flex-col justify-between">
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                    {legacyApps.map((item) => (
                      <div
                        key={item.app}
                        className="rounded-xl bg-background-secondary-default/75 p-3 space-y-1"
                      >
                        <div className="flex items-center justify-between">
                          <span className="text-body-2-semibold text-text-primary">{item.app}</span>
                          <Chip variant="caption" color="rose">
                            {item.role}
                          </Chip>
                        </div>
                        <p className="text-caption-1-regular text-text-secondary flex items-start gap-1.5">
                          <RiCloseCircleLine className="size-3.5 shrink-0 text-status-rose-text mt-0.5" aria-hidden />
                          <span>{item.friction}</span>
                        </p>
                      </div>
                    ))}
                  </div>

                  <div className="pt-3 border-t border-separator-border space-y-2.5">
                    <Meter
                      label="Weekly time lost switching apps"
                      value={78}
                      valueLabel="14.2 hrs/wk lost"
                      tone="error"
                      size="sm"
                    />
                    <div className="flex items-center justify-between gap-2 text-caption-1-medium text-text-secondary">
                      <span>Apps talking to each other: None</span>
                      <Button size="xs" variant="primary" onClick={() => setCompareArch('lifesolver')}>
                        See LifeSolver
                      </Button>
                    </div>
                  </div>
                </div>
              ) : (
                <div className="space-y-3 flex-1 flex flex-col justify-between">
                  <div className="space-y-2.5">
                    <div className="flex items-center justify-between gap-2">
                      <span className="text-body-2-semibold text-text-primary flex items-center gap-1.5">
                        <RiShieldCheckLine className="size-4 text-accent-600 shrink-0" aria-hidden />
                        <span>All 8 tools working together seamlessly</span>
                      </span>
                      <Chip variant="caption" color="lime" className="shrink-0">
                        Connected
                      </Chip>
                    </div>
                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 text-caption-1-medium">
                      <div className="rounded-xl bg-background-secondary-default/75 px-3 py-2.5 flex items-center gap-2">
                        <RiCheckboxCircleFill className="size-4 text-accent-600 shrink-0" aria-hidden />
                        <span className="text-text-primary truncate">Schedule adapts to sleep</span>
                      </div>
                      <div className="rounded-xl bg-background-secondary-default/75 px-3 py-2.5 flex items-center gap-2">
                        <RiCheckboxCircleFill className="size-4 text-accent-600 shrink-0" aria-hidden />
                        <span className="text-text-primary truncate">Notes + smart flashcards</span>
                      </div>
                      <div className="rounded-xl bg-background-secondary-default/75 px-3 py-2.5 flex items-center gap-2">
                        <RiCheckboxCircleFill className="size-4 text-accent-600 shrink-0" aria-hidden />
                        <span className="text-text-primary truncate">Budgets + savings runway</span>
                      </div>
                      <div className="rounded-xl bg-background-secondary-default/75 px-3 py-2.5 flex items-center gap-2">
                        <RiCheckboxCircleFill className="size-4 text-accent-600 shrink-0" aria-hidden />
                        <span className="text-text-primary truncate">Private vault + Orbit AI</span>
                      </div>
                    </div>
                  </div>

                  <div className="pt-3 border-t border-separator-border space-y-2.5">
                    <Meter
                      label="Time reclaimed every week"
                      value={94}
                      valueLabel="+14.2 hrs/wk"
                      tone="success"
                      size="sm"
                    />
                    <div className="flex flex-wrap items-center justify-between gap-2 text-caption-1-medium text-text-secondary">
                      <span>
                        Smart adjustment: Slept 5.4h → <strong className="text-text-primary">Protects 90m recharge</strong>
                      </span>
                      <Button size="xs" variant="secondary" onClick={() => setActiveTab('cockpit')}>
                        View Today
                      </Button>
                    </div>
                  </div>
                </div>
              )}
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
