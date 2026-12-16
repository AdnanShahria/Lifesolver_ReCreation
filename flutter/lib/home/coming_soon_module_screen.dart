import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../_core/theme.dart';
import 'life_solver_modules.dart';

/// Fallback screen when navigating directly to `/module/:key`.
class ComingSoonModuleScreen extends StatelessWidget {
  const ComingSoonModuleScreen({
    super.key,
    required this.moduleKey,
  });

  final String moduleKey;

  @override
  Widget build(BuildContext context) {
    final module = findLifeSolverModule(moduleKey);

    return Scaffold(
      backgroundColor: CyberNoirTheme.bgRoot,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to Home',
          icon: const Icon(LucideIcons.arrowLeft, size: 20),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(module.name),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: module.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: module.accent.withValues(alpha: 0.35),
                  ),
                ),
                child: Icon(module.icon, size: 28, color: module.accent),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: CyberNoirTheme.surfaceCardElevated,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: CyberNoirTheme.borderSubtle),
                ),
                child: const Text(
                  'Coming soon',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: CyberNoirTheme.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                module.name,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                module.description,
                style: const TextStyle(
                  fontSize: 15,
                  color: CyberNoirTheme.textSecondary,
                  height: 1.5,
                ),
              ),
              if (module.capabilities.isNotEmpty) ...[
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: CyberNoirTheme.surfaceCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: CyberNoirTheme.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Planned capabilities',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: CyberNoirTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final capability in module.capabilities) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Icon(
                                  LucideIcons.checkCircle,
                                  size: 16,
                                  color: module.accent,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  capability,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: CyberNoirTheme.textPrimary,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => context.go('/home'),
                  child: const Text('Back to Home'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
