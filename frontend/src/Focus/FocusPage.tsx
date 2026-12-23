import React, { useEffect, useState } from 'react';
import { focusSfx } from './audio/focusSfx';
import { useFocusEngine } from './context/FocusContext';
import { useFocusStats } from './hooks/useFocusQueries';
import { FocusSidebar } from './components/FocusSidebar';
import { FocusTopNav } from './components/FocusTopNav';
import { FocusViewTransition } from './components/FocusPrimitives';
import {
  AddEditTimerModal,
  AddRecordModal,
  CompletionFeedbackModal,
  SoundscapeDrawer,
  TaskMindLinkerModal,
  ZenFullscreenOverlay,
} from './components/FocusModals';
import { FocusTimerStage } from './views/FocusTimerStage';
import { CustomTimersView } from './views/CustomTimersView';
import { FocusStatisticsView } from './views/FocusStatisticsView';
import { FocusShieldSettingsView } from './views/FocusShieldSettingsView';
import type { FocusTimer, FocusViewTab } from './types';

const VIEW_ORDER: FocusViewTab[] = [
  'stage',
  'timers',
  'statistics',
  'records',
  'shield',
  'settings',
];

export const FocusPage: React.FC = () => {
  const {
    phase,
    startSession,
    pauseSession,
    resumeSession,
    isZenFullscreen,
    setZenFullscreen,
    toggleSoundMute,
  } = useFocusEngine();

  const [activeView, setActiveView] = useState<FocusViewTab>('stage');
  const [direction, setDirection] = useState<1 | -1>(1);
  const [isMobileSidebarOpen, setIsMobileSidebarOpen] = useState(false);

  const [timerModalOpen, setTimerModalOpen] = useState(false);
  const [editingTimer, setEditingTimer] = useState<FocusTimer | null>(null);
  const [recordModalOpen, setRecordModalOpen] = useState(false);
  const [recordTimerId, setRecordTimerId] = useState<string | null>(null);
  const [linkerModalOpen, setLinkerModalOpen] = useState(false);
  const [soundDrawerOpen, setSoundDrawerOpen] = useState(false);

  const todayIso = new Date().toISOString().slice(0, 10);
  const { data: stats } = useFocusStats({
    range: 'week',
    trendsRange: 'week',
    groupBy: 'timer',
    anchor: todayIso,
  });

  const navigateView = (nextView: FocusViewTab) => {
    if (nextView === activeView) return;
    const prevIdx = VIEW_ORDER.indexOf(activeView);
    const nextIdx = VIEW_ORDER.indexOf(nextView);
    const dir: 1 | -1 = nextIdx >= prevIdx ? 1 : -1;
    setDirection(dir);
    focusSfx.playSwoosh(dir === 1 ? 'right' : 'left');
    setActiveView(nextView);
  };

  // Global Focus Stage Keyboard Shortcuts (Space, F, M)
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      const target = e.target as HTMLElement | null;
      if (
        target &&
        (target.tagName === 'INPUT' ||
          target.tagName === 'TEXTAREA' ||
          target.tagName === 'SELECT' ||
          target.isContentEditable)
      ) {
        return;
      }

      if (e.code === 'Space' && activeView === 'stage') {
        e.preventDefault();
        if (phase === 'idle') startSession();
        else if (phase === 'running' || phase === 'break') pauseSession();
        else if (phase === 'paused') resumeSession();
      } else if (e.key.toLowerCase() === 'f') {
        e.preventDefault();
        setZenFullscreen(!isZenFullscreen);
      } else if (e.key.toLowerCase() === 'm') {
        e.preventDefault();
        toggleSoundMute();
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [activeView, phase, startSession, pauseSession, resumeSession, isZenFullscreen, setZenFullscreen, toggleSoundMute]);

  return (
    <div className="flex h-full w-full overflow-hidden bg-background-full text-text-primary">

      <div data-tour="focus-nav" className="shrink-0 flex">
      <FocusSidebar
        activeView={activeView}
        onSelectView={navigateView}
        todayMinutes={stats?.kpis.todayFocusMinutes ?? 0}
        streakDays={stats?.kpis.currentStreakDays ?? 0}
        onNewTimer={() => {
          setEditingTimer(null);
          setTimerModalOpen(true);
        }}
        isMobileOpen={isMobileSidebarOpen}
        onCloseMobile={() => setIsMobileSidebarOpen(false)}
      />
      </div>

      <div className="flex-1 min-w-0 flex flex-col overflow-hidden">
        <FocusTopNav
          activeView={activeView}
          onSelectView={navigateView}
          onOpenMobileSidebar={() => {
            focusSfx.playSwoosh('right');
            setIsMobileSidebarOpen(true);
          }}
          onNewTimer={() => {
            focusSfx.playPop(true);
            setEditingTimer(null);
            setTimerModalOpen(true);
          }}
        />

        <main data-tour="focus-stage" className="flex-1 overflow-y-auto px-4 py-5 sm:px-6 lg:px-8 pb-24">
          <div className="mx-auto max-w-6xl">
            <FocusViewTransition viewKey={activeView} direction={direction}>
              {activeView === 'stage' && (
                <FocusTimerStage
                  todayMinutes={stats?.kpis.todayFocusMinutes ?? 0}
                  streakDays={stats?.kpis.currentStreakDays ?? 0}
                  onOpenLinker={() => setLinkerModalOpen(true)}
                  onOpenSoundscape={() => setSoundDrawerOpen(true)}
                  onOpenNewTimer={() => {
                    setEditingTimer(null);
                    setTimerModalOpen(true);
                  }}
                  onNavigateView={navigateView}
                />
              )}

              {activeView === 'timers' && (
                <CustomTimersView
                  onNewTimer={() => {
                    setEditingTimer(null);
                    setTimerModalOpen(true);
                  }}
                  onEditTimer={(timer) => {
                    setEditingTimer(timer);
                    setTimerModalOpen(true);
                  }}
                  onOpenAddRecord={(timerId) => {
                    setRecordTimerId(timerId || null);
                    setRecordModalOpen(true);
                  }}
                  onStartTimerOnStage={(timer) => {
                    if (phase === 'idle') startSession(timer);
                    navigateView('stage');
                  }}
                />
              )}

              {(activeView === 'statistics' || activeView === 'records') && (
                <FocusStatisticsView
                  mode={activeView}
                  onOpenAddRecord={() => {
                    setRecordTimerId(null);
                    setRecordModalOpen(true);
                  }}
                />
              )}

              {(activeView === 'shield' || activeView === 'settings') && (
                <FocusShieldSettingsView section={activeView} />
              )}
            </FocusViewTransition>
          </div>
        </main>
      </div>

      {/* Modals, Drawers & Zen Overlay */}
      <AddEditTimerModal
        isOpen={timerModalOpen}
        onOpenChange={setTimerModalOpen}
        editingTimer={editingTimer}
      />
      <AddRecordModal
        isOpen={recordModalOpen}
        onOpenChange={setRecordModalOpen}
        defaultTimerId={recordTimerId}
      />
      <TaskMindLinkerModal isOpen={linkerModalOpen} onOpenChange={setLinkerModalOpen} />
      <SoundscapeDrawer isOpen={soundDrawerOpen} onOpenChange={setSoundDrawerOpen} />
      <CompletionFeedbackModal />
      <ZenFullscreenOverlay />
    </div>
  );
};
