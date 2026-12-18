import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../finance/providers/finance_providers.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../finance/theme/finance_theme.dart';
import 'life_solver_modules.dart';

/// Fallback screen when navigating directly to `/module/:key`.
class ComingSoonModuleScreen extends ConsumerWidget {
  const ComingSoonModuleScreen({
    super.key,
    required this.moduleKey,
  });

  final String moduleKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(financeThemeModeProvider);
    final b = mode == ThemeMode.dark ? Brightness.dark : mode == ThemeMode.light ? Brightness.light : MediaQuery.platformBrightnessOf(context);
    return Theme(data: FinanceTheme.build(b), child: Builder(builder: (context) => _body(context)));
  }

  Widget _body(BuildContext context) {
    final c = FinanceColors.of(context);
    final module = findLifeSolverModule(moduleKey);

    return Scaffold(
      backgroundColor: c.canvasBg,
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
                  color: c.bgTertiary,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: c.borderButton),
                ),
                child: Text(
                  'Coming soon',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.textSecondary,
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
                style: TextStyle(
                  fontSize: 15,
                  color: c.textSecondary,
                  height: 1.5,
                ),
              ),
              if (module.capabilities.isNotEmpty) ...[
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.bgPrimary,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Planned capabilities',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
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
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: c.textPrimary,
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
