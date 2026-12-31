import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';
import { broadcastCrossTab, subscribeCrossTab } from './offline/crossTabSync';
import { applyDocumentChromeColors } from './pwa/themeColorConfig';

type Theme = 'light' | 'dark';

interface ThemeOrigin {
  clientX: number;
  clientY: number;
}

interface ThemeContextType {
  theme: Theme;
  isDark: boolean;
  toggleTheme: (origin?: ThemeOrigin) => void;
  setTheme: (theme: Theme) => void;
}

const ThemeContext = createContext<ThemeContextType | undefined>(undefined);

function applyThemeClass(currentTheme: Theme) {
  if (typeof window === 'undefined') return;
  applyDocumentChromeColors(window.location.pathname, currentTheme);
}

export const ThemeProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [theme, setThemeState] = useState<Theme>(() => {
    try {
      const saved = localStorage.getItem('lifesolver_theme');
      const resolved: Theme = saved === 'light' ? 'light' : 'dark';
      applyThemeClass(resolved);
      return resolved;
    } catch {
      applyThemeClass('dark');
      return 'dark';
    }
  });

  const applyThemeToDOM = useCallback((currentTheme: Theme) => {
    applyThemeClass(currentTheme);
  }, []);

  const setTheme = useCallback(
    (newTheme: Theme) => {
      setThemeState(newTheme);
      try {
        localStorage.setItem('lifesolver_theme', newTheme);
      } catch {
        // Ignore storage errors
      }
      applyThemeToDOM(newTheme);
      broadcastCrossTab({ type: 'THEME_CHANGE', theme: newTheme });
    },
    [applyThemeToDOM]
  );

  const toggleTheme = useCallback((origin?: ThemeOrigin) => {
    const next: Theme = theme === 'dark' ? 'light' : 'dark';
    const commit = () => {
      setThemeState(next);
      try {
        localStorage.setItem('lifesolver_theme', next);
      } catch {
        // Ignore storage errors
      }
      applyThemeToDOM(next);
      broadcastCrossTab({ type: 'THEME_CHANGE', theme: next });
    };

    const prefersReduced =
      typeof window !== 'undefined' &&
      window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;
    const doc = typeof document !== 'undefined' ? (document as Document & {
      startViewTransition?: (cb: () => void) => { ready: Promise<void>; finished: Promise<void> };
    }) : null;

    if (
      !doc?.startViewTransition ||
      prefersReduced ||
      !origin ||
      typeof origin.clientX !== 'number' ||
      typeof origin.clientY !== 'number'
    ) {
      commit();
      return;
    }

    const x = origin.clientX;
    const y = origin.clientY;
    const endRadius = Math.hypot(
      Math.max(x, window.innerWidth - x),
      Math.max(y, window.innerHeight - y),
    );
    const root = document.documentElement;
    root.classList.add('theme-transitioning');

    const transition = doc.startViewTransition(() => {
      commit();
    });

    transition.ready
      .then(() => {
        root.animate(
          {
            clipPath: [
              `circle(0px at ${x}px ${y}px)`,
              `circle(${endRadius}px at ${x}px ${y}px)`,
            ],
          },
          {
            duration: 460,
            easing: 'cubic-bezier(0.22, 1, 0.36, 1)',
            pseudoElement: '::view-transition-new(root)',
          },
        );
      })
      .catch(() => {});

    transition.finished
      .finally(() => {
        root.classList.remove('theme-transitioning');
      })
      .catch(() => {});
  }, [theme, applyThemeToDOM]);

  useEffect(() => {
    applyThemeToDOM(theme);
  }, [theme, applyThemeToDOM]);

  useEffect(() => {
    return subscribeCrossTab((msg) => {
      if (msg.type === 'THEME_CHANGE') {
        setThemeState(msg.theme);
        applyThemeToDOM(msg.theme);
      }
    });
  }, [applyThemeToDOM]);

  return (
    <ThemeContext.Provider
      value={{
        theme,
        isDark: theme === 'dark',
        toggleTheme,
        setTheme
      }}
    >
      {children}
    </ThemeContext.Provider>
  );
};

export const useTheme = (): ThemeContextType => {
  const context = useContext(ThemeContext);
  if (!context) {
    throw new Error('useTheme must be used within a ThemeProvider');
  }
  return context;
};
