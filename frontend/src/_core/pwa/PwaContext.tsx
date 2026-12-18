import React, { createContext, useCallback, useContext, useEffect, useState } from 'react';
import { applySwUpdate } from '../offline/registerSw';

interface BeforeInstallPromptEvent extends Event {
  prompt: () => Promise<void>;
  userChoice: Promise<{ outcome: 'accepted' | 'dismissed'; platform: string }>;
}

interface PwaContextValue {
  canInstall: boolean;
  isStandalone: boolean;
  isWindowControlsOverlay: boolean;
  titlebarHeight: number;
  updateAvailable: boolean;
  promptInstall: () => Promise<boolean>;
  applyUpdate: () => void;
}

const PwaContext = createContext<PwaContextValue | undefined>(undefined);

function detectStandalone(): boolean {
  if (typeof window === 'undefined') return false;
  return (
    window.matchMedia('(display-mode: standalone)').matches ||
    window.matchMedia('(display-mode: window-controls-overlay)').matches ||
    Boolean((window.navigator as any).standalone)
  );
}

export const PwaProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [deferredPrompt, setDeferredPrompt] = useState<BeforeInstallPromptEvent | null>(null);
  const [isStandalone, setIsStandalone] = useState<boolean>(() => detectStandalone());
  const [isWindowControlsOverlay, setIsWindowControlsOverlay] = useState<boolean>(() =>
    typeof window !== 'undefined'
      ? window.matchMedia('(display-mode: window-controls-overlay)').matches
      : false
  );
  const [titlebarHeight, setTitlebarHeight] = useState<number>(0);
  const [updateAvailable, setUpdateAvailable] = useState<boolean>(false);

  useEffect(() => {
    if (typeof window === 'undefined') return;

    const onBeforeInstall = (e: Event) => {
      e.preventDefault();
      setDeferredPrompt(e as BeforeInstallPromptEvent);
    };

    const onAppInstalled = () => {
      setDeferredPrompt(null);
      setIsStandalone(true);
    };

    const onSwUpdate = () => {
      setUpdateAvailable(true);
    };

    const standaloneMq = window.matchMedia('(display-mode: standalone)');
    const wcoMq = window.matchMedia('(display-mode: window-controls-overlay)');
    const syncDisplayMode = () => {
      setIsStandalone(detectStandalone());
      setIsWindowControlsOverlay(wcoMq.matches);
    };

    window.addEventListener('beforeinstallprompt', onBeforeInstall);
    window.addEventListener('appinstalled', onAppInstalled);
    window.addEventListener('lifesolver:sw-update-available', onSwUpdate);
    standaloneMq.addEventListener('change', syncDisplayMode);
    wcoMq.addEventListener('change', syncDisplayMode);

    const wco = (navigator as any).windowControlsOverlay;
    const onGeometryChange = () => {
      if (wco?.visible && wco?.getTitlebarAreaRect) {
        const rect = wco.getTitlebarAreaRect();
        setTitlebarHeight(Number(rect?.height || 0));
      } else {
        setTitlebarHeight(0);
      }
    };

    if (wco) {
      onGeometryChange();
      wco.addEventListener('geometrychange', onGeometryChange);
    }

    return () => {
      window.removeEventListener('beforeinstallprompt', onBeforeInstall);
      window.removeEventListener('appinstalled', onAppInstalled);
      window.removeEventListener('lifesolver:sw-update-available', onSwUpdate);
      standaloneMq.removeEventListener('change', syncDisplayMode);
      wcoMq.removeEventListener('change', syncDisplayMode);
      if (wco) {
        wco.removeEventListener('geometrychange', onGeometryChange);
      }
    };
  }, []);

  const promptInstall = useCallback(async (): Promise<boolean> => {
    if (!deferredPrompt) return false;
    try {
      await deferredPrompt.prompt();
      const choice = await deferredPrompt.userChoice;
      if (choice.outcome === 'accepted') {
        setDeferredPrompt(null);
        return true;
      }
      return false;
    } catch {
      return false;
    }
  }, [deferredPrompt]);

  const applyUpdate = useCallback(() => {
    setUpdateAvailable(false);
    applySwUpdate();
  }, []);

  return (
    <PwaContext.Provider
      value={{
        canInstall: Boolean(deferredPrompt) && !isStandalone,
        isStandalone,
        isWindowControlsOverlay,
        titlebarHeight,
        updateAvailable,
        promptInstall,
        applyUpdate
      }}
    >
      {children}
    </PwaContext.Provider>
  );
};

export function usePwa(): PwaContextValue {
  const ctx = useContext(PwaContext);
  if (!ctx) {
    throw new Error('usePwa must be used within PwaProvider');
  }
  return ctx;
}
