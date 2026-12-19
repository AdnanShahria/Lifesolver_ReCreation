import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';

/// BoardUI-inspired animated thinking indicator with pulsing sparkles
/// and live elapsed seconds timer.
class OrbitAgentThinking extends StatefulWidget {
  const OrbitAgentThinking({
    super.key,
    this.label = 'Orbit AI is thinking',
  });

  final String label;

  @override
  State<OrbitAgentThinking> createState() => _OrbitAgentThinkingState();
}

class _OrbitAgentThinkingState extends State<OrbitAgentThinking>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  Timer? _ticker;
  int _elapsedSec = 0;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSec++);
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: c.isDark ? const Color(0xFF111626) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.indigo.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (_, __) {
              final t = _pulseCtrl.value;
              return Transform.scale(
                scale: 0.9 + (0.2 * t),
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        c.indigo.withValues(alpha: 0.25 + 0.35 * t),
                        c.sky.withValues(alpha: 0.2 + 0.25 * (1 - t)),
                      ],
                    ),
                  ),
                  child: Icon(LucideIcons.sparkles, size: 12, color: c.indigo),
                ),
              );
            },
          ),
          const SizedBox(width: 10),
          Text(
            widget.label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(width: 8),
          _Dots(ctrl: _pulseCtrl, color: c.indigo),
          const SizedBox(width: 10),
          Text(
            '${_elapsedSec}s',
            style: FinanceTypography.mono(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: c.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.ctrl, required this.color});

  final AnimationController ctrl;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ctrl,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final phase = ((ctrl.value + i * 0.33) % 1.0);
            final alpha = (0.3 + 0.7 * phase).clamp(0.25, 1.0);
            return Container(
              width: 4.5,
              height: 4.5,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: alpha),
              ),
            );
          }),
        );
      },
    );
  }
}
