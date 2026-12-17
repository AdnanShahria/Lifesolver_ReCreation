import 'package:flutter/material.dart';
import '../../_core/theme.dart';

/// Branded LifeSolver splash screen featuring the official hexagonal logo
/// and a continuous left-to-right cyan-white text glow sweep across "LifeSolver".
class LifeSolverSplashScreen extends StatefulWidget {
  const LifeSolverSplashScreen({super.key});

  @override
  State<LifeSolverSplashScreen> createState() => _LifeSolverSplashScreenState();
}

class _LifeSolverSplashScreenState extends State<LifeSolverSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: CyberNoirTheme.boardBgFull,
      body: Stack(
        children: [
          // Ambient cyan glow behind logo & wordmark
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 0.72,
                    colors: [
                      CyberNoirTheme.cyan500.withValues(alpha: 0.14),
                      CyberNoirTheme.logoCyan.withValues(alpha: 0.04),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    final pulse = reduceMotion
                        ? 0.5
                        : (0.5 - 0.5 * (1 - (_controller.value * 2 - 1).abs()));
                    return Container(
                      width: 92,
                      height: 92,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: CyberNoirTheme.cyan400.withValues(
                            alpha: 0.35 + pulse * 0.25,
                          ),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: CyberNoirTheme.logoCyan.withValues(
                              alpha: 0.18 + pulse * 0.14,
                            ),
                            blurRadius: 28 + pulse * 10,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: child,
                    );
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 88,
                      height: 88,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: const Color(0xFF030712),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.check_circle_outline,
                          size: 40,
                          color: CyberNoirTheme.logoCyan,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                if (reduceMotion)
                  const Text(
                    'LifeSolver',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                      color: CyberNoirTheme.textPrimary,
                    ),
                  )
                else
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      // Sweep gradient smoothly from left (-1.0) to right (+2.0)
                      final slide = -1.0 + _controller.value * 3.0;
                      return ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (bounds) {
                          return LinearGradient(
                            begin: Alignment(slide - 0.85, 0),
                            end: Alignment(slide + 0.85, 0),
                            colors: const [
                              Color(0xFF71717A),
                              Color(0xFFE4E4E7),
                              Color(0xFFFFFFFF),
                              CyberNoirTheme.cyan400,
                              Color(0xFF71717A),
                            ],
                            stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
                          ).createShader(bounds);
                        },
                        child: Text(
                          'LifeSolver',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.6,
                            color: Colors.white,
                            shadows: [
                              Shadow(
                                color: CyberNoirTheme.cyan400.withValues(
                                  alpha: 0.32,
                                ),
                                blurRadius: 16,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
