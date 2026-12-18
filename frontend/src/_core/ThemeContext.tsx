import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';
import { broadcastCrossTab, subscribeCrossTab } from './offline/crossTabSync';
import { applyDocumentChromeColors } from './pwa/themeColorConfig';

type Theme = 'light' | 'dark';

interface ThemeContextType {
  theme: Theme;
  isDark: boolean;
  toggleTheme: () => void;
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

  const toggleTheme = useCallback(() => {
    setThemeState((prev) => {
      const next = prev === 'dark' ? 'light' : 'dark';
      try {
        localStorage.setItem('lifesolver_theme', next);
      } catch {
        // Ignore storage errors
      }
      applyThemeToDOM(next);
      broadcastCrossTab({ type: 'THEME_CHANGE', theme: next });
      return next;
    });
  }, [applyThemeToDOM]);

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
