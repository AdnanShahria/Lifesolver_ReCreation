import React from 'react';
import {
  RiShieldCheckLine,
  RiStackLine,
  RiSparkling2Line,
  RiFlashlightLine,
  RiWifiOffLine,
  RiDownloadCloud2Line,
} from '@remixicon/react';
import { Chip } from '@/components/base/badges/chip';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { DirectionalReveal, type ScrollDirection } from './MotionReveal';

export const WhyChooseLifeSolver: React.FC<{ scrollDirection?: ScrollDirection }> = ({
  scrollDirection = 'down',
}) => {
  const cards = [
    {
      icon: RiShieldCheckLine,
      title: 'Private by default',
      desc: 'Your notes, finances, and personal records belong to you alone. No ads, no data brokers, and no hidden tracking.',
      status: 'Private',
      chipColor: 'lime' as const,
      tileClass: 'ls-icon-emerald',
    },
    {
      icon: RiStackLine,
      title: 'Everything in one calm home',
      desc: 'Stop juggling 8 different apps. Your tasks, money, notes, study cards, and habits work together effortlessly.',
      status: 'All-in-One',
      chipColor: 'blue' as const,
      tileClass: 'ls-icon-blue',
    },
    {
      icon: RiSparkling2Line,
      title: 'Helpful personal AI',
      desc: 'Orbit spots busy days before they overwhelm you — helping you adjust your schedule and stay on budget.',
      status: 'Smart Assistant',
      chipColor: 'purple' as const,
      tileClass: 'ls-icon-purple',
    },
    {
      icon: RiFlashlightLine,
      title: 'Fast on every device',
      desc: 'No waiting around for pages to load. LifeSolver opens immediately on your phone, tablet, and desktop.',
      status: 'Instant',
      chipColor: 'cyan' as const,
      tileClass: 'ls-icon-cyan',
    },
    {
      icon: RiWifiOffLine,
      title: 'Works even without Wi-Fi',
      desc: 'Plan your week on flights, trains, or commutes. Everything saves safely and syncs the moment you reconnect.',
      status: 'Offline Ready',
      chipColor: 'yellow' as const,
      tileClass: 'ls-icon-amber',
    },
    {
      icon: RiDownloadCloud2Line,
      title: 'Your data, always portable',
      desc: 'Never feel locked in. Download your notes, plans, or financial summaries to clean spreadsheets or PDFs anytime.',
      status: 'Easy Export',
      chipColor: 'neutral' as const,
      tileClass: 'ls-icon-neutral',
    },
  ];

  return (
    <section id="why" className="ls-section-rule py-12 sm:py-24 relative">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        {/* Section Header */}
        <DirectionalReveal direction="auto" scrollDirection={scrollDirection} className="text-center max-w-3xl mx-auto mb-8 sm:mb-14 space-y-3 sm:space-y-4">
          <Chip variant="subtle" color="neutral" className="inline-flex items-center gap-1.5 rounded-full px-3">
            <RiShieldCheckLine className="size-3.5 text-accent-600" aria-hidden />
            <span>Why People Switch</span>
          </Chip>
          <h2 className="text-title-1-semibold sm:text-display-2-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.12]">
            Designed for clarity, privacy, and everyday calm.
          </h2>
          <p className="text-body-regular sm:text-headline-regular text-text-secondary leading-relaxed">
            Built around real schedules and real goals — so you spend less time managing apps and more time living.
          </p>
        </DirectionalReveal>

        {/* 6 Editorial Trust Cards */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3.5 sm:gap-5">
          {cards.map((card, idx) => {
            const Icon = card.icon;
            const col = idx % 3;
            const dir = col === 0 ? 'left' : col === 2 ? 'right' : 'auto';
            return (
              <DirectionalReveal
                key={idx}
                direction={dir}
                scrollDirection={scrollDirection}
                delay={col * 0.05}
                className="flex"
              >
                <SpotlightCard
                  spotlightColor="rgba(59, 130, 246, 0.07)"
                  className="group ls-top-sweep w-full rounded-2xl sm:rounded-3xl ls-surface-card p-5 sm:p-6 flex flex-col justify-between gap-4"
                >
                  <div className="space-y-3">
                    <div className="flex items-center justify-between">
                      <span className={`ls-icon-tile ${card.tileClass} size-10 sm:size-11 bg-background-secondary-default flex items-center justify-center text-accent-600`}>
                        <Icon className="size-5" aria-hidden />
                      </span>
                      <Chip variant="caption" color={card.chipColor} className="font-mono">
                        {card.status}
                      </Chip>
                    </div>
                    <div className="space-y-1.5">
                      <h3 className="text-title-3-semibold text-text-primary">
                        {card.title}
                      </h3>
                      <p className="text-body-2-regular text-text-secondary leading-relaxed">
                        {card.desc}
                      </p>
                    </div>
                  </div>
                </SpotlightCard>
              </DirectionalReveal>
            );
          })}
        </div>
      </div>
    </section>
  );
};
