import React, { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  ArrowLeft,
  ArrowRight,
  BookOpen,
  Brain,
  ChevronRight,
  Clock,
  Compass,
  FileText,
  Flame,
  Layers,
  LogOut,
  Pause,
  Play,
  Plus,
  Send,
  Sparkles,
  Wallet,
} from 'lucide-react';
import { useAuth } from '../_core/AuthContext';
import { useTheme } from '../_core/ThemeContext';
import { useLanguage } from '../_core/LanguageContext';
import { useTour } from '../_core/tour/TourContext';
import { useMindNotes } from '../Mind/hooks/useMind';
import { useFocusEngine } from '../Focus/context/FocusContext';
import { useFocusStats } from '../Focus/hooks/useFocusQueries';
import { formatClock } from '../Focus/types';
import { ExecutiveFinanceWidget } from './ExecutiveFinanceWidget';
import { ExecutivePlannerWidget } from './ExecutivePlannerWidget';
import { TransactionModal } from '../Finance/components/modals/TransactionModal';
import { useCopilot } from '../Copilot/useCopilot';
import { ActionPreviewCard } from '../Copilot/ActionPreviewCard';

interface QuickDashboardViewProps {
  onBackToLanding: () => void;
}

const COPILOT_STARTERS = {
  en: ['Breakfast 90 taka today', 'Remind me tomorrow to review notes', 'Start 25 min focus session'],
  bn: ['সকালের নাস্তা ৯০ টাকা', 'আগামীকাল নোট রিভিশন মনে করিয়ে দিও', '২৫ মিনিট ফোকাস সেশন শুরু করো'],
};

