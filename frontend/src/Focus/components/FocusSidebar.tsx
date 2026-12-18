import React, { useState } from 'react';
import {
  BarChart3,
  Clock,
  Flame,
  History,
  PanelLeftClose,
  PanelLeftOpen,
  Play,
  Plus,
  Settings,
  ShieldCheck,
  Volume2,
  VolumeX,
  X,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { Meter } from '@/components/base/meter/meter';
import { focusSfx } from '../audio/focusSfx';
import { useFocusEngine } from '../context/FocusContext';
import { formatDurationHuman, type FocusTimer, type FocusViewTab } from '../types';
import { FocusTimerAvatar } from './FocusPrimitives';

export interface FocusSidebarProps {
  activeView: FocusViewTab;
  onSelectView: (view: FocusViewTab) => void;
  todayMinutes: number;
  streakDays: number;
  onNewTimer: () => void;
  isMobileOpen?: boolean;
  onCloseMobile?: () => void;
}

const STORAGE_KEY = 'lifesolver_focus_sidebar_expanded';

interface FocusNavItem {
  id: FocusViewTab;
  label: string;
  icon: React.ElementType;
  iconColor: string;
}

const NAV_ITEMS: FocusNavItem[] = [
  { id: 'stage', label: 'Focus Stage', icon: Clock, iconColor: 'text-violet-500' },
  { id: 'timers', label: 'My Timers', icon: Flame, iconColor: 'text-amber-500' },
  { id: 'statistics', label: 'Statistics', icon: BarChart3, iconColor: 'text-indigo-500' },
  { id: 'records', label: 'Focus Records', icon: History, iconColor: 'text-cyan-500' },
  { id: 'shield', label: 'Shield & Detox', icon: ShieldCheck, iconColor: 'text-emerald-500' },
  { id: 'settings', label: 'Settings', icon: Settings, iconColor: 'text-zinc-400' },
];

export const FocusSidebar: React.FC<FocusSidebarProps> = ({
  activeView,
  onSelectView,
  todayMinutes,
  streakDays,
  onNewTimer,
  isMobileOpen = false,
  onCloseMobile,
}) => {
  const { timers, settings, startSession, activeTimer, phase, updateSettings } = useFocusEngine();

  const [isExpanded, setIsExpanded] = useState<boolean>(() => {
    if (typeof window === 'undefined') return true;
    const saved = window.localStorage.getItem(STORAGE_KEY);
    if (saved !== null) return saved === 'true';
    return window.innerWidth >= 1024;
  });

  const toggleExpanded = () => {
    focusSfx.playTick(1100, 0.03);
    setIsExpanded((prev) => {
      const next = !prev;
      if (typeof window !== 'undefined') {
        window.localStorage.setItem(STORAGE_KEY, String(next));
      }
      return next;
    });
  };

  const showExpanded = isExpanded || isMobileOpen;
  const goalPct = Math.min(100, Math.round((todayMinutes / Math.max(1, settings.dailyGoalMinutes)) * 100));

  const handleLaunchTimer = (timer: FocusTimer) => {
    if (phase === 'idle') {
      startSession(timer);
    }
    onSelectView('stage');
    onCloseMobile?.();
  };

  return (
    <>
      {isMobileOpen && (
        <div
          onClick={() => {
            focusSfx.playSwoosh('left');
            onCloseMobile?.();
          }}
          className="fixed inset-0 bg-black/45 backdrop-blur-xs z-30 lg:hidden"
        />
      )}

      <aside
        aria-label="Focus Views"
        className={cx(
          'fixed top-0 bottom-0 left-0 z-50 w-[84vw] max-w-xs shrink-0 flex flex-col select-none font-sans',
          'bg-background-primary-default text-text-primary border-r border-separator-border',
          'transition-[transform,width] duration-250 ease-[cubic-bezier(0.16,1,0.3,1)] lg:static lg:z-20',
          isExpanded ? 'lg:w-64' : 'lg:w-14',
          isMobileOpen ? 'translate-x-0' : '-translate-x-full lg:translate-x-0'
        )}
      >
        {/* Header */}
        <div className="p-2.5 border-b border-separator-border shrink-0">
          {showExpanded ? (
            <div className="flex items-center justify-between px-1.5 h-8">
              <span className="text-[11px] font-semibold uppercase tracking-wider text-text-tertiary truncate">
                Focus Views
              </span>
              <div className="flex items-center gap-1">
                <button
                  type="button"
                  onClick={toggleExpanded}
                  title="Collapse Focus Sidebar"
                  aria-label="Collapse Focus Sidebar"
                  className="hidden lg:flex items-center justify-center size-7 rounded-lg text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer"
                >
                  <PanelLeftClose className="size-4" />
                </button>
                {onCloseMobile && (
                  <button
                    type="button"
                    onClick={() => {
                      focusSfx.playSwoosh('left');
                      onCloseMobile();
                    }}
                    title="Close Menu"
                    className="lg:hidden flex items-center justify-center size-7 rounded-lg text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer"
                  >
                    <X className="size-4" />
                  </button>
                )}
              </div>
            </div>
          ) : (
            <button
              type="button"
              onClick={toggleExpanded}
              title="Expand Focus Sidebar"
              aria-label="Expand Focus Sidebar"
              className="w-full flex items-center justify-center h-8 rounded-lg text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer"
            >
              <PanelLeftOpen className="size-4" />
            </button>
          )}
        </div>

        {/* Navigation Views */}
        <div className="flex-1 overflow-y-auto p-2 flex flex-col gap-1">
          {NAV_ITEMS.map((item) => {
            const Icon = item.icon;
            const active = activeView === item.id;
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => {
                  onSelectView(item.id);
                  onCloseMobile?.();
                }}
                title={!showExpanded ? item.label : undefined}
                className={cx(
                  'td-pressable flex items-center gap-2.5 rounded-xl px-2.5 py-2 text-xs font-medium cursor-pointer transition-colors',
                  active
                    ? 'bg-violet-500/14 text-text-primary border border-violet-500/30'
                    : 'text-text-secondary hover:bg-background-secondary-default hover:text-text-primary border border-transparent',
                  !showExpanded && 'justify-center px-0'
                )}
              >
                <Icon className={cx('size-4 shrink-0', active ? 'text-violet-400' : item.iconColor)} />
                {showExpanded && <span className="truncate flex-1 text-left">{item.label}</span>}
                {showExpanded && item.id === 'shield' && settings.strictMode && (
                  <span className="td-badge-enter rounded-full bg-rose-500/15 border border-rose-500/30 px-1.5 py-0.5 text-[9px] font-bold uppercase text-rose-400">
                    Strict
                  </span>
                )}
              </button>
            );
          })}

          {/* Pinned Timers Quick Launch */}
          {showExpanded && (
            <div className="mt-4 pt-3 border-t border-separator-border">
              <div className="flex items-center justify-between px-2 mb-2">
                <span className="text-[10px] font-semibold uppercase tracking-wider text-text-tertiary">
                  Quick Timers
                </span>
                <button
                  type="button"
                  onClick={() => {
                    focusSfx.playPop(true);
                    onNewTimer();
                  }}
                  title="New Custom Timer"
                  className="td-pressable flex size-5 items-center justify-center rounded-md text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default cursor-pointer"
                >
                  <Plus className="size-3.5" />
                </button>
              </div>

              <div className="flex flex-col gap-1">
                {timers.slice(0, 6).map((timer) => {
                  const selected = activeTimer?.id === timer.id;
                  return (
                    <div
                      key={timer.id}
                      className={cx(
                        'group flex items-center justify-between gap-2 rounded-xl px-2 py-1.5 transition-colors',
                        selected
                          ? 'bg-background-secondary-default border border-border-button-default'
                          : 'hover:bg-background-secondary-default/70 border border-transparent'
                      )}
                    >
                      <button
                        type="button"
                        onClick={() => {
                          onSelectView('timers');
                          onCloseMobile?.();
                        }}
                        className="flex min-w-0 flex-1 items-center gap-2 text-left cursor-pointer"
                      >
                        <FocusTimerAvatar
                          icon={timer.icon}
                          monogram={timer.monogram}
                          color={timer.color}
                          size="sm"
                        />
                        <div className="min-w-0 flex-1">
                          <div className="truncate text-xs font-medium text-text-primary">
                            {timer.name}
                          </div>
                          <div className="text-[10px] text-text-tertiary tabular-nums">
                            {timer.mode === 'stopwatch'
                              ? 'Stopwatch'
                              : `${timer.defaultMinutes}m ${timer.mode === 'flowtime' ? 'Flow' : 'Pomo'}`}
                          </div>
                        </div>
                      </button>
                      <button
                        type="button"
                        onClick={() => handleLaunchTimer(timer)}
                        title={`Start ${timer.name}`}
                        className="td-pressable flex size-6 shrink-0 items-center justify-center rounded-full bg-violet-500/15 text-violet-400 hover:bg-violet-500 hover:text-white transition-colors cursor-pointer"
                      >
                        <Play className="size-3 fill-current ml-0.5" />
                      </button>
                    </div>
                  );
                })}
              </div>
            </div>
          )}
        </div>

        {/* Bottom Daily Goal & UI Sound Toggle */}
        {showExpanded && (
          <div className="p-3 border-t border-separator-border flex flex-col gap-2.5 shrink-0">
            <div className="rounded-xl border border-separator-border bg-background-secondary-default/65 p-2.5">
              <div className="flex items-center justify-between text-[11px] mb-1.5">
                <span className="font-medium text-text-secondary">Daily Goal</span>
                <span className="font-mono font-semibold text-text-primary tabular-nums">
                  {formatDurationHuman(todayMinutes)} / {formatDurationHuman(settings.dailyGoalMinutes)}
                </span>
              </div>
              <Meter
                aria-label="Daily focus goal"
                value={goalPct}
                tone={goalPct >= 100 ? 'success' : 'accent'}
                showValueLabel={false}
              />
              <div className="mt-1.5 flex items-center justify-between text-[10px] text-text-tertiary">
                <span>{streakDays}d streak</span>
                <span className="tabular-nums">{goalPct}%</span>
              </div>
            </div>

            <button
              type="button"
              onClick={() => {
                const next = !settings.uiSfxEnabled;
                focusSfx.setEnabled(next);
                if (next) focusSfx.playPop(true);
                void updateSettings({ uiSfxEnabled: next });
              }}
              className="td-pressable flex items-center justify-between rounded-xl border border-separator-border px-2.5 py-2 text-xs text-text-secondary hover:text-text-primary hover:bg-background-secondary-default cursor-pointer"
            >
              <span className="flex items-center gap-2">
                {settings.uiSfxEnabled ? (
                  <Volume2 className="size-3.5 text-violet-400" />
                ) : (
                  <VolumeX className="size-3.5 text-text-tertiary" />
                )}
                <span>UI Micro-SFX</span>
              </span>
              <span className="text-[10px] font-semibold uppercase text-text-tertiary">
                {settings.uiSfxEnabled ? 'On' : 'Muted'}
              </span>
            </button>
          </div>
        )}
      </aside>
    </>
  );
};
