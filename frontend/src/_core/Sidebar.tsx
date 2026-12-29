import React, { useState, useEffect, useRef } from 'react';
import { useNavigate, useLocation } from 'react-router-dom';
import { useAuth } from './AuthContext';
import { useTheme } from './ThemeContext';
import { useLanguage } from './LanguageContext';
import { useTour } from './tour/TourContext';
import { usePwa } from './pwa/PwaContext';
import { useOfflineSyncState } from './offline/syncQueue';
import { useQuery } from '@tanstack/react-query';
import { api } from './api';
import { prefetchRoute } from '../App';
import {
  LayoutGrid,
  CalendarClock,
  BrainCircuit,
  WalletCards,
  Activity,
  Timer,
  PackageCheck,
  Users,
  Sparkles,
  Settings,
  ShieldCheck,
  HelpCircle,
  Sun,
  Moon,
  PanelLeftClose,
  PanelLeftOpen,
  ChevronRight,
  ChevronsUpDown,
  Search,
  LogOut,
  User as UserIcon,
  Check,
  ExternalLink,
  Laptop,
  Download,
  CloudOff,
  RefreshCw,
  Compass,
  Languages,
  Smartphone
} from 'lucide-react';
import logoImg from '../assets/logo-192.png';

interface SidebarProps {
  currentVertical?:
    | 'dashboard'
    | 'planner'
    | 'mind'
    | 'finance'
    | 'health'
    | 'focus'
    | 'assets'
    | 'network'
    | 'copilot'
    | 'admin'
    | 'sysadmin'
    | 'settings'
    | 'support'
    | string;
  theme?: 'dark' | 'light';
  onToggleTheme?: () => void;
}

