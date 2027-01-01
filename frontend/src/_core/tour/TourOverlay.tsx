import React, { useEffect, useLayoutEffect, useRef, useState } from 'react';
import { AnimatePresence, motion } from 'motion/react';
import { ArrowLeft, ArrowRight, Compass, Lightbulb, Sparkles, X } from 'lucide-react';
import { useLanguage } from '../LanguageContext';
import { useTour } from './TourContext';

interface RectBox {
  top: number;
  left: number;
  width: number;
  height: number;
}

const CARD_WIDTH = 340;
const CARD_WIDTH_DETAILED = 440;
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
  const [measuredCardH, setMeasuredCardH] = useState<number>(215);
  const cardRef = useRef<HTMLDivElement | null>(null);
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

      if (cardRef.current) {
        const ch = cardRef.current.getBoundingClientRect().height;
        if (ch > 40) setMeasuredCardH(ch);
      }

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
    const t2 = window.setTimeout(measure, 280);
    window.addEventListener('resize', measure);
    window.addEventListener('scroll', measure, true);

    return () => {
      window.cancelAnimationFrame(raf);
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
  const details = currentStep.details ? currentStep.details[isBn ? 'bn' : 'en'] : [];
  const tip = currentStep.tip ? currentStep.tip[isBn ? 'bn' : 'en'] : null;
  const hasRichContent = details.length > 0 || Boolean(tip);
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
  const desiredWidth = hasRichContent ? CARD_WIDTH_DETAILED : CARD_WIDTH;
  const cardW = Math.min(desiredWidth, viewport.w - CARD_PADDING * 2);
  const maxCardH = Math.min(viewport.h - CARD_PADDING * 2, hasRichContent ? 560 : 320);
  const estCardH = Math.min(maxCardH, Math.max(215, measuredCardH));

  const isCentered = !targetRect || (hasRichContent && currentStep.placement === 'center');
  const isMobileBottom = viewport.w < 640 && Boolean(targetRect);

  let cardStyle: React.CSSProperties;
  if (isCentered || isMobileBottom) {
    // Positioning is handled by a flex wrapper so Framer Motion's y/scale never clobbers translate(-50%, -50%)!
    cardStyle = {
      width: cardW,
      maxHeight: maxCardH,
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

    cardStyle = { left, top, width: cardW, maxHeight: maxCardH };
  }

  const cardNode = (
    <motion.div
      ref={cardRef}
      key={`card-${currentStep.id}`}
      initial={{ opacity: 0, y: 10, scale: 0.97 }}
      animate={{ opacity: 1, y: 0, scale: 1 }}
      exit={{ opacity: 0, y: 6, scale: 0.97 }}
      transition={{ duration: 0.18, ease: [0.16, 1, 0.3, 1] }}
      style={cardStyle}
      className={`${
        isCentered || isMobileBottom ? 'relative' : 'fixed'
      } pointer-events-auto flex flex-col rounded-3xl border border-border-button-default bg-background-primary-default/98 p-5 shadow-2xl text-text-primary gap-3`}
    >
      <div className="flex items-start justify-between gap-3 shrink-0">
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

      <div className="overflow-y-auto pr-1 space-y-2.5 min-h-0">
        <p className="text-xs leading-relaxed text-text-secondary">{description}</p>

        {details.length > 0 && (
          <ul className="space-y-1.5 rounded-2xl border border-separator-border bg-background-secondary-default/60 p-3 text-[11.5px] leading-relaxed text-text-primary">
            {details.map((line, i) => (
              <li key={i} className="flex items-start gap-2">
                <span className="mt-1.5 size-1.5 shrink-0 rounded-full bg-cyan-500" />
                <span>{line}</span>
              </li>
            ))}
          </ul>
        )}

        {tip && (
          <div className="flex items-start gap-2 rounded-2xl border border-amber-500/25 bg-amber-500/10 px-3 py-2 text-[11.5px] leading-relaxed text-amber-800 dark:text-amber-200">
            <Lightbulb className="mt-0.5 size-3.5 shrink-0 text-amber-500" aria-hidden />
            <span>{tip}</span>
          </div>
        )}
      </div>

      {/* Progress Dots */}
      <div className="flex items-center gap-1.5 flex-wrap shrink-0">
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
      <div className="flex items-center justify-between gap-2 pt-1 shrink-0">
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
  );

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

        {/* Friendly Guided Card (flex wrapper prevents Framer Motion from overriding centering transform) */}
        {isCentered ? (
          <div className="fixed inset-0 flex items-center justify-center p-4 pointer-events-none">
            {cardNode}
          </div>
        ) : isMobileBottom ? (
          <div className="fixed inset-x-0 bottom-20 flex justify-center px-4 pointer-events-none">
            {cardNode}
          </div>
        ) : (
          cardNode
        )}
      </div>
    </AnimatePresence>
  );
};
