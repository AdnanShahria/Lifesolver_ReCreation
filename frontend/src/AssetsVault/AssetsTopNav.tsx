import React from 'react';
import {
  LayoutDashboard,
  PackageCheck,
  MapPin,
  ShieldCheck,
  Lock,
  Wrench,
  FileText,
  Bell,
  Menu,
  Plus,
  RefreshCw,
  FileDown
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
import type { AssetsTab } from './AssetsSidebar';

export interface AssetsTopNavProps {
  activeTab: AssetsTab;
  onSelectTab: (tab: AssetsTab) => void;
  onOpenMobileSidebar?: () => void;
  onAddAsset: () => void;
  onEvaluateAlerts: () => void;
  onExportPdf: () => void;
  unreadAlertsCount?: number;
}

interface TopNavItem {
  id: AssetsTab;
  label: string;
  icon: React.ElementType;
  inactiveIcon: string;
  activePill: string;
  activeText: string;
  activeIcon: string;
}

const TOP_NAV_ITEMS: TopNavItem[] = [
  {
    id: 'overview',
    label: 'Overview',
    icon: LayoutDashboard,
    inactiveIcon: 'text-sky-600/75 dark:text-sky-400/75',
    activePill: 'bg-sky-500/14 border border-sky-500/30 dark:bg-sky-400/18 dark:border-sky-400/35',
    activeText: 'text-sky-700 dark:text-sky-200',
    activeIcon: 'text-sky-600 dark:text-sky-300'
  },
  {
    id: 'inventory',
    label: 'Inventory',
    icon: PackageCheck,
    inactiveIcon: 'text-amber-600/75 dark:text-amber-400/75',
    activePill: 'bg-amber-500/14 border border-amber-500/30 dark:bg-amber-400/18 dark:border-amber-400/35',
    activeText: 'text-amber-700 dark:text-amber-200',
    activeIcon: 'text-amber-600 dark:text-amber-300'
  },
  {
    id: 'locations',
    label: 'Locations',
    icon: MapPin,
    inactiveIcon: 'text-orange-600/75 dark:text-orange-400/75',
    activePill: 'bg-orange-500/14 border border-orange-500/30 dark:bg-orange-400/18 dark:border-orange-400/35',
    activeText: 'text-orange-700 dark:text-orange-200',
    activeIcon: 'text-orange-600 dark:text-orange-300'
  },
  {
    id: 'warranties',
    label: 'Warranties',
    icon: ShieldCheck,
    inactiveIcon: 'text-emerald-600/75 dark:text-emerald-400/75',
    activePill: 'bg-emerald-500/14 border border-emerald-500/30 dark:bg-emerald-400/18 dark:border-emerald-400/35',
    activeText: 'text-emerald-700 dark:text-emerald-200',
    activeIcon: 'text-emerald-600 dark:text-emerald-300'
  },
  {
    id: 'vault',
    label: 'Vault',
    icon: Lock,
    inactiveIcon: 'text-violet-600/75 dark:text-violet-400/75',
    activePill: 'bg-violet-500/14 border border-violet-500/30 dark:bg-violet-400/18 dark:border-violet-400/35',
    activeText: 'text-violet-700 dark:text-violet-200',
    activeIcon: 'text-violet-600 dark:text-violet-300'
  },
  {
    id: 'maintenance',
    label: 'Maintenance',
    icon: Wrench,
    inactiveIcon: 'text-cyan-600/75 dark:text-cyan-400/75',
    activePill: 'bg-cyan-500/14 border border-cyan-500/30 dark:bg-cyan-400/18 dark:border-cyan-400/35',
    activeText: 'text-cyan-700 dark:text-cyan-200',
    activeIcon: 'text-cyan-600 dark:text-cyan-300'
  },
  {
    id: 'insurance',
    label: 'Insurance',
    icon: FileText,
    inactiveIcon: 'text-indigo-600/75 dark:text-indigo-400/75',
    activePill: 'bg-indigo-500/14 border border-indigo-500/30 dark:bg-indigo-400/18 dark:border-indigo-400/35',
    activeText: 'text-indigo-700 dark:text-indigo-200',
    activeIcon: 'text-indigo-600 dark:text-indigo-300'
  },
  {
    id: 'alerts',
    label: 'Alerts',
    icon: Bell,
    inactiveIcon: 'text-rose-600/75 dark:text-rose-400/75',
    activePill: 'bg-rose-500/14 border border-rose-500/30 dark:bg-rose-400/18 dark:border-rose-400/35',
    activeText: 'text-rose-700 dark:text-rose-200',
    activeIcon: 'text-rose-600 dark:text-rose-300'
  }
];

export const AssetsTopNav: React.FC<AssetsTopNavProps> = ({
  activeTab,
  onSelectTab,
  onOpenMobileSidebar,
  onAddAsset,
  onEvaluateAlerts,
  onExportPdf,
  unreadAlertsCount = 0
}) => {
  return (
    <div className="shrink-0 flex items-center justify-between gap-2 px-3 py-2.5 border-b border-separator-border bg-background-primary-default/90 backdrop-blur-md">
      <div className="flex items-center gap-1.5 min-w-0 flex-1 overflow-x-auto no-scrollbar">
        {onOpenMobileSidebar && (
          <button
            type="button"
            onClick={onOpenMobileSidebar}
            aria-label="Open Assets Views"
            className="md:hidden shrink-0 inline-flex items-center justify-center size-8 rounded-xl border border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary cursor-pointer"
          >
            <Menu className="size-4" />
          </button>
        )}

        <div className="inline-flex items-center gap-1 rounded-full border border-separator-border bg-background-secondary-default/70 p-1">
          {TOP_NAV_ITEMS.map((item) => {
            const Icon = item.icon;
            const active = activeTab === item.id;
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => onSelectTab(item.id)}
                className={cx(
                  'shrink-0 inline-flex items-center gap-1.5 rounded-full px-3 py-1.5 text-xs font-semibold transition-all cursor-pointer td-pressable',
                  active
                    ? cx(item.activePill, item.activeText, 'shadow-2xs')
                    : 'border border-transparent text-text-secondary hover:text-text-primary hover:bg-background-primary-default/60'
                )}
              >
                <Icon className={cx('size-3.5 shrink-0', active ? item.activeIcon : item.inactiveIcon)} />
                <span>{item.label}</span>
                {item.id === 'alerts' && unreadAlertsCount > 0 && (
                  <span className="rounded-full bg-rose-500 px-1.5 py-0.2 text-[10px] font-mono text-white tabular-nums">
                    {unreadAlertsCount}
                  </span>
                )}
              </button>
            );
          })}
        </div>
      </div>

      {/* Compact Right Toolbar Actions */}
      <div className="flex items-center gap-1.5 shrink-0">
        <button
          type="button"
          onClick={onEvaluateAlerts}
          title="Run Alert Check"
          aria-label="Run Alert Check"
          className="inline-flex size-8 items-center justify-center rounded-full border border-border-button-default bg-background-primary-default text-text-secondary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer td-pressable"
        >
          <RefreshCw className="size-3.5" />
        </button>
        <button
          type="button"
          onClick={onExportPdf}
          title="Export Insurance PDF"
          aria-label="Export Insurance PDF"
          className="inline-flex size-8 items-center justify-center rounded-full border border-border-button-default bg-background-primary-default text-text-secondary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer td-pressable"
        >
          <FileDown className="size-3.5" />
        </button>
        <MagneticButton
          type="button"
          onClick={onAddAsset}
          className="inline-flex items-center gap-1.5 rounded-full bg-cyan-600 px-3.5 py-1.5 text-xs font-semibold text-white shadow-sm hover:bg-cyan-700 transition-colors cursor-pointer"
        >
          <Plus className="size-3.5" />
          <span className="hidden sm:inline">Add</span>
        </MagneticButton>
      </div>
    </div>
  );
};
