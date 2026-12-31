import React, { useState } from 'react';
import {
  RiGitBranchLine,
  RiCloseCircleLine,
  RiCheckboxCircleFill,
  RiArrowUpLine,
} from '@remixicon/react';
import { Chip } from '@/components/base/badges/chip';
import { LinkButton } from '@/components/base/buttons/link-button';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import {
  Table,
  TableBody,
  TableCell,
  TableColumn,
  TableHeader,
  TableRow,
} from '@/components/base/table/table';
import { DirectionalReveal, type ScrollDirection } from './MotionReveal';

type FilterGroup = 'all' | 'execution' | 'capital';

interface ComparisonRow {
  id: string;
  group: 'execution' | 'capital';
  domain: string;
  chaos: string;
  sovereign: string;
}

export const TransformationTable: React.FC<{ scrollDirection?: ScrollDirection }> = ({
  scrollDirection = 'down',
}) => {
  const [filter, setFilter] = useState<FilterGroup>('all');

  const comparisons: ComparisonRow[] = [
    {
      id: 'execution',
      group: 'execution',
      domain: 'Daily planning',
      chaos: 'Tasks in one app, calendar in another, workouts somewhere else. Constant back-and-forth.',
      sovereign: 'Your schedule, tasks, and habits stay together in one clean view that adapts automatically.',
    },
    {
      id: 'brain',
      group: 'execution',
      domain: 'Notes & learning',
      chaos: 'Useful articles saved and forgotten. Notes scattered across three apps with no review system.',
      sovereign: 'Organized notes paired with smart flashcards that remind you right before you forget.',
    },
    {
      id: 'focus',
      group: 'execution',
      domain: 'Focus & screen time',
      chaos: 'Noisy social feeds break your concentration and turn quick breaks into lost hours.',
      sovereign: 'Built-in distraction blocker and focus timer that protect your best work hours.',
    },
    {
      id: 'finance',
      group: 'capital',
      domain: 'Money & budgets',
      chaos: 'Checking bank apps once a week and abandoning complicated spreadsheets after two weeks.',
      sovereign: 'Effortless income, spending, and savings tracking with clear monthly cashflow visibility.',
    },
    {
      id: 'vault',
      group: 'capital',
      domain: 'Private documents',
      chaos: 'Receipts buried in emails, important IDs scattered across folders, renewals easily missed.',
      sovereign: 'Private locked vault for passports, warranties, contracts, and important personal records.',
    },
    {
      id: 'copilot',
      group: 'capital',
      domain: 'AI assistant',
      chaos: 'Generic chat tools that forget your goals, schedule, and budget every single time.',
      sovereign: 'Orbit AI understands your full day and proposes practical updates you approve in one tap.',
    },
  ];

  const visibleRows =
    filter === 'all' ? comparisons : comparisons.filter((row) => row.group === filter);

  const scrollToCockpit = (e: React.MouseEvent) => {
    e.preventDefault();
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  return (
    <section className="ls-section-rule py-12 sm:py-24 relative">
      <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8">
        {/* Section Header */}
        <DirectionalReveal direction="auto" scrollDirection={scrollDirection} className="text-center max-w-3xl mx-auto mb-8 sm:mb-12 space-y-3 sm:space-y-4">
          <Chip variant="subtle" color="blue" className="inline-flex items-center gap-1.5 rounded-full px-3">
            <RiGitBranchLine className="size-3.5" aria-hidden />
            <span>Before & After</span>
          </Chip>
          <h2 className="text-title-1-semibold sm:text-display-2-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.12]">
            8 Separate Apps vs. LifeSolver.
          </h2>
          <p className="text-body-regular sm:text-headline-regular text-text-secondary leading-relaxed">
            See how replacing scattered tools with one calm workspace simplifies every part of your week.
          </p>
        </DirectionalReveal>

        {/* Single Unified Comparison Container (Mobile List + Desktop Table) */}
        <DirectionalReveal direction="auto" scrollDirection={scrollDirection} delay={0.05}>
          <div className="ls-surface-card rounded-2xl sm:rounded-3xl overflow-hidden">
            <div className="flex flex-wrap items-center justify-between gap-3 px-4 sm:px-5 py-3.5 border-b border-separator-border bg-background-primary-default">
              <div className="w-full sm:w-auto overflow-x-auto">
                <SegmentedControl
                  aria-label="Filter architecture dimensions"
                  selectedKeys={[filter]}
                  onSelectionChange={(keys) => {
                    const next = Array.from(keys)[0] as FilterGroup | undefined;
                    if (next) setFilter(next);
                  }}
                >
                  <SegmentedControlItem id="all">All</SegmentedControlItem>
                  <SegmentedControlItem id="execution">Daily Routine</SegmentedControlItem>
                  <SegmentedControlItem id="capital">Money & Privacy</SegmentedControlItem>
                </SegmentedControl>
              </div>

              <div className="hidden sm:block">
                <LinkButton
                  href="#top"
                  onClick={scrollToCockpit}
                  variant="primary"
                  size="small"
                  trailingIcon={RiArrowUpLine}
                >
                  Try the live preview
                </LinkButton>
              </div>
            </div>

            {/* Mobile-Native Compact Stack (Zero horizontal clipping) */}
            <div className="md:hidden divide-y divide-separator-border">
              {visibleRows.map((row) => (
                <div key={row.id} className="p-4 space-y-2.5">
                  <div className="text-body-semibold text-text-primary">{row.domain}</div>
                  <div className="space-y-1.5 text-caption-1-regular">
                    <div className="flex items-start gap-2 text-text-secondary">
                      <RiCloseCircleLine className="size-4 text-status-rose-text shrink-0 mt-0.5" aria-hidden />
                      <span className="leading-relaxed">{row.chaos}</span>
                    </div>
                    <div className="flex items-start gap-2 text-text-primary font-medium">
                      <RiCheckboxCircleFill className="size-4 text-accent-600 shrink-0 mt-0.5" aria-hidden />
                      <span className="leading-relaxed">{row.sovereign}</span>
                    </div>
                  </div>
                </div>
              ))}
            </div>

            {/* Desktop BoardUI Table */}
            <div className="hidden md:block">
              <Table aria-label="Architecture comparison matrix" size="md">
                <TableHeader>
                  <TableColumn id="dimension" isRowHeader>
                    Everyday area
                  </TableColumn>
                  <TableColumn id="conventional">
                    <span className="inline-flex items-center gap-1.5 text-text-secondary">
                      <RiCloseCircleLine className="size-4 text-status-rose-text" aria-hidden />
                      <span>8 separate apps</span>
                    </span>
                  </TableColumn>
                  <TableColumn id="lifesolver">
                    <span className="inline-flex items-center gap-1.5 text-accent-600">
                      <RiCheckboxCircleFill className="size-4 text-accent-600" aria-hidden />
                      <span>LifeSolver Workspace</span>
                    </span>
                  </TableColumn>
                </TableHeader>
                <TableBody items={visibleRows}>
                  {(row) => (
                    <TableRow id={row.id}>
                      <TableCell>
                        <span className="text-body-medium font-semibold text-text-primary whitespace-nowrap">
                          {row.domain}
                        </span>
                      </TableCell>
                      <TableCell>
                        <span className="text-body-2-regular text-text-secondary leading-relaxed block min-w-56">
                          {row.chaos}
                        </span>
                      </TableCell>
                      <TableCell>
                        <span className="text-body-2-medium text-text-primary leading-relaxed block min-w-56">
                          {row.sovereign}
                        </span>
                      </TableCell>
                    </TableRow>
                  )}
                </TableBody>
              </Table>
            </div>
          </div>
        </DirectionalReveal>
      </div>
    </section>
  );
};
