import {
  RiCalendarCheckLine,
  RiWallet3Line,
  RiBookOpenLine,
  RiHeartPulseLine,
  RiFocus3Line,
  RiShieldKeyholeLine,
  RiTeamLine,
  RiLock2Line,
  RiFlashlightLine,
  RiWifiOffLine,
  RiShieldCheckLine,
  RiCloudLine,
  RiSparkling2Line,
} from '@remixicon/react';

export type CockpitTab = 'today' | 'orbit' | 'focus';
export type OrbitScenarioId = 'budget' | 'energy' | 'learning';

export const COCKPIT_TABS: CockpitTab[] = ['today', 'orbit', 'focus'];
export const ORBIT_SCENARIO_KEYS: OrbitScenarioId[] = ['budget', 'energy', 'learning'];

export const ORBIT_SCENARIOS: Record<
  OrbitScenarioId,
  {
    label: string;
    verdict: string;
    metrics: { label: string; color: 'lime' | 'blue' | 'purple' }[];
  }
> = {
  budget: {
    label: 'Finances',
    verdict:
      'Your savings are on track for 14 months of cushion, and moving 2 meetings opens 90m for priority work.',
    metrics: [
      { label: '92% On Track', color: 'lime' },
      { label: '14 mo Cushion', color: 'blue' },
    ],
  },
  energy: {
    label: 'Energy',
    verdict:
      'You slept 5.4 hours last night — your morning deep work was shifted by 30m so you can ease in smoothly.',
    metrics: [
      { label: '+30m Recovery', color: 'purple' },
      { label: 'Less Burnout', color: 'lime' },
    ],
  },
  learning: {
    label: 'Study',
    verdict:
      '14 quick review cards were placed into your 11:15 AM break so you stay sharp without extra study hours.',
    metrics: [
      { label: '14 Cards Ready', color: 'blue' },
      { label: '93% Retained', color: 'lime' },
    ],
  },
};

export const SERVICES = [
  {
    id: 'planner',
    name: 'Planner',
    title: 'Daily Planner',
    summary: 'Organize tasks, meetings, and priorities in one clear schedule that adjusts with your day.',
    metric: '10/14 done',
    icon: RiCalendarCheckLine,
    tint: 'text-accent-600 bg-accent-500/12',
  },
  {
    id: 'finance',
    name: 'Finance',
    title: 'Money & Budgets',
    summary: 'Track income, spending, savings goals, and monthly cashflow in plain, effortless views.',
    metric: '$24.2k saved',
    icon: RiWallet3Line,
    tint: 'text-status-lime-text bg-status-lime-bg',
  },
  {
    id: 'mind',
    name: 'Notes',
    title: 'Notes & Flashcards',
    summary: 'Capture ideas, meeting notes, and study flashcards that remind you right before you forget.',
    metric: '91% memory',
    icon: RiBookOpenLine,
    tint: 'text-status-purple-text bg-status-purple-bg',
  },
  {
    id: 'health',
    name: 'Health',
    title: 'Habits & Wellness',
    summary: 'Log sleep, workouts, and daily routines so your schedule always matches your energy.',
    metric: '18d streak',
    icon: RiHeartPulseLine,
    tint: 'text-status-rose-text bg-status-rose-bg',
  },
  {
    id: 'focus',
    name: 'Focus',
    title: 'Focus Timer',
    summary: 'Built-in distraction-free focus sessions that automatically log progress on your key tasks.',
    metric: '25m session',
    icon: RiFocus3Line,
    tint: 'text-status-yellow-text bg-status-yellow-bg',
  },
  {
    id: 'vault',
    name: 'Vault',
    title: 'Private Vault',
    summary: 'Keep passports, contracts, private journals, and important files locked safely in one place.',
    metric: 'Locked & Private',
    icon: RiShieldKeyholeLine,
    tint: 'text-accent-600 bg-accent-500/12',
  },
  {
    id: 'network',
    name: 'Contacts',
    title: 'People & Follow-ups',
    summary: 'Remember client details, birthdays, and follow-up dates so important relationships never slip.',
    metric: '3 follow-ups',
    icon: RiTeamLine,
    tint: 'text-status-purple-text bg-status-purple-bg',
  },
  {
    id: 'orbit',
    name: 'Orbit AI',
    title: 'Personal AI Assistant',
    summary: 'One helpful assistant that understands your tasks, finances, and habits to keep you balanced.',
    metric: 'Always ready',
    icon: RiSparkling2Line,
    tint: 'text-accent-600 bg-accent-500/12',
  },
];

export const CAPABILITY_MARQUEE = [
  'Daily Planning',
  'Budget & Cashflow',
  'Smart Flashcards',
  'Deep Focus Timer',
  'Private File Vault',
  'Habit Streaks',
  'Client Follow-ups',
  'Works Offline',
  'Personal AI Helper',
];

export const COMPARE_ROWS = [
  { label: 'Daily tools', legacy: '8 separate apps', lifesolver: '1 calm workspace' },
  { label: 'Privacy', legacy: 'Ads & tracking', lifesolver: 'Private & locked' },
  { label: 'AI help', legacy: 'Generic replies', lifesolver: 'Knows your goals' },
  { label: 'Travel mode', legacy: 'Needs Wi-Fi', lifesolver: 'Works anywhere' },
];

export const TRUST_PILLARS = [
  { icon: RiLock2Line, title: 'Private Vault', spec: 'Only you can read', color: 'text-accent-600' },
  { icon: RiFlashlightLine, title: 'Always Fast', spec: 'Instant on every device', color: 'text-status-lime-text' },
  { icon: RiWifiOffLine, title: 'Works Offline', spec: 'Flights & commutes', color: 'text-status-purple-text' },
  { icon: RiShieldCheckLine, title: 'Ad-Free Forever', spec: 'We never sell data', color: 'text-status-yellow-text' },
];

export const OPERATORS = [
  {
    quote: 'Replaced 6 apps in one weekend. I saved at least 15 hours of scattered busywork every week.',
    initials: 'DR',
    color: 'neutral' as const,
    name: 'David Rao',
    role: 'Founder & CEO',
  },
  {
    quote: 'Having my schedule, research notes, and private documents together makes every workday calmer.',
    initials: 'SL',
    color: 'blue' as const,
    name: 'Dr. Sarah Lin',
    role: 'Medical Director',
  },
  {
    quote: 'I plan my entire week on flights without Wi-Fi and everything updates the moment I land.',
    initials: 'MV',
    color: 'pink' as const,
    name: 'Marcus Vance',
    role: 'Product Strategist',
  },
  {
    quote: 'Seeing my budget, sleep, and weekly goals adjust together feels like having a chief of staff.',
    initials: 'AK',
    color: 'lime' as const,
    name: 'Amina Karim',
    role: 'Managing Partner',
  },
];

export const FOOTER_GROUPS = [
  {
    id: 'services',
    title: 'What’s Included',
    items: [
      { label: 'Daily Planner & Focus', target: 'm-services' },
      { label: 'Money & Budgets', target: 'm-services' },
      { label: 'Notes & Smart Flashcards', target: 'm-services' },
      { label: 'Habits, Contacts & Vault', target: 'm-services' },
    ],
  },
  {
    id: 'product',
    title: 'Explore',
    items: [
      { label: 'Orbit AI Assistant', target: 'm-orbit' },
      { label: '8 Apps vs LifeSolver', target: 'm-compare' },
      { label: 'Privacy & FAQ', target: 'm-security' },
    ],
  },
];
