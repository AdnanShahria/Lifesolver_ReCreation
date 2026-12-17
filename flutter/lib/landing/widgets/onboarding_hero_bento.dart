import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import 'onboarding_models.dart';

/// ObsidianUI-inspired mini Bento showcase card tailored to each LifeSolver vertical.
class OnboardingHeroBento extends StatelessWidget {
  const OnboardingHeroBento({
    super.key,
    required this.slide,
    required this.parallaxOffset,
    required this.reduceMotion,
  });

  final OnboardingSlideData slide;
  final double parallaxOffset;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final shiftX = reduceMotion ? 0.0 : parallaxOffset * 18.0;

    return Container(
      height: 214,
      width: double.infinity,
      decoration: BoxDecoration(
        color: CyberNoirTheme.boardCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: slide.accent.withValues(alpha: 0.28),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.42),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: slide.accent.withValues(alpha: 0.10),
            blurRadius: 34,
            spreadRadius: -8,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.45, -0.6),
                    radius: 1.15,
                    colors: [
                      slide.accent.withValues(alpha: 0.14),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Top specular hairline for crisp BoardUI card depth
            Positioned(
              top: 0,
              left: 20,
              right: 20,
              height: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      slide.accent.withValues(alpha: 0.55),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(shiftX, 0),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _buildPreviewContent(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewContent() {
    switch (slide.kind) {
      case OnboardingSlideKind.os:
        return _OsBentoPreview(accent: slide.accent);
      case OnboardingSlideKind.planner:
        return _PlannerBentoPreview(accent: slide.accent);
      case OnboardingSlideKind.finance:
        return _FinanceBentoPreview(accent: slide.accent);
      case OnboardingSlideKind.security:
        return _SecurityBentoPreview(accent: slide.accent);
    }
  }
}

class _OsBentoPreview extends StatelessWidget {
  const _OsBentoPreview({required this.accent});

  final Color accent;

  static const List<(IconData, String)> _modules = [
    (LucideIcons.checkSquare, 'Planner'),
    (LucideIcons.wallet, 'Finance'),
    (LucideIcons.activity, 'Habits'),
    (LucideIcons.target, 'Goals'),
    (LucideIcons.brain, 'Focus'),
    (LucideIcons.layers, 'Notes'),
    (LucideIcons.calendarClock, 'Schedule'),
    (LucideIcons.users, 'Circles'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            _BrandLogoBadge(accent: accent),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Command Hub',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: CyberNoirTheme.textPrimary,
                    ),
                  ),
                  Text(
                    'Unified daily workspace',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: CyberNoirTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            _StatusPill(label: '8 MODULES', color: accent),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Column(
            children: [
              for (int row = 0; row < 2; row++) ...[
                if (row > 0) const SizedBox(height: 8),
                Expanded(
                  child: Row(
                    children: [
                      for (int col = 0; col < 4; col++) ...[
                        if (col > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _ModuleMiniTile(
                            icon: _modules[row * 4 + col].$1,
                            label: _modules[row * 4 + col].$2,
                            accent: accent,
                            highlighted: (row * 4 + col) < 2,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ModuleMiniTile extends StatelessWidget {
  const _ModuleMiniTile({
    required this.icon,
    required this.label,
    required this.accent,
    required this.highlighted,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted
            ? accent.withValues(alpha: 0.14)
            : CyberNoirTheme.boardInput.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: highlighted
              ? accent.withValues(alpha: 0.35)
              : CyberNoirTheme.boardSeparator,
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: highlighted ? accent : CyberNoirTheme.textSecondary,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: highlighted ? FontWeight.w600 : FontWeight.w500,
                color: highlighted
                    ? CyberNoirTheme.textPrimary
                    : CyberNoirTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlannerBentoPreview extends StatelessWidget {
  const _PlannerBentoPreview({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _MiniChip(label: 'Today', accent: accent, active: true),
                    const SizedBox(width: 6),
                    _MiniChip(label: 'Kanban', accent: accent, active: false),
                    const SizedBox(width: 6),
                    _MiniChip(label: 'Matrix', accent: accent, active: false),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(LucideIcons.sparkles, size: 15, color: accent),
          ],
        ),
        const SizedBox(height: 10),
        _MockTaskTile(
          title: 'Finalize sprint milestones',
          tag: 'Q1 • Urgent',
          tagColor: CyberNoirTheme.emeraldGreen,
          checked: true,
          accent: accent,
        ),
        const SizedBox(height: 8),
        _MockTaskTile(
          title: 'Review monthly ledger guardrails',
          tag: 'Today • 4:00 PM',
          tagColor: accent,
          checked: false,
          accent: accent,
        ),
      ],
    );
  }
}

class _MockTaskTile extends StatelessWidget {
  const _MockTaskTile({
    required this.title,
    required this.tag,
    required this.tagColor,
    required this.checked,
    required this.accent,
  });

  final String title;
  final String tag;
  final Color tagColor;
  final bool checked;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: CyberNoirTheme.boardInput.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: checked
              ? accent.withValues(alpha: 0.32)
              : CyberNoirTheme.boardSeparator,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: checked ? accent : Colors.transparent,
              border: Border.all(
                color: checked ? accent : CyberNoirTheme.textMuted,
                width: 1.5,
              ),
            ),
            child: checked
                ? const Icon(LucideIcons.check, size: 12, color: Colors.white)
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: checked
                        ? CyberNoirTheme.textSecondary
                        : CyberNoirTheme.textPrimary,
                    decoration: checked ? TextDecoration.lineThrough : null,
                    decorationColor: CyberNoirTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tagColor,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        tag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: CyberNoirTheme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FinanceBentoPreview extends StatelessWidget {
  const _FinanceBentoPreview({required this.accent});

  final Color accent;

  static const List<double> _barHeights = [0.42, 0.65, 0.52, 0.88, 0.72, 0.95];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Net Cashflow',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: CyberNoirTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Flexible(
                        child: Text(
                          '৳48,250',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                            color: CyberNoirTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: CyberNoirTheme.successSurface,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.arrowUpRight,
                              size: 11,
                              color: CyberNoirTheme.emeraldGreen,
                            ),
                            SizedBox(width: 2),
                            Text(
                              '12.4%',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: CyberNoirTheme.emeraldGreen,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (int i = 0; i < _barHeights.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Container(
                    width: 8,
                    height: 44 * _barHeights[i],
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: i == _barHeights.length - 1
                          ? accent
                          : accent.withValues(alpha: 0.28),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: CyberNoirTheme.boardInput.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: CyberNoirTheme.boardSeparator),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.walletCards, size: 14, color: accent),
                        const SizedBox(width: 6),
                        const Flexible(
                          child: Text(
                            'Monthly Guardrail',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: CyberNoirTheme.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    '68% used',
                    style: TextStyle(
                      fontSize: 11,
                      color: CyberNoirTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: 0.68,
                  minHeight: 6,
                  backgroundColor: CyberNoirTheme.boardCard,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SecurityBentoPreview extends StatelessWidget {
  const _SecurityBentoPreview({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: accent.withValues(alpha: 0.14),
                    ),
                  ),
                ),
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.08),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.28),
                    ),
                  ),
                ),
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.18),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Icon(
                    LucideIcons.shieldCheck,
                    size: 26,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _SecurityPill(
                icon: LucideIcons.shield,
                label: 'Encrypted',
                accent: accent,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SecurityPill(
                icon: LucideIcons.smartphone,
                label: '6-digit OTP',
                accent: accent,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SecurityPill(
                icon: LucideIcons.user,
                label: 'Google SSO',
                accent: accent,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SecurityPill extends StatelessWidget {
  const _SecurityPill({
    required this.icon,
    required this.label,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: CyberNoirTheme.boardInput.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: CyberNoirTheme.boardSeparator),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 12.5, color: accent),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: CyberNoirTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandLogoBadge extends StatelessWidget {
  const _BrandLogoBadge({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: accent.withValues(alpha: 0.42)),
        color: accent.withValues(alpha: 0.14),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.asset(
          'assets/images/logo.png',
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Icon(
            LucideIcons.layoutGrid,
            size: 18,
            color: accent,
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: color,
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.label,
    required this.accent,
    required this.active,
  });

  final String label;
  final Color accent;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active
            ? accent.withValues(alpha: 0.18)
            : CyberNoirTheme.boardInput,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: active
              ? accent.withValues(alpha: 0.45)
              : CyberNoirTheme.boardSeparator,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: active ? CyberNoirTheme.textPrimary : CyberNoirTheme.textMuted,
        ),
      ),
    );
  }
}
