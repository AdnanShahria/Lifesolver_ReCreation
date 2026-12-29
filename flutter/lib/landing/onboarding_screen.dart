import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../_core/theme.dart';
import '../auth/providers/auth_provider.dart';
import 'widgets/onboarding_controls.dart';
import 'widgets/onboarding_hero_bento.dart';
import 'widgets/onboarding_models.dart';
import 'widgets/onboarding_spotlight_backdrop.dart';

/// Four-slide LifeSolver onboarding experience built with BoardUI dark tokens,
/// Aceternity radial spotlighting, Obsidian Bento hero cards, and Transitions.dev motion.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  double _pageOffset = 0.0;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _pageController.addListener(_handleScroll);
  }

  void _handleScroll() {
    if (!_pageController.hasClients) return;
    final page = _pageController.page;
    if (page == null) return;
    setState(() => _pageOffset = page);
  }

  @override
  void dispose() {
    _pageController
      ..removeListener(_handleScroll)
      ..dispose();
    super.dispose();
  }

  Color _interpolatedAccent() {
    const slides = kOnboardingSlides;
    final clamped = _pageOffset.clamp(0.0, (slides.length - 1).toDouble());
    final low = clamped.floor();
    final high = clamped.ceil();
    final t = clamped - low;
    return Color.lerp(slides[low].accent, slides[high].accent, t) ??
        slides[low].accent;
  }

  Future<void> _animateToPage(int target) async {
    if (target < 0 || target >= kOnboardingSlides.length) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _pageController.jumpToPage(target);
    } else {
      await _pageController.animateToPage(
        target,
        duration: const Duration(milliseconds: 320),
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

  Future<void> _continueOffline() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await ref.read(authProvider.notifier).enterOfflineMode();
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isLastSlide = _currentPage == kOnboardingSlides.length - 1;
    final activeSlide = kOnboardingSlides[_currentPage];
    final spotlightColor = _interpolatedAccent();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: CyberNoirTheme.boardBgFull,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: CyberNoirTheme.boardBgFull,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: CyberNoirTheme.boardBgFull,
        body: OnboardingSpotlightBackdrop(
          accentColor: spotlightColor,
          pageOffset: _pageOffset,
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  children: [
                    OnboardingStepBar(
                      currentIndex: _currentPage,
                      totalCount: kOnboardingSlides.length,
                      accentColor: activeSlide.accent,
                      isLastSlide: isLastSlide,
                      isSubmitting: _isSubmitting,
                      reduceMotion: reduceMotion,
                      onSkip: () => _finishAndNavigate('/login'),
                    ),
                    Expanded(
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: kOnboardingSlides.length,
                        onPageChanged: (index) {
                          if (!reduceMotion) {
                            HapticFeedback.selectionClick();
                          }
                          setState(() => _currentPage = index);
                        },
                        itemBuilder: (context, index) {
                          final parallax = (index - _pageOffset).clamp(-1.0, 1.0);
                          return _SlideView(
                            slide: kOnboardingSlides[index],
                            isActive: index == _currentPage,
                            parallaxOffset: parallax,
                            reduceMotion: reduceMotion,
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 6, 24, 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OnboardingPageIndicator(
                            currentIndex: _currentPage,
                            totalCount: kOnboardingSlides.length,
                            accentColor: activeSlide.accent,
                            reduceMotion: reduceMotion,
                            onSelectPage: _animateToPage,
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 112,
                            child: AnimatedSwitcher(
                              duration: reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 220),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              child: !isLastSlide
                                  ? Column(
                                      key: const ValueKey('onboarding-next'),
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        OnboardingActionButton(
                                          label: 'Next',
                                          trailingIcon: LucideIcons.arrowRight,
                                          gradientTop: activeSlide.ctaTop,
                                          gradientBottom: activeSlide.ctaBottom,
                                          onPressed: _isSubmitting
                                              ? null
                                              : () => _animateToPage(
                                                    _currentPage + 1,
                                                  ),
                                        ),
                                        const SizedBox(height: 6),
                                        TextButton(
                                          onPressed: _isSubmitting
                                              ? null
                                              : () => _finishAndNavigate('/login'),
                                          style: TextButton.styleFrom(
                                            foregroundColor:
                                                CyberNoirTheme.textSecondary,
                                          ),
                                          child: const Text(
                                            'Already have an account? Log in',
                                          ),
                                        ),
                                      ],
                                    )
                                  : Column(
                                      key: const ValueKey('onboarding-finish'),
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        OnboardingActionButton(
                                          label: 'Get started',
                                          trailingIcon: LucideIcons.arrowRight,
                                          gradientTop: activeSlide.ctaTop,
                                          gradientBottom: activeSlide.ctaBottom,
                                          isLoading: _isSubmitting,
                                          onPressed: _isSubmitting
                                              ? null
                                              : () =>
                                                  _finishAndNavigate('/register'),
                                        ),
                                        const SizedBox(height: 12),
                                        SizedBox(
                                          width: double.infinity,
                                          child: OutlinedButton(
                                            onPressed: _isSubmitting
                                                ? null
                                                : () =>
                                                    _finishAndNavigate('/login'),
                                            style: OutlinedButton.styleFrom(
                                              backgroundColor:
                                                  CyberNoirTheme.boardCard,
                                              side: const BorderSide(
                                                color:
                                                    CyberNoirTheme.boardBorder,
                                              ),
                                              minimumSize: const Size(44, 50),
                                              shape: const RoundedRectangleBorder(
                                                borderRadius: BorderRadius.all(
                                                  Radius.circular(999),
                                                ),
                                              ),
                                            ),
                                            child: const Text('Log in'),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextButton.icon(
                            onPressed: _isSubmitting ? null : _continueOffline,
                            icon: const Icon(
                              LucideIcons.hardDrive,
                              size: 15,
                              color: CyberNoirTheme.emeraldGreen,
                            ),
                            label: const Text(
                              'Continue Offline · Local Mode',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: CyberNoirTheme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({
    required this.slide,
    required this.isActive,
    required this.parallaxOffset,
    required this.reduceMotion,
  });

  final OnboardingSlideData slide;
  final bool isActive;
  final double parallaxOffset;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OnboardingHeroBento(
            slide: slide,
            parallaxOffset: parallaxOffset,
            reduceMotion: reduceMotion,
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: slide.accent,
                  boxShadow: [
                    BoxShadow(
                      color: slide.accent.withValues(alpha: 0.6),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  slide.eyebrow,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                    color: slide.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            slide.title,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
              height: 1.15,
              color: CyberNoirTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            slide.description,
            style: const TextStyle(
              fontSize: 15,
              color: CyberNoirTheme.textSecondary,
              height: 1.48,
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: CyberNoirTheme.boardCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: CyberNoirTheme.boardSeparator),
            ),
            child: Column(
              children: [
                for (int i = 0; i < slide.highlights.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _HighlightRow(
                    text: slide.highlights[i],
                    accent: slide.accent,
                    index: i,
                    isActive: isActive,
                    reduceMotion: reduceMotion,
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

class _HighlightRow extends StatelessWidget {
  const _HighlightRow({
    required this.text,
    required this.accent,
    required this.index,
    required this.isActive,
    required this.reduceMotion,
  });

  final String text;
  final Color accent;
  final int index;
  final bool isActive;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          margin: const EdgeInsets.only(top: 1),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accent.withValues(alpha: 0.14),
            border: Border.all(color: accent.withValues(alpha: 0.36)),
          ),
          child: Icon(
            LucideIcons.check,
            size: 13,
            color: accent,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              color: CyberNoirTheme.textPrimary,
              height: 1.4,
            ),
          ),
        ),
      ],
    );

    if (reduceMotion || !isActive) return row;

    return TweenAnimationBuilder<double>(
      key: ValueKey('hl-$index-$text'),
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 240 + (index * 70)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1.0 - value) * 8.0),
            child: child,
          ),
        );
      },
      child: row,
    );
  }
}
