import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../_core/theme.dart';

/// Metadata for each of the 8 LifeSolver personal verticals.
class LifeSolverModule {
  const LifeSolverModule({
    required this.key,
    required this.name,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.accent,
    required this.isAvailable,
    this.route,
    this.capabilities = const [],
  });

  final String key;
  final String name;
  final String subtitle;
  final String description;
  final IconData icon;
  final Color accent;
  final bool isAvailable;
  final String? route;
  final List<String> capabilities;
}

const List<LifeSolverModule> kLifeSolverModules = [
  LifeSolverModule(
    key: 'planner',
    name: 'Planner',
    subtitle: 'Tasks, Kanban & Matrix',
    description:
        'Organize tasks with Smart views, sectioned Kanban boards, Eisenhower Matrix quadrants, and subtasks.',
    icon: LucideIcons.checkSquare,
    accent: CyberNoirTheme.primaryViolet,
    isAvailable: true,
    route: '/planner',
  ),
  LifeSolverModule(
    key: 'finance',
    name: 'Finance',
    subtitle: 'Ledgers, charts & budgets',
    description:
        'Manage multi-account balances, daily income and expenses, spending analytics, and category budgets.',
    icon: LucideIcons.wallet,
    accent: CyberNoirTheme.cyanAccent,
    isAvailable: true,
    route: '/finance',
  ),
  LifeSolverModule(
    key: 'mind',
    name: 'Mind',
    subtitle: 'Journal & clarity',
    description:
        'Structured daily reflection, mood patterns, and quiet personal notes connected to your schedule.',
    icon: LucideIcons.brain,
    accent: CyberNoirTheme.indigoAccent,
    isAvailable: false,
    capabilities: [
      'Guided daily reflection prompts',
      'Mood and energy check-in timeline',
      'Searchable personal knowledge notes',
    ],
  ),
  LifeSolverModule(
    key: 'health',
    name: 'Health',
    subtitle: 'Habits & recovery',
    description:
        'Track recurring wellness routines, sleep consistency, hydration, and activity streaks.',
    icon: LucideIcons.activity,
    accent: CyberNoirTheme.emeraldGreen,
    isAvailable: false,
    capabilities: [
      'Daily habit streaks and gentle reminders',
      'Sleep and recovery readiness logs',
      'Weekly consistency summaries',
    ],
  ),
  LifeSolverModule(
    key: 'focus',
    name: 'Focus',
    subtitle: 'Deep work timers',
    description:
        'Run distraction-free focus sessions linked directly to your Planner tasks.',
    icon: LucideIcons.target,
    accent: CyberNoirTheme.amberOrange,
    isAvailable: false,
    capabilities: [
      'Configurable Pomodoro and deep-work timers',
      'Session tracking linked to Planner tasks',
      'Daily and weekly focus time breakdown',
    ],
  ),
  LifeSolverModule(
    key: 'assets',
    name: 'Assets',
    subtitle: 'Vault & inventory',
    description:
        'Keep warranties, serial records, subscriptions, and important personal documents organized.',
    icon: LucideIcons.layers,
    accent: CyberNoirTheme.skyBlue,
    isAvailable: false,
    capabilities: [
      'Personal equipment and warranty ledger',
      'Recurring subscription renewal alerts',
      'Structured document checklists',
    ],
  ),
  LifeSolverModule(
    key: 'network',
    name: 'Network',
    subtitle: 'People & follow-ups',
    description:
        'Remember key conversations, birthdays, and follow-up reminders for people you care about.',
    icon: LucideIcons.users,
    accent: CyberNoirTheme.roseRed,
    isAvailable: false,
    capabilities: [
      'Personal relationship check-in cadence',
      'Meeting notes and follow-up prompts',
      'Important dates and milestone alerts',
    ],
  ),
  LifeSolverModule(
    key: 'copilot',
    name: 'Copilot',
    subtitle: 'AI life assistant',
    description:
        'Cross-vertical daily planning briefings and natural-language capture across LifeSolver.',
    icon: LucideIcons.sparkles,
    accent: CyberNoirTheme.primaryViolet,
    isAvailable: false,
    capabilities: [
      'Morning priority digest across Planner & Finance',
      'Natural-language task and expense drafting',
      'Weekly review summaries',
    ],
  ),
];

LifeSolverModule findLifeSolverModule(String key) {
  final normalized = key.trim().toLowerCase();
  for (final module in kLifeSolverModules) {
    if (module.key == normalized) {
      return module;
    }
  }
  return LifeSolverModule(
    key: normalized,
    name: normalized.isEmpty
        ? 'Module'
        : '${normalized[0].toUpperCase()}${normalized.substring(1)}',
    subtitle: 'Upcoming vertical',
    description: 'This LifeSolver vertical is currently in development.',
    icon: LucideIcons.sparkles,
    accent: CyberNoirTheme.primaryViolet,
    isAvailable: false,
    capabilities: const [
      'Unified LifeSolver navigation',
      'Cross-module data integration',
    ],
  );
}
