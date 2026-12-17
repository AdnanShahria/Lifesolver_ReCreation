import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';

/// Identifies the specific LifeSolver vertical showcased on each onboarding slide.
enum OnboardingSlideKind { os, planner, finance, security }

/// Immutable presentation data for a single onboarding slide.
class OnboardingSlideData {
  const OnboardingSlideData({
    required this.kind,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.ctaTop,
    required this.ctaBottom,
    required this.highlights,
  });

  final OnboardingSlideKind kind;
  final String eyebrow;
  final String title;
  final String description;
  final IconData icon;
  final Color accent;
  final Color ctaTop;
  final Color ctaBottom;
  final List<String> highlights;
}

/// Canonical 4-slide LifeSolver onboarding dataset.
const List<OnboardingSlideData> kOnboardingSlides = [
  OnboardingSlideData(
    kind: OnboardingSlideKind.os,
    eyebrow: 'PERSONAL OPERATING SYSTEM',
    title: 'LifeSolver OS',
    description:
        'All 8 personal verticals in one calm command center. Move from daily tasks to finances without switching tools.',
    icon: LucideIcons.layoutGrid,
    accent: CyberNoirTheme.primaryViolet,
    ctaTop: Color(0xFF7C3AED),
    ctaBottom: Color(0xFF6D28D9),
    highlights: [
      '8 integrated life modules in one workspace',
      'Calm dark surface tuned for daily focus',
      'Instant switch between Planner and Finance',
    ],
  ),
  OnboardingSlideData(
    kind: OnboardingSlideKind.planner,
    eyebrow: 'EXECUTION & CLARITY',
    title: 'Planner OS',
    description:
        'Organize your week with Smart views, Kanban boards, Eisenhower Matrix quadrants, and structured subtasks.',
    icon: LucideIcons.checkSquare,
    accent: CyberNoirTheme.indigoAccent,
    ctaTop: Color(0xFF4F46E5),
    ctaBottom: Color(0xFF4338CA),
    highlights: [
      'Inbox, Today, Tomorrow & Next 7 Days views',
      'Sectioned Kanban columns with drag reorder',
      'Priority Matrix to focus on what matters',
    ],
  ),
  OnboardingSlideData(
    kind: OnboardingSlideKind.finance,
    eyebrow: 'CASHFLOW & GUARDRAILS',
    title: 'Unified Finance',
    description:
        'Track multi-account ledgers, category budgets, and spending analytics in a clear daily ledger.',
    icon: LucideIcons.wallet,
    accent: CyberNoirTheme.cyanAccent,
    ctaTop: CyberNoirTheme.cyan600,
    ctaBottom: CyberNoirTheme.cyan700,
    highlights: [
      'Banks, mobile wallets & cash accounts',
      'Visual category breakdown & monthly trends',
      'Guardrails to keep spending on track',
    ],
  ),
  OnboardingSlideData(
    kind: OnboardingSlideKind.security,
    eyebrow: 'SECURITY FIRST',
    title: 'Private by Design',
    description:
        'Your session stays protected with encrypted device token storage and code-verified account recovery.',
    icon: LucideIcons.shieldCheck,
    accent: CyberNoirTheme.emeraldGreen,
    ctaTop: Color(0xFF059669),
    ctaBottom: Color(0xFF047857),
    highlights: [
      'Hardware-backed secure token storage',
      '6-digit OTP verification & password reset',
      'Sign in with email or Google account',
    ],
  ),
];
