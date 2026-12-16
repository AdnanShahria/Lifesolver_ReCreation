import React, { useEffect, useMemo, useRef } from 'react';
import { motion } from 'motion/react';
import { RiArrowLeftSLine, RiArrowRightSLine } from '@remixicon/react';
import { cx } from '@/utils/cx';

export interface RollableDayItem {
  iso: string;
  dayNum: number;
  weekday: string;
}

export interface RollableCalendarStripProps {
  /** Active YYYY-MM month key displayed by the roller */
  monthKey: string;
  /** Currently selected YYYY-MM-DD date (null when showing all / range) */
  selectedDate: string | null;
  /** Set of YYYY-MM-DD dates that contain entries (renders subtle dot) */
  markedDates?: Set<string>;
  /** Today's YYYY-MM-DD date */
  todayIso: string;
  /** Formatted expense amount (e.g. "-৳2,244") */
  expenseLabel: string;
  /** Formatted income amount (e.g. "৳100") */
  incomeLabel: string;
  onPrevMonth: () => void;
  onNextMonth: () => void;
  onSelectDate: (iso: string) => void;
  /** Called when user resets back to unfiltered all-dates view */
  onClearDate?: () => void;
  className?: string;
}

function formatMonthYear(monthKey: string): string {
  const [y, m] = monthKey.split('-').map(Number);
  const dt = new Date(y || new Date().getFullYear(), (m || 1) - 1, 1);
  return dt.toLocaleDateString('en-US', { month: 'short', year: 'numeric' });
}

function buildMonthDays(monthKey: string): RollableDayItem[] {
  const [y, m] = monthKey.split('-').map(Number);
  const year = y || new Date().getFullYear();
  const month = m || new Date().getMonth() + 1;
  const totalDays = new Date(year, month, 0).getDate();
  const days: RollableDayItem[] = [];

  for (let d = 1; d <= totalDays; d += 1) {
    const dt = new Date(year, month - 1, d);
    const iso = `${year}-${String(month).padStart(2, '0')}-${String(d).padStart(2, '0')}`;
    const weekday = dt.toLocaleDateString('en-US', { weekday: 'short' });
    days.push({ iso, dayNum: d, weekday });
  }
  return days;
}

/**
 * RollableCalendarStrip
 * Composed from BoardUI semantic tokens + scroll-snap mechanics, Bencho spring
 * layoutId physics, and Transitions.dev edge-fade masking.
 */
