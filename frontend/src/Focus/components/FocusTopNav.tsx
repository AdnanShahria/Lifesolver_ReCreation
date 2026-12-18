import React from 'react';
import { motion } from 'motion/react';
import {
  BarChart3,
  Clock,
  Flame,
  History,
  Maximize2,
  Menu,
  PictureInPicture2,
  Plus,
  Settings,
  ShieldCheck,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { Button } from '@/components/base/buttons/button';
import { useFocusEngine } from '../context/FocusContext';
import type { FocusViewTab } from '../types';

export interface FocusTopNavProps {
  activeView: FocusViewTab;
  onSelectView: (view: FocusViewTab) => void;
  onOpenMobileSidebar: () => void;
  onNewTimer: () => void;
}

const TOP_TABS: Array<{
  id: FocusViewTab;
  label: string;
  icon: React.ElementType;
  accentText: string;
}> = [
  { id: 'stage', label: 'Stage', icon: Clock, accentText: 'text-violet-400' },
  { id: 'timers', label: 'Timers', icon: Flame, accentText: 'text-amber-400' },
  { id: 'statistics', label: 'Stats', icon: BarChart3, accentText: 'text-indigo-400' },
  { id: 'records', label: 'Records', icon: History, accentText: 'text-cyan-400' },
  { id: 'shield', label: 'Shield', icon: ShieldCheck, accentText: 'text-emerald-400' },
  { id: 'settings', label: 'Settings', icon: Settings, accentText: 'text-zinc-400' },
];

export const FocusTopNav: React.FC<FocusTopNavProps> = ({
  activeView,
  onSelectView,
  onOpenMobileSidebar,
  onNewTimer,
}) => {
  const { openPipWindow, setZenFullscreen } = useFocusEngine();

  return (
    <header className="sticky top-0 z-20 flex items-center justify-between gap-3 border-b border-separator-border bg-background-primary-default/85 backdrop-blur-md px-3 sm:px-5 h-14 shrink-0">
      <div className="flex items-center gap-2 min-w-0">
        <button
          type="button"
          onClick={onOpenMobileSidebar}
          aria-label="Open Focus Sidebar"
          className="td-pressable lg:hidden flex size-9 items-center justify-center rounded-xl border border-border-button-default bg-background-secondary-default text-text-primary cursor-pointer"
        >
          <Menu className="size-4" />
        </button>

        {/* Horizontal Animated Pill Tabs */}
        <nav
          aria-label="Focus Navigation"
          className="flex items-center gap-1 overflow-x-auto no-scrollbar py-1"
        >
          {TOP_TABS.map((tab) => {
            const Icon = tab.icon;
            const active = activeView === tab.id;
            return (
              <button
                key={tab.id}
                type="button"
                onClick={() => onSelectView(tab.id)}
                className={cx(
                  'relative flex items-center gap-1.5 rounded-full px-3 py-1.5 text-xs font-medium whitespace-nowrap cursor-pointer transition-colors',
                  active ? 'text-text-primary' : 'text-text-secondary hover:text-text-primary'
                )}
              >
                {active && (
                  <motion.span
                    layoutId="ls-focus-top-pill"
                    transition={{ type: 'spring', stiffness: 420, damping: 32 }}
                    className="absolute inset-0 rounded-full bg-violet-500/16 border border-violet-500/35"
                  />
                )}
                <Icon className={cx('relative z-10 size-3.5', active ? tab.accentText : 'text-text-tertiary')} />
                <span className="relative z-10">{tab.label}</span>
              </button>
            );
          })}
        </nav>
      </div>

      {/* Right Utility Actions */}
      <div className="flex items-center gap-1.5 shrink-0">
        <button
          type="button"
          onClick={() => void openPipWindow()}
          title="Floating Window (PiP)"
          className="td-pressable hidden sm:flex size-8 items-center justify-center rounded-xl border border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary cursor-pointer"
        >
          <PictureInPicture2 className="size-3.5" />
        </button>
        <button
          type="button"
          onClick={() => setZenFullscreen(true)}
          title="Zen Full-Screen (F)"
          className="td-pressable hidden sm:flex size-8 items-center justify-center rounded-xl border border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary cursor-pointer"
        >
          <Maximize2 className="size-3.5" />
        </button>
        <Button size="small" onClick={onNewTimer}>
          <Plus className="size-3.5 mr-1" />
          <span className="hidden sm:inline">New Timer</span>
          <span className="sm:hidden">New</span>
        </Button>
      </div>
    </header>
  );
};
