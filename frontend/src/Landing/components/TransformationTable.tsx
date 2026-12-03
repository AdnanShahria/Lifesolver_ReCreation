import React from 'react';
import { Check, X, Split } from 'lucide-react';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';

export const TransformationTable: React.FC = () => {
  const comparisons = [
    {
      domain: 'Daily execution',
      chaos: 'Tasks isolated in Todoist or Notion. Calendar unaware of workout times. Constant context-switching.',
      sovereign: 'Planner, Health, and Calendar synchronized in one unified grid with automatic ripple adaptation.',
    },
    {
      domain: 'Second brain & recall',
      chaos: 'Articles bookmarked and forgotten. Notes scattered across three apps with zero active recall.',
      sovereign: 'Integrated Markdown Second Brain with algorithmic SM-2 spaced repetition for lasting retention.',
    },
    {
      domain: 'Financial clarity',
      chaos: 'Checking banking apps once a week. Budgeting spreadsheets abandoned after twelve days.',
      sovereign: 'Dual-ledger cash tracking (Standard vs. Discretionary) with live runway countdown and burn rates.',
    },
    {
      domain: 'Focus & attention shield',
      chaos: 'Algorithmic feeds hijack willpower. Screen time drifts into hours of fragmented administrative noise.',
      sovereign: 'Chrome MV3 screen-time sync, Feed Eradicator, and strict Pomodoro deep-work enforcement.',
    },
    {
      domain: 'Personal assets & vault',
      chaos: 'Warranties lost in email threads, passwords in plain notes, equipment maintenance neglected.',
      sovereign: 'Zero-knowledge AES-256 vault with warranty countdowns, hardware logs, and title records.',
    },
    {
      domain: 'AI copilot experience',
      chaos: 'Isolated chat window with zero memory of your goals, ledger balances, calendar, or sleep.',
      sovereign: 'Orbit AI Copilot with unified context across all 8 verticals, preview cards, and consent gates.',
    },
  ];

  return (
    <section className="py-20 sm:py-28 relative">
      <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8">
        {/* Section Header */}
        <div className="text-center max-w-3xl mx-auto mb-14 space-y-4">
          <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-background-secondary-default border border-separator-border text-caption-1-medium text-text-secondary">
            <Split className="size-3.5 text-[#0071e3] dark:text-[#64d2ff]" strokeWidth={1.75} />
            <span>The Transformation</span>
          </div>
          <h2 className="text-3xl sm:text-5xl font-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.1]">
            Compare the architectures.
          </h2>
          <p className="text-base sm:text-lg text-text-secondary leading-relaxed">
            See how LifeSolver replaces fragmented cognitive drag with relational clarity.
          </p>
        </div>

        {/* Comparison Matrix */}
        <AstryxSurface variant="elevated" className="ls-surface-card rounded-[28px] overflow-hidden">
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse">
              <thead>
                <tr className="border-b border-separator-border bg-background-secondary-default/80 text-caption-1-semibold font-mono text-text-secondary">
                  <th className="py-4 px-6 w-1/4">Life dimension</th>
                  <th className="py-4 px-6 w-3/8">
                    <div className="flex items-center gap-2">
                      <span className="size-4 rounded-full bg-background-tertiary-default flex items-center justify-center text-text-secondary">
                        <X className="size-3" strokeWidth={2.5} />
                      </span>
                      <span>Conventional stack</span>
                    </div>
                  </th>
                  <th className="py-4 px-6 w-3/8 bg-[#0071e3]/7 text-[#0071e3] dark:text-[#64d2ff]">
                    <div className="flex items-center gap-2">
                      <span className="size-4 rounded-full bg-[#0071e3] flex items-center justify-center text-text-white">
                        <Check className="size-3" strokeWidth={3} />
                      </span>
                      <span>LifeSolver Omniscient OS</span>
                    </div>
                  </th>
                </tr>
              </thead>
              <tbody className="divide-y divide-separator-border text-body-2-regular">
                {comparisons.map((row, idx) => (
                  <tr key={idx} className="hover:bg-background-secondary-default/40 transition-colors">
                    <td className="py-5 px-6 font-semibold text-text-primary">
                      {row.domain}
                    </td>
                    <td className="py-5 px-6 text-text-secondary leading-relaxed">
                      {row.chaos}
                    </td>
                    <td className="py-5 px-6 text-text-primary bg-[#0071e3]/4 font-medium leading-relaxed">
                      {row.sovereign}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </AstryxSurface>
      </div>
    </section>
  );
};