export const RollableCalendarStrip: React.FC<RollableCalendarStripProps> = ({
  monthKey,
  selectedDate,
  markedDates,
  todayIso,
  expenseLabel,
  incomeLabel,
  onPrevMonth,
  onNextMonth,
  onSelectDate,
  onClearDate,
  className,
}) => {
  const trackRef = useRef<HTMLDivElement>(null);
  const pillRefs = useRef<Record<string, HTMLButtonElement | null>>({});
  const ignoreScrollUntilRef = useRef<number>(0);
  const snapTimerRef = useRef<number | null>(null);

  const days = useMemo(() => buildMonthDays(monthKey), [monthKey]);
  const monthLabel = useMemo(() => formatMonthYear(monthKey), [monthKey]);

  // Smoothly center the selected day (or today) when month or selection changes
  useEffect(() => {
    const targetIso =
      selectedDate && selectedDate.startsWith(monthKey)
        ? selectedDate
        : monthKey === todayIso.slice(0, 7)
          ? todayIso
          : `${monthKey}-01`;

    const pill = pillRefs.current[targetIso];
    if (!pill) return;
    ignoreScrollUntilRef.current = Date.now() + 450;
    pill.scrollIntoView({ behavior: 'smooth', inline: 'center', block: 'nearest' });
  }, [monthKey, selectedDate, todayIso]);

  useEffect(() => {
    return () => {
      if (snapTimerRef.current) window.clearTimeout(snapTimerRef.current);
    };
  }, []);

  const handleScroll = () => {
    if (Date.now() < ignoreScrollUntilRef.current) return;
    if (snapTimerRef.current) window.clearTimeout(snapTimerRef.current);

    snapTimerRef.current = window.setTimeout(() => {
      const container = trackRef.current;
      if (!container || !selectedDate) return;

      const rect = container.getBoundingClientRect();
      const centerX = rect.left + rect.width / 2;

      let closestIso: string | null = null;
      let closestDist = Infinity;

      for (const day of days) {
        const el = pillRefs.current[day.iso];
        if (!el) continue;
        const r = el.getBoundingClientRect();
        const dist = Math.abs(r.left + r.width / 2 - centerX);
        if (dist < closestDist) {
          closestDist = dist;
          closestIso = day.iso;
        }
      }

      if (closestIso && closestIso !== selectedDate) {
        onSelectDate(closestIso);
      }
    }, 140);
  };

  const handleWheel = (e: React.WheelEvent<HTMLDivElement>) => {
    const container = trackRef.current;
    if (!container) return;
    if (Math.abs(e.deltaY) > Math.abs(e.deltaX)) {
      container.scrollLeft += e.deltaY;
    }
  };

  return (
    <div
      className={cx(
        'rounded-2xl border border-black/10 dark:border-white/12 bg-background-primary-default px-2.5 py-2 shadow-card space-y-1.5',
        className
      )}
    >
      {/* Top Bar: Left = < Month Year > | Right = -Expense | Income */}
      <div className="flex items-center justify-between gap-2 px-0.5">
        <div className="flex items-center gap-0.5">
          <button
            type="button"
            onClick={onPrevMonth}
            aria-label="Previous month"
            className="td-pressable flex size-6.5 items-center justify-center rounded-lg text-text-secondary hover:bg-background-secondary-default hover:text-text-primary cursor-pointer"
          >
            <RiArrowLeftSLine className="size-4" aria-hidden />
          </button>

          <button
            type="button"
            onClick={() => {
              if (selectedDate && onClearDate) onClearDate();
            }}
            title={selectedDate ? 'Tap to show all entries' : monthLabel}
            className={cx(
              'font-mono text-caption-1-semibold tabular-nums px-1.5 py-0.5 rounded-md transition-colors',
              selectedDate && onClearDate
                ? 'text-text-primary hover:bg-background-secondary-default cursor-pointer'
                : 'text-text-primary cursor-default'
            )}
          >
            {monthLabel}
          </button>

          <button
            type="button"
            onClick={onNextMonth}
            aria-label="Next month"
            className="td-pressable flex size-6.5 items-center justify-center rounded-lg text-text-secondary hover:bg-background-secondary-default hover:text-text-primary cursor-pointer"
          >
            <RiArrowRightSLine className="size-4" aria-hidden />
          </button>
        </div>

        {/* Right: Red Negative Expense | Hairline Divider | Green Positive Income */}
        <div className="flex items-center gap-2 font-mono text-caption-1-semibold tabular-nums shrink-0 pr-0.5">
          <span className="text-rose-600 dark:text-rose-400">
            {expenseLabel}
          </span>
          <span aria-hidden className="h-3.5 w-px bg-separator-border" />
          <span className="text-emerald-600 dark:text-emerald-400">
            {incomeLabel}
          </span>
        </div>
      </div>

      {/* Horizontal Scroll-Snap Rollable Date Wheel with Soft Edge Fade */}
      <div
        ref={trackRef}
        onScroll={handleScroll}
        onWheel={handleWheel}
        className="flex items-center gap-1 overflow-x-auto overscroll-x-contain snap-x snap-mandatory [scrollbar-width:none] [&::-webkit-scrollbar]:hidden px-2 py-0.5"
        style={{
          WebkitMaskImage:
            'linear-gradient(to right, transparent 0%, black 6%, black 94%, transparent 100%)',
          maskImage:
            'linear-gradient(to right, transparent 0%, black 6%, black 94%, transparent 100%)',
        }}
      >
        {days.map((day) => {
          const isSelected = selectedDate === day.iso;
          const isToday = day.iso === todayIso;
          const hasTx = markedDates?.has(day.iso) ?? false;

          return (
            <motion.button
              key={day.iso}
              ref={(el) => {
                pillRefs.current[day.iso] = el;
              }}
              type="button"
              whileTap={{ scale: 0.93 }}
              onClick={() => {
                if (isSelected && onClearDate) {
                  onClearDate();
                } else {
                  onSelectDate(day.iso);
                }
              }}
              className={cx(
                'relative snap-center shrink-0 flex flex-col items-center justify-center w-10.5 h-12 rounded-xl border transition-colors cursor-pointer select-none',
                isSelected
                  ? 'border-transparent text-white'
                  : isToday
                    ? 'bg-emerald-500/10 border-emerald-500/35 text-emerald-700 dark:text-emerald-300'
                    : 'bg-background-secondary-default/65 border-transparent text-text-secondary hover:bg-background-secondary-hover hover:text-text-primary'
              )}
            >
              {isSelected && (
                <motion.span
                  layoutId="rollable-calendar-active-pill"
                  transition={{ type: 'spring', stiffness: 420, damping: 32 }}
                  className="absolute inset-0 rounded-xl bg-emerald-600 shadow-xs"
                  aria-hidden
                />
              )}

              <span
                className={cx(
                  'relative z-10 text-[9.5px] font-medium uppercase leading-none',
                  isSelected ? 'text-white/80' : 'text-text-tertiary'
                )}
              >
                {day.weekday}
              </span>
              <span className="relative z-10 mt-1 font-mono text-xs font-bold tabular-nums leading-none">
                {day.dayNum}
              </span>
              <span
                aria-hidden
                className={cx(
                  'relative z-10 mt-1 size-1 rounded-full',
                  hasTx
                    ? isSelected
                      ? 'bg-white'
                      : 'bg-emerald-500'
                    : 'bg-transparent'
                )}
              />
            </motion.button>
          );
        })}
      </div>
    </div>
  );
};
