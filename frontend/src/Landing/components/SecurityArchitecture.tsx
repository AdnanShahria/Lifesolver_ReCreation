import React from 'react';
import {
  RiShieldCheckLine,
  RiLock2Line,
  RiDatabase2Line,
  RiGlobalLine,
  RiWifiOffLine,
  RiKey2Line,
  RiCloudLine,
  RiSparkling2Line,
} from '@remixicon/react';
import { Accordion, AccordionItem } from '@/components/base/accordion/accordion';
import { Chip } from '@/components/base/badges/chip';
import { StatusDot } from '@/components/base/badges/status-dot';
import { Divider } from '@/components/base/divider/divider';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { DirectionalReveal, type ScrollDirection } from './MotionReveal';

export const SecurityArchitecture: React.FC<{ scrollDirection?: ScrollDirection }> = ({
  scrollDirection = 'down',
}) => {
  const specs = [
    {
      icon: RiLock2Line,
      title: 'Only you can read your private files',
      tech: 'Bank-Grade Privacy Protection',
      desc: 'Your private vault, personal journal, and financial records are locked before leaving your device — not even our team can view them.',
    },
    {
      icon: RiGlobalLine,
      title: 'Fast wherever you travel',
      tech: 'Global Instant Access',
      desc: 'Whether you’re working from home, at the office, or abroad, LifeSolver stays responsive and smooth across every screen.',
    },
    {
      icon: RiDatabase2Line,
      title: 'Everything stays neatly in sync',
      tech: 'Reliable Everyday Updates',
      desc: 'Check off a task on your phone or update your budget on your laptop — every connected view updates cleanly without duplicates.',
    },
    {
      icon: RiWifiOffLine,
      title: 'Reliable on flights and commutes',
      tech: 'Full Offline Access',
      desc: 'No Wi-Fi? No problem. Keep writing notes, logging expenses, and ticking off tasks offline — everything syncs automatically later.',
    },
  ];

  return (
    <section id="architecture" className="ls-section-rule py-12 sm:py-24 relative">
      <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8">
        {/* Section Header */}
        <DirectionalReveal direction="auto" scrollDirection={scrollDirection} className="text-center max-w-3xl mx-auto mb-8 sm:mb-14 space-y-3 sm:space-y-4">
          <Chip variant="subtle" color="lime" className="inline-flex items-center gap-1.5 rounded-full px-3">
            <RiShieldCheckLine className="size-3.5" aria-hidden />
            <span>Privacy & Peace of Mind</span>
          </Chip>
          <h2 className="text-title-1-semibold sm:text-display-2-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.12]">
            Built to protect your privacy from day one.
          </h2>
          <p className="text-body-regular sm:text-headline-regular text-text-secondary leading-relaxed">
            Your plans, finances, and personal reflections stay safe, private, and available whenever you need them.
          </p>
        </DirectionalReveal>

        {/* 2x2 Promise Cards */}
        <div className="grid grid-cols-1 md:grid-cols-2 gap-3.5 sm:gap-5">
          {specs.map((item, idx) => {
            const Icon = item.icon;
            return (
              <DirectionalReveal
                key={idx}
                direction={idx % 2 === 0 ? 'left' : 'right'}
                scrollDirection={scrollDirection}
                delay={(idx % 2) * 0.06}
                className="flex"
              >
                <SpotlightCard
                  spotlightColor="rgba(132, 204, 22, 0.08)"
                  className="w-full rounded-2xl sm:rounded-3xl ls-surface-card p-5 sm:p-7 space-y-4"
                >
                  <div className="flex items-center justify-between">
                    <span className="size-10 rounded-xl bg-status-lime-background text-status-lime-text flex items-center justify-center">
                      <Icon className="size-5" aria-hidden />
                    </span>
                    <Chip variant="caption" color="neutral">
                      0{idx + 1}
                    </Chip>
                  </div>

                  <div className="space-y-1.5">
                    <h3 className="text-title-3-semibold sm:text-title-2-semibold text-text-primary">
                      {item.title}
                    </h3>
                    <div className="text-caption-1-semibold text-status-lime-text">
                      {item.tech}
                    </div>
                    <p className="text-body-2-regular text-text-secondary leading-relaxed pt-1">
                      {item.desc}
                    </p>
                  </div>
                </SpotlightCard>
              </DirectionalReveal>
            );
          })}
        </div>

        {/* Everyday Questions Accordion */}
        <div className="mt-6">
          <Accordion variant="contained" indicator="plus" defaultExpandedKeys={['keys']}>
            <AccordionItem
              id="keys"
              icon={RiKey2Line}
              title="Is my personal & financial data kept private?"
              description="Locked for your eyes only — zero ads and zero data selling"
            >
              <p className="leading-relaxed">
                Yes. Your private documents, journal entries, and financial records are encrypted with bank-grade security so only you can view them. We never sell your personal information or display third-party ads.
              </p>
            </AccordionItem>
            <AccordionItem
              id="sync"
              icon={RiCloudLine}
              title="Can I use LifeSolver offline on flights or commutes?"
              description="Everything works smoothly without Wi-Fi and syncs later"
            >
              <p className="leading-relaxed">
                Absolutely. You can check off tasks, capture notes, and log expenses anywhere without an internet connection. The moment you reconnect, all your devices update automatically.
              </p>
            </AccordionItem>
            <AccordionItem
              id="ai-gates"
              icon={RiSparkling2Line}
              title="Does Orbit AI change my schedule without asking?"
              description="You always review and approve every suggestion first"
            >
              <p className="leading-relaxed">
                Never. Orbit looks at your active plans to suggest helpful schedule shifts or budget tips in a clean preview card — nothing changes until you tap confirm.
              </p>
            </AccordionItem>
          </Accordion>
        </div>

        {/* Clean Privacy Promise Bar */}
        <Divider variant="fill" className="mt-5 rounded-2xl">
          <div className="flex flex-col sm:flex-row items-center justify-between gap-3 w-full">
            <div className="flex items-center gap-2.5 text-caption-1-medium text-text-secondary">
              <StatusDot color="green" />
              <span>
                <strong className="text-text-primary font-semibold">Our Privacy Promise:</strong>{' '}
                We never track your personal activity, sell user profiles, or show ads.
              </span>
            </div>
            <span className="text-caption-2-medium text-text-tertiary shrink-0">
              Private · Ad-Free · Always Yours
            </span>
          </div>
        </Divider>
      </div>
    </section>
  );
};
