import React, { useState, useEffect } from 'react';
import {
  RiSparkling2Line,
  RiNodeTree,
  RiCheckboxCircleLine,
  RiCpuLine,
  RiTimeLine,
  RiFlashlightLine,
  RiShieldCheckLine,
  RiStackLine,
  RiLock2Line,
  RiCompass3Line,
  RiPulseLine,
  RiCornerDownLeftLine,
} from '@remixicon/react';
import type { Selection } from 'react-aria-components';
import { StatCards, type Stat } from '@/components/application/dashboard/stat-cards';
import { AgentThinking } from '@/components/application/agent-thinking/agent-thinking';
import { Chip } from '@/components/base/badges/chip';
import { StatusDot } from '@/components/base/badges/status-dot';
import { Button } from '@/components/base/buttons/button';
import { Divider } from '@/components/base/divider/divider';
import { Input } from '@/components/base/input/input';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { Switch } from '@/components/base/switch/switch';
import { Tag, TagGroup } from '@/components/base/tag-group/tag-group';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { DirectionalReveal, type ScrollDirection } from './MotionReveal';

interface PromptScenario {
  id: string;
  pillLabel: string;
  icon: React.ComponentType<{ className?: string }>;
  userPrompt: string;
  response: string;
  telemetry: { label: string; value: string; color: 'lime' | 'blue' | 'purple' | 'yellow' | 'rose' }[];
}

const PILLAR_JOIN_INFO: Record<string, string> = {
  Tasks: 'Automatically aligns your to-dos with your calendar openings and energy levels.',
  Finance: 'Tracks income, spending, and savings goals so every big decision feels clear.',
  Notes: 'Turns reading highlights and meeting notes into quick review flashcards automatically.',
  Habits: 'Keeps daily routines flexible around busy travel weeks and recovery days.',
  Health: 'Connects your sleep and workouts so heavy tasks never land on low-energy mornings.',
  Vault: 'Keeps private documents, IDs, and personal journals locked for your eyes only.',
  Focus: 'Blocks noisy feeds during work sessions and tracks your real focus hours.',
  Journal: 'Links daily reflections with your mood, sleep, and weekly wins.',
};

