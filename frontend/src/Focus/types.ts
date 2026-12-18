import type { ComponentType } from 'react';
import {
  Activity,
  Award,
  BookOpen,
  Brain,
  Briefcase,
  Code2,
  Coffee,
  Compass,
  Cpu,
  Dumbbell,
  Feather,
  Flame,
  FolderKanban,
  Globe,
  GraduationCap,
  Headphones,
  HeartPulse,
  Layers,
  Lightbulb,
  Microscope,
  Music,
  Palette,
  PenTool,
  Rocket,
  Shield,
  Sparkles,
  Sun,
  Target,
  Terminal,
  Timer,
  Trophy,
  Zap,
} from 'lucide-react';

export type FocusMode = 'pomodoro' | 'stopwatch' | 'flowtime';
export type FocusViewTab = 'stage' | 'timers' | 'statistics' | 'records' | 'shield' | 'settings';
export type FocusSessionStatus = 'completed' | 'abandoned' | 'manual';
export type FloatingWindowStyle = 'standard' | 'compact' | 'ring';
export type StatsRange = 'day' | 'week' | 'month' | 'year' | 'custom';
export type TrendsRange = 'week' | 'month' | 'year';

export interface FocusTimer {
  id: string;
  userId?: string;
  name: string;
  icon: string;
  monogram: string | null;
  color: string;
  mode: FocusMode;
  defaultMinutes: number;
  shortBreakMinutes: number;
  longBreakMinutes: number;
  isPinned: boolean;
  sortOrder: number;
  archived: boolean;
  todayMinutes: number;
  totalMinutes: number;
  focusedDays: number;
  sessionCount: number;
}

export interface FocusSession {
  id: string;
  type: FocusMode | 'deep_work';
  timerId: string | null;
  taskId: string | null;
  mindNoteId: string | null;
  label: string;
  durationMinutes: number;
  durationSeconds: number;
  effectiveMinutes: number;
  plannedSeconds: number;
  startedAt: string;
  endedAt: string;
  status: FocusSessionStatus;
  completed: boolean;
  note: string | null;
  flowRating: 1 | 2 | 3 | null;
  interruptions: number;
  ambientSound: string | null;
  strictMode: boolean;
  deviceType: string;
  createdAt?: string | null;
  timerName?: string | null;
  timerColor?: string;
  timerIcon?: string;
}

export interface FocusSettings {
  pomoMinutes: number;
  shortBreakMinutes: number;
  longBreakMinutes: number;
  longBreakInterval: number;
  autoStartBreak: boolean;
  autoStartNextPomo: boolean;
  quickPresets: number[];
  dailyGoalMinutes: number;
  strictMode: boolean;
  allowlist: string[];
  blocklist: string[];
  antiBurnIn: boolean;
  syncAcrossDevices: boolean;
  autoFullscreen: boolean;
  floatingWindowStyle: FloatingWindowStyle;
  autoFloatingWindow: boolean;
  flipStartEnabled: boolean;
  uiSfxEnabled: boolean;
  chimeSound: string;
  soundscapeMix: Record<string, number>;
  updatedAt?: string | null;
}

export interface ActiveFocusState {
  sessionId: string | null;
  status: 'idle' | 'running' | 'paused' | 'break';
  mode: FocusMode;
  timerId: string | null;
  taskId: string | null;
  mindNoteId: string | null;
  label: string;
  startedAt: string | null;
  pausedAt: string | null;
  accumulatedPausedSeconds: number;
  plannedSeconds: number;
  strictMode: boolean;
  deviceId: string | null;
  updatedAt: string | null;
}

export interface FocusStatsResponse {
  kpis: {
    todayPomoCount: number;
    yesterdayPomoCount: number;
    todayFocusMinutes: number;
    yesterdayFocusMinutes: number;
    totalPomoCount: number;
    totalFocusMinutes: number;
    currentStreakDays: number;
    bestStreakDays: number;
    dailyGoalMinutes: number;
    avgFlowRating: number | null;
  };
  breakdown: {
    range: string;
    fromIso: string;
    toIso: string;
    totalMinutes: number;
    items: Array<{
      id: string;
      name: string;
      color: string;
      minutes: number;
      sessions: number;
      percentage: number;
    }>;
  };
  trends: {
    range: TrendsRange;
    totalMinutes: number;
    dailyAverageMinutes: number;
    bars: Array<{ key: string; label: string; minutes: number }>;
  };
  timeline: {
    weekStart: string;
    weekEnd: string;
    blocks: Array<{
      id: string;
      date: string;
      dayIndex: number;
      startMinute: number;
      endMinute: number;
      durationMinutes: number;
      label: string;
      color: string;
    }>;
  };
  mostFocusedTime: {
    peakWindowLabel: string;
    hours: Array<{
      hour: number;
      label: string;
      totalMinutes: number;
      sessions: number;
    }>;
  };
  heatmap365: Array<{
    date: string;
    minutes: number;
    level: 0 | 1 | 2 | 3 | 4;
  }>;
  shieldTelemetry: {
    focusMinutes: number;
    distractionMinutes: number;
    blockedAttempts: number;
    topDomains: Array<{ domain: string; minutes: number }>;
  };
}