export const QuickDashboardView: React.FC<QuickDashboardViewProps> = ({ onBackToLanding }) => {
  const { user, logout } = useAuth();
  const { theme } = useTheme();
  const { language } = useLanguage();
  const { startTour } = useTour();
  const navigate = useNavigate();
  const isBn = language === 'bn';

  const [avatarError, setAvatarError] = useState(false);
  const [quickExpenseOpen, setQuickExpenseOpen] = useState(false);
  const [copilotInput, setCopilotInput] = useState('');

  // Live Mind stats
  const { data: mindData, isLoading: isMindLoading } = useMindNotes({ view: 'all' });
  const mindCounts = mindData?.counts;
  const totalNotes = mindCounts?.notes ?? 0;
  const totalStudyNotebooks = mindCounts?.study ?? 0;
  const dueFlashcards = mindCounts?.dueFlashcards ?? 0;

  // Live Focus stats & active timer engine
  const focusEngine = useFocusEngine();
  const todayIso = new Date().toISOString().slice(0, 10);
  const { data: focusStats, isLoading: isFocusLoading } = useFocusStats({
    range: 'week',
    trendsRange: 'week',
    groupBy: 'timer',
    anchor: todayIso,
  });
  const todayFocusMinutes = focusStats?.kpis.todayFocusMinutes ?? 0;
  const dailyGoalMinutes = focusEngine.settings.dailyGoalMinutes || 120;
  const goalPercent = Math.min(100, Math.round((todayFocusMinutes / Math.max(1, dailyGoalMinutes)) * 100));
  const streakDays = focusStats?.kpis.currentStreakDays ?? 0;

  // Embedded live Copilot assistant
  const { activeThread, sendMessage, executeAction, dismissAction, isSending } = useCopilot();
  const latestAssistantMsg = [...(activeThread?.messages ?? [])]
    .reverse()
    .find((m) => m.role === 'assistant');

  useEffect(() => {
    setAvatarError(false);
  }, [user?.avatarUrl]);

  const userInitials = user?.name
    ? user.name.slice(0, 2).toUpperCase()
    : user?.email
      ? user.email.slice(0, 2).toUpperCase()
      : 'U';

  const todayDisplay = new Date().toLocaleDateString(isBn ? 'bn-BD' : 'en-US', {
    weekday: 'long',
    month: 'short',
    day: 'numeric',
  });

  const handleSignOut = () => {
    logout();
    navigate('/');
  };

  const handleFocusToggle = () => {
    if (focusEngine.phase === 'running' || focusEngine.phase === 'break') {
      focusEngine.pauseSession();
    } else if (focusEngine.phase === 'paused') {
      focusEngine.resumeSession();
    } else {
      focusEngine.startSession();
    }
  };

  const handleCopilotSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = copilotInput.trim();
    if (!trimmed || isSending) return;
    setCopilotInput('');
    void sendMessage(trimmed, 'Overview');
  };

  return (
    <div className="ls-dashboard-root min-h-full bg-background-full text-text-primary transition-colors duration-200 font-sans relative overflow-x-hidden">
      {/* Static dual-theme GAU atmosphere (Light pastel mesh / Dark 48px dot grid — zero scroll repaint) */}
      <div className="fixed inset-0 pointer-events-none z-0" aria-hidden="true">
        <div className="ls-ambient-mesh absolute inset-0" />
        <div className="ls-dot-atmosphere absolute inset-0" />
      </div>

      <main className="relative z-10 flex-1 min-w-0 p-4 sm:p-8 pb-24 md:pb-12">
        <div className="max-w-6xl mx-auto space-y-5">
          {/* ── Top Utility Bar (GAU v23 Quiet Glass Layer) ── */}
          <div className="ls-nav-capsule rounded-2xl px-4 sm:px-5 py-3 flex flex-wrap items-center justify-between gap-3">
            <div className="flex items-center gap-3 min-w-0">
              <button
                type="button"
                onClick={onBackToLanding}
                className="inline-flex items-center gap-1.5 rounded-xl px-2.5 py-1.5 text-xs font-medium text-text-secondary hover:text-text-primary hover:bg-text-primary/8 transition-colors cursor-pointer"
              >
                <ArrowLeft className="size-3.5" />
                <span className="hidden sm:inline">{isBn ? 'হোম পেজ' : 'Landing'}</span>
              </button>

              <div className="h-5 w-px bg-separator-border hidden sm:block" />

              <div className="flex items-center gap-2.5 min-w-0">
                <div className="size-8 rounded-full overflow-hidden bg-accent-600 flex items-center justify-center font-bold text-xs text-white shrink-0">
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
                <div className="min-w-0">
                  <div className="text-xs font-bold text-text-primary truncate leading-tight">
                    {user?.name || 'Account'}
                  </div>
                  <div className="text-[11px] text-text-tertiary truncate">
                    {user?.email || ''}
                  </div>
                </div>
              </div>
            </div>

            <div className="flex items-center gap-2">
              <button
                type="button"
                data-tour="overview-guide-btn"
                onClick={() => startTour('overview')}
                className="inline-flex items-center gap-1.5 rounded-xl border border-accent-500/30 bg-accent-500/10 px-3 py-1.5 text-xs font-semibold text-accent-600 dark:text-accent-400 hover:bg-accent-500/18 transition-colors cursor-pointer"
              >
                <Compass className="size-3.5" />
                <span>{isBn ? 'গাইড' : 'Guide'}</span>
              </button>

              <button
                type="button"
                onClick={handleSignOut}
                className="inline-flex items-center gap-1.5 rounded-xl border border-rose-500/25 bg-rose-500/10 px-3 py-1.5 text-xs font-semibold text-rose-600 dark:text-rose-400 hover:bg-rose-500/18 transition-colors cursor-pointer"
              >
                <LogOut className="size-3.5" />
                <span className="hidden sm:inline">{isBn ? 'সাইন আউট' : 'Sign Out'}</span>
              </button>
            </div>
          </div>

          {/* ── Welcome Header ── */}
          <section
            data-tour="overview-welcome"
            className="ls-surface-panel ls-top-sweep rounded-2xl p-5 sm:p-7"
          >
            <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-4">
              <div className="space-y-1.5">
                <div className="ls-orbit-border inline-flex items-center gap-1.5 rounded-full bg-background-primary-default/85 px-2.5 py-0.5 text-[11px] font-semibold text-accent-600 dark:text-accent-400">
                  <Sparkles className="size-3" />
                  <span>{todayDisplay}</span>
                </div>
                <h1 className="text-2xl sm:text-3xl font-extrabold tracking-tight text-text-primary">
                  {isBn
                    ? `স্বাগতম, ${user?.name || 'বন্ধু'}`
                    : `Welcome back, ${user?.name || 'there'}.`}
                </h1>
                <p className="text-xs sm:text-sm text-text-secondary max-w-2xl">
                  {isBn
                    ? 'আপনার আসল টাস্ক, অর্থনীতি, নোট, ফোকাস এবং Orbit AI — সব একসাথে লাইভ।'
                    : 'Your live hub across Planner, Finance, Mind, Focus, and Orbit AI.'}
                </p>
              </div>

              <div className="inline-flex items-center gap-2 rounded-xl border border-separator-border bg-background-secondary-default px-3 py-1.5 text-xs text-text-secondary shrink-0">
                <span className="size-2 rounded-full bg-emerald-500" />
                <span>{isBn ? 'সব তথ্য লাইভ সিঙ্ক হচ্ছে' : 'Live & Synced'}</span>
              </div>
            </div>
          </section>

          {/* ── Quick Actions Strip ── */}
          <section
            data-tour="overview-quick-actions"
            className="flex flex-wrap items-center gap-2"
          >
            <button
              type="button"
              onClick={() => navigate('/planner')}
              className="td-pressable inline-flex items-center gap-1.5 rounded-xl bg-accent-600 px-3.5 py-2 text-xs font-semibold text-white hover:bg-accent-700 shadow-xs cursor-pointer"
            >
              <Plus className="size-3.5" />
              <span>{isBn ? 'নতুন টাস্ক' : 'Add Task'}</span>
            </button>
            <button
              type="button"
              onClick={() => setQuickExpenseOpen(true)}
              className="td-pressable inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-primary-default px-3.5 py-2 text-xs font-semibold text-text-primary hover:border-emerald-500/40 cursor-pointer"
            >
              <Wallet className="size-3.5 text-emerald-500" />
              <span>{isBn ? 'খরচ লিখুন' : '+ Expense'}</span>
            </button>
            <button
              type="button"
              onClick={() => navigate('/mind')}
              className="td-pressable inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-primary-default px-3.5 py-2 text-xs font-semibold text-text-primary hover:border-indigo-500/40 cursor-pointer"
            >
              <FileText className="size-3.5 text-indigo-500" />
              <span>{isBn ? 'নতুন নোট' : '+ Note'}</span>
            </button>
            <button
              type="button"
              onClick={() => navigate('/focus')}
              className="td-pressable inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-primary-default px-3.5 py-2 text-xs font-semibold text-text-primary hover:border-cyan-500/40 cursor-pointer"
            >
              <Clock className="size-3.5 text-cyan-500" />
              <span>{isBn ? 'ফোকাস শুরু' : 'Start Focus'}</span>
            </button>
            <button
              type="button"
              onClick={() => navigate('/copilot')}
              className="td-pressable inline-flex items-center gap-1.5 rounded-xl border border-border-button-default bg-background-primary-default px-3.5 py-2 text-xs font-semibold text-text-primary hover:border-fuchsia-500/40 cursor-pointer"
            >
              <Sparkles className="size-3.5 text-fuchsia-500" />
              <span>{isBn ? 'AI-কে জিজ্ঞাসা করুন' : 'Ask AI'}</span>
            </button>
          </section>

          {/* ── Live 5-Module Overview ── */}
          <div data-tour="overview-modules" className="space-y-5">
            {/* 1. Planner */}
            <ExecutivePlannerWidget theme={theme} />

            {/* 2. Finance */}
            <ExecutiveFinanceWidget theme={theme} />

            {/* 3. Mind + 4. Focus live side-by-side cards */}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
              {/* Mind Live Card */}
              <div className="group ls-surface-card ls-top-sweep rounded-2xl p-5 sm:p-6 flex flex-col justify-between gap-4">
                <div className="flex items-center justify-between gap-3">
                  <div className="flex items-center gap-3">
                    <div className="ls-icon-tile ls-icon-purple size-10 sm:size-11 bg-indigo-500/12 flex items-center justify-center text-indigo-500 shrink-0">
                      <Brain className="size-5" />
                    </div>
                    <div>
                      <h2 className="text-sm font-bold text-text-primary">
                        {isBn ? 'Mind ও স্টাডি' : 'Mind & Study'}
                      </h2>
                      <p className="text-xs text-text-secondary">
                        {isBn
                          ? 'নোট, PDF ক্যানভাস ও ফ্ল্যাশকার্ড'
                          : 'Notes, PDF notebooks & flashcards'}
                      </p>
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => navigate('/mind')}
                    className="td-pressable inline-flex items-center gap-1 rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-1.5 text-xs font-semibold text-text-primary hover:border-indigo-500/40 cursor-pointer"
                  >
                    <span>{isBn ? 'খুলুন' : 'Open'}</span>
                    <ChevronRight className="size-3.5" />
                  </button>
                </div>

                {isMindLoading ? (
                  <div className="grid grid-cols-3 gap-3">
                    {[0, 1, 2].map((k) => (
                      <div key={k} className="h-18 rounded-xl bg-background-secondary-default animate-pulse" />
                    ))}
                  </div>
                ) : totalNotes === 0 && totalStudyNotebooks === 0 && dueFlashcards === 0 ? (
                  <div className="rounded-xl border border-dashed border-separator-border bg-background-secondary-default/45 p-4 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                    <p className="text-xs text-text-secondary">
                      {isBn
                        ? 'এখনো কোনো নোট বা ফ্ল্যাশকার্ড নেই। প্রথম নোট বা PDF যোগ করে শুরু করুন।'
                        : 'No notes or flashcards yet. Create your first note or import a PDF to get started.'}
                    </p>
                    <button
                      type="button"
                      onClick={() => navigate('/mind')}
                      className="shrink-0 inline-flex items-center gap-1 rounded-xl bg-indigo-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-indigo-700 cursor-pointer"
                    >
                      <Plus className="size-3.5" />
                      <span>{isBn ? 'নোট তৈরি' : 'New Note'}</span>
                    </button>
                  </div>
                ) : (
                  <div className="grid grid-cols-3 gap-3">
                    <button
                      type="button"
                      onClick={() => navigate('/mind')}
                      className="rounded-xl border border-separator-border bg-background-secondary-default/55 p-3 text-left hover:border-indigo-500/40 transition-colors cursor-pointer"
                    >
                      <div className="text-[11px] font-mono uppercase tracking-wider text-text-secondary flex items-center gap-1">
                        <FileText className="size-3 text-indigo-500" />
                        <span>Notes</span>
                      </div>
                      <div className="text-xl font-bold font-mono tabular-nums text-text-primary mt-1">
                        {totalNotes}
                      </div>
                    </button>

                    <button
                      type="button"
                      onClick={() => navigate('/mind/study')}
                      className="rounded-xl border border-separator-border bg-background-secondary-default/55 p-3 text-left hover:border-indigo-500/40 transition-colors cursor-pointer"
                    >
                      <div className="text-[11px] font-mono uppercase tracking-wider text-text-secondary flex items-center gap-1">
                        <BookOpen className="size-3 text-cyan-500" />
                        <span>Study</span>
                      </div>
                      <div className="text-xl font-bold font-mono tabular-nums text-text-primary mt-1">
                        {totalStudyNotebooks}
                      </div>
                    </button>

                    <button
                      type="button"
                      onClick={() => navigate('/mind/cards')}
                      className="rounded-xl border border-separator-border bg-background-secondary-default/55 p-3 text-left hover:border-indigo-500/40 transition-colors cursor-pointer"
                    >
                      <div className="text-[11px] font-mono uppercase tracking-wider text-text-secondary flex items-center gap-1">
                        <Layers className="size-3 text-amber-500" />
                        <span>Due</span>
                      </div>
                      <div className="text-xl font-bold font-mono tabular-nums text-text-primary mt-1">
                        {dueFlashcards}
                      </div>
                    </button>
                  </div>
                )}
              </div>

              {/* Focus Live Card */}
              <div className="group ls-surface-card ls-top-sweep rounded-2xl p-5 sm:p-6 flex flex-col justify-between gap-4">
                <div className="flex items-center justify-between gap-3">
                  <div className="flex items-center gap-3">
                    <div className="ls-icon-tile ls-icon-cyan size-10 sm:size-11 bg-cyan-500/12 flex items-center justify-center text-cyan-500 shrink-0">
                      <Clock className="size-5" />
                    </div>
                    <div>
                      <h2 className="text-sm font-bold text-text-primary">
                        {isBn ? 'Focus ও টাইমার' : 'Focus & Timer'}
                      </h2>
                      <p className="text-xs text-text-secondary">
                        {focusEngine.phase === 'running'
                          ? `${isBn ? 'চলছে' : 'Active'} · ${formatClock(focusEngine.remainingSeconds)}`
                          : focusEngine.phase === 'paused'
                            ? `${isBn ? 'বিরতি' : 'Paused'} · ${formatClock(focusEngine.remainingSeconds)}`
                            : isBn
                              ? `দৈনিক লক্ষ্য: ${dailyGoalMinutes} মিনিট`
                              : `Daily goal: ${dailyGoalMinutes}m`}
                      </p>
                    </div>
                  </div>

                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={handleFocusToggle}
                      className="td-pressable inline-flex items-center gap-1.5 rounded-xl bg-cyan-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-cyan-700 cursor-pointer"
                    >
                      {focusEngine.phase === 'running' || focusEngine.phase === 'break' ? (
                        <>
                          <Pause className="size-3.5" />
                          <span>{isBn ? 'বিরতি' : 'Pause'}</span>
                        </>
                      ) : (
                        <>
                          <Play className="size-3.5" />
                          <span>{isBn ? 'শুরু' : 'Start'}</span>
                        </>
                      )}
                    </button>
                    <button
                      type="button"
                      onClick={() => navigate('/focus')}
                      className="td-pressable inline-flex items-center justify-center rounded-xl border border-border-button-default bg-background-secondary-default px-2.5 py-1.5 text-xs font-semibold text-text-primary hover:border-cyan-500/40 cursor-pointer"
                    >
                      <ChevronRight className="size-3.5" />
                    </button>
                  </div>
                </div>

                {isFocusLoading ? (
                  <div className="h-18 rounded-xl bg-background-secondary-default animate-pulse" />
                ) : (
                  <div className="space-y-3">
                    <div className="grid grid-cols-3 gap-3">
                      <div className="rounded-xl border border-separator-border bg-background-secondary-default/55 p-3">
                        <div className="text-[11px] font-mono uppercase tracking-wider text-text-secondary">
                          Today
                        </div>
                        <div className="text-xl font-bold font-mono tabular-nums text-text-primary mt-1">
                          {todayFocusMinutes}m
                        </div>
                      </div>
                      <div className="rounded-xl border border-separator-border bg-background-secondary-default/55 p-3">
                        <div className="text-[11px] font-mono uppercase tracking-wider text-text-secondary">
                          Goal
                        </div>
                        <div className="text-xl font-bold font-mono tabular-nums text-cyan-600 dark:text-cyan-400 mt-1">
                          {goalPercent}%
                        </div>
                      </div>
                      <div className="rounded-xl border border-separator-border bg-background-secondary-default/55 p-3">
                        <div className="text-[11px] font-mono uppercase tracking-wider text-text-secondary flex items-center gap-1">
                          <Flame className="size-3 text-amber-500" />
                          <span>Streak</span>
                        </div>
                        <div className="text-xl font-bold font-mono tabular-nums text-text-primary mt-1">
                          {streakDays}d
                        </div>
                      </div>
                    </div>

                    <div className="h-2 w-full rounded-full bg-background-secondary-default overflow-hidden">
                      <div
                        className="h-full rounded-full bg-cyan-500 transition-all duration-300"
                        style={{ width: `${goalPercent}%` }}
                      />
                    </div>
                  </div>
                )}
              </div>
            </div>

            {/* 5. Embedded Orbit AI Quick Prompt Card */}
            <div className="group ls-surface-panel ls-top-sweep rounded-2xl p-5 sm:p-6 space-y-4">
              <div className="flex flex-wrap items-center justify-between gap-3">
                <div className="flex items-center gap-3">
                  <div className="ls-icon-tile ls-icon-rose size-10 sm:size-11 bg-fuchsia-500/12 flex items-center justify-center text-fuchsia-500 shrink-0">
                    <Sparkles className="size-5" />
                  </div>
                  <div>
                    <h2 className="text-sm font-bold text-text-primary">
                      {isBn ? 'Orbit AI অ্যাসিস্ট্যান্ট' : 'Orbit AI Assistant'}
                    </h2>
                    <p className="text-xs text-text-secondary">
                      {isBn
                        ? 'বাংলা বা ইংরেজিতে সহজভাবে লিখুন — যেমন "সকালের নাস্তা ৯০ টাকা"'
                        : 'Type naturally in English or বাংলা — e.g. "Breakfast 90 taka today"'}
                    </p>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => navigate('/copilot')}
                  className="td-pressable inline-flex items-center gap-1 rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-1.5 text-xs font-semibold text-text-primary hover:border-fuchsia-500/40 cursor-pointer"
                >
                  <span>{isBn ? 'পুরো চ্যাট খুলুন' : 'Open Orbit AI'}</span>
                  <ArrowRight className="size-3.5" />
                </button>
              </div>

              <form
                onSubmit={handleCopilotSubmit}
                className="flex items-center gap-2 rounded-xl border border-border-button-default bg-background-secondary-default/65 px-3 py-2 focus-within:border-accent-500 focus-within:ring-2 focus-within:ring-accent-500/15 transition-all"
              >
                <input
                  type="text"
                  value={copilotInput}
                  onChange={(e) => setCopilotInput(e.target.value)}
                  placeholder={
                    isBn
                      ? 'যেকোনো খরচ, টাস্ক বা প্রশ্ন লিখুন...'
                      : 'Log an expense, add a task, or ask anything...'
                  }
                  className="flex-1 min-w-0 bg-transparent text-xs sm:text-sm text-text-primary placeholder:text-text-tertiary focus:outline-none"
                />
                <button
                  type="submit"
                  disabled={!copilotInput.trim() || isSending}
                  className="inline-flex size-8 items-center justify-center rounded-lg bg-accent-600 text-white hover:bg-accent-700 disabled:opacity-35 cursor-pointer"
                  aria-label="Send to Orbit AI"
                >
                  <Send className="size-3.5" />
                </button>
              </form>

              <div className="flex flex-wrap gap-2">
                {COPILOT_STARTERS[isBn ? 'bn' : 'en'].map((prompt) => (
                  <button
                    key={prompt}
                    type="button"
                    onClick={() => void sendMessage(prompt, 'Overview')}
                    className="rounded-xl border border-separator-border bg-background-secondary-default/60 px-3 py-1.5 text-xs text-text-secondary hover:border-accent-500/40 hover:text-text-primary transition-colors cursor-pointer"
                  >
                    {prompt}
                  </button>
                ))}
              </div>

              {latestAssistantMsg && (
                <div className="space-y-2.5 pt-2 border-t border-separator-border">
                  <div className="text-xs text-text-primary leading-relaxed">
                    {latestAssistantMsg.content}
                  </div>
                  {latestAssistantMsg.actions && latestAssistantMsg.actions.length > 0 && (
                    <div className="space-y-2">
                      {latestAssistantMsg.actions.map((act) => (
                        <ActionPreviewCard
                          key={act.action.id}
                          item={act}
                          onApprove={(updated) => void executeAction(latestAssistantMsg.id, updated)}
                          onDismiss={() => dismissAction(latestAssistantMsg.id, act.action.id)}
                        />
                      ))}
                    </div>
                  )}
                </div>
              )}
            </div>
          </div>
        </div>
      </main>

      <TransactionModal
        isOpen={quickExpenseOpen}
        onClose={() => setQuickExpenseOpen(false)}
        defaultType="expense"
      />
    </div>
  );
};
