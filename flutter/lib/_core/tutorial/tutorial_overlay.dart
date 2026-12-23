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

/// Hosts the animated spotlight / coach-mark tutorial card overlay inside AppShell.
/// Gracefully renders a crisp centered card whenever [TutorialStep.targetKey]
/// is null or not currently attached in the widget tree.
class TutorialOverlayHost extends ConsumerWidget {
  const TutorialOverlayHost({super.key});

  Rect? _resolveTargetRect(GlobalKey? key) {
    if (key == null) return null;
    final ctx = key.currentContext;
    if (ctx == null) return null;
    final renderObj = ctx.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize) return null;
    final topLeft = renderObj.localToGlobal(Offset.zero);
    return (topLeft & renderObj.size).inflate(8);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tutorial = ref.watch(appTutorialProvider);
    final step = tutorial.currentStep;
    if (!tutorial.isVisible || step == null) {
      return const SizedBox.shrink();
    }

    final lang = ref.watch(appLanguageProvider);
    final c = FinanceColors.of(context);
    final isDark = c.isDark;
    final total = tutorial.activeSteps.length;
    final index = tutorial.activeIndex;
    final isFirst = index == 0;
    final isLast = index == total - 1;
    final targetRect = _resolveTargetRect(step.targetKey);
    final screen = MediaQuery.sizeOf(context);
    final ctaLabel = step.ctaLabel(lang);
    final tipText = step.tip(lang);

    final cardWidget = Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF121622) : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: c.accent.withValues(alpha: isDark ? 0.40 : 0.30),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.20),
                blurRadius: 34,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Module badge + skip
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: c.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(step.module.icon, size: 12, color: c.accent),
                        const SizedBox(width: 5),
                        Text(
                          step.module.title(lang),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: c.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: c.textSecondary,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      ref.read(appTutorialProvider.notifier).skip();
                    },
                    child: Text(
                      trLang(lang, en: 'Skip', bn: 'এড়িয়ে যান'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Icon + Title
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: c.accent.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Icon(step.icon, size: 22, color: c.accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        step.title(lang),
                        style: FinanceTypography.display(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Body copy
              Text(
                step.body(lang),
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: c.textSecondary,
                ),
              ),

              if (tipText != null && tipText.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: c.amber.withValues(alpha: isDark ? 0.10 : 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: c.amber.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        LucideIcons.lightbulb,
                        size: 14,
                        color: c.amber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tipText,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (ctaLabel != null && step.ctaRoute != null) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    final targetRoute = step.ctaRoute!;
                    final router = GoRouter.maybeOf(context);
                    ref.read(appTutorialProvider.notifier).finishCurrent();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      try {
                        router?.go(targetRoute);
                      } catch (_) {}
                    });
                  },
                  icon: const Icon(LucideIcons.arrowRight, size: 16),
                  label: Text(ctaLabel),
                ),
              ],

              const SizedBox(height: 18),

              // Progress dots + Back / Next
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (total <= 10)
                          for (var i = 0; i < total; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: i == index ? 18 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: i == index
                                    ? c.accent
                                    : c.textTertiary.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            )
                        else
                          Text(
                            '${index + 1} / $total',
                            style: FinanceTypography.mono(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: c.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!isFirst) ...[
                    TextButton(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        ref.read(appTutorialProvider.notifier).previousStep();
                      },
                      child: Text(trLang(lang, en: 'Back', bn: 'পিছনে')),
                    ),
                    const SizedBox(width: 4),
                  ],
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(86, 40),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                    ),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      if (isLast) {
                        ref.read(appTutorialProvider.notifier).finishCurrent();
                      } else {
                        ref.read(appTutorialProvider.notifier).nextStep();
                      }
                    },
                    child: Text(
                      isLast
                          ? trLang(lang, en: 'Got it', bn: 'বুঝেছি')
                          : trLang(lang, en: 'Next', bn: 'পরবর্তী'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    final bool placeAboveTarget = targetRect != null &&
        targetRect.center.dy > screen.height * 0.56;
    final double spotTop = targetRect == null
        ? 0.0
        : (targetRect.bottom + 18).clamp(48.0, (screen.height - 260).clamp(48.0, double.infinity));
    final double spotBottom = targetRect == null
        ? 0.0
        : (screen.height - targetRect.top + 18).clamp(48.0, (screen.height - 260).clamp(48.0, double.infinity));

    return Stack(
      children: [
        // Dimmed backdrop with optional spotlight cutout
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: CustomPaint(
              painter: _SpotlightBackdropPainter(
                targetRect: targetRect,
                accentColor: c.accent,
                scrimColor: Colors.black.withValues(alpha: isDark ? 0.68 : 0.52),
              ),
            ),
          ),
        ),
        // Animated step card (keep Positioned outside AnimatedSwitcher to prevent ParentData errors)
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: targetRect == null
                ? Center(
                    key: ValueKey('center_${step.id}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: SingleChildScrollView(child: cardWidget),
                    ),
                  )
                : Align(
                    key: ValueKey('spot_${step.id}'),
                    alignment: placeAboveTarget
                        ? Alignment.bottomCenter
                        : Alignment.topCenter,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        placeAboveTarget ? 20 : spotTop,
                        20,
                        placeAboveTarget ? spotBottom : 20,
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
    required this.accentColor,
    required this.scrimColor,
  });

  final Rect? targetRect;
  final Color accentColor;
  final Color scrimColor;

  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Offset.zero & size;
    if (targetRect == null) {
      canvas.drawRect(fullRect, Paint()..color = scrimColor);
      return;
    }

    final cutout = RRect.fromRectAndRadius(targetRect!, const Radius.circular(18));
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(fullRect)
      ..addRRect(cutout);

    canvas.drawPath(path, Paint()..color = scrimColor);
    canvas.drawRRect(
      cutout,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = accentColor.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightBackdropPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.scrimColor != scrimColor;
  }
}
