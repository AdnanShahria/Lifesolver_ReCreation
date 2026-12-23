import React, { useEffect, useLayoutEffect, useState } from 'react';
import { AnimatePresence, motion } from 'motion/react';
import { ArrowLeft, ArrowRight, Compass, Sparkles, X } from 'lucide-react';
import { useLanguage } from '../LanguageContext';
import { useTour } from './TourContext';

interface RectBox {
  top: number;
  left: number;
  width: number;
  height: number;
}

const CARD_WIDTH = 340;
const CARD_PADDING = 16;

function isElementVisible(el: Element | null): el is HTMLElement {
  if (!el || !(el instanceof HTMLElement)) return false;
  const style = window.getComputedStyle(el);
  if (style.display === 'none' || style.visibility === 'hidden' || Number(style.opacity) === 0) {
    return false;
  }
  const rect = el.getBoundingClientRect();
  return rect.width > 4 && rect.height > 4;
}

export const TourOverlay: React.FC = () => {
  const { language } = useLanguage();
  const {
    isTourOpen,
    currentStep,
    stepIndex,
    totalSteps,
    nextStep,
    prevStep,
    skipTour,
    finishTour,
  } = useTour();

  const [targetRect, setTargetRect] = useState<RectBox | null>(null);
  const [viewport, setViewport] = useState<{ w: number; h: number }>({
    w: typeof window !== 'undefined' ? window.innerWidth : 1280,
    h: typeof window !== 'undefined' ? window.innerHeight : 720,
  });

  // Measure target element & keep it scrolled nicely into view
  useLayoutEffect(() => {
    if (!isTourOpen || !currentStep) {
      setTargetRect(null);
      return;
    }

    const measure = () => {
      setViewport({ w: window.innerWidth, h: window.innerHeight });
      if (!currentStep.target || currentStep.placement === 'center') {
        setTargetRect(null);
        return;
      }
      const el = document.querySelector(currentStep.target);
      if (!isElementVisible(el)) {
        setTargetRect(null);
        return;
      }
      const r = el.getBoundingClientRect();
      const pad = 6;
      setTargetRect({
        top: Math.max(4, r.top - pad),
        left: Math.max(4, r.left - pad),
        width: Math.min(window.innerWidth - 8, r.width + pad * 2),
        height: Math.min(window.innerHeight - 8, r.height + pad * 2),
      });
    };

    if (currentStep.target && currentStep.placement !== 'center') {
      const el = document.querySelector(currentStep.target);
      if (isElementVisible(el)) {
        try {
          el.scrollIntoView({ behavior: 'smooth', block: 'center', inline: 'nearest' });
        } catch {
          // ignore
        }
      }
    }

    measure();
    const t1 = window.setTimeout(measure, 180);
    const t2 = window.setTimeout(measure, 420);
    window.addEventListener('resize', measure);
    window.addEventListener('scroll', measure, true);

    return () => {
      window.clearTimeout(t1);
      window.clearTimeout(t2);
      window.removeEventListener('resize', measure);
      window.removeEventListener('scroll', measure, true);
    };
  }, [isTourOpen, currentStep, stepIndex]);

  // Keyboard shortcuts
  useEffect(() => {
    if (!isTourOpen) return;
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        e.preventDefault();
        skipTour();
      } else if (e.key === 'ArrowRight') {
        e.preventDefault();
        nextStep();
      } else if (e.key === 'ArrowLeft') {
        e.preventDefault();
        prevStep();
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [isTourOpen, skipTour, nextStep, prevStep]);

  if (!isTourOpen || !currentStep) return null;

  const isBn = language === 'bn';
  const isLast = stepIndex === totalSteps - 1;
  const title = currentStep.title[isBn ? 'bn' : 'en'];
  const description = currentStep.description[isBn ? 'bn' : 'en'];
  const primaryLabel = currentStep.ctaLabel
    ? currentStep.ctaLabel[isBn ? 'bn' : 'en']
    : isLast
      ? isBn
        ? 'শেষ করুন'
        : 'Finish'
      : isBn
        ? 'পরবর্তী'
        : 'Next';

  // Compute smart clamped tooltip position
  const cardW = Math.min(CARD_WIDTH, viewport.w - CARD_PADDING * 2);
  const estCardH = 215;

  let cardStyle: React.CSSProperties;
  if (!targetRect || viewport.w < 640) {
    cardStyle = {
      left: '50%',
      top: viewport.w < 640 && targetRect ? undefined : '50%',
      bottom: viewport.w < 640 && targetRect ? 84 : undefined,
      transform:
        viewport.w < 640 && targetRect ? 'translateX(-50%)' : 'translate(-50%, -50%)',
      width: cardW,
    };
  } else {
    const pref = currentStep.placement ?? 'bottom';
    let top = targetRect.top + targetRect.height + 14;
    let left = targetRect.left + targetRect.width / 2 - cardW / 2;

    if (pref === 'right') {
      left = targetRect.left + targetRect.width + 14;
      top = targetRect.top + targetRect.height / 2 - estCardH / 2;
      if (left + cardW > viewport.w - CARD_PADDING) {
        left = Math.max(CARD_PADDING, targetRect.left - cardW - 14);
      }
    } else if (pref === 'left') {
      left = targetRect.left - cardW - 14;
      top = targetRect.top + targetRect.height / 2 - estCardH / 2;
      if (left < CARD_PADDING) {
        left = Math.min(viewport.w - cardW - CARD_PADDING, targetRect.left + targetRect.width + 14);
      }
    } else if (pref === 'top') {
      top = targetRect.top - estCardH - 14;
      if (top < CARD_PADDING) {
        top = targetRect.top + targetRect.height + 14;
      }
    } else {
      if (top + estCardH > viewport.h - CARD_PADDING) {
        top = Math.max(CARD_PADDING, targetRect.top - estCardH - 14);
      }
    }

    left = Math.max(CARD_PADDING, Math.min(viewport.w - cardW - CARD_PADDING, left));
    top = Math.max(CARD_PADDING, Math.min(viewport.h - estCardH - CARD_PADDING, top));

    cardStyle = { left, top, width: cardW };
  }

  return (
    <AnimatePresence>
      <div
        role="dialog"
        aria-modal="true"
        aria-label={title}
        className="fixed inset-0 z-[120] pointer-events-none"
      >
        {/* Subtle dim backdrop */}
        <motion.div
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={{ duration: 0.2 }}
          onClick={skipTour}
          className="fixed inset-0 bg-black/45 backdrop-blur-[1px] pointer-events-auto"
        />

        {/* Animated highlight cutout ring */}
        {targetRect && (
          <motion.div
            key={currentStep.id}
            initial={{ opacity: 0, scale: 0.96 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0 }}
            transition={{ type: 'spring', stiffness: 360, damping: 30 }}
            style={{
              top: targetRect.top,
              left: targetRect.left,
              width: targetRect.width,
              height: targetRect.height,
              boxShadow: '0 0 0 9999px rgba(0, 0, 0, 0.42), 0 0 0 2px rgba(99, 102, 241, 0.95)',
            }}
            className="fixed rounded-2xl pointer-events-none transition-all duration-300"
          />
        )}

        {/* Friendly Guided Card */}
        <motion.div
          key={`card-${currentStep.id}`}
          initial={{ opacity: 0, y: 12, scale: 0.97 }}
          animate={{ opacity: 1, y: 0, scale: 1 }}
          exit={{ opacity: 0, y: 8, scale: 0.97 }}
          transition={{ duration: 0.22, ease: [0.16, 1, 0.3, 1] }}
          style={cardStyle}
          className="fixed pointer-events-auto rounded-3xl border border-border-button-default bg-background-primary-default/96 p-5 shadow-2xl backdrop-blur-xl text-text-primary space-y-3.5"
        >
          <div className="flex items-start justify-between gap-3">
            <div className="flex items-center gap-2">
              <div className="flex size-8 shrink-0 items-center justify-center rounded-xl bg-accent-500/15 text-accent-600 dark:text-accent-400">
                {stepIndex === 0 ? (
                  <Sparkles className="size-4" aria-hidden />
                ) : (
                  <Compass className="size-4" aria-hidden />
                )}
              </div>
              <div>
                <div className="text-[10.5px] font-semibold uppercase tracking-wider text-accent-600 dark:text-accent-400">
                  {isBn
                    ? `গাইড · ধাপ ${stepIndex + 1} / ${totalSteps}`
                    : `Guide · Step ${stepIndex + 1} of ${totalSteps}`}
                </div>
                <h3 className="text-sm font-bold text-text-primary leading-snug">{title}</h3>
              </div>
            </div>

            <button
              type="button"
              onClick={skipTour}
              aria-label={isBn ? 'গাইড বন্ধ করুন' : 'Close guide'}
              className="inline-flex size-7 shrink-0 items-center justify-center rounded-lg text-text-tertiary hover:bg-background-secondary-default hover:text-text-primary cursor-pointer"
            >
              <X className="size-4" />
            </button>
          </div>

          <p className="text-xs leading-relaxed text-text-secondary">{description}</p>

          {/* Progress Dots */}
          <div className="flex items-center gap-1.5">
            {Array.from({ length: totalSteps }).map((_, i) => (
              <span
                key={i}
                className={
                  i === stepIndex
                    ? 'h-1.5 w-5 rounded-full bg-accent-600 transition-all'
                    : i < stepIndex
                      ? 'size-1.5 rounded-full bg-accent-500/50'
                      : 'size-1.5 rounded-full bg-border-button-default'
                }
              />
            ))}
          </div>

          {/* Controls */}
          <div className="flex items-center justify-between gap-2 pt-1">
            <button
              type="button"
              onClick={skipTour}
              className="text-xs font-medium text-text-tertiary hover:text-text-primary px-2 py-1 rounded-lg hover:bg-background-secondary-default cursor-pointer"
            >
              {isBn ? 'বাদ দিন' : 'Skip'}
            </button>

            <div className="flex items-center gap-2">
              {stepIndex > 0 && (
                <button
                  type="button"
                  onClick={prevStep}
                  className="inline-flex items-center gap-1 rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-1.5 text-xs font-semibold text-text-primary hover:bg-background-tertiary-default cursor-pointer"
                >
                  <ArrowLeft className="size-3.5" />
                  <span>{isBn ? 'পিছনে' : 'Back'}</span>
                </button>
              )}

              <button
                type="button"
                onClick={isLast ? finishTour : nextStep}
                className="inline-flex items-center gap-1.5 rounded-xl bg-accent-600 px-3.5 py-1.5 text-xs font-semibold text-white hover:bg-accent-700 shadow-sm cursor-pointer"
              >
                <span>{primaryLabel}</span>
                {!isLast && <ArrowRight className="size-3.5" />}
              </button>
            </div>
          </div>
        </motion.div>
      </div>
    </AnimatePresence>
  );
};
