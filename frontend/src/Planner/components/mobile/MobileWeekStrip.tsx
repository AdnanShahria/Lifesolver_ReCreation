import React, { useRef, useMemo } from 'react';
import { motion, useReducedMotion } from 'motion/react';
import { ChevronLeft, ChevronRight } from 'lucide-react';
import { cx } from '@/utils/cx';
import { getWeekDays, shiftIsoDate } from './quickAddOptions';
import { getIsoDate } from '../../hooks/usePlanner';

interface MobileWeekStripProps {
  anchorDate: string;
  selectedDate: string;
  taskCountByDate: Map<string, number>;
  onSelectDate: (iso: string) => void;
  onChangeWeek: (newAnchorIso: string) => void;
  onJumpToday?: () => void;
}

export const MobileWeekStrip: React.FC<MobileWeekStripProps> = ({
  anchorDate,
  selectedDate,
  taskCountByDate,
  onSelectDate,
  onChangeWeek,
  onJumpToday
}) => {
  const prefersReducedMotion = useReducedMotion();
  const touchStartX = useRef<number | null>(null);
  const touchStartY = useRef<number | null>(null);

  const todayIso = getIsoDate(0);
  const weekDays = useMemo(() => getWeekDays(anchorDate), [anchorDate]);

  const isCurrentWeek = weekDays.some((cell) => cell.iso === todayIso);
  const showTodayJump = (!isCurrentWeek || selectedDate !== todayIso) && Boolean(onJumpToday);

  const handleTouchStart = (e: React.TouchEvent<HTMLDivElement>) => {
    const touch = e.touches[0];
    if (!touch) return;
    touchStartX.current = touch.clientX;
    touchStartY.current = touch.clientY;
  };

  const handleTouchEnd = (e: React.TouchEvent<HTMLDivElement>) => {
    if (touchStartX.current === null || touchStartY.current === null) return;
    const touch = e.changedTouches[0];
    if (!touch) return;

    const dx = touch.clientX - touchStartX.current;
    const dy = touch.clientY - touchStartY.current;
    touchStartX.current = null;
    touchStartY.current = null;

    // Require predominantly horizontal swipe > 48px
    if (Math.abs(dx) > 48 && Math.abs(dx) > Math.abs(dy) * 1.4) {
      onChangeWeek(shiftIsoDate(anchorDate, dx < 0 ? 7 : -7));
    }
  };

  return (
    <section
      aria-label="Weekly calendar strip"
      onTouchStart={handleTouchStart}
      onTouchEnd={handleTouchEnd}
      className="px-2 pt-1 pb-2 select-none shrink-0"
    >
      <div className="grid grid-cols-7 items-center px-1">
        {weekDays.map((cell) => {
          const isSelected = cell.iso === selectedDate;
          const taskCount = taskCountByDate.get(cell.iso) || 0;

          return (
            <button
              key={cell.iso}
              type="button"
              aria-label={`${cell.dayShort}, ${cell.monthName} ${cell.dayNum}${cell.isToday ? ', Today' : ''}`}
              aria-pressed={isSelected}
              onClick={() => onSelectDate(cell.iso)}
              className="td-pressable relative flex min-h-12 w-full flex-col items-center justify-center gap-1 py-1 rounded-xl focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-[#4D6BFE]"
            >
              <span
                className={cx(
                  'text-[11px] font-medium leading-none',
                  isSelected
                    ? 'text-[#4D6BFE]'
                    : cell.isToday
                    ? 'text-[#4D6BFE]'
                    : 'text-text-tertiary'
                )}
              >
                {cell.dayShort}
              </span>

              <span className="relative flex size-8 items-center justify-center">
                {isSelected && (
                  <motion.span
                    layoutId="mobile-week-selected-pill"
                    transition={
                      prefersReducedMotion
                        ? { duration: 0 }
                        : { type: 'spring', stiffness: 480, damping: 34 }
                    }
                    className="absolute inset-0 rounded-full bg-[#4D6BFE]"
                  />
                )}
                <span
                  className={cx(
                    'relative z-10 text-sm font-semibold tabular-nums leading-none',
                    isSelected
                      ? 'text-white'
                      : cell.isToday
                      ? 'text-[#4D6BFE]'
                      : 'text-text-primary'
                  )}
                >
                  {cell.dayNum}
                </span>
              </span>

              <span className="h-1 flex items-center justify-center">
                {taskCount > 0 && (
                  <span
                    aria-hidden
                    className="size-1 rounded-full bg-[#4D6BFE]"
                  />
                )}
              </span>
            </button>
          );
        })}
      </div>

      {showTodayJump && (
        <div className="mt-1 flex items-center justify-center gap-2">
          <button
            type="button"
            aria-label="Previous week"
            onClick={() => onChangeWeek(shiftIsoDate(anchorDate, -7))}
            className="td-pressable flex size-9 items-center justify-center rounded-full text-text-tertiary hover:text-text-primary"
          >
            <ChevronLeft className="size-4" />
          </button>
          <button
            type="button"
            onClick={onJumpToday}
            className="td-badge-enter inline-flex min-h-8 items-center gap-1 rounded-full bg-[#4D6BFE]/12 px-3 py-1 text-xs font-semibold text-[#4D6BFE] active:bg-[#4D6BFE]/20"
          >
            Jump to Today
          </button>
          <button
            type="button"
            aria-label="Next week"
            onClick={() => onChangeWeek(shiftIsoDate(anchorDate, 7))}
            className="td-pressable flex size-9 items-center justify-center rounded-full text-text-tertiary hover:text-text-primary"
          >
            <ChevronRight className="size-4" />
          </button>
        </div>
      )}
    </section>
  );
};
