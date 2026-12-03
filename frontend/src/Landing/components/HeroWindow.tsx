import React, { useState, useRef, useEffect } from 'react';
import {
  CheckCircle2,
  Wallet,
  BookOpen,
  Flame,
  Sparkles,
  Send,
  Play,
  Pause,
  RotateCcw,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { ProgressTrack } from '@/components/base/progress/progress';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { BenchoTaskCheckbox } from '@/components/libraries/bencho/BenchoTaskCheckbox';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';

type TabKey = 'cockpit' | 'orbit' | 'focus';

interface CockpitTask {
  id: number;
  title: string;
  done: boolean;
  tag: string;
}

export const HeroWindow: React.FC = () => {
  const cardRef = useRef<HTMLDivElement>(null);
  const [tilt, setTilt] = useState({ x: 0, y: 0 });

  const handleMouseMove = (e: React.MouseEvent<HTMLDivElement>) => {
    if (!cardRef.current) return;
    const rect = cardRef.current.getBoundingClientRect();
    const xPct = (e.clientX - rect.left) / rect.width - 0.5;
    const yPct = (e.clientY - rect.top) / rect.height - 0.5;
    setTilt({ x: -yPct * 5, y: xPct * 6 });
  };

  const handleMouseLeave = () => {
    setTilt({ x: 0, y: 0 });
  };

  const [activeTab, setActiveTab] = useState<TabKey>('cockpit');

  const [tasks, setTasks] = useState<CockpitTask[]>([
    { id: 1, title: 'Review Series B Cap Table & Liquidity', done: true, tag: 'Finance' },
    { id: 2, title: 'Deep Focus: ML Neural Graph Optimization', done: true, tag: 'Mind' },
    { id: 3, title: 'Biometric Cardiovascular Protocol (45m)', done: false, tag: 'Health' },
    { id: 4, title: 'Rebalance Institutional Crypto Enclave', done: false, tag: 'Assets' },
  ]);

  const completedInList = tasks.filter((t) => t.done).length;
  const tasksDone = 16 + completedInList;
  const tasksTotal = 24;
  const executionRatio = Math.round((tasksDone / tasksTotal) * 100);

  const toggleTask = (id: number) => {
    setTasks((prev) => prev.map((t) => (t.id === id ? { ...t, done: !t.done } : t)));
  };

  // Focus Pomodoro Timer (25:00)
  const totalFocusSeconds = 25 * 60;
  const [focusSeconds, setFocusSeconds] = useState(totalFocusSeconds);
  const [isFocusActive, setIsFocusActive] = useState(false);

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
  const focusRadius = 58;
  const focusCircumference = 2 * Math.PI * focusRadius;
  const focusDashOffset = focusCircumference - (focusProgress / 100) * focusCircumference;

  // Orbit AI Interactive Chat State
  const [chatMessages, setChatMessages] = useState<
    Array<{ sender: 'user' | 'orbit'; text: string; pill?: string; action?: string }>
  >([
    {
      sender: 'user',
      text: 'Orbit, what is my runway status if I hire a senior infra engineer next month?',
    },
    {
      sender: 'orbit',
      text: 'At an estimated $18,500/mo fully loaded compensation, your liquidity runway shifts from 24.2 months to 19.8 months. Cash reserve remains 210% above safety threshold.',
      pill: 'Safe Scenario',
      action: 'Simulated in Financial Ledger',
    },
  ]);
  const [inputPrompt, setInputPrompt] = useState('');

  const quickPrompts = [
    'Reschedule workout after deep work',
    'How is my daily focus budget?',
    'Summarize SM-2 backlog',
  ];

  const handleSendMessage = (textToSend?: string) => {
    const query = (textToSend || inputPrompt).trim();
    if (!query) return;
    setInputPrompt('');
    setChatMessages((prev) => [...prev, { sender: 'user', text: query }]);
    setTimeout(() => {
      setChatMessages((prev) => [
        ...prev,
        {
          sender: 'orbit',
          text: `Executed "${query}" across Planner, Health, and Finance tables with zero conflicting state.`,
          pill: 'Reconciled',
          action: '8/8 Modules Synced',
        },
      ]);
    }, 360);
  };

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
        <AstryxSurface
          variant="elevated"
          className="w-full rounded-3xl p-4 sm:p-5 lg:p-6 relative overflow-hidden h-130 sm:h-125 flex flex-col justify-between bg-background-primary-default/95 backdrop-blur-2xl shadow-[0_24px_60px_-16px_rgba(17,17,20,0.14)] dark:shadow-[0_28px_72px_-18px_rgba(0,0,0,0.75)]"
        >
          {/* Window Chrome Bar */}
          <div className="flex flex-wrap items-center justify-between pb-3.5 border-b border-separator-border mb-3.5 gap-2.5 shrink-0">
            <div className="flex items-center gap-2">
              <div className="flex items-center gap-1.5" aria-hidden="true">
                <span className="size-2.5 rounded-full bg-[#ff5f56]/90 border border-black/10" />
                <span className="size-2.5 rounded-full bg-[#ffbd2e]/90 border border-black/10" />
                <span className="size-2.5 rounded-full bg-[#27c93f]/90 border border-black/10" />
              </div>
              <span className="ml-2 text-body-2-semibold text-text-primary hidden sm:inline">
                LifeSolver Cockpit
              </span>
            </div>

            <SegmentedControl
              aria-label="Cockpit view switcher"
              selectedKeys={[activeTab]}
              onSelectionChange={(keys) => {
                const next = Array.from(keys)[0] as TabKey | undefined;
                if (next) setActiveTab(next);
              }}
            >
              <SegmentedControlItem id="cockpit">Cockpit</SegmentedControlItem>
              <SegmentedControlItem id="orbit">
                <Sparkles className="size-3.5 text-[#0071e3] dark:text-[#64d2ff]" aria-hidden />
                <span>Orbit AI</span>
              </SegmentedControlItem>
              <SegmentedControlItem id="focus">Focus</SegmentedControlItem>
            </SegmentedControl>

            <div className="hidden sm:flex items-center gap-1.5 text-[11px] font-mono text-emerald-700 dark:text-emerald-400 bg-emerald-500/10 px-2.5 py-1 rounded-full border border-emerald-500/20">
              <span className="size-1.5 rounded-full bg-emerald-500" />
              <span>18ms Edge</span>
            </div>
          </div>

          {/* ── TAB 1: EXECUTIVE COCKPIT ── */}
          {activeTab === 'cockpit' && (
            <div className="td-popover-enter flex-1 flex flex-col justify-between min-h-0 gap-3">
              {/* 4 Precision KPI Tiles */}
              <div className="grid grid-cols-2 sm:grid-cols-4 lg:grid-cols-2 xl:grid-cols-4 gap-2.5 shrink-0">
                <div className="rounded-2xl border border-separator-border bg-background-secondary-default/70 p-3 flex flex-col justify-between">
                  <div className="flex items-center justify-between">
                    <span className="size-7 rounded-lg bg-[#0071e3]/10 text-[#0071e3] dark:text-[#64d2ff] flex items-center justify-center">
                      <CheckCircle2 className="size-4" strokeWidth={1.75} />
                    </span>
                    <span className="text-[11px] font-mono text-text-secondary tabular-nums">
                      {executionRatio}%
                    </span>
                  </div>
                  <div className="mt-2.5">
                    <div className="text-title-2-semibold text-text-primary tabular-nums font-mono flex items-baseline gap-1">
                      <FlipCounter value={tasksDone} />
                      <span className="text-caption-1-regular text-text-tertiary font-sans">
                        / {tasksTotal}
                      </span>
                    </div>
                    <div className="text-caption-1-medium text-text-secondary mt-0.5 truncate">
                      Tasks executed
                    </div>
                  </div>
                </div>

                <div className="rounded-2xl border border-separator-border bg-background-secondary-default/70 p-3 flex flex-col justify-between">
                  <div className="flex items-center justify-between">
                    <span className="size-7 rounded-lg bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 flex items-center justify-center">
                      <Wallet className="size-4" strokeWidth={1.75} />
                    </span>
                    <span className="text-[11px] font-mono text-emerald-600 dark:text-emerald-400">
                      Safe
                    </span>
                  </div>
                  <div className="mt-2.5">
                    <div className="text-title-2-semibold text-text-primary tabular-nums font-mono">
                      $14.3k
                    </div>
                    <div className="text-caption-1-medium text-text-secondary mt-0.5 truncate">
                      Liquid buffer
                    </div>
                  </div>
                </div>

                <div className="rounded-2xl border border-separator-border bg-background-secondary-default/70 p-3 flex flex-col justify-between">
                  <div className="flex items-center justify-between">
                    <span className="size-7 rounded-lg bg-indigo-500/10 text-indigo-600 dark:text-indigo-400 flex items-center justify-center">
                      <BookOpen className="size-4" strokeWidth={1.75} />
                    </span>
                    <span className="text-[11px] font-mono text-indigo-600 dark:text-indigo-400">
                      SM-2
                    </span>
                  </div>
                  <div className="mt-2.5">
                    <div className="text-title-2-semibold text-text-primary tabular-nums font-mono">
                      9.2h
                    </div>
                    <div className="text-caption-1-medium text-text-secondary mt-0.5 truncate">
                      Study retention
                    </div>
                  </div>
                </div>

                <div className="rounded-2xl border border-separator-border bg-background-secondary-default/70 p-3 flex flex-col justify-between">
                  <div className="flex items-center justify-between">
                    <span className="size-7 rounded-lg bg-amber-500/10 text-amber-600 dark:text-amber-400 flex items-center justify-center">
                      <Flame className="size-4" strokeWidth={1.75} />
                    </span>
                    <span className="text-[11px] font-mono text-amber-600 dark:text-amber-400">
                      Active
                    </span>
                  </div>
                  <div className="mt-2.5">
                    <div className="text-title-2-semibold text-text-primary tabular-nums font-mono flex items-baseline gap-1">
                      <span>18</span>
                      <span className="text-caption-1-medium text-text-tertiary font-sans">days</span>
                    </div>
                    <div className="text-caption-1-medium text-text-secondary mt-0.5 truncate">
                      Cadence streak
                    </div>
                  </div>
                </div>
              </div>

              {/* Interactive High-Leverage Task Tray (Bencho Spring Checkboxes) */}
              <AstryxSurface variant="inset" className="p-3.5 space-y-2.5 shrink-0">
                <div className="flex items-center justify-between">
                  <span className="text-caption-1-semibold text-text-primary">
                    High-leverage tasks
                  </span>
                  <span className="text-[11px] font-mono text-text-secondary tabular-nums">
                    {completedInList}/{tasks.length} completed
                  </span>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-1 xl:grid-cols-2 gap-2">
                  {tasks.map((t) => (
                    <div
                      key={t.id}
                      onClick={() => toggleTask(t.id)}
                      className={cx(
                        'p-2.5 rounded-xl border cursor-pointer transition-colors duration-150 flex items-center justify-between gap-2 select-none',
                        t.done
                          ? 'bg-background-primary-default/50 border-separator-border text-text-tertiary'
                          : 'bg-background-primary-default border-border-button-default text-text-primary hover:border-[#0071e3]/40',
                      )}
                    >
                      <div className="flex items-center gap-2.5 min-w-0">
                        <BenchoTaskCheckbox
                          checked={t.done}
                          completedBgClassName="bg-[#0071e3]"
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
                      <span className="text-[10px] font-mono px-2 py-0.5 rounded-md bg-background-secondary-default border border-separator-border text-text-secondary shrink-0">
                        {t.tag}
                      </span>
                    </div>
                  ))}
                </div>
              </AstryxSurface>

              {/* BoardUI Progress Gauges */}
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 shrink-0">
                <div className="p-3 rounded-xl border border-separator-border bg-background-secondary-default/50 space-y-2">
                  <div className="flex items-center justify-between text-caption-1-medium">
                    <span className="text-text-secondary">Weekly execution ratio</span>
                    <span className="font-mono text-[#0071e3] dark:text-[#64d2ff] font-semibold tabular-nums">
                      {executionRatio}%
                    </span>
                  </div>
                  <ProgressTrack
                    percentage={executionRatio}
                    size="sm"
                    className="text-[#0071e3] dark:text-[#64d2ff]"
                  />
                </div>

                <div className="p-3 rounded-xl border border-separator-border bg-background-secondary-default/50 space-y-2">
                  <div className="flex items-center justify-between text-caption-1-medium">
                    <span className="text-text-secondary">Financial runway buffer</span>
                    <span className="font-mono text-emerald-600 dark:text-emerald-400 font-semibold tabular-nums">
                      84%
                    </span>
                  </div>
                  <ProgressTrack
                    percentage={84}
                    size="sm"
                    className="text-emerald-500"
                  />
                </div>
              </div>
            </div>
          )}

          {/* ── TAB 2: ORBIT AI INTELLIGENCE ── */}
          {activeTab === 'orbit' && (
            <div className="td-popover-enter flex-1 flex flex-col justify-between min-h-0 gap-3">
              <div className="flex-1 overflow-y-auto min-h-0 pr-1 space-y-2.5">
                {chatMessages.map((msg, i) => (
                  <div
                    key={i}
                    className={cx('flex', msg.sender === 'user' ? 'justify-end' : 'justify-start')}
                  >
                    <div
                      className={cx(
                        'max-w-[88%] rounded-2xl px-3.5 py-2.5 text-body-2-regular leading-relaxed',
                        msg.sender === 'user'
                          ? 'bg-[#0071e3] text-text-white rounded-br-sm'
                          : 'bg-background-secondary-default border border-separator-border text-text-primary rounded-bl-sm space-y-2',
                      )}
                    >
                      <div>{msg.text}</div>
                      {msg.pill && (
                        <div className="pt-2 border-t border-separator-border flex items-center justify-between gap-3 text-[11px] font-mono text-text-secondary">
                          <span className="text-[#0071e3] dark:text-[#64d2ff] font-semibold">
                            {msg.pill}
                          </span>
                          <span>{msg.action}</span>
                        </div>
                      )}
                    </div>
                  </div>
                ))}
              </div>

              <div className="space-y-2.5 pt-1 shrink-0">
                <div className="flex flex-wrap gap-1.5">
                  {quickPrompts.map((p, idx) => (
                    <button
                      key={idx}
                      type="button"
                      onClick={() => handleSendMessage(p)}
                      className="px-2.5 py-1 rounded-full bg-background-secondary-default hover:bg-background-tertiary-default border border-border-button-default text-[11px] text-text-secondary hover:text-text-primary font-medium transition-colors cursor-pointer"
                    >
                      {p}
                    </button>
                  ))}
                </div>

                <form
                  onSubmit={(e) => {
                    e.preventDefault();
                    handleSendMessage();
                  }}
                  className="relative flex items-center gap-2"
                >
                  <input
                    type="text"
                    value={inputPrompt}
                    onChange={(e) => setInputPrompt(e.target.value)}
                    placeholder="Ask Orbit to synthesize your day"
                    className="w-full px-3.5 py-2.5 rounded-xl bg-background-secondary-default border border-border-button-default text-body-2-regular text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-[#0071e3] focus:ring-2 focus:ring-[#0071e3]/20 transition-colors"
                  />
                  <button
                    type="submit"
                    className="size-9 rounded-xl bg-[#0071e3] hover:bg-[#0077ed] text-text-white flex items-center justify-center shrink-0 transition-colors cursor-pointer active:scale-95"
                    aria-label="Send prompt to Orbit"
                  >
                    <Send className="size-4" strokeWidth={1.75} />
                  </button>
                </form>
              </div>
            </div>
          )}

          {/* ── TAB 3: DEEP WORK ENCLAVE (POMODORO) ── */}
          {activeTab === 'focus' && (
            <div className="td-popover-enter flex-1 flex flex-col items-center justify-center text-center gap-5 my-auto min-h-0">
              <div className="relative size-36 flex items-center justify-center shrink-0">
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
                    stroke="#0071e3"
                    strokeWidth="6"
                    strokeLinecap="round"
                    strokeDasharray={focusCircumference}
                    strokeDashoffset={focusDashOffset}
                    style={{ transition: 'stroke-dashoffset 300ms cubic-bezier(0.16, 1, 0.3, 1)' }}
                  />
                </svg>
                <div className="absolute inset-0 flex flex-col items-center justify-center">
                  <div className="text-3xl font-semibold text-text-primary font-mono tabular-nums tracking-tight">
                    {formatTimer(focusSeconds)}
                  </div>
                  <div className="text-[11px] text-text-secondary mt-0.5 font-mono">
                    {isFocusActive ? 'Deep work active' : 'Session paused'}
                  </div>
                </div>
              </div>

              <div className="flex items-center gap-2.5 shrink-0">
                <button
                  type="button"
                  onClick={() => setIsFocusActive(!isFocusActive)}
                  className="px-5 py-2 rounded-full bg-[#0071e3] hover:bg-[#0077ed] text-text-white font-semibold text-body-2-semibold flex items-center gap-2 transition-colors cursor-pointer active:scale-98"
                >
                  {isFocusActive ? (
                    <Pause className="size-3.5" strokeWidth={2} />
                  ) : (
                    <Play className="size-3.5" strokeWidth={2} />
                  )}
                  <span>{isFocusActive ? 'Pause flow' : 'Initiate focus'}</span>
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setIsFocusActive(false);
                    setFocusSeconds(totalFocusSeconds);
                  }}
                  className="p-2 rounded-full bg-background-secondary-default hover:bg-background-tertiary-default text-text-secondary hover:text-text-primary border border-border-button-default transition-colors cursor-pointer"
                  title="Reset session"
                  aria-label="Reset focus session"
                >
                  <RotateCcw className="size-4" strokeWidth={1.75} />
                </button>
              </div>

              <p className="text-caption-1-regular text-text-secondary max-w-xs leading-relaxed shrink-0">
                Distraction shielding suppresses algorithmic feeds and updates your daily planner blocks automatically.
              </p>
            </div>
          )}
        </AstryxSurface>
      </div>
    </div>
  );
};
