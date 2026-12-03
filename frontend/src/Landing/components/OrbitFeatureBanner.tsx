import React, { useState } from 'react';
import {
  Sparkles,
  BrainCircuit,
  Check,
  Cpu,
  Clock,
  Zap,
  ShieldCheck,
  Layers,
  Lock,
  Compass,
  Activity,
  CornerDownLeft,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { Chip } from '@/components/base/badges/chip';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';

interface PromptScenario {
  id: string;
  pillLabel: string;
  icon: React.ElementType;
  userPrompt: string;
  response: string;
  telemetry: { label: string; value: string; color: 'lime' | 'blue' | 'purple' | 'yellow' | 'rose' }[];
}

export const OrbitFeatureBanner: React.FC = () => {
  const [activeScenarioIndex, setActiveScenarioIndex] = useState<number>(0);
  const [inputValue, setInputValue] = useState<string>('');
  const [customResponse, setCustomResponse] = useState<{
    prompt: string;
    text: string;
  } | null>(null);
  const [isProcessing, setIsProcessing] = useState<boolean>(false);

  const scenarios: PromptScenario[] = [
    {
      id: 'runway',
      pillLabel: 'Runway & Equilibrium',
      icon: Compass,
      userPrompt: 'Analyze my runway if I increase deep work hours and reduce consulting next quarter.',
      response:
        'With your current $42.8k cash reserve and $3,200/mo baseline burn, shifting 15 hrs/wk from client consulting to core product development extends self-funding runway by 4.2 months while holding your Equilibrium Score at 91/100.',
      telemetry: [
        { label: 'Runway delta', value: '+4.2 months', color: 'lime' },
        { label: 'Equilibrium', value: '91 / 100', color: 'blue' },
        { label: 'Monthly burn', value: '-$820 / mo', color: 'purple' },
      ],
    },
    {
      id: 'burnout',
      pillLabel: 'Burnout Guardrail',
      icon: Activity,
      userPrompt: 'My sleep dropped to 5.4h for 3 consecutive nights. What should I reschedule?',
      response:
        'Cognitive recovery is down to 48%. Automatically deferred 2 non-critical design reviews to Thursday morning and protected a 90-minute restorative recovery block today at 2:00 PM.',
      telemetry: [
        { label: 'Recovery score', value: '48% deficit', color: 'yellow' },
        { label: 'Auto-deferred', value: '2 reviews', color: 'rose' },
        { label: 'Protected slot', value: '14:00 - 15:30', color: 'lime' },
      ],
    },
    {
      id: 'deepwork',
      pillLabel: 'Deep Work Reschedule',
      icon: Clock,
      userPrompt: 'Stakeholder demo ran 45 minutes over. Optimize my remaining evening blocks.',
      response:
        "Shifted 'Q3 Systems Refactor' to tomorrow's 09:30 AM peak energy window. Compacted evening reading to 20 minutes and preserved your 6:30 PM zone-2 workout without disruption.",
      telemetry: [
        { label: 'Rescheduled', value: 'Tomorrow 09:30', color: 'blue' },
        { label: 'Habit buffer', value: '20m compacted', color: 'purple' },
        { label: 'Workout', value: 'Preserved', color: 'lime' },
      ],
    },
  ];

  const activeScenario = scenarios[activeScenarioIndex];

  const handleCustomSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!inputValue.trim()) return;

    setIsProcessing(true);
    const userQuery = inputValue.trim();

    setTimeout(() => {
      setCustomResponse({
        prompt: userQuery,
        text: `Synthesized context across all 8 pillars for "${userQuery}": financial runway parameters, active milestones, and biometric recovery schedules are aligned with zero scheduling conflicts.`,
      });
      setIsProcessing(false);
      setInputValue('');
    }, 320);
  };

  const handleSelectScenario = (index: number) => {
    setActiveScenarioIndex(index);
    setCustomResponse(null);
  };

  const pillarsList = ['Tasks', 'Finance', 'Brain', 'Habits', 'Health', 'Vault', 'Time', 'Journal'];

  return (
    <section id="orbit-ai" className="py-20 sm:py-28 relative">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 relative z-10">
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-stretch">
          {/* ── LEFT: INTERACTIVE ORBIT COPILOT WORKBENCH (lg:col-span-7) ── */}
          <SpotlightCard
            spotlightColor="rgba(0, 113, 227, 0.08)"
            className="lg:col-span-7 rounded-[28px] ls-surface-card p-6 sm:p-8 lg:p-10 flex flex-col justify-between"
          >
            <div className="space-y-6">
              <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-background-secondary-default border border-separator-border text-caption-1-medium text-text-secondary">
                <Sparkles className="size-3.5 text-[#0071e3] dark:text-[#64d2ff]" strokeWidth={1.75} />
                <span>Orbit Intelligence Engine</span>
              </div>

              <div className="space-y-3">
                <h2 className="text-3xl sm:text-4xl lg:text-[42px] font-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.1]">
                  Meet Orbit AI. Intelligence across your entire life graph.
                </h2>
                <p className="text-base text-text-secondary leading-relaxed max-w-2xl">
                  Conventional chatbots forget your context the moment you close a tab. Orbit queries your tasks, ledger balances, study backlog, and sleep metrics together before proposing an action.
                </p>
              </div>

              {/* Interactive Copilot Simulation Container */}
              <AstryxSurface variant="inset" className="p-4 sm:p-5 space-y-4">
                {/* Scenario Pills */}
                <div className="flex flex-wrap items-center gap-2">
                  <span className="text-caption-1-medium text-text-tertiary mr-1 select-none">
                    Simulate:
                  </span>
                  {scenarios.map((scenario, idx) => {
                    const IconComponent = scenario.icon;
                    const isActive = activeScenarioIndex === idx && !customResponse;
                    return (
                      <button
                        key={scenario.id}
                        type="button"
                        onClick={() => handleSelectScenario(idx)}
                        className={cx(
                          'inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full text-caption-1-medium transition-colors duration-150 cursor-pointer border',
                          isActive
                            ? 'bg-[#0071e3] text-text-white border-[#0071e3]'
                            : 'bg-background-primary-default text-text-secondary hover:text-text-primary border-border-button-default',
                        )}
                      >
                        <IconComponent className="size-3.5" strokeWidth={1.75} />
                        <span>{scenario.pillLabel}</span>
                      </button>
                    );
                  })}
                </div>

                {/* Copilot Response Card */}
                <div className="rounded-xl border border-border-button-default bg-background-primary-default p-4 sm:p-5 space-y-3.5">
                  <div className="flex items-center justify-between border-b border-separator-border pb-3">
                    <div className="flex items-center gap-2">
                      <span className="size-5 rounded-md bg-[#0071e3] flex items-center justify-center">
                        <Sparkles className="size-3 text-text-white" strokeWidth={2} />
                      </span>
                      <span className="text-body-2-semibold text-text-primary">Orbit Copilot</span>
                      <Chip variant="caption" color="blue">
                        v3.2 Edge
                      </Chip>
                    </div>

                    <div className="flex items-center gap-1.5 text-[11px] font-mono text-text-secondary">
                      <Zap className="size-3.5 text-amber-500" strokeWidth={1.75} />
                      <span>18ms · Local Enclave</span>
                    </div>
                  </div>

                  <div className="text-caption-1-regular text-text-secondary flex items-start gap-2">
                    <span className="font-mono text-text-tertiary select-none">Q:</span>
                    <span>{customResponse ? customResponse.prompt : activeScenario.userPrompt}</span>
                  </div>

                  <div className="text-body-regular text-text-primary leading-relaxed">
                    {isProcessing ? (
                      <div className="flex items-center gap-2 py-1 text-text-secondary">
                        <span className="size-2 rounded-full bg-[#0071e3]" />
                        <span className="font-mono text-caption-1-medium">
                          Synthesizing relational telemetry across 8 pillars...
                        </span>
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
                    <div className="flex flex-wrap items-center gap-2 pt-2 border-t border-separator-border">
                      {activeScenario.telemetry.map((item, tIdx) => (
                        <Chip key={`${activeScenario.id}-${tIdx}`} variant="caption" color={item.color} className="td-badge-enter font-mono">
                          <span className="opacity-75 mr-1">{item.label}:</span>
                          <span className="font-semibold">{item.value}</span>
                        </Chip>
                      ))}
                    </div>
                  )}
                </div>

                {/* Interactive Prompt Bar */}
                <form onSubmit={handleCustomSubmit} className="relative flex items-center">
                  <div className="absolute left-3.5 text-text-tertiary pointer-events-none">
                    <Sparkles className="size-4 text-[#0071e3] dark:text-[#64d2ff]" strokeWidth={1.75} />
                  </div>
                  <input
                    type="text"
                    value={inputValue}
                    onChange={(e) => setInputValue(e.target.value)}
                    placeholder="Ask Orbit anything across your 8 pillars"
                    className="w-full pl-10 pr-24 py-2.5 rounded-xl bg-background-primary-default border border-border-button-default text-body-2-regular text-text-primary placeholder:text-text-placeholder focus:outline-none focus:ring-2 focus:ring-[#0071e3]/25 focus:border-[#0071e3] transition-colors"
                  />
                  <button
                    type="submit"
                    disabled={!inputValue.trim() || isProcessing}
                    className="absolute right-1.5 px-3 py-1.5 rounded-lg bg-[#0071e3] hover:bg-[#0077ed] disabled:opacity-35 text-text-white text-caption-1-semibold flex items-center gap-1 transition-colors cursor-pointer"
                  >
                    <span>Ask</span>
                    <CornerDownLeft className="size-3" />
                  </button>
                </form>
              </AstryxSurface>

              {/* 2 Capability Summaries */}
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 pt-2 border-t border-separator-border">
                <div className="space-y-1.5 pt-2">
                  <div className="flex items-center gap-2 text-text-primary font-semibold text-body-medium">
                    <BrainCircuit className="size-4 text-[#0071e3] dark:text-[#64d2ff] shrink-0" strokeWidth={1.75} />
                    <span>Contextual relational graph</span>
                  </div>
                  <p className="text-caption-1-regular text-text-secondary leading-relaxed">
                    Connects ledger transactions, task dependencies, and circadian patterns into one synchronized graph.
                  </p>
                </div>

                <div className="space-y-1.5 pt-2">
                  <div className="flex items-center gap-2 text-text-primary font-semibold text-body-medium">
                    <Zap className="size-4 text-indigo-500 shrink-0" strokeWidth={1.75} />
                    <span>Autonomous time-blocking</span>
                  </div>
                  <p className="text-caption-1-regular text-text-secondary leading-relaxed">
                    Self-adjusting scheduling engine that rebalances blocks when meetings overrun or sleep recovery dips.
                  </p>
                </div>
              </div>
            </div>
          </SpotlightCard>

          {/* ── RIGHT: ASYMMETRIC TELEMETRY BENTO STACK (lg:col-span-5) ── */}
          <div className="lg:col-span-5 flex flex-col gap-5">
            {/* Top Wide Architectural Summary Card */}
            <SpotlightCard
              spotlightColor="rgba(0, 113, 227, 0.08)"
              className="rounded-3xl ls-surface-card p-6 flex flex-col justify-between gap-4"
            >
              <div className="flex items-center justify-between">
                <span className="text-caption-1-medium font-mono text-text-secondary">
                  Unified architecture
                </span>
                <span className="size-8 rounded-xl bg-[#0071e3]/10 text-[#0071e3] dark:text-[#64d2ff] flex items-center justify-center">
                  <Layers className="size-4" strokeWidth={1.75} />
                </span>
              </div>

              <div className="flex items-baseline gap-2.5">
                <span className="text-4xl font-semibold font-mono text-text-primary tracking-tight tabular-nums">
                  8
                </span>
                <span className="text-title-3-semibold text-text-secondary">
                  interconnected pillars
                </span>
              </div>

              <div className="flex flex-wrap gap-1.5">
                {pillarsList.map((pillar) => (
                  <span
                    key={pillar}
                    className="px-2.5 py-1 rounded-md text-[11px] font-mono font-medium bg-background-secondary-default text-text-primary border border-separator-border"
                  >
                    {pillar}
                  </span>
                ))}
              </div>

              <p className="text-caption-1-regular text-text-secondary pt-3 border-t border-separator-border">
                Zero siloed databases. Every table joins deterministically in local memory and edge SQLite.
              </p>
            </SpotlightCard>

            {/* Middle Two Compact Metric Cards */}
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-5 flex-1">
              <SpotlightCard
                spotlightColor="rgba(0, 113, 227, 0.08)"
                className="rounded-3xl ls-surface-card p-6 flex flex-col justify-between gap-4"
              >
                <div className="flex items-center justify-between">
                  <span className="text-caption-1-medium font-mono text-text-secondary">Edge cloud</span>
                  <Cpu className="size-4 text-[#0071e3] dark:text-[#64d2ff]" strokeWidth={1.75} />
                </div>
                <div>
                  <div className="text-3xl font-semibold font-mono text-[#0071e3] dark:text-[#64d2ff] tracking-tight tabular-nums">
                    <FlipCounter value="< 20ms" />
                  </div>
                  <div className="text-body-2-semibold text-text-primary mt-1">
                    Cloudflare D1 Edge
                  </div>
                </div>
                <div className="inline-flex items-center gap-2 text-caption-1-medium font-mono text-emerald-700 dark:text-emerald-400">
                  <span className="size-2 rounded-full bg-emerald-500" />
                  <span>300+ global nodes</span>
                </div>
              </SpotlightCard>

              <SpotlightCard
                spotlightColor="rgba(16, 185, 129, 0.08)"
                className="rounded-3xl ls-surface-card p-6 flex flex-col justify-between gap-4"
              >
                <div className="flex items-center justify-between">
                  <span className="text-caption-1-medium font-mono text-text-secondary">Enclave</span>
                  <Lock className="size-4 text-emerald-600 dark:text-emerald-400" strokeWidth={1.75} />
                </div>
                <div>
                  <div className="text-3xl font-semibold font-mono text-emerald-600 dark:text-emerald-400 tracking-tight tabular-nums">
                    100%
                  </div>
                  <div className="text-body-2-semibold text-text-primary mt-1">
                    Local-first vault
                  </div>
                </div>
                <div className="text-caption-1-regular font-mono text-text-secondary">
                  Client AES-256-GCM
                </div>
              </SpotlightCard>
            </div>

            {/* Bottom Guardrail Strip */}
            <SpotlightCard
              spotlightColor="rgba(99, 102, 241, 0.08)"
              className="rounded-3xl ls-surface-card p-6 flex items-center justify-between gap-4"
            >
              <div className="space-y-1">
                <div className="flex items-center gap-2 text-body-medium font-semibold text-text-primary">
                  <ShieldCheck className="size-4 text-indigo-500" strokeWidth={1.75} />
                  <span>Zero telemetry & consent gates</span>
                </div>
                <p className="text-caption-1-regular text-text-secondary">
                  No public model training. All cross-module mutations preview before commit.
                </p>
              </div>
              <Chip variant="caption" color="purple" className="shrink-0 font-mono">
                <Check className="size-3 mr-1" />
                Verified
              </Chip>
            </SpotlightCard>
          </div>
        </div>
      </div>
    </section>
  );
};
