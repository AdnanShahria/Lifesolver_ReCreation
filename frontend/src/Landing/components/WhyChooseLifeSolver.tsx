import React from 'react';
import {
  ShieldCheck,
  Layers,
  Sparkles,
  Zap,
  WifiOff,
  Download,
} from 'lucide-react';
import { Chip } from '@/components/base/badges/chip';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';

export const WhyChooseLifeSolver: React.FC = () => {
  const cards = [
    {
      icon: ShieldCheck,
      title: 'Privacy as an invariant',
      desc: 'Your data stays yours. Local-first architecture and client-side AES-256 encryption guarantee zero third-party telemetry and zero ad tracking.',
      status: 'Zero-Knowledge',
      chipColor: 'lime' as const,
    },
    {
      icon: Layers,
      title: 'Harmonious unification',
      desc: 'Eliminate context switching. LifeSolver unifies tasks, finances, notes, study cards, and habits into one synchronized relational graph.',
      status: 'Relational Sync',
      chipColor: 'blue' as const,
    },
    {
      icon: Sparkles,
      title: 'Autonomous Orbit AI',
      desc: 'Orbit surfaces bottlenecks across domains—from rebalancing focus schedules to stress-testing your financial runway before you commit.',
      status: 'Multi-Domain',
      chipColor: 'purple' as const,
    },
    {
      icon: Zap,
      title: 'Instant edge architecture',
      desc: 'Zero loading spinners. Built on Cloudflare distributed D1 SQLite across 300+ edge nodes for sub-20ms responsiveness worldwide.',
      status: 'Sub-20ms Latency',
      chipColor: 'cyan' as const,
    },
    {
      icon: WifiOff,
      title: 'Deterministic offline sync',
      desc: 'Offline-first IndexedDB and SQLite storage ensure full capability without Wi-Fi. Mutations queue locally and reconcile cleanly on reconnect.',
      status: 'Local-First',
      chipColor: 'yellow' as const,
    },
    {
      icon: Download,
      title: 'True data sovereignty',
      desc: 'Zero vendor lock-in. Export your entire relational graph to structured JSON, CSV, or formatted PDF dossiers with a single click.',
      status: 'Open Export',
      chipColor: 'neutral' as const,
    },
  ];

  return (
    <section id="why" className="py-20 sm:py-28 relative">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        {/* Section Header */}
        <div className="text-center max-w-3xl mx-auto mb-14 space-y-4">
          <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-background-secondary-default border border-separator-border text-caption-1-medium text-text-secondary">
            <ShieldCheck className="size-3.5 text-[#0071e3] dark:text-[#64d2ff]" strokeWidth={1.75} />
            <span>Architectural Integrity</span>
          </div>
          <h2 className="text-3xl sm:text-5xl font-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.1]">
            Engineered for uncompromising trust.
          </h2>
          <p className="text-base sm:text-lg text-text-secondary leading-relaxed">
            Every layer was architected from first principles to deliver speed, cryptographic privacy, and systemic calm.
          </p>
        </div>

        {/* 6 Editorial Trust Cards */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-5">
          {cards.map((card, idx) => {
            const Icon = card.icon;
            return (
              <SpotlightCard
                key={idx}
                spotlightColor="rgba(0, 113, 227, 0.07)"
                className="rounded-3xl ls-surface-card p-6 sm:p-7 flex flex-col justify-between gap-6"
              >
                <div className="space-y-4">
                  <div className="flex items-center justify-between">
                    <span className="size-10 rounded-xl bg-background-secondary-default border border-separator-border flex items-center justify-center text-[#0071e3] dark:text-[#64d2ff]">
                      <Icon className="size-5" strokeWidth={1.65} />
                    </span>
                    <Chip variant="caption" color={card.chipColor} className="font-mono">
                      {card.status}
                    </Chip>
                  </div>
                  <div className="space-y-2">
                    <h3 className="text-title-3-semibold text-text-primary">
                      {card.title}
                    </h3>
                    <p className="text-body-2-regular text-text-secondary leading-relaxed">
                      {card.desc}
                    </p>
                  </div>
                </div>
              </SpotlightCard>
            );
          })}
        </div>
      </div>
    </section>
  );
};
