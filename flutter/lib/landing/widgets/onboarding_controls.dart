import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../_core/theme.dart';

/// Top progress bar + step counter pill + Skip control for onboarding.
class OnboardingStepBar extends StatelessWidget {
  const OnboardingStepBar({
    super.key,
    required this.currentIndex,
    required this.totalCount,
    required this.accentColor,
    required this.isLastSlide,
    required this.isSubmitting,
    required this.reduceMotion,
    required this.onSkip,
  });

  final int currentIndex;
  final int totalCount;
  final Color accentColor;
  final bool isLastSlide;
  final bool isSubmitting;
  final bool reduceMotion;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final progress = ((currentIndex + 1) / totalCount).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: CyberNoirTheme.boardCard,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: CyberNoirTheme.boardSeparator),
            ),
            child: Text(
              '${currentIndex + 1} of $totalCount',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: CyberNoirTheme.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Container(
                height: 4,
                color: CyberNoirTheme.boardSeparator,
                alignment: Alignment.centerLeft,
                child: AnimatedFractionallySizedBox(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  widthFactor: progress,
                  heightFactor: 1.0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (!isLastSlide)
            TextButton(
              onPressed: isSubmitting ? null : onSkip,
              style: TextButton.styleFrom(
                foregroundColor: accentColor,
                minimumSize: const Size(48, 44),
              ),
              child: const Text('Skip'),
            )
          else
            const SizedBox(width: 48, height: 44),
        ],
      ),
    );
  }
}

/// Interactive pill pagination dots with Transitions.dev sliding width & haptics.
class OnboardingPageIndicator extends StatelessWidget {
  const OnboardingPageIndicator({
    super.key,
    required this.currentIndex,
    required this.totalCount,
    required this.accentColor,
    required this.reduceMotion,
    required this.onSelectPage,
  });

  final int currentIndex;
  final int totalCount;
  final Color accentColor;
  final bool reduceMotion;
  final ValueChanged<int> onSelectPage;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(totalCount, (index) {
        final active = index == currentIndex;
        return Semantics(
          button: true,
          label: 'Slide ${index + 1} of $totalCount',
          selected: active,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (!reduceMotion) {
                HapticFeedback.selectionClick();
              }
              onSelectPage(index);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: AnimatedContainer(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                height: 7,
                width: active ? 28 : 8,
                decoration: BoxDecoration(
                  color: active ? accentColor : CyberNoirTheme.boardBorder,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: accentColor.withValues(alpha: 0.45),
                            blurRadius: 8,
                          ),
                        ]
                      : null,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// Tactile BoardUI + ObsidianUI pill CTA button with slide-adaptive gradient.
class OnboardingActionButton extends StatefulWidget {
  const OnboardingActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.gradientTop,
    required this.gradientBottom,
    this.isLoading = false,
    this.trailingIcon,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color gradientTop;
  final Color gradientBottom;
  final bool isLoading;
  final IconData? trailingIcon;

  @override
  State<OnboardingActionButton> createState() => _OnboardingActionButtonState();
}

class _OnboardingActionButtonState extends State<OnboardingActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.isLoading;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled
            ? (_) {
                if (!reduceMotion) {
                  HapticFeedback.lightImpact();
                }
                setState(() => _pressed = true);
              }
            : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled ? widget.onPressed : null,
        child: AnimatedScale(
          scale: (!reduceMotion && _pressed) ? 0.965 : 1.0,
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 120),
          curve: const Cubic(0.22, 1, 0.36, 1),
          child: AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 180),
            height: 50,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: !enabled
                    ? const [Color(0xFF27272A), Color(0xFF1F1F23)]
                    : (_pressed
                        ? [widget.gradientBottom, widget.gradientBottom]
                        : [widget.gradientTop, widget.gradientBottom]),
              ),
              border: Border.all(
                color: enabled
                    ? Colors.white.withValues(alpha: 0.22)
                    : CyberNoirTheme.boardSeparator,
              ),
              boxShadow: enabled
                  ? [
                      BoxShadow(
                        color: widget.gradientBottom.withValues(alpha: 0.44),
                        blurRadius: 18,
                        spreadRadius: -4,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              children: [
                if (enabled)
                  Positioned(
                    top: 0,
                    left: 18,
                    right: 18,
                    height: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.white.withValues(alpha: 0.38),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                Center(
                  child: widget.isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.label,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: enabled
                                    ? Colors.white
                                    : CyberNoirTheme.textMuted,
                              ),
                            ),
                            if (widget.trailingIcon != null) ...[
                              const SizedBox(width: 8),
                              Icon(
                                widget.trailingIcon,
                                size: 17,
                                color: enabled
                                    ? Colors.white
                                    : CyberNoirTheme.textMuted,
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
