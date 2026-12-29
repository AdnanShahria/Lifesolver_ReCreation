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

function isRectInViewport(rect: DOMRect, margin = 72): boolean {
  return (
    rect.top >= margin &&
    rect.bottom <= window.innerHeight - margin &&
    rect.left >= 0 &&
    rect.right <= window.innerWidth
  );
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

  // Measure target element immediately & scroll only when actually out of view
  useLayoutEffect(() => {
    if (!isTourOpen || !currentStep) {
      setTargetRect(null);
      return;
    }

    const measure = () => {
      const vw = window.innerWidth;
      const vh = window.innerHeight;
      setViewport({ w: vw, h: vh });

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
      const pad = 8;
      setTargetRect({
        top: Math.max(4, r.top - pad),
        left: Math.max(4, r.left - pad),
        width: Math.min(vw - 8, r.width + pad * 2),
        height: Math.min(vh - 8, r.height + pad * 2),
      });
    };

    if (currentStep.target && currentStep.placement !== 'center') {
      const el = document.querySelector(currentStep.target);
      if (isElementVisible(el)) {
        const r = el.getBoundingClientRect();
        if (!isRectInViewport(r)) {
          try {
            el.scrollIntoView({ behavior: 'auto', block: 'center', inline: 'nearest' });
          } catch {
            // ignore
          }
        }
      }
    }

    measure();
    const raf = window.requestAnimationFrame(measure);
    const t1 = window.setTimeout(measure, 120);
    window.addEventListener('resize', measure);
    window.addEventListener('scroll', measure, true);

    return () => {
      window.cancelAnimationFrame(raf);
      window.clearTimeout(t1);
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

  // Compute smart clamped tooltip position so it never obscures the spotlight target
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
    const gap = 16;
    let top = targetRect.top + targetRect.height + gap;
    let left = targetRect.left + targetRect.width / 2 - cardW / 2;

    if (pref === 'right') {
      left = targetRect.left + targetRect.width + gap;
      top = targetRect.top + targetRect.height / 2 - estCardH / 2;
      if (left + cardW > viewport.w - CARD_PADDING) {
        left = Math.max(CARD_PADDING, targetRect.left - cardW - gap);
      }
    } else if (pref === 'left') {
      left = targetRect.left - cardW - gap;
      top = targetRect.top + targetRect.height / 2 - estCardH / 2;
      if (left < CARD_PADDING) {
        left = Math.min(viewport.w - cardW - CARD_PADDING, targetRect.left + targetRect.width + gap);
      }
    } else if (pref === 'top') {
      top = targetRect.top - estCardH - gap;
      if (top < CARD_PADDING) {
        top = targetRect.top + targetRect.height + gap;
      }
    } else {
      if (top + estCardH > viewport.h - CARD_PADDING) {
        top = Math.max(CARD_PADDING, targetRect.top - estCardH - gap);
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
        className="fixed inset-0 z-120 pointer-events-none"
      >
        {/*
          TRUE SVG SPOTLIGHT MASK:
          Dims EVERYTHING around the target with a crisp dark veil while cutting out
          an unobstructed 100%-bright hole straight over the focused element!
        */}
        <svg
          aria-hidden="true"
          className="fixed inset-0 w-full h-full pointer-events-none"
          width={viewport.w}
          height={viewport.h}
        >
          <defs>
            <mask id="ls-tour-spotlight-mask">
              <rect x={0} y={0} width="100%" height="100%" fill="white" />
              {targetRect && (
                <rect
                  x={targetRect.left}
                  y={targetRect.top}
                  width={targetRect.width}
                  height={targetRect.height}
                  rx={16}
                  ry={16}
                  fill="black"
                  style={{ transition: 'all 220ms cubic-bezier(0.16, 1, 0.3, 1)' }}
                />
              )}
            </mask>
          </defs>
          <rect
            x={0}
            y={0}
            width="100%"
            height="100%"
            fill="rgba(5, 7, 15, 0.72)"
            mask="url(#ls-tour-spotlight-mask)"
            style={{ pointerEvents: 'auto' }}
            onClick={skipTour}
          />
        </svg>

        {/* Crisp elevated focus ring strictly around the bright cutout */}
        {targetRect && (
          <motion.div
            key={`ring-${currentStep.id}`}
            initial={{ opacity: 0, scale: 0.97 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.2, ease: [0.16, 1, 0.3, 1] }}
            style={{
              top: targetRect.top,
              left: targetRect.left,
              width: targetRect.width,
              height: targetRect.height,
            }}
            className="fixed rounded-2xl pointer-events-none ring-2 ring-cyan-400 shadow-[0_0_0_4px_rgba(34,211,238,0.18),0_0_28px_rgba(99,102,241,0.45)] transition-all duration-200"
          />
        )}

        {/* Friendly Guided Card */}
        <motion.div
          key={`card-${currentStep.id}`}
          initial={{ opacity: 0, y: 10, scale: 0.97 }}
          animate={{ opacity: 1, y: 0, scale: 1 }}
          exit={{ opacity: 0, y: 6, scale: 0.97 }}
          transition={{ duration: 0.18, ease: [0.16, 1, 0.3, 1] }}
          style={cardStyle}
          className="fixed pointer-events-auto rounded-3xl border border-border-button-default bg-background-primary-default/98 p-5 shadow-2xl text-text-primary space-y-3.5"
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
