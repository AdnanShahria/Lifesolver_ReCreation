import React, { useEffect, useRef, useState } from 'react';
import { motion, useInView, useReducedMotion } from 'motion/react';
import { cx } from '@/utils/cx';

export type ScrollDirection = 'down' | 'up';
export type RevealDirection = 'left' | 'right' | 'up' | 'down' | 'auto';

export function useScrollIntelligence(sectionIds: string[]) {
  const [scrollDirection, setScrollDirection] = useState<ScrollDirection>('down');
  const [isScrolled, setIsScrolled] = useState(false);
  const [scrollProgress, setScrollProgress] = useState(0);
  const [activeSection, setActiveSection] = useState<string>(sectionIds[0] ?? 'orbit-ai');

  const lastScrollY = useRef(0);

  useEffect(() => {
    lastScrollY.current = window.scrollY;

    const handleScroll = () => {
      const currentY = window.scrollY;
      const delta = currentY - lastScrollY.current;

      if (Math.abs(delta) > 6) {
        setScrollDirection(delta > 0 ? 'down' : 'up');
        lastScrollY.current = currentY;
      }

      setIsScrolled(currentY > 24);

      const maxScroll = document.documentElement.scrollHeight - window.innerHeight;
      if (maxScroll > 0) {
        setScrollProgress(Math.min(100, Math.max(0, (currentY / maxScroll) * 100)));
      }

      if (currentY < 220) {
        setActiveSection('hero');
        return;
      }

      const anchorLine = window.innerHeight * 0.35;
      let matched: string | null = null;
      for (const id of sectionIds) {
        const el = document.getElementById(id);
        if (!el) continue;
        const rect = el.getBoundingClientRect();
        if (rect.top <= anchorLine && rect.bottom >= 100) {
          matched = id;
        }
      }
      if (matched) {
        setActiveSection(matched);
      }
    };

    handleScroll();
    window.addEventListener('scroll', handleScroll, { passive: true });
    return () => window.removeEventListener('scroll', handleScroll);
  }, [sectionIds]);

  return { scrollDirection, isScrolled, scrollProgress, activeSection, setActiveSection };
}

interface DirectionalRevealProps {
  children: React.ReactNode;
  direction?: RevealDirection;
  scrollDirection?: ScrollDirection;
  delay?: number;
  immediate?: boolean;
  className?: string;
}

export const DirectionalReveal: React.FC<DirectionalRevealProps> = ({
  children,
  direction = 'auto',
  scrollDirection = 'down',
  delay = 0,
  immediate = false,
  className,
}) => {
  const ref = useRef<HTMLDivElement>(null);
  const prefersReduced = useReducedMotion();
  const isInView = useInView(ref, { amount: 0.12, once: false });

  const getHiddenOffset = () => {
    if (prefersReduced) return { x: 0, y: 0 };
    switch (direction) {
      case 'left':
        return { x: -42, y: 0 };
      case 'right':
        return { x: 42, y: 0 };
      case 'up':
        return { x: 0, y: 30 };
      case 'down':
        return { x: 0, y: -30 };
      case 'auto':
      default:
        return { x: 0, y: scrollDirection === 'up' ? -28 : 28 };
    }
  };

  const hidden = getHiddenOffset();
  const visible = immediate || isInView;

  return (
    <motion.div
      ref={ref}
      initial={prefersReduced ? { opacity: 1, x: 0, y: 0 } : { opacity: 0, ...hidden }}
      animate={
        visible
          ? { opacity: 1, x: 0, y: 0 }
          : { opacity: 0, ...hidden }
      }
      transition={{
        duration: prefersReduced ? 0 : 0.56,
        delay: visible ? delay : 0,
        ease: [0.16, 1, 0.3, 1],
      }}
      className={cx('will-change-[transform,opacity]', className)}
    >
      {children}
    </motion.div>
  );
};
