part of '../auth_widgets.dart';

class AuthBackdropScaffold extends StatelessWidget {
  const AuthBackdropScaffold({
    super.key,
    required this.child,
    this.topBar,
    this.footer,
  });

  final Widget child;
  final Widget? topBar;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: CyberNoirTheme.boardBgFull,
      body: Stack(
        children: [
          // Top Aceternity radial cyan spotlight
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.78),
                    radius: 1.05,
                    colors: [
                      CyberNoirTheme.cyan500.withValues(alpha: 0.16),
                      CyberNoirTheme.logoCyan.withValues(alpha: 0.04),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                if (topBar != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: topBar!,
                    ),
                  ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 20,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _AuthCardContainer(
                              reduceMotion: reduceMotion,
                              child: child,
                            ),
                            if (footer != null) ...[
                              const SizedBox(height: 16),
                              footer!,
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthCardContainer extends StatelessWidget {
  const _AuthCardContainer({
    required this.child,
    required this.reduceMotion,
  });

  final Widget child;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: CyberNoirTheme.boardCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: CyberNoirTheme.boardSeparator),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.48),
            blurRadius: 36,
            offset: const Offset(0, 18),
          ),
          BoxShadow(
            color: CyberNoirTheme.cyan500.withValues(alpha: 0.05),
            blurRadius: 40,
            spreadRadius: -8,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // Top 1px cyan specular hairline
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      CyberNoirTheme.cyan400.withValues(alpha: 0.55),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
              child: child,
            ),
          ],
        ),
      ),
    );

    if (reduceMotion) return card;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 240),
      curve: const Cubic(0.22, 1, 0.36, 1),
      builder: (context, t, childWidget) {
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.97 + 0.03 * t,
            child: childWidget,
          ),
        );
      },
      child: card,
    );
  }
}

/// Horizontal BoardUI Auth header row:
/// [48px cyan-rimmed icon/logo badge] [Title (Line 1) / Subtitle (Line 2)]
class AuthHeader extends StatelessWidget {
  const AuthHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon = LucideIcons.lock,
    this.useOfficialLogo = false,
    this.accentColor = CyberNoirTheme.cyan400,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool useOfficialLogo;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final Widget badge;
    if (useOfficialLogo) {
      badge = Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF030712),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: CyberNoirTheme.cyan400.withValues(alpha: 0.38),
          ),
          boxShadow: [
            BoxShadow(
              color: CyberNoirTheme.logoCyan.withValues(alpha: 0.25),
              blurRadius: 16,
              spreadRadius: -2,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: Image.asset(
            'assets/images/logo.png',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Icon(
              icon,
              size: 22,
              color: accentColor,
            ),
          ),
        ),
      );
    } else {
      badge = Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accentColor.withValues(alpha: 0.32)),
          boxShadow: [
            BoxShadow(
              color: accentColor.withValues(alpha: 0.18),
              blurRadius: 14,
              spreadRadius: -4,
            ),
          ],
        ),
        child: Icon(icon, size: 22, color: accentColor),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        badge,
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: CyberNoirTheme.textPrimary,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: CyberNoirTheme.textSecondary,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// BoardUI Primary Pill CTA Button ported 1:1 from `button.tsx` + `boardui.css`.
