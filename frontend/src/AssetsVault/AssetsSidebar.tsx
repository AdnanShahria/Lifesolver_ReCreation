import React, { useState } from 'react';
import {
  LayoutDashboard,
  PackageCheck,
  MapPin,
  ShieldCheck,
  Lock,
  Wrench,
  FileText,
  Bell,
  PanelLeftClose,
  PanelLeftOpen,
  X
} from 'lucide-react';
import { cx } from '@/utils/cx';

export type AssetsTab =
  | 'overview'
  | 'inventory'
  | 'locations'
  | 'warranties'
  | 'vault'
  | 'maintenance'
  | 'insurance'
  | 'alerts';

export interface AssetsSidebarProps {
  activeTab: AssetsTab;
  onSelectTab: (tab: AssetsTab) => void;
  unreadAlertsCount?: number;
  expiringCount?: number;
  isMobileOpen?: boolean;
  onCloseMobile?: () => void;
}

const STORAGE_KEY = 'lifesolver_assets_sidebar_expanded';

interface NavItemConfig {
  id: AssetsTab;
  label: string;
  icon: React.ElementType;
  iconColor: string;
}

export const ASSETS_NAV_ITEMS: NavItemConfig[] = [
  { id: 'overview', label: 'Overview', icon: LayoutDashboard, iconColor: 'text-sky-500' },
  { id: 'inventory', label: 'Inventory', icon: PackageCheck, iconColor: 'text-amber-500' },
  { id: 'locations', label: 'Locations', icon: MapPin, iconColor: 'text-orange-500' },
  { id: 'warranties', label: 'Warranties', icon: ShieldCheck, iconColor: 'text-emerald-500' },
  { id: 'vault', label: 'Vault', icon: Lock, iconColor: 'text-violet-500' },
  { id: 'maintenance', label: 'Maintenance', icon: Wrench, iconColor: 'text-cyan-500' },
  { id: 'insurance', label: 'Insurance', icon: FileText, iconColor: 'text-indigo-500' },
  { id: 'alerts', label: 'Alerts', icon: Bell, iconColor: 'text-rose-500' }
];

export const AssetsSidebar: React.FC<AssetsSidebarProps> = ({
  activeTab,
  onSelectTab,
  unreadAlertsCount = 0,
  expiringCount = 0,
  isMobileOpen = false,
  onCloseMobile
}) => {
  const [isExpanded, setIsExpanded] = useState<boolean>(() => {
    if (typeof window === 'undefined') return true;
    const saved = window.localStorage.getItem(STORAGE_KEY);
    if (saved !== null) return saved === 'true';
    return window.innerWidth >= 1024;
  });

  const toggleExpanded = () => {
    setIsExpanded((prev) => {
      const next = !prev;
      if (typeof window !== 'undefined') {
        window.localStorage.setItem(STORAGE_KEY, String(next));
      }
      return next;
    });
  };

  const showExpanded = isExpanded || isMobileOpen;

  return (
    <>
      {isMobileOpen && (
        <div
          onClick={onCloseMobile}
          className="fixed inset-0 bg-black/40 z-30 md:hidden"
        />
      )}

      <aside
        aria-label="Assets Views"
        className={cx(
          'fixed top-0 bottom-0 left-0 z-50 w-[84vw] max-w-xs shrink-0 flex flex-col select-none font-sans bg-background-primary-default text-text-primary border-r border-separator-border transition-[transform,width] duration-200 md:static md:z-20',
          isExpanded ? 'md:w-52 lg:w-60' : 'md:w-14',
          isMobileOpen ? 'translate-x-0' : '-translate-x-full md:translate-x-0'
        )}
      >
        {/* Top Header */}
        <div className="p-2.5 border-b border-separator-border shrink-0">
          {showExpanded ? (
            <div className="flex items-center justify-between px-1.5 h-8">
              <span className="text-[11px] font-semibold uppercase tracking-wider text-text-tertiary truncate">
                Assets Views
              </span>

              <div className="flex items-center gap-1">
                <button
                  type="button"
                  onClick={toggleExpanded}
                  title="Collapse Assets Sidebar"
                  aria-label="Collapse Assets Sidebar"
                  className="hidden md:flex items-center justify-center size-7 rounded-lg text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer"
                >
                  <PanelLeftClose className="size-4" />
                </button>

                {onCloseMobile && (
                  <button
                    type="button"
                    onClick={onCloseMobile}
                    title="Close Assets Views"
                    aria-label="Close Assets Views"
                    className="md:hidden flex items-center justify-center size-7 rounded-lg text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer"
                  >
                    <X className="size-4" />
                  </button>
                )}
              </div>
            </div>
          ) : (
            <div className="flex justify-center h-8 items-center">
              <button
                type="button"
                onClick={toggleExpanded}
                title="Expand Assets Sidebar"
                aria-label="Expand Assets Sidebar"
                className="flex items-center justify-center size-8 rounded-lg text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer"
              >
                <PanelLeftOpen className="size-4" />
              </button>
            </div>
          )}
        </div>

        {/* Vertical Navigation List */}
        <nav className="flex-1 overflow-y-auto overflow-x-hidden p-2 space-y-1 custom-scrollbar">
          {ASSETS_NAV_ITEMS.map((item) => {
            const Icon = item.icon;
            const isSelected = activeTab === item.id;
            const badgeCount =
              item.id === 'alerts'
                ? unreadAlertsCount
                : item.id === 'warranties'
                  ? expiringCount
                  : 0;

            return (
              <button
                key={item.id}
                type="button"
                onClick={() => {
                  onSelectTab(item.id);
                  onCloseMobile?.();
                }}
                title={!showExpanded ? item.label : undefined}
                className={cx(
                  'w-full flex items-center rounded-xl transition-colors cursor-pointer',
                  showExpanded ? 'px-2.5 py-2 gap-2.5 justify-between' : 'justify-center py-2.5',
                  isSelected
                    ? 'bg-background-secondary-default text-text-primary font-semibold shadow-2xs border border-border-button-default/60'
                    : 'text-text-secondary hover:bg-background-secondary-default/70 hover:text-text-primary border border-transparent'
                )}
              >
                <span className="flex items-center gap-2.5 min-w-0">
                  <Icon
                    className={cx(
                      'size-4 shrink-0',
                      isSelected ? item.iconColor : 'text-text-tertiary'
                    )}
                  />
                  {showExpanded && (
                    <span className="text-[13px] truncate">{item.label}</span>
                  )}
                </span>

                {showExpanded && badgeCount > 0 && (
                  <span
                    className={cx(
                      'rounded-full px-1.5 py-0.5 text-[10px] font-mono font-semibold tabular-nums',
                      item.id === 'alerts'
                        ? 'bg-rose-500/15 text-rose-600 dark:text-rose-400'
                        : 'bg-amber-500/15 text-amber-600 dark:text-amber-400'
                    )}
                  >
                    {badgeCount}
                  </span>
                )}
              </button>
            );
          })}
        </nav>
      </aside>
    </>
  );
};
