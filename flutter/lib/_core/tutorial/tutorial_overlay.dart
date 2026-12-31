import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../app_language_provider.dart';
import 'tutorial_models.dart';
import 'tutorial_provider.dart';

/// Convenience helper so any module (including Mind & Focus) can open a module
/// tutorial picker or start a specific module guide in one line.
void showModuleTutorialSheet(
  BuildContext context,
  WidgetRef ref, {
  TutorialModule? preferredModule,
}) {
  final c = FinanceColors.of(context);
  final lang = ref.read(appLanguageProvider);
  final tutorialState = ref.read(appTutorialProvider);

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: c.bgPrimary,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.borderButton,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: c.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: c.accent.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Icon(
                      LucideIcons.bookOpen,
                      size: 18,
                      color: c.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          trLang(
                            lang,
                            en: 'Guided Tutorials',
                            bn: 'সহজ অ্যাপ গাইড',
                          ),
                          style: FinanceTypography.display(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        Text(
                          trLang(
                            lang,
                            en: 'Replay any quick tour anytime',
                            bn: 'যেকোনো সময় যেকোনো গাইড আবার দেখুন',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (preferredModule != null) ...[
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    ref
                        .read(appTutorialProvider.notifier)
                        .startModule(preferredModule);
                  },
                  icon: Icon(preferredModule.icon, size: 17),
                  label: Text(
                    trLang(
                      lang,
                      en: 'Start ${preferredModule.title('en')}',
                      bn: '${preferredModule.title('bn')} শুরু করুন',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  ref.read(appTutorialProvider.notifier).startFullTour();
                },
                icon: const Icon(LucideIcons.sparkles, size: 16),
                label: Text(
                  trLang(
                    lang,
                    en: 'Replay Full App Tour',
                    bn: 'সম্পূর্ণ অ্যাপ ট্যুর আবার দেখুন',
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final m in TutorialCatalog.tourOrder)
                        ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          leading: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: c.bgSecondary,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.borderButton),
                            ),
                            child: Icon(
                              m.icon,
                              size: 16,
                              color: m == preferredModule
                                  ? c.accent
                                  : c.textSecondary,
                            ),
                          ),
                          title: Text(
                            m.title(lang),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            m.subtitle(lang),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: c.textSecondary,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (tutorialState.hasSeen(m))
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: Icon(
                                    LucideIcons.checkCircle2,
                                    size: 14,
                                    color: c.emerald,
                                  ),
                                ),
                              Icon(
                                LucideIcons.chevronRight,
                                size: 15,
                                color: c.textTertiary,
                              ),
                            ],
                          ),
                          onTap: () {
                            Navigator.of(sheetCtx).pop();
                            ref
                                .read(appTutorialProvider.notifier)
                                .startModule(m);
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Hosts the animated true-spotlight coach-mark tutorial overlay inside AppShell.
/// Mirrors the website's `TourOverlay.tsx`:
/// - Auto-scrolls off-screen target widgets into view
/// - Cuts a bright rounded-rectangle spotlight hole directly over the element
/// - Draws a crisp glowing cyan focus ring around the target
/// - Positions a compact, sleek bilingual guide card cleanly beside/above/below
///   the spotlight without obscuring it.
class TutorialOverlayHost extends ConsumerStatefulWidget {
  const TutorialOverlayHost({super.key});

  @override
  ConsumerState<TutorialOverlayHost> createState() =>
      _TutorialOverlayHostState();
}

class _TutorialOverlayHostState extends ConsumerState<TutorialOverlayHost> {
  static const double _cardMaxWidth = 340.0;
  static const double _cardEdgePadding = 16.0;
  static const double _spotlightGap = 14.0;
  static const Color _ringCyan = Color(0xFF22D3EE);
  static const Color _ringIndigo = Color(0xFF6366F1);

  String? _lastStepId;
  Rect? _measuredRect;
  Size _lastScreenSize = Size.zero;

  Rect? _measureTarget(GlobalKey? key, double pad, Size screen) {
    if (key == null) return null;
    final ctx = key.currentContext;
    if (ctx == null) return null;
    final renderObj = ctx.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize) return null;
    if (renderObj.size.width <= 4 || renderObj.size.height <= 4) return null;
    final topLeft = renderObj.localToGlobal(Offset.zero);
    final raw = (topLeft & renderObj.size).inflate(pad);
    final left = raw.left.clamp(4.0, (screen.width - 12).clamp(4.0, double.infinity));
    final top = raw.top.clamp(4.0, (screen.height - 12).clamp(4.0, double.infinity));
    final right = raw.right.clamp(left + 8, (screen.width - 4).clamp(left + 8, double.infinity));
    final bottom = raw.bottom.clamp(top + 8, (screen.height - 4).clamp(top + 8, double.infinity));
    return Rect.fromLTRB(left, top, right, bottom);
  }

  void _syncStepTarget(TutorialStep step, Size screen) {
    final targetCtx = step.targetKey?.currentContext;
    if (targetCtx != null) {
      final box = targetCtx.findRenderObject();
      if (box is RenderBox && box.hasSize) {
        final topLeft = box.localToGlobal(Offset.zero);
        final bottom = topLeft.dy + box.size.height;
        final needsScroll = topLeft.dy < 72 || bottom > screen.height - 72;
        if (needsScroll) {
          Scrollable.ensureVisible(
            targetCtx,
            alignment: 0.42,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
          ).whenComplete(() {
            if (!mounted) return;
            final updated = _measureTarget(
              step.targetKey,
              step.highlightPadding,
              MediaQuery.sizeOf(context),
            );
            if (updated != _measuredRect) {
              setState(() => _measuredRect = updated);
            }
          });
        }
      }
    }

    // Immediate measure + post-animation re-measure to match web rAF + timeout
    final immediate = _measureTarget(step.targetKey, step.highlightPadding, screen);
    if (mounted && immediate != _measuredRect) {
      setState(() => _measuredRect = immediate);
    }

    Future<void>.delayed(const Duration(milliseconds: 140), () {
      if (!mounted || _lastStepId != step.id) return;
      final re = _measureTarget(
        step.targetKey,
        step.highlightPadding,
        MediaQuery.sizeOf(context),
      );
      if (re != _measuredRect) {
        setState(() => _measuredRect = re);
      }
    });

    Future<void>.delayed(const Duration(milliseconds: 310), () {
      if (!mounted || _lastStepId != step.id) return;
      final re = _measureTarget(
        step.targetKey,
        step.highlightPadding,
        MediaQuery.sizeOf(context),
      );
      if (re != _measuredRect) {
        setState(() => _measuredRect = re);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tutorial = ref.watch(appTutorialProvider);
    final step = tutorial.currentStep;
    if (!tutorial.isVisible || step == null) {
      _lastStepId = null;
      _measuredRect = null;
      return const SizedBox.shrink();
    }

    final screen = MediaQuery.sizeOf(context);
    final safePadding = MediaQuery.paddingOf(context);
    if (_lastStepId != step.id || _lastScreenSize != screen) {
      _lastStepId = step.id;
      _lastScreenSize = screen;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _lastStepId != step.id) return;
        _syncStepTarget(step, MediaQuery.sizeOf(context));
      });
    }

    final lang = ref.watch(appLanguageProvider);
    final isBn = lang == 'bn';
    final c = FinanceColors.of(context);
    final isDark = c.isDark;
    final total = tutorial.activeSteps.length;
    final index = tutorial.activeIndex;
    final isFirst = index == 0;
    final isLast = index == total - 1;
    final targetRect = _measuredRect ??
        _measureTarget(step.targetKey, step.highlightPadding, screen);
    final ctaLabel = step.ctaLabel(lang);
    final tipText = step.tip(lang);

    final primaryLabel = ctaLabel ??
        (isLast
            ? (isBn ? 'শেষ করুন' : 'Finish')
            : (isBn ? 'পরবর্তী' : 'Next'));

    final cardWidth = (screen.width - _cardEdgePadding * 2)
        .clamp(220.0, _cardMaxWidth);

    final cardWidget = Material(
      color: Colors.transparent,
      child: SizedBox(
        width: cardWidth,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF0E121D).withValues(alpha: 0.98)
                : Colors.white.withValues(alpha: 0.98),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isDark
                  ? const Color(0xFF283044)
                  : const Color(0xFFE2E8F0),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.60 : 0.22),
                blurRadius: 36,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Compact header matching web TourOverlay: icon + Guide · Step X/Y + title + X
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: c.accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      isFirst ? LucideIcons.sparkles : step.icon,
                      size: 16,
                      color: c.accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isBn
                              ? 'গাইড · ধাপ ${index + 1} / $total'
                              : 'GUIDE · STEP ${index + 1} OF $total',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: c.accent,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          step.title(lang),
                          style: FinanceTypography.display(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref.read(appTutorialProvider.notifier).skip();
                    },
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: Icon(
                        LucideIcons.x,
                        size: 16,
                        color: c.textTertiary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),

              // Description copy
              Text(
                step.body(lang),
                style: TextStyle(
                  fontSize: 12.8,
                  height: 1.5,
                  color: c.textSecondary,
                ),
              ),

              if (tipText != null && tipText.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: c.amber.withValues(alpha: isDark ? 0.10 : 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: c.amber.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(LucideIcons.lightbulb, size: 13, color: c.amber),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          tipText,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.38,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 13),

              // Progress dots (matching web active pill + inactive dots)
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (total <= 10)
                    for (var i = 0; i < total; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: i == index ? 20 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == index
                              ? c.accent
                              : (i < index
                                  ? c.accent.withValues(alpha: 0.45)
                                  : c.borderButton),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      )
                  else
                    Text(
                      '${index + 1} / $total',
                      style: FinanceTypography.mono(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: c.textSecondary,
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 13),

              // Bottom controls: Skip | Back + Next / Open Planner / Finish
              Row(
                children: [
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: c.textTertiary,
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      ref.read(appTutorialProvider.notifier).skip();
                    },
                    child: Text(
                      isBn ? 'বাদ দিন' : 'Skip',
                      style: const TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (!isFirst) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.textPrimary,
                        side: BorderSide(color: c.borderButton),
                        backgroundColor: c.bgSecondary,
                        visualDensity: VisualDensity.compact,
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        ref.read(appTutorialProvider.notifier).previousStep();
                      },
                      icon: const Icon(LucideIcons.arrowLeft, size: 13.5),
                      label: Text(
                        isBn ? 'পিছনে' : 'Back',
                        style: const TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: c.accent,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      if (ctaLabel != null && step.ctaRoute != null) {
                        final targetRoute = step.ctaRoute!;
                        final router = GoRouter.maybeOf(context);
                        ref.read(appTutorialProvider.notifier).finishCurrent();
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          try {
                            router?.go(targetRoute);
                          } catch (_) {}
                        });
                        return;
                      }
                      if (isLast) {
                        ref.read(appTutorialProvider.notifier).finishCurrent();
                      } else {
                        ref.read(appTutorialProvider.notifier).nextStep();
                      }
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          primaryLabel,
                          style: const TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (!isLast || (ctaLabel != null && step.ctaRoute != null)) ...[
                          const SizedBox(width: 5),
                          const Icon(LucideIcons.arrowRight, size: 13.5),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    // Smart card placement that NEVER obscures the spotlight cutout on phones or tablets
    final double safeTop = safePadding.top + 12;
    final double safeBottom = safePadding.bottom + 12;
    final double spaceAbove = targetRect == null ? 0 : (targetRect.top - safeTop);
    final double spaceBelow = targetRect == null ? 0 : (screen.height - safeBottom - targetRect.bottom);
    final bool placeBelow = targetRect != null && spaceBelow >= spaceAbove;
    final bool isLargeTarget = targetRect != null &&
        spaceAbove < 210 &&
        spaceBelow < 210;

    return Stack(
      children: [
        // True dark spotlight veil cutting out an unobstructed bright hole over the target
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              ref.read(appTutorialProvider.notifier).skip();
            },
            child: CustomPaint(
              painter: _SpotlightBackdropPainter(
                targetRect: targetRect,
                scrimColor: const Color(0xB805070F), // rgba(5, 7, 15, 0.72) matching web
                ringColor: _ringCyan,
                glowColor: _ringIndigo,
              ),
            ),
          ),
        ),
        // Animated crisp guide card positioned cleanly away from the spotlight
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: (targetRect == null || isLargeTarget)
                ? Center(
                    key: ValueKey('center_${step.id}'),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        _cardEdgePadding,
                        safeTop,
                        _cardEdgePadding,
                        safeBottom,
                      ),
                      child: SingleChildScrollView(child: cardWidget),
                    ),
                  )
                : Align(
                    key: ValueKey('spot_${step.id}'),
                    alignment: placeBelow
                        ? Alignment.topCenter
                        : Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        _cardEdgePadding,
                        placeBelow
                            ? (targetRect.bottom + _spotlightGap)
                                .clamp(safeTop, screen.height - 180)
                            : safeTop,
                        _cardEdgePadding,
                        placeBelow
                            ? safeBottom
                            : (screen.height - targetRect.top + _spotlightGap)
                                .clamp(safeBottom, screen.height - 180),
                      ),
                      child: SingleChildScrollView(child: cardWidget),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _SpotlightBackdropPainter extends CustomPainter {
  const _SpotlightBackdropPainter({
    required this.targetRect,
    required this.scrimColor,
    required this.ringColor,
    required this.glowColor,
  });

  final Rect? targetRect;
  final Color scrimColor;
  final Color ringColor;
  final Color glowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Offset.zero & size;
    if (targetRect == null) {
      canvas.drawRect(fullRect, Paint()..color = scrimColor);
      return;
    }

    final cutout = RRect.fromRectAndRadius(targetRect!, const Radius.circular(16));
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(fullRect)
      ..addRRect(cutout);

    canvas.drawPath(path, Paint()..color = scrimColor);

    // Outer subtle indigo ambient glow (matching web TourOverlay)
    canvas.drawRRect(
      cutout.inflate(2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = glowColor.withValues(alpha: 0.32)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // Soft cyan halo ring
    canvas.drawRRect(
      cutout.inflate(3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = ringColor.withValues(alpha: 0.18),
    );

    // Crisp elevated cyan focus ring strictly around the bright cutout
    canvas.drawRRect(
      cutout,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = ringColor,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightBackdropPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect ||
        oldDelegate.scrimColor != scrimColor ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.glowColor != glowColor;
  }
}
