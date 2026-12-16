import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../_core/theme.dart';
import '../auth/providers/auth_provider.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isSubmitting = false;

  static const List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      eyebrow: 'PERSONAL OPERATING SYSTEM',
      title: 'LifeSolver OS',
      description:
          'All 8 personal verticals in one calm command center. Move from daily tasks to finances without switching tools.',
      icon: LucideIcons.layoutGrid,
      accent: CyberNoirTheme.primaryViolet,
      highlights: [
        '8 integrated life modules in one workspace',
        'Calm dark surface tuned for daily focus',
        'Instant switch between Planner and Finance',
      ],
    ),
    _OnboardingSlide(
      eyebrow: 'EXECUTION & CLARITY',
      title: 'Planner OS',
      description:
          'Organize your week with Smart views, Kanban boards, Eisenhower Matrix quadrants, and structured subtasks.',
      icon: LucideIcons.checkSquare,
      accent: CyberNoirTheme.indigoAccent,
      highlights: [
        'Inbox, Today, Tomorrow & Next 7 Days views',
        'Sectioned Kanban columns with drag reorder',
        'Priority Matrix to focus on what matters',
      ],
    ),
    _OnboardingSlide(
      eyebrow: 'CASHFLOW & GUARDRAILS',
      title: 'Unified Finance',
      description:
          'Track multi-account ledgers, category budgets, and spending analytics in a clear daily ledger.',
      icon: LucideIcons.wallet,
      accent: CyberNoirTheme.cyanAccent,
      highlights: [
        'Banks, mobile wallets & cash accounts',
        'Visual category breakdown & monthly trends',
        'Guardrails to keep spending on track',
      ],
    ),
    _OnboardingSlide(
      eyebrow: 'SECURITY FIRST',
      title: 'Private by Design',
      description:
          'Your session stays protected with encrypted device token storage and code-verified account recovery.',
      icon: LucideIcons.shieldCheck,
      accent: CyberNoirTheme.emeraldGreen,
      highlights: [
        'Hardware-backed secure token storage',
        '6-digit OTP verification & password reset',
        'Sign in with email or Google account',
      ],
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _goToNextPage() async {
    if (_currentPage >= _slides.length - 1) return;
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final target = _currentPage + 1;
    if (disableAnimations) {
      _pageController.jumpToPage(target);
    } else {
      await _pageController.animateToPage(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _finishAndNavigate(String route) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await ref.read(authProvider.notifier).completeOnboarding();
      if (!mounted) return;
      context.go(route);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final isLastSlide = _currentPage == _slides.length - 1;

    return Scaffold(
      backgroundColor: CyberNoirTheme.bgRoot,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 12, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${_currentPage + 1} of ${_slides.length}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: CyberNoirTheme.textSecondary,
                        ),
                      ),
                      if (!isLastSlide)
                        TextButton(
                          onPressed: _isSubmitting
                              ? null
                              : () => _finishAndNavigate('/login'),
                          child: const Text('Skip'),
                        )
                      else
                        const SizedBox(height: 44),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _slides.length,
                    onPageChanged: (index) {
                      setState(() => _currentPage = index);
                    },
                    itemBuilder: (context, index) {
                      return _SlideView(slide: _slides[index]);
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(_slides.length, (index) {
                          final active = index == _currentPage;
                          return Semantics(
                            label: 'Slide ${index + 1} of ${_slides.length}',
                            selected: active,
                            child: AnimatedContainer(
                              duration: disableAnimations
                                  ? Duration.zero
                                  : const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              height: 8,
                              width: active ? 24 : 8,
                              decoration: BoxDecoration(
                                color: active
                                    ? _slides[_currentPage].accent
                                    : CyberNoirTheme.borderSubtle,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 24),
                      if (!isLastSlide)
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _isSubmitting ? null : _goToNextPage,
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('Next'),
                                SizedBox(width: 8),
                                Icon(LucideIcons.arrowRight, size: 18),
                              ],
                            ),
                          ),
                        )
                      else ...[
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _isSubmitting
                                ? null
                                : () => _finishAndNavigate('/register'),
                            child: _isSubmitting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Get started'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: _isSubmitting
                                ? null
                                : () => _finishAndNavigate('/login'),
                            child: const Text('Log in'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});

  final _OnboardingSlide slide;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: slide.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: slide.accent.withValues(alpha: 0.35)),
            ),
            child: Icon(slide.icon, size: 32, color: slide.accent),
          ),
          const SizedBox(height: 28),
          Text(
            slide.eyebrow,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: slide.accent,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            slide.title,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          Text(
            slide.description,
            style: const TextStyle(
              fontSize: 16,
              color: CyberNoirTheme.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: CyberNoirTheme.surfaceCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: CyberNoirTheme.borderSubtle),
            ),
            child: Column(
              children: [
                for (int i = 0; i < slide.highlights.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          LucideIcons.checkCircle,
                          size: 18,
                          color: slide.accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          slide.highlights[i],
                          style: const TextStyle(
                            fontSize: 14,
                            color: CyberNoirTheme.textPrimary,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.highlights,
  });

  final String eyebrow;
  final String title;
  final String description;
  final IconData icon;
  final Color accent;
  final List<String> highlights;
}