export const Sidebar: React.FC<SidebarProps> = ({
  currentVertical = 'dashboard',
  theme: propTheme,
  onToggleTheme: propToggleTheme
}) => {
  const navigate = useNavigate();
  const location = useLocation();
  const { user, subscription, logout, isAuthenticated } = useAuth();
  const { data: isAdminUser = false } = useQuery({
    queryKey: ['admin', 'me-check', user?.id ?? 'anon'],
    queryFn: async () => {
      try {
        const res = await api.get<{ isAdmin?: boolean }>('/api/admin/me');
        return Boolean(res?.isAdmin);
      } catch {
        return false;
      }
    },
    enabled: Boolean(isAuthenticated && user?.id),
    retry: false,
    staleTime: 1000 * 60 * 5,
  });
  const globalTheme = useTheme();
  const { language, setLanguage } = useLanguage();
  const { replayCurrentOrOverview } = useTour();
  const { canInstall, isStandalone, promptInstall } = usePwa();
  const { isOnline, pendingCount, isSyncing, syncNow } = useOfflineSyncState();
  const [avatarError, setAvatarError] = useState(false);

  useEffect(() => {
    setAvatarError(false);
  }, [user?.avatarUrl]);

  const userInitials = user?.name
    ? user.name.slice(0, 2).toUpperCase()
    : user?.email
      ? user.email.slice(0, 2).toUpperCase()
      : 'U';

  const planLabel =
    subscription?.planId === 'elite'
      ? 'Elite Plan'
      : subscription?.planId === 'pro'
        ? 'Pro Plan'
        : 'Free Plan';

  const theme = propTheme || globalTheme.theme;
  const onToggleTheme = propToggleTheme || globalTheme.toggleTheme;
  const isDark = theme === 'dark';

  // Sidebar expanded / collapsed state (persisted; auto-compact on tablet < 1024px unless toggled)
  const [isExpanded, setIsExpanded] = useState<boolean>(() => {
    const saved = localStorage.getItem('lifesolver_sidebar_expanded');
    if (saved !== null) return saved === 'true';
    return typeof window !== 'undefined' ? window.innerWidth >= 1024 : true;
  });

  // Mobile "More Apps" drawer state
  const [isMobileAppsOpen, setIsMobileAppsOpen] = useState(false);

  const toggleSidebarExpanded = () => {
    setIsExpanded((prev) => {
      const next = !prev;
      localStorage.setItem('lifesolver_sidebar_expanded', String(next));
      return next;
    });
  };

  // Popover menus
  const [userMenuOpen, setUserMenuOpen] = useState(false);
  const [workspaceMenuOpen, setWorkspaceMenuOpen] = useState(false);
  const [hoveredItemId, setHoveredItemId] = useState<string | null>(null);

  const userMenuRef = useRef<HTMLDivElement>(null);
  const workspaceMenuRef = useRef<HTMLDivElement>(null);

  // Close menus on outside click
  useEffect(() => {
    const handleClickOutside = (e: MouseEvent) => {
      if (userMenuRef.current && !userMenuRef.current.contains(e.target as Node)) {
        setUserMenuOpen(false);
      }
      if (workspaceMenuRef.current && !workspaceMenuRef.current.contains(e.target as Node)) {
        setWorkspaceMenuOpen(false);
      }
    };
    document.addEventListener('mousedown', handleClickOutside);
    const handleLanguageSwitch = (next: 'en' | 'bn') => {
    if (next === language) return;
    setLanguage(next);
    void api.put('/api/settings', { language: next }).catch(() => {});
  };

  return () => document.removeEventListener('mousedown', handleClickOutside);
  }, []);

  // Keyboard shortcut listener (Alt/Option + 1-9 for core verticals)
  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      const target = e.target as HTMLElement;
      if (
        target &&
        (target.tagName === 'INPUT' ||
          target.tagName === 'TEXTAREA' ||
          target.isContentEditable)
      ) {
        return;
      }

      if (e.altKey) {
        switch (e.key) {
          case '1':
            e.preventDefault();
            navigate('/dashboard');
            break;
          case '2':
            e.preventDefault();
            navigate('/planner');
            break;
          case '3':
            e.preventDefault();
            navigate('/mind');
            break;
          case '4':
            e.preventDefault();
            navigate('/finance');
            break;
          case '5':
            e.preventDefault();
            navigate('/health');
            break;
          case '6':
            e.preventDefault();
            navigate('/focus');
            break;
          case '7':
            e.preventDefault();
            navigate('/assets');
            break;
          case '8':
            e.preventDefault();
            navigate('/network');
            break;
          case '9':
            e.preventDefault();
            navigate('/copilot');
            break;
        }
      }
    };

    window.addEventListener('keydown', handleKeyDown);
    const handleLanguageSwitch = (next: 'en' | 'bn') => {
    if (next === language) return;
    setLanguage(next);
    void api.put('/api/settings', { language: next }).catch(() => {});
  };

  return () => window.removeEventListener('keydown', handleKeyDown);
  }, [navigate]);

  // ── 8 Core Verticals strictly mapped per lifesolver-recreation.md Section 22 ──
  const coreVerticals = [
    {
      id: 'planner',
      label: 'Planner',
      subtitle: 'Tasks, Calendar & Goals',
      icon: CalendarClock,
      path: '/planner',
      badge: 'Active',
      shortcutKey: 'Alt+2',
      accentColor: 'text-violet-600 dark:text-violet-400',
      activeBg: 'bg-violet-500/10 text-violet-700 border-violet-500/20 dark:text-violet-300'
    },
    {
      id: 'mind',
      label: 'Second Mind',
      subtitle: 'Notes, Study & Asset Docs',
      icon: BrainCircuit,
      path: '/mind',
      badge: null,
      shortcutKey: 'Alt+3',
      accentColor: 'text-indigo-600 dark:text-indigo-400',
      activeBg: 'bg-indigo-500/10 text-indigo-700 border-indigo-500/20 dark:text-indigo-300'
    },
    {
      id: 'finance',
      label: 'Finance',
      subtitle: 'Cash Ledgers & Budgets',
      icon: WalletCards,
      path: '/finance',
      badge: null,
      shortcutKey: 'Alt+4',
      accentColor: 'text-emerald-600 dark:text-emerald-400',
      activeBg: 'bg-emerald-500/10 text-emerald-700 border-emerald-500/20 dark:text-emerald-300'
    },
    {
      id: 'health',
      label: 'Health',
      subtitle: 'Habits, Gym & Vitals',
      icon: Activity,
      path: '/health',
      badge: null,
      shortcutKey: 'Alt+5',
      accentColor: 'text-rose-600 dark:text-rose-400',
      activeBg: 'bg-rose-500/10 text-rose-700 border-rose-500/20 dark:text-rose-300'
    },
    {
      id: 'focus',
      label: 'Focus',
      subtitle: 'Pomodoro & Edge Shield',
      icon: Timer,
      path: '/focus',
      badge: null,
      shortcutKey: 'Alt+6',
      accentColor: 'text-cyan-600 dark:text-cyan-400',
      activeBg: 'bg-cyan-500/10 text-cyan-700 border-cyan-500/20 dark:text-cyan-300'
    },
    {
      id: 'assets',
      label: 'Assets',
      subtitle: 'Inventory & Encrypted Vault',
      icon: PackageCheck,
      path: '/assets',
      badge: null,
      shortcutKey: 'Alt+7',
      accentColor: 'text-amber-600 dark:text-amber-400',
      activeBg: 'bg-amber-500/10 text-amber-700 border-amber-500/20 dark:text-amber-300'
    },
    {
      id: 'network',
      label: 'Network',
      subtitle: 'Personal CRM & Dates',
      icon: Users,
      path: '/network',
      badge: null,
      shortcutKey: 'Alt+8',
      accentColor: 'text-pink-600 dark:text-pink-400',
      activeBg: 'bg-pink-500/10 text-pink-700 border-pink-500/20 dark:text-pink-300'
    },
    {
      id: 'copilot',
      label: 'Orbit AI',
      subtitle: 'Orbit Assistant',
      icon: Sparkles,
      path: '/copilot',
      badge: 'AI',
      shortcutKey: 'Alt+9',
      accentColor: 'text-fuchsia-600 dark:text-fuchsia-400',
      activeBg: 'bg-fuchsia-500/10 text-fuchsia-700 border-fuchsia-500/20 dark:text-fuchsia-300'
    }
  ];

  // ── System & Utilities (SysAdmin strictly hidden from non-admin users) ──
  const systemItems = [
    ...(isAdminUser
      ? [{ id: 'admin', label: 'SysAdmin', icon: ShieldCheck, path: '/admin' }]
      : []),
    { id: 'settings', label: 'Settings', icon: Settings, path: '/settings' },
    { id: 'support', label: 'Support & Docs', icon: HelpCircle, path: '/support' }
  ];

  const isItemActive = (id: string, path: string) => {
    return id === currentVertical || location.pathname === path || (path !== '/' && location.pathname.startsWith(path));
  };

  const handleLanguageSwitch = (next: 'en' | 'bn') => {
    if (next === language) return;
    setLanguage(next);
    void api.put('/api/settings', { language: next }).catch(() => {});
  };

  return (
    <>
      <aside
        className={`hidden flex-col justify-between shrink-0 h-screen sticky top-0 z-30 select-none font-sans overflow-hidden transition-all duration-300 ease-in-out apple-sidebar-material md:flex ${
          isExpanded ? 'w-64' : 'w-18'
        } ${
          isDark ? 'text-zinc-100' : 'text-zinc-900'
        }`}
      >
        {/* ── Fixed Top Header Section ── */}
        <div className="p-3 shrink-0 space-y-2.5">
          {/* Workspace Switcher & Brand Header */}
          <div className="relative" ref={workspaceMenuRef}>
            <div
              onClick={() => {
                if (isExpanded) {
                  setWorkspaceMenuOpen(!workspaceMenuOpen);
                } else {
                  toggleSidebarExpanded();
                }
              }}
              className={`flex items-center rounded-2xl p-2 cursor-pointer transition-all ${
                isDark
                  ? 'hover:bg-white/6 border border-white/8 bg-white/2'
                  : 'hover:bg-white/90 border border-white/80 bg-white/60 shadow-[0_2px_8px_rgba(0,0,0,0.03)]'
              } ${isExpanded ? 'justify-between space-x-2.5' : 'justify-center'}`}
            >
              <div className="flex items-center space-x-2.5 min-w-0">
                {/* Fixed Image Logo from Assets */}
                <img
                  src={logoImg}
                  alt="LifeSolver"
                  className="rounded-2xl object-cover shrink-0 shadow-sm shadow-cyan-500/10 ring-1 ring-cyan-500/25 size-9 dark:ring-cyan-500/35"
                />

                {isExpanded && (
                  <div className="min-w-0 text-left animate-in fade-in duration-200">
                    <div className="flex items-center space-x-1.5">
                      <span className="text-sm font-bold tracking-tight text-zinc-900 truncate dark:text-white">
                        LifeSolver
                      </span>
                      <span className="px-1.5 py-0.2 rounded-md bg-violet-500/15 text-violet-700 text-[9px] font-mono font-bold border border-violet-500/30 dark:text-violet-300">
                        v3.2
                      </span>
                    </div>
                    <div className="text-[11px] text-zinc-500 truncate font-medium dark:text-zinc-400">
                      AI Command Center
                    </div>
                  </div>
                )}
              </div>

              {isExpanded && (
                <button
                  type="button"
                  onClick={(e) => {
                    e.stopPropagation();
                    toggleSidebarExpanded();
                  }}
                  title="Collapse Sidebar"
                  className="p-1 rounded-lg text-zinc-400 transition-colors hover:text-zinc-900 hover:bg-black/4 dark:hover:text-white dark:hover:bg-white/6"
                >
                  <PanelLeftClose className="size-3.5" />
                </button>
              )}
            </div>

            {/* Workspace Dropdown Popover */}
            {workspaceMenuOpen && isExpanded && (
              <div
                className={`absolute top-full left-0 mt-2 w-60 rounded-2xl p-2 shadow-2xl border z-50 animate-in fade-in zoom-in-95 ${
                  isDark
                    ? 'bg-[#18181b]/95 backdrop-blur-xl border-white/10 text-zinc-100 shadow-black/50'
                    : 'bg-white/95 backdrop-blur-xl border-black/8 text-zinc-900 shadow-xl'
                }`}
              >
                <div className="px-2.5 py-1.5 text-[10px] font-bold uppercase tracking-wider text-zinc-400">
                  Workspaces &amp; Plans
                </div>
                <div className="p-2 rounded-xl bg-violet-500/10 border border-violet-500/20 flex items-center justify-between mb-1">
                  <div className="flex items-center space-x-2">
                    <span className="rounded-full bg-violet-600 size-2" />
                    <span className="text-xs font-semibold">Personal Life OS</span>
                  </div>
                  <Check className="text-violet-600 size-3.5" />
                </div>
                <div className="px-2.5 py-2 text-[11px] text-zinc-500 border-t border-black/4 mt-1 flex items-center justify-between dark:text-zinc-400 dark:border-white/6">
                  <span>Cloudflare D1 Native</span>
                  <span className="font-mono text-[10px] text-emerald-600 font-semibold">Online</span>
                </div>
              </div>
            )}
          </div>

          {/* Search Trigger / Command Bar (Apple HIG) */}
          {isExpanded ? (
            <button
              type="button"
              onClick={() => navigate('/copilot')}
              className={`w-full flex items-center justify-between px-3 py-2 rounded-xl text-xs transition-all border ${
                isDark
                  ? 'bg-white/4 border-white/8 text-zinc-400 hover:text-white hover:border-white/[0.14]'
                  : 'bg-white/60 border-white/80 text-zinc-600 shadow-[0_1px_4px_rgba(0,0,0,0.03)] hover:bg-white/90 hover:text-zinc-950'
              }`}
            >
              <div className="flex items-center space-x-2">
                <Search className="text-violet-500 size-3.5" />
                <span className="font-medium">Command Palette...</span>
              </div>
              <kbd className="px-1.5 py-0.5 rounded-md bg-white/70 text-[10px] font-mono text-zinc-500 border border-black/6 shadow-[0_1px_1px_rgba(0,0,0,0.04)] dark:bg-zinc-800 dark:text-zinc-400 dark:border-white/8">
                ⌘K
              </kbd>
            </button>
          ) : (
            <div className="flex justify-center">
              <button
                type="button"
                onClick={toggleSidebarExpanded}
                title="Expand Sidebar"
                className="w-10 h-8 flex items-center justify-center rounded-xl text-zinc-500 transition-colors hover:text-zinc-950 hover:bg-black/4 dark:hover:text-white dark:hover:bg-white/6"
              >
                <PanelLeftOpen className="size-4" />
              </button>
            </div>
          )}
        </div>

        {/* ── Scrollable Middle Navigation Section (Custom Scrollbar, No Overlap) ── */}
        <div className="flex-1 overflow-y-auto overflow-x-hidden px-3 py-1 space-y-3 custom-scrollbar">
          {/* Section 1: Dashboard Home */}
          <div className="space-y-0.5">
            {(() => {
              const active = isItemActive('dashboard', '/dashboard');
              const handleLanguageSwitch = (next: 'en' | 'bn') => {
    if (next === language) return;
    setLanguage(next);
    void api.put('/api/settings', { language: next }).catch(() => {});
  };

  return (
                <div className="relative">
                  <button
                    type="button"
                    onClick={() => navigate('/dashboard')}
                    onMouseEnter={() => {
                      setHoveredItemId('dashboard');
                      prefetchRoute('/dashboard');
                    }}
                    onFocus={() => prefetchRoute('/dashboard')}
                    onMouseLeave={() => setHoveredItemId(null)}
                    className={`w-full min-h-10 flex items-center rounded-2xl px-3 py-2 text-xs transition-all relative group ${
                      active
                        ? isDark
                          ? 'bg-white/12 text-white font-bold shadow-xs border border-white/[0.14]'
                          : 'bg-white/90 text-zinc-950 font-bold shadow-[0_2px_8px_rgba(0,0,0,0.05),inset_0_1px_0_rgba(255,255,255,1)] border border-white/90'
                        : isDark
                        ? 'text-zinc-400 hover:text-zinc-100 hover:bg-white/5'
                        : 'text-zinc-700 font-medium hover:text-zinc-950 hover:bg-black/4'
                    } ${isExpanded ? 'justify-start space-x-3' : 'justify-center'}`}
                  >
                    <LayoutGrid
                      className={`shrink-0 transition-colors size-4 ${
                        active
                          ? 'text-violet-600 dark:text-violet-400'
                          : 'text-zinc-500 group-hover:text-zinc-900 dark:group-hover:text-white'
                      }`}
                    />
                    {isExpanded && <span className="truncate">Command Center</span>}
                  </button>

                  {/* Tooltip when collapsed */}
                  {!isExpanded && hoveredItemId === 'dashboard' && (
                    <div className="absolute left-18 top-1/2 -translate-y-1/2 px-3 py-1.5 bg-zinc-900 text-white text-xs font-semibold rounded-xl shadow-2xl z-50 whitespace-nowrap animate-in fade-in slide-in-from-left-2 pointer-events-none flex items-center space-x-2 border border-white/10">
                      <span>Command Center</span>
                      <span className="text-[10px] text-zinc-400 font-mono">(Alt+1)</span>
                    </div>
                  )}
                </div>
              );
            })()}
          </div>

          {/* Section 2: The 8 Core Verticals */}
          <div className="space-y-0.5">
            {isExpanded && (
              <div className="px-3 pb-1 text-[10px] font-bold uppercase tracking-widest text-zinc-400 dark:text-zinc-500">
                Core Verticals
              </div>
            )}

            {coreVerticals.map((v) => {
              const Icon = v.icon;
              const active = isItemActive(v.id, v.path);

              const handleLanguageSwitch = (next: 'en' | 'bn') => {
    if (next === language) return;
    setLanguage(next);
    void api.put('/api/settings', { language: next }).catch(() => {});
  };

  return (
                <div key={v.id} className="relative">
                  <button
                    type="button"
                    data-tour={`nav-${v.id}`}
                    onClick={() => navigate(v.path)}
                    onMouseEnter={() => {
                      setHoveredItemId(v.id);
                      prefetchRoute(v.path);
                    }}
                    onFocus={() => prefetchRoute(v.path)}
                    onMouseLeave={() => setHoveredItemId(null)}
                    className={`w-full min-h-10 flex items-center rounded-2xl px-3 py-2 text-xs transition-all relative group ${
                      active
                        ? isDark
                          ? 'bg-white/10 text-white font-bold shadow-xs border border-white/12'
                          : 'bg-white text-zinc-950 font-bold shadow-[0_1px_3px_rgba(0,0,0,0.06)] border border-black/8'
                        : isDark
                        ? 'text-zinc-400 hover:text-zinc-100 hover:bg-white/4'
                        : 'text-zinc-700 font-medium hover:text-zinc-950 hover:bg-black/4'
                    } ${isExpanded ? 'justify-between' : 'justify-center'}`}
                  >
                    <div className="flex items-center space-x-3 min-w-0">
                      <Icon
                        className={`shrink-0 transition-transform size-4 ${
                          active
                            ? v.accentColor
                            : 'text-zinc-500 group-hover:scale-105 group-hover:text-zinc-900 dark:group-hover:text-white'
                        }`}
                      />
                      {isExpanded && (
                        <div className="text-left min-w-0">
                          <span className="truncate block font-semibold leading-tight">{v.label}</span>
                        </div>
                      )}
                    </div>

                    {/* Clean Badges (NO numbers on the tab rows) */}
                    {isExpanded && v.badge && (
                      <span className="px-1.5 py-0.2 rounded-full bg-violet-100 text-violet-700 text-[10px] font-mono font-bold shrink-0 dark:bg-violet-900/40 dark:text-violet-300">
                        {v.badge}
                      </span>
                    )}
                  </button>

                  {/* Tooltip when collapsed */}
                  {!isExpanded && hoveredItemId === v.id && (
                    <div className="absolute left-18 top-1/2 -translate-y-1/2 px-3 py-1.5 bg-zinc-900 text-white text-xs font-semibold rounded-xl shadow-2xl z-50 whitespace-nowrap animate-in fade-in slide-in-from-left-2 pointer-events-none flex items-center space-x-2 border border-white/10">
                      <span>{v.label}</span>
                      <span className="text-[10px] text-zinc-400 font-normal">· {v.subtitle}</span>
                      <span className="text-[10px] text-zinc-400 font-mono">({v.shortcutKey})</span>
                    </div>
                  )}
                </div>
              );
            })}
          </div>

          {/* Section 3: System & Utilities */}
          <div className="pt-2 border-t border-black/6 space-y-0.5 dark:border-white/8">
            {isExpanded && (
              <div className="px-3 pb-1 text-[10px] font-bold uppercase tracking-widest text-zinc-400 dark:text-zinc-500">
                System
              </div>
            )}

            {systemItems.map((item) => {
              const Icon = item.icon;
              const active = isItemActive(item.id, item.path);

              const handleLanguageSwitch = (next: 'en' | 'bn') => {
    if (next === language) return;
    setLanguage(next);
    void api.put('/api/settings', { language: next }).catch(() => {});
  };

  return (
                <div key={item.id} className="relative">
                  <button
                    type="button"
                    data-tour={`nav-${item.id}`}
                    onClick={() => navigate(item.path)}
                    onMouseEnter={() => {
                      setHoveredItemId(item.id);
                      prefetchRoute(item.path);
                    }}
                    onFocus={() => prefetchRoute(item.path)}
                    onMouseLeave={() => setHoveredItemId(null)}
                    className={`w-full min-h-9.5 flex items-center rounded-2xl px-3 py-1.5 text-xs transition-colors ${
                      active
                        ? isDark
                          ? 'bg-white/8 text-white font-semibold'
                          : 'bg-white text-zinc-950 font-bold shadow-xs border border-black/8'
                        : isDark
                        ? 'text-zinc-400 hover:text-zinc-200 hover:bg-white/3'
                        : 'text-zinc-600 font-medium hover:text-zinc-950 hover:bg-black/4'
                    } ${isExpanded ? 'space-x-3 justify-start' : 'justify-center'}`}
                  >
                    <Icon className="shrink-0 text-zinc-500 size-4 group-hover:text-zinc-900 dark:group-hover:text-white" />
                    {isExpanded && <span>{item.label}</span>}
                  </button>

                  {!isExpanded && hoveredItemId === item.id && (
                    <div className="absolute left-18 top-1/2 -translate-y-1/2 px-3 py-1.5 bg-zinc-900 text-white text-xs font-semibold rounded-xl shadow-2xl z-50 whitespace-nowrap animate-in fade-in slide-in-from-left-2 pointer-events-none border border-white/10">
                      <span>{item.label}</span>
                    </div>
                  )}
                </div>
              );
            })}
          </div>
        </div>

        {/* ── Fixed Bottom Section: Sync Status, Install CTA, Theme & User Profile ── */}
        <div
          className={`p-3 shrink-0 border-t space-y-2.5 ${
            isDark ? 'border-white/8 bg-white/2' : 'border-black/5 bg-white/40'
          }`}
        >
          {/* Compact Offline / Sync Pill, Tutorial Guide, PWA Install & Android APK */}
          <div className="space-y-1.5">
            {(!isOnline || pendingCount > 0 || isSyncing) && (
              <button
                type="button"
                onClick={() => {
                  if (isOnline && pendingCount > 0) void syncNow();
                }}
                title={
                  !isOnline
                    ? 'Offline mode active — edits are saved locally'
                    : pendingCount > 0
                      ? 'Click to sync queued offline edits now'
                      : 'Syncing...'
                }
                className={`w-full flex items-center rounded-xl px-2.5 py-1.5 text-[11px] font-medium transition-colors ${
                  !isOnline
                    ? 'bg-amber-500/12 text-amber-400 border border-amber-500/25'
                    : 'bg-cyan-500/12 text-cyan-400 border border-cyan-500/25 hover:bg-cyan-500/20'
                } ${isExpanded ? 'justify-between' : 'justify-center'}`}
              >
                <span className="flex items-center gap-1.5 min-w-0">
                  {!isOnline ? (
                    <CloudOff className="size-3.5 shrink-0" />
                  ) : (
                    <RefreshCw className={`size-3.5 shrink-0 ${isSyncing ? 'animate-spin' : ''}`} />
                  )}
                  {isExpanded && (
                    <span className="truncate">
                      {!isOnline ? 'Offline' : isSyncing ? 'Syncing' : 'Pending Sync'}
                    </span>
                  )}
                </span>
                {isExpanded && pendingCount > 0 && (
                  <span className="rounded-full bg-white/10 px-1.5 py-0.5 text-[10px] font-mono tabular-nums">
                    {pendingCount}
                  </span>
                )}
              </button>
            )}

            <div className={`grid gap-1.5 ${isExpanded ? (canInstall && !isStandalone ? 'grid-cols-2' : 'grid-cols-2') : 'grid-cols-1'}`}>
              {canInstall && !isStandalone && (
                <button
                  type="button"
                  onClick={() => void promptInstall()}
                  title="Install LifeSolver App"
                  className={`col-span-full w-full flex items-center rounded-xl px-2.5 py-1.5 text-[11px] font-semibold transition-all cursor-pointer ${
                    isDark
                      ? 'bg-cyan-500/15 text-cyan-300 border border-cyan-400/30 hover:bg-cyan-500/25'
                      : 'bg-cyan-50 text-cyan-700 border border-cyan-200 hover:bg-cyan-100'
                  } justify-center gap-1.5`}
                >
                  <Download className="size-3.5 shrink-0" />
                  {isExpanded && <span>Install App</span>}
                </button>
              )}

              <a
                href="/api/system/download-apk"
                download="LifeSolver-latest.apk"
                data-tour="apk-download"
                title={language === 'bn' ? 'অ্যান্ড্রয়েড অ্যাপ ডাউনলোড (APK)' : 'Download Android App (APK)'}
                className={`flex items-center justify-center gap-1 rounded-xl px-2 py-1.5 text-[11px] font-semibold transition-all border ${
                  isDark
                    ? 'bg-emerald-500/12 text-emerald-300 border-emerald-500/25 hover:bg-emerald-500/20'
                    : 'bg-emerald-50 text-emerald-700 border-emerald-200 hover:bg-emerald-100'
                }`}
              >
                <Smartphone className="size-3.5 shrink-0" />
                {isExpanded && <span className="truncate">APK</span>}
              </a>

              <button
                type="button"
                data-tour="tour-replay"
                onClick={replayCurrentOrOverview}
                title={language === 'bn' ? 'টিউটোরিয়াল গাইড চালু করুন' : 'Start Guided Tutorial'}
                className={`flex items-center justify-center gap-1 rounded-xl px-2 py-1.5 text-[11px] font-semibold transition-all border cursor-pointer ${
                  isDark
                    ? 'bg-violet-500/12 text-violet-300 border-violet-500/25 hover:bg-violet-500/20'
                    : 'bg-violet-50 text-violet-700 border-violet-200 hover:bg-violet-100'
                }`}
              >
                <Compass className="size-3.5 shrink-0" />
                {isExpanded && <span className="truncate">{language === 'bn' ? 'গাইড' : 'Guide'}</span>}
              </button>
            </div>
          </div>

          {/* Segmented Theme & Language Controls */}
          <div data-tour="sidebar-preferences" className={`flex items-center gap-1.5 ${isExpanded ? 'flex-row' : 'flex-col'}`}>
            <div
              data-tour="theme-toggle"
              className={`flex items-center rounded-2xl p-1 transition-all ${
                isExpanded ? 'flex-1' : 'w-full'
              } ${
                isDark
                  ? 'bg-zinc-900/80 border border-white/8'
                  : 'bg-black/4 border border-black/4'
              }`}
            >
              <button
                type="button"
                onClick={() => {
                  if (isDark) onToggleTheme();
                }}
                title="Switch to Light Mode"
                className={`flex-1 min-h-7.5 flex items-center justify-center rounded-xl text-[11px] font-semibold transition-all ${
                  !isDark
                    ? 'bg-white text-zinc-950 shadow-[0_2px_6px_rgba(0,0,0,0.08),inset_0_0.5px_0_rgba(255,255,255,1)] font-bold'
                    : 'text-zinc-400 hover:text-white'
                }`}
              >
                <Sun className="text-amber-500 size-3.5" />
              </button>
              <button
                type="button"
                onClick={() => {
                  if (!isDark) onToggleTheme();
                }}
                title="Switch to Dark Mode"
                className={`flex-1 min-h-7.5 flex items-center justify-center rounded-xl text-[11px] font-semibold transition-all ${
                  isDark
                    ? 'bg-zinc-800 text-white shadow-xs border border-white/8'
                    : 'text-zinc-600 hover:text-zinc-950'
                }`}
              >
                <Moon className="text-cyan-400 size-3.5" />
              </button>
            </div>

            {/* Compact Language Switcher (EN | বাংলা) */}
            <div
              data-tour="lang-toggle"
              className={`flex items-center rounded-2xl p-1 transition-all ${
                isExpanded ? 'shrink-0' : 'w-full'
              } ${
                isDark
                  ? 'bg-zinc-900/80 border border-white/8'
                  : 'bg-black/4 border border-black/4'
              }`}
            >
              {isExpanded ? (
                <>
                  <button
                    type="button"
                    onClick={() => handleLanguageSwitch('en')}
                    title="English"
                    className={`min-h-7.5 px-2 flex items-center justify-center rounded-xl text-[10.5px] font-bold transition-all cursor-pointer ${
                      language === 'en'
                        ? isDark
                          ? 'bg-zinc-800 text-white shadow-xs border border-white/8'
                          : 'bg-white text-zinc-950 shadow-xs'
                        : isDark
                          ? 'text-zinc-400 hover:text-white'
                          : 'text-zinc-600 hover:text-zinc-950'
                    }`}
                  >
                    EN
                  </button>
                  <button
                    type="button"
                    onClick={() => handleLanguageSwitch('bn')}
                    title="বাংলা (Bengali)"
                    className={`min-h-7.5 px-2 flex items-center justify-center rounded-xl text-[10.5px] font-bold transition-all cursor-pointer ${
                      language === 'bn'
                        ? isDark
                          ? 'bg-zinc-800 text-white shadow-xs border border-white/8'
                          : 'bg-white text-zinc-950 shadow-xs'
                        : isDark
                          ? 'text-zinc-400 hover:text-white'
                          : 'text-zinc-600 hover:text-zinc-950'
                    }`}
                  >
                    বাং
                  </button>
                </>
              ) : (
                <button
                  type="button"
                  onClick={() => handleLanguageSwitch(language === 'en' ? 'bn' : 'en')}
                  title={language === 'en' ? 'Switch to বাংলা' : 'Switch to English'}
                  className="w-full min-h-7.5 flex items-center justify-center rounded-xl text-[10px] font-bold cursor-pointer hover:bg-white/10"
                >
                  <Languages className="size-3.5 text-violet-400" />
                </button>
              )}
            </div>
          </div>

          {/* User Profile Card with Popover */}
          <div className="relative" ref={userMenuRef}>
            <button
              type="button"
              onClick={() => setUserMenuOpen(!userMenuOpen)}
              className={`w-full min-h-11 flex items-center rounded-2xl p-2 transition-all cursor-pointer ${
                isDark
                  ? 'hover:bg-white/6 border border-transparent'
                  : 'hover:bg-white/90 border border-white/80 bg-white/60 shadow-[0_1px_4px_rgba(0,0,0,0.03)]'
              } ${isExpanded ? 'justify-between space-x-2.5' : 'justify-center'}`}
            >
              <div className="flex items-center space-x-2.5 min-w-0">
                {/* User Avatar */}
                <div className="rounded-full overflow-hidden bg-linear-to-br from-violet-600 to-indigo-600 flex items-center justify-center text-xs font-bold text-white shrink-0 shadow-sm ring-2 ring-violet-500/20 size-8">
                  {user?.avatarUrl && !avatarError ? (
                    <img
                      src={user.avatarUrl}
                      alt={user?.name || 'User avatar'}
                      referrerPolicy="no-referrer"
                      onError={() => setAvatarError(true)}
                      className="size-full object-cover"
                    />
                  ) : (
                    <span>{userInitials}</span>
                  )}
                </div>

                {isExpanded && (
                  <div className="text-left min-w-0">
                    <div className="text-xs font-bold truncate text-zinc-900 dark:text-white">
                      {user?.name || 'Account'}
                    </div>
                    <div className="text-[10px] text-zinc-500 truncate font-medium dark:text-zinc-400">
                      {user?.email || ''}
                    </div>
                  </div>
                )}
              </div>

              {isExpanded && <ChevronsUpDown className="text-zinc-400 size-3.5" />}
            </button>

            {/* Apple Floating Popover Menu */}
            {userMenuOpen && (
              <div
                className={`absolute bottom-full left-0 mb-2 w-64 rounded-3xl p-2.5 shadow-2xl border z-50 animate-in fade-in zoom-in-95 font-sans ${
                  isDark
                    ? 'bg-[#18181b]/95 backdrop-blur-2xl border-white/10 text-zinc-100 shadow-black/50'
                    : 'bg-white/95 backdrop-blur-2xl border-black/8 text-zinc-900 shadow-2xl'
                }`}
              >
                {/* User Info Header */}
                <div className="px-3 py-2 border-b border-black/6 mb-1.5 dark:border-white/8">
                  <div className="text-xs font-bold text-zinc-900 dark:text-white">
                    {user?.name || 'Account'}
                  </div>
                  <div className="text-[11px] text-zinc-500 truncate dark:text-zinc-400">
                    {user?.email || ''}
                  </div>
                  <span className="inline-block mt-1 px-2 py-0.5 rounded-full bg-emerald-500/10 text-emerald-700 text-[10px] font-bold border border-emerald-500/20 dark:text-emerald-300">
                    {planLabel}
                  </span>
                </div>

                {/* Popover Actions */}
                <div className="space-y-0.5">
                  <button
                    type="button"
                    onClick={() => {
                      setUserMenuOpen(false);
                      navigate('/settings');
                    }}
                    className="w-full text-left px-3 py-2 rounded-xl text-xs font-medium flex items-center space-x-2 transition-colors hover:bg-black/4 dark:hover:bg-white/6"
                  >
                    <Settings className="text-zinc-500 size-3.5" />
                    <span>Account Settings</span>
                  </button>

                  <button
                    type="button"
                    onClick={() => {
                      setUserMenuOpen(false);
                      navigate('/support');
                    }}
                    className="w-full text-left px-3 py-2 rounded-xl text-xs font-medium flex items-center space-x-2 transition-colors hover:bg-black/4 dark:hover:bg-white/6"
                  >
                    <HelpCircle className="text-zinc-500 size-3.5" />
                    <span>Help &amp; Documentation</span>
                  </button>

                  <div className="h-px my-1 bg-black/6 dark:border-white/8" />

                  <button
                    type="button"
                    onClick={() => {
                      setUserMenuOpen(false);
                      logout();
                      navigate('/');
                    }}
                    className="w-full text-left px-3 py-2 rounded-xl text-xs font-semibold text-red-600 flex items-center space-x-2 transition-colors dark:text-red-400 hover:bg-red-50 dark:hover:bg-red-950/30"
                  >
                    <LogOut className="size-3.5" />
                    <span>Sign Out</span>
                  </button>
                </div>
              </div>
            )}
          </div>
        </div>
      </aside>

      {/* ── Mobile Bottom Adaptive Navigation Dock (< 768px) ── */}
      <nav
        aria-label="Mobile Navigation"
        className="md:hidden fixed inset-x-0 bottom-0 z-40 border-t border-separator-border bg-background-primary-default/90 backdrop-blur-xl px-2 py-1.5 pb-[max(0.375rem,env(safe-area-inset-bottom))]"
      >
        <div className="grid grid-cols-5 items-center gap-1">
          {[
            { id: 'dashboard', label: 'Home', icon: LayoutGrid, path: '/dashboard' },
            { id: 'planner', label: 'Planner', icon: CalendarClock, path: '/planner' },
            { id: 'finance', label: 'Finance', icon: WalletCards, path: '/finance' },
            { id: 'copilot', label: 'Orbit AI', icon: Sparkles, path: '/copilot' }
          ].map((item) => {
            const Icon = item.icon;
            const active = isItemActive(item.id, item.path);
            const handleLanguageSwitch = (next: 'en' | 'bn') => {
    if (next === language) return;
    setLanguage(next);
    void api.put('/api/settings', { language: next }).catch(() => {});
  };

  return (
              <button
                key={item.id}
                type="button"
                onClick={() => navigate(item.path)}
                className={`flex flex-col items-center justify-center gap-0.5 rounded-xl py-1.5 text-[10px] font-semibold transition-colors ${
                  active
                    ? 'bg-accent-500/12 text-accent-600 dark:text-accent-400'
                    : 'text-text-secondary hover:text-text-primary'
                }`}
              >
                <Icon className="size-4" />
                <span className="truncate">{item.label}</span>
              </button>
            );
          })}

          <button
            type="button"
            onClick={() => setIsMobileAppsOpen(true)}
            className="flex flex-col items-center justify-center gap-0.5 rounded-xl py-1.5 text-[10px] font-semibold text-text-secondary transition-colors hover:text-text-primary"
          >
            <ChevronsUpDown className="size-4" />
            <span>Apps</span>
          </button>
        </div>
      </nav>

      {/* ── Mobile All-Verticals Sheet Drawer ── */}
      {isMobileAppsOpen && (
        <div
          className="md:hidden fixed inset-0 z-50 bg-black/45 backdrop-blur-xs flex items-end"
          onClick={() => setIsMobileAppsOpen(false)}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="w-full max-h-[82dvh] overflow-y-auto rounded-t-3xl border-t border-border-button-default bg-background-primary-default p-5 space-y-4 shadow-sidebar"
          >
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2.5">
                <img src={logoImg} alt="LifeSolver" className="rounded-xl object-cover size-8" />
                <div>
                  <div className="text-sm font-bold text-text-primary">LifeSolver OS</div>
                  <div className="text-[11px] text-text-secondary">Switch Vertical & Preferences</div>
                </div>
              </div>
              <div className="flex items-center gap-1.5">
                <button
                  type="button"
                  onClick={() => handleLanguageSwitch(language === 'en' ? 'bn' : 'en')}
                  className="inline-flex items-center rounded-xl border border-border-button-default bg-background-secondary-default px-2.5 py-1.5 text-xs font-bold text-text-primary"
                >
                  {language === 'en' ? 'বাংলা' : 'EN'}
                </button>
                <button
                  type="button"
                  onClick={onToggleTheme}
                  className="inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-1.5 text-xs font-semibold text-text-primary"
                >
                  {isDark ? <Sun className="text-amber-400 size-3.5" /> : <Moon className="text-indigo-500 size-3.5" />}
                  <span>{isDark ? 'Light' : 'Dark'}</span>
                </button>
              </div>
            </div>

            <div className="grid grid-cols-2 gap-2">
              <a
                href="/api/system/download-apk"
                download="LifeSolver-latest.apk"
                className="flex items-center justify-center gap-1.5 rounded-xl border border-emerald-500/30 bg-emerald-500/10 py-2 text-xs font-semibold text-emerald-600 dark:text-emerald-300"
              >
                <Smartphone className="size-3.5" />
                <span>Download APK</span>
              </a>
              <button
                type="button"
                onClick={() => {
                  setIsMobileAppsOpen(false);
                  replayCurrentOrOverview();
                }}
                className="flex items-center justify-center gap-1.5 rounded-xl border border-violet-500/30 bg-violet-500/10 py-2 text-xs font-semibold text-violet-600 dark:text-violet-300"
              >
                <Compass className="size-3.5" />
                <span>{language === 'bn' ? 'টিউটোরিয়াল' : 'Tutorial Guide'}</span>
              </button>
            </div>

            <div className="grid grid-cols-2 gap-2.5">
              {coreVerticals.map((v) => {
                const Icon = v.icon;
                const active = isItemActive(v.id, v.path);
                const handleLanguageSwitch = (next: 'en' | 'bn') => {
    if (next === language) return;
    setLanguage(next);
    void api.put('/api/settings', { language: next }).catch(() => {});
  };

  return (
                  <button
                    key={v.id}
                    type="button"
                    onClick={() => {
                      setIsMobileAppsOpen(false);
                      navigate(v.path);
                    }}
                    className={`flex items-center gap-2.5 rounded-2xl border p-3 text-left transition-all ${
                      active
                        ? 'border-accent-500 bg-accent-500/10 text-text-primary'
                        : 'border-border-button-default bg-background-secondary-default text-text-primary'
                    }`}
                  >
                    <Icon className={`shrink-0 size-4 ${v.accentColor}`} />
                    <div className="min-w-0">
                      <div className="text-xs font-bold truncate">{v.label}</div>
                      <div className="text-[10px] text-text-secondary truncate">{v.subtitle}</div>
                    </div>
                  </button>
                );
              })}
            </div>

            <div className={`grid gap-2 pt-2 border-t border-separator-border ${systemItems.length === 3 ? 'grid-cols-3' : 'grid-cols-2'}`}>
              {systemItems.map((sys) => {
                const Icon = sys.icon;
                const handleLanguageSwitch = (next: 'en' | 'bn') => {
    if (next === language) return;
    setLanguage(next);
    void api.put('/api/settings', { language: next }).catch(() => {});
  };

  return (
                  <button
                    key={sys.id}
                    type="button"
                    onClick={() => {
                      setIsMobileAppsOpen(false);
                      navigate(sys.path);
                    }}
                    className="flex items-center justify-center gap-1.5 rounded-xl border border-border-button-default bg-background-secondary-default py-2 text-xs font-medium text-text-secondary"
                  >
                    <Icon className="size-3.5" />
                    <span>{sys.label}</span>
                  </button>
                );
              })}
            </div>
          </div>
        </div>
      )}
    </>
  );
};