export interface TimerDetailStatsResponse {
  timer: FocusTimer;
  summary: {
    focusedDays: number;
    todayMinutes: number;
    totalMinutes: number;
    sessionCount: number;
  };
  chart: {
    period: TrendsRange;
    rangeLabel: string;
    periodTotalMinutes: number;
    averageMinutes: number;
    bars: Array<{ key: string; label: string; minutes: number }>;
  };
}

export interface TimerIconDef {
  id: string;
  label: string;
  icon: ComponentType<{ className?: string }>;
}

export const FOCUS_TIMER_ICONS: TimerIconDef[] = [
  { id: 'target', label: 'Target', icon: Target },
  { id: 'flame', label: 'Deep Fire', icon: Flame },
  { id: 'book-open', label: 'Study', icon: BookOpen },
  { id: 'graduation-cap', label: 'Exam', icon: GraduationCap },
  { id: 'brain', label: 'Mind', icon: Brain },
  { id: 'code-2', label: 'Code', icon: Code2 },
  { id: 'terminal', label: 'Terminal', icon: Terminal },
  { id: 'cpu', label: 'Compute', icon: Cpu },
  { id: 'pen-tool', label: 'Design', icon: PenTool },
  { id: 'palette', label: 'Creative', icon: Palette },
  { id: 'feather', label: 'Write', icon: Feather },
  { id: 'microscope', label: 'Research', icon: Microscope },
  { id: 'briefcase', label: 'Work', icon: Briefcase },
  { id: 'folder-kanban', label: 'Project', icon: FolderKanban },
  { id: 'layers', label: 'Stack', icon: Layers },
  { id: 'lightbulb', label: 'Ideate', icon: Lightbulb },
  { id: 'rocket', label: 'Launch', icon: Rocket },
  { id: 'zap', label: 'Sprint', icon: Zap },
  { id: 'timer', label: 'Sprint Timer', icon: Timer },
  { id: 'headphones', label: 'Audio', icon: Headphones },
  { id: 'music', label: 'Music', icon: Music },
  { id: 'dumbbell', label: 'Train', icon: Dumbbell },
  { id: 'activity', label: 'Cardio', icon: Activity },
  { id: 'heart-pulse', label: 'Wellness', icon: HeartPulse },
  { id: 'sun', label: 'Morning', icon: Sun },
  { id: 'coffee', label: 'Routine', icon: Coffee },
  { id: 'compass', label: 'Explore', icon: Compass },
  { id: 'globe', label: 'Language', icon: Globe },
  { id: 'shield', label: 'Shield', icon: Shield },
  { id: 'sparkles', label: 'Flow', icon: Sparkles },
  { id: 'award', label: 'Milestone', icon: Award },
  { id: 'trophy', label: 'Goal', icon: Trophy },
];

export const FOCUS_TIMER_COLORS = [
  '#8b5cf6', // Primary Violet
  '#6366f1', // Indigo
  '#10b981', // Emerald
  '#06b6d4', // Cyan
  '#f59e0b', // Amber
  '#f43f5e', // Rose
  '#3b82f6', // Blue
  '#ec4899', // Pink
];

export function resolveTimerIcon(iconId?: string | null): ComponentType<{ className?: string }> {
  const found = FOCUS_TIMER_ICONS.find((item) => item.id === iconId);
  return found ? found.icon : Target;
}

export function formatClock(totalSeconds: number): string {
  const safe = Math.max(0, Math.floor(totalSeconds));
  const hrs = Math.floor(safe / 3600);
  const mins = Math.floor((safe % 3600) / 60);
  const secs = safe % 60;
  if (hrs > 0) {
    return `${String(hrs).padStart(2, '0')}:${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
  }
  return `${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
}

export function formatDurationHuman(totalMinutes: number): string {
  const safe = Math.max(0, Math.round(totalMinutes));
  const h = Math.floor(safe / 60);
  const m = safe % 60;
  if (h === 0) return `${m}m`;
  if (m === 0) return `${h}h 0m`;
  return `${h}h ${m}m`;
}