export const OrbitFeatureBanner: React.FC<{ scrollDirection?: ScrollDirection }> = ({
  scrollDirection = 'down',
}) => {
  const [activeScenarioId, setActiveScenarioId] = useState<string>('runway');
  const [scenarioPaused, setScenarioPaused] = useState(false);
  const [inputValue, setInputValue] = useState<string>('');
  const [customResponse, setCustomResponse] = useState<{
    prompt: string;
    text: string;
  } | null>(null);
  const [isProcessing, setIsProcessing] = useState<boolean>(false);
  const [selectedPillar, setSelectedPillar] = useState<Selection>(new Set(['Tasks']));
  const [requireConsentGate, setRequireConsentGate] = useState(true);

  const scenarios: PromptScenario[] = [
    {
      id: 'runway',
      pillLabel: 'Savings & Goals',
      icon: RiCompass3Line,
      userPrompt: 'Can I cut back on client hours next quarter and focus more on my own business?',
      response:
        'With $42.8k in savings and $3,200/mo in expenses, shifting 15 hours a week toward your own product gives you 4.2 extra months of comfortable cushion while keeping your weekly balance at 91%.',
      telemetry: [
        { label: 'Extra cushion', value: '+4.2 months', color: 'lime' },
        { label: 'Life balance', value: '91 / 100', color: 'blue' },
        { label: 'Monthly savings', value: '+$820 / mo', color: 'purple' },
      ],
    },
    {
      id: 'burnout',
      pillLabel: 'Energy & Sleep',
      icon: RiPulseLine,
      userPrompt: 'I only slept 5.4 hours for three nights straight. How should I adjust today?',
      response:
        'Your energy is running low today. I moved 2 non-urgent review calls to Thursday morning and protected a 90-minute recharge break today at 2:00 PM.',
      telemetry: [
        { label: 'Energy level', value: 'Needs rest', color: 'yellow' },
        { label: 'Moved gently', value: '2 meetings', color: 'rose' },
        { label: 'Recharge break', value: '2:00 - 3:30 PM', color: 'lime' },
      ],
    },
    {
      id: 'deepwork',
      pillLabel: 'Smart Reschedule',
      icon: RiTimeLine,
      userPrompt: 'My client call ran 45 minutes over. Reorganize the rest of my evening.',
      response:
        "Moved 'Q3 Proposal Draft' to tomorrow at 9:30 AM when you focus best. Shortened evening reading to 20 minutes so you still make your 6:30 PM workout.",
      telemetry: [
        { label: 'Moved to', value: 'Tomorrow 9:30 AM', color: 'blue' },
        { label: 'Evening reading', value: '20 mins', color: 'purple' },
        { label: 'Workout', value: 'Protected', color: 'lime' },
      ],
    },
  ];

  useEffect(() => {
    if (scenarioPaused || customResponse || isProcessing) return;
    const order = ['runway', 'burnout', 'deepwork'];
    const id = window.setInterval(() => {
      setActiveScenarioId((prev) => order[(order.indexOf(prev) + 1) % order.length]);
    }, 4800);
    return () => window.clearInterval(id);
  }, [scenarioPaused, customResponse, isProcessing]);

  const activeScenario = scenarios.find((s) => s.id === activeScenarioId) ?? scenarios[0];

  const handleCustomSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!inputValue.trim() || isProcessing) return;

    setScenarioPaused(true);
    setIsProcessing(true);
    const userQuery = inputValue.trim();

    setTimeout(() => {
      setCustomResponse({
        prompt: userQuery,
        text: `Got it — I reviewed your calendar, budget, and habits for "${userQuery}" and prepared a clean, conflict-free plan ready for your approval.`,
      });
      setIsProcessing(false);
      setInputValue('');
    }, 620);
  };

  const handleSelectScenario = (id: string) => {
    setScenarioPaused(true);
    setActiveScenarioId(id);
    setCustomResponse(null);
  };

  const pillarsList = Object.keys(PILLAR_JOIN_INFO);
  const currentPillarName = (Array.from(selectedPillar)[0] as string) || 'Tasks';

  const architectureStats: Stat[] = [
    {
      id: 'edge',
      icon: RiCpuLine,
      label: 'Instant Speed',
      value: 'Instant',
      delta: 'Every device',
      deltaColor: 'lime',
      tone: 'blue',
      caption: 'Works offline too',
      hint: 'Opens immediately on phone, tablet, and desktop — even on flights without Wi-Fi.',
    },
    {
      id: 'enclave',
      icon: RiLock2Line,
      label: '100% Private',
      value: 'Yours',
      delta: 'Locked',
      deltaColor: 'lime',
      tone: 'emerald',
      caption: 'Bank-grade privacy',
      hint: 'Only you can view your personal notes, finances, and private vault files.',
    },
  ];

  return (
    <section id="orbit-ai" className="ls-section-rule py-12 sm:py-24 relative">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 relative z-10">
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-5 sm:gap-6 items-stretch">
          {/* ── LEFT: INTERACTIVE ORBIT COPILOT WORKBENCH (FLAT 1-LAYER SURFACE) ── */}
          <DirectionalReveal direction="left" scrollDirection={scrollDirection} className="lg:col-span-7 flex">
            <SpotlightCard
              spotlightColor="rgba(59, 130, 246, 0.08)"
              className="w-full rounded-3xl ls-surface-card p-5 sm:p-8 flex flex-col justify-between gap-6"
            >
              <div className="space-y-4">
                <Chip variant="subtle" color="blue" className="inline-flex items-center gap-1.5 rounded-full px-3">
                  <RiSparkling2Line className="size-3.5" aria-hidden />
                  <span>Personal AI Assistant</span>
                </Chip>

                <div className="space-y-2.5">
                  <h2 className="text-title-1-semibold sm:text-display-3-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.12]">
                    Meet Orbit AI. An assistant that truly knows your day.
                  </h2>
                  <p className="text-body-regular sm:text-headline-regular text-text-secondary leading-relaxed max-w-2xl">
                    Ordinary chatbots forget who you are the second you close the tab. Orbit understands your schedule, budget, study goals, and sleep — so its advice actually fits your life.
                  </p>
                </div>
              </div>

              {/* Flat Copilot Console (hairline separated, zero nested card-in-card) */}
              <div className="pt-5 border-t border-separator-border space-y-3.5">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <span className="text-caption-1-semibold text-text-tertiary">
                    Try a real example
                  </span>
                  <div className="w-full sm:w-auto overflow-x-auto">
                    <SegmentedControl
                      aria-label="Orbit simulation scenarios"
                      selectedKeys={customResponse ? [] : [activeScenarioId]}
                      onSelectionChange={(keys) => {
                        const next = Array.from(keys)[0] as string | undefined;
                        if (next) handleSelectScenario(next);
                      }}
                    >
                      {scenarios.map((scenario) => {
                        const Icon = scenario.icon;
                        return (
                          <SegmentedControlItem key={scenario.id} id={scenario.id}>
                            <Icon className="size-3.5" aria-hidden />
                            <span>{scenario.pillLabel}</span>
                          </SegmentedControlItem>
                        );
                      })}
                    </SegmentedControl>
                  </div>
                </div>

                {/* Soft Borderless Response Surface */}
                <div className="rounded-2xl bg-background-secondary-default/80 p-4 space-y-3">
                  <div className="flex flex-wrap items-center justify-between gap-2 pb-2.5 border-b border-separator-border">
                    <div className="flex items-center gap-2">
                      <span className="size-6 rounded-md bg-accent-500 flex items-center justify-center text-text-white">
                        <RiSparkling2Line className="size-3.5" aria-hidden />
                      </span>
                      <span className="text-body-2-semibold text-text-primary">Orbit AI</span>
                      <Chip variant="caption" color="blue">
                        Assistant
                      </Chip>
                    </div>

                    <div className="flex items-center gap-1.5 text-caption-2-medium text-text-secondary">
                      <StatusDot color="green" />
                      <span>Private & Ready</span>
                    </div>
                  </div>

                  <div className="text-body-2-regular text-text-secondary flex items-start gap-2">
                    <span className="font-mono text-text-tertiary select-none">Q:</span>
                    <span>{customResponse ? customResponse.prompt : activeScenario.userPrompt}</span>
                  </div>

                  <div className="text-body-2-regular sm:text-body-regular text-text-primary leading-relaxed">
                    {isProcessing ? (
                      <div className="py-1">
                        <AgentThinking
                          variant="wave"
                          tone="accent"
                          label="Reviewing your schedule and goals"
                          showTimer
                        />
                      </div>
                    ) : customResponse ? (
                      <div className="td-popover-enter">{customResponse.text}</div>
                    ) : (
                      <div key={activeScenario.id} className="td-popover-enter">
                        {activeScenario.response}
                      </div>
                    )}
                  </div>

                  {!customResponse && !isProcessing && (
                    <div className="flex flex-wrap items-center gap-1.5 pt-1">
                      {activeScenario.telemetry.map((item, tIdx) => (
                        <Chip
                          key={`${activeScenario.id}-${tIdx}`}
                          variant="caption"
                          color={item.color}
                          className="td-badge-enter font-mono"
                        >
                          <span className="opacity-75 mr-1">{item.label}:</span>
                          <span className="font-semibold">{item.value}</span>
                        </Chip>
                      ))}
                    </div>
                  )}
                </div>

                {/* Interactive BoardUI Prompt Bar */}
                <form onSubmit={handleCustomSubmit} className="flex items-center gap-2">
                  <Input
                    aria-label="Ask Orbit anything across your 8 pillars"
                    value={inputValue}
                    onChange={setInputValue}
                    placeholder="Ask Orbit across your 8 pillars"
                    leadingIcon={RiSparkling2Line}
                    className="flex-1"
                  />
                  <Button
                    type="submit"
                    variant="primary"
                    size="medium"
                    trailingIcon={RiCornerDownLeftLine}
                    disabled={!inputValue.trim() || isProcessing}
                  >
                    Ask
                  </Button>
                </form>
              </div>

              {/* 2 Capability Summaries */}
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 pt-4 border-t border-separator-border">
                <div className="space-y-1">
                  <div className="flex items-center gap-2 text-text-primary text-body-2-semibold">
                    <RiNodeTree className="size-4 text-accent-600 shrink-0" aria-hidden />
                    <span>Sees the full picture</span>
                  </div>
                  <p className="text-caption-1-regular text-text-secondary leading-relaxed">
                    Connects your spending, tasks, and energy patterns so your daily plan stays realistic.
                  </p>
                </div>

                <div className="space-y-1">
                  <div className="flex items-center gap-2 text-text-primary text-body-2-semibold">
                    <RiFlashlightLine className="size-4 text-accent-600 shrink-0" aria-hidden />
                    <span>Smart auto-scheduling</span>
                  </div>
                  <p className="text-caption-1-regular text-text-secondary leading-relaxed">
                    Gently reorganizes your day whenever a meeting runs long or you need extra rest.
                  </p>
                </div>
              </div>
            </SpotlightCard>
          </DirectionalReveal>

          {/* ── RIGHT: COMPACT CONNECTED OVERVIEW (lg:col-span-5) ── */}
          <DirectionalReveal direction="right" scrollDirection={scrollDirection} delay={0.08} className="lg:col-span-5 flex flex-col justify-between gap-4">
            {/* Top Interactive 8-Tool Card */}
            <div className="rounded-3xl ls-surface-card p-5 sm:p-6 space-y-3.5">
              <div className="flex items-center justify-between">
                <span className="text-caption-1-semibold text-text-secondary">
                  Everything connected
                </span>
                <span className="size-8 rounded-xl bg-status-blue-background text-status-blue-text flex items-center justify-center">
                  <RiStackLine className="size-4" aria-hidden />
                </span>
              </div>

              <div className="flex items-baseline gap-2.5">
                <span className="text-display-3-semibold text-text-primary tabular-nums">
                  8
                </span>
                <span className="text-title-3-semibold text-text-secondary">
                  everyday tools in one app
                </span>
              </div>

              <TagGroup
                aria-label="Explore connected tools"
                selectionMode="single"
                disallowEmptySelection
                selectedKeys={selectedPillar}
                onSelectionChange={setSelectedPillar}
                size="small"
              >
                {pillarsList.map((pillar) => (
                  <Tag key={pillar} id={pillar}>
                    {pillar}
                  </Tag>
                ))}
              </TagGroup>

              <div className="rounded-xl bg-background-secondary-default/80 p-3 space-y-1">
                <div className="flex items-center justify-between text-caption-1-semibold text-text-primary">
                  <span>How {currentPillarName} helps</span>
                  <StatusDot color="green" />
                </div>
                <p className="text-caption-1-regular text-text-secondary leading-relaxed">
                  {PILLAR_JOIN_INFO[currentPillarName]}
                </p>
              </div>
            </div>

            {/* Middle BoardUI Footer StatCards */}
            <StatCards variant="footer" columns={2} stats={architectureStats} className="grid-cols-2" />

            {/* Bottom Approval Control Card */}
            <div className="rounded-3xl ls-surface-card p-5 space-y-3">
              <div className="flex items-start justify-between gap-3">
                <div className="space-y-1">
                  <div className="flex items-center gap-2 text-body-medium font-semibold text-text-primary">
                    <RiShieldCheckLine className="size-4 text-accent-600 shrink-0" aria-hidden />
                    <span>You’re always in control</span>
                  </div>
                  <p className="text-caption-1-regular text-text-secondary leading-relaxed">
                    Your data is never used to train public AI. Orbit always previews changes before making them.
                  </p>
                </div>
                <Chip variant="caption" color="purple" className="shrink-0 inline-flex items-center gap-1">
                  <RiCheckboxCircleLine className="size-3.5" aria-hidden />
                  <span>Private</span>
                </Chip>
              </div>

              <Divider variant="single" />

              <div className="flex items-center justify-between gap-3">
                <span className="text-caption-1-medium text-text-secondary">
                  Ask before updating my schedule
                </span>
                <Switch
                  size="sm"
                  aria-label="Ask before updating my schedule"
                  isSelected={requireConsentGate}
                  onChange={setRequireConsentGate}
                />
              </div>
            </div>
          </DirectionalReveal>
        </div>
      </div>
    </section>
  );
};
