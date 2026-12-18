import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../_core/ota_updater.dart';
import '../_core/theme.dart';
import '../auth/providers/auth_provider.dart';
import 'life_solver_modules.dart';

class HomeHubScreen extends ConsumerWidget {
  const HomeHubScreen({super.key});

  String _greetingForHour(int hour) {
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String _firstName(String? fullName) {
    final trimmed = fullName?.trim() ?? '';
    if (trimmed.isEmpty) return 'there';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  void _showComingSoonSheet(BuildContext context, LifeSolverModule module) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CyberNoirTheme.surfaceCard,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: CyberNoirTheme.borderSubtle,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: module.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: module.accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Icon(module.icon, size: 22, color: module.accent),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            module.name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: CyberNoirTheme.surfaceCardElevated,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: CyberNoirTheme.borderSubtle,
                              ),
                            ),
                            child: const Text(
                              'Coming soon',
                              style: TextStyle(
                                fontSize: 12,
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
                const SizedBox(height: 16),
                Text(
                  module.description,
                  style: const TextStyle(
                    fontSize: 15,
                    color: CyberNoirTheme.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (module.capabilities.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text(
                    'Planned capabilities',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: CyberNoirTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final capability in module.capabilities) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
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
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: const Text('Got it'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      OtaUpdater.checkForUpdate(context);
    });
    final authState = ref.watch(authProvider).valueOrNull;
    final user = authState?.user;
    final greeting = _greetingForHour(DateTime.now().hour);
    final firstName = _firstName(user?.name);

    return Scaffold(
      backgroundColor: CyberNoirTheme.bgRoot,
      body: SafeArea(
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$greeting, $firstName',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Your personal LifeSolver command center',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: CyberNoirTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: 'Open profile',
                          child: InkWell(
                            onTap: () => context.go('/me'),
                            borderRadius: BorderRadius.circular(22),
                            child: Container(
                              width: 44,
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: CyberNoirTheme.violetSurface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: CyberNoirTheme.borderAccent,
                                ),
                              ),
                              child: Text(
                                user?.initials ?? '?',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: CyberNoirTheme.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _QuickStatusCard(
                      isVerified: user?.isVerified ?? true,
                      userEmail: user?.email ?? '',
                      onOpenPlanner: () => context.go('/planner'),
                      onOpenFinance: () => context.push('/finance'),
                      onVerifyEmail: user == null
                          ? null
                          : () => context.go(
                                '/verify-otp?email=${Uri.encodeComponent(user.email)}&purpose=verification',
                              ),
                    ),
                    const SizedBox(height: 24),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Verticals',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: CyberNoirTheme.textPrimary,
                          ),
                        ),
                        Text(
                          '3 active • 5 upcoming',
                          style: TextStyle(
                            fontSize: 14,
                            color: CyberNoirTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: 164,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final module = kLifeSolverModules[index];
                    return _ModuleCard(
                      module: module,
                      onTap: () {
                        if (module.isAvailable && module.route != null) {
                          if (module.route == '/finance' || module.route == '/mind') {
                            context.push(module.route!);
                          } else {
                            context.go(module.route!);
                          }
                        } else {
                          _showComingSoonSheet(context, module);
                        }
                      },
                    );
                  },
                  childCount: kLifeSolverModules.length,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickStatusCard extends StatelessWidget {
  const _QuickStatusCard({
    required this.isVerified,
    required this.userEmail,
    required this.onOpenPlanner,
    required this.onOpenFinance,
    this.onVerifyEmail,
  });

  final bool isVerified;
  final String userEmail;
  final VoidCallback onOpenPlanner;
  final VoidCallback onOpenFinance;
  final VoidCallback? onVerifyEmail;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CyberNoirTheme.surfaceCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CyberNoirTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: CyberNoirTheme.violetSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  LucideIcons.layoutGrid,
                  size: 18,
                  color: CyberNoirTheme.primaryViolet,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Workspace status',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: CyberNoirTheme.textPrimary,
                      ),
                    ),
                    Text(
                      'Planner & Finance connected',
                      style: TextStyle(
                        fontSize: 14,
                        color: CyberNoirTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!isVerified && onVerifyEmail != null) ...[
            const SizedBox(height: 12),
            InkWell(
              onTap: onVerifyEmail,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: CyberNoirTheme.warningSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: CyberNoirTheme.amberOrange.withValues(alpha: 0.4),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(
                      LucideIcons.alertCircle,
                      size: 16,
                      color: CyberNoirTheme.amberOrange,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Verify your email to secure recovery',
                        style: TextStyle(
                          fontSize: 14,
                          color: CyberNoirTheme.textPrimary,
                        ),
                      ),
                    ),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 16,
                      color: CyberNoirTheme.amberOrange,
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: onOpenPlanner,
                  style: FilledButton.styleFrom(
                    backgroundColor: CyberNoirTheme.surfaceCardElevated,
                    foregroundColor: CyberNoirTheme.textPrimary,
                    minimumSize: const Size(44, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: CyberNoirTheme.borderSubtle),
                    ),
                  ),
                  icon: const Icon(
                    LucideIcons.checkSquare,
                    size: 16,
                    color: CyberNoirTheme.primaryViolet,
                  ),
                  label: const Text('Open Planner'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: onOpenFinance,
                  style: FilledButton.styleFrom(
                    backgroundColor: CyberNoirTheme.surfaceCardElevated,
                    foregroundColor: CyberNoirTheme.textPrimary,
                    minimumSize: const Size(44, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: CyberNoirTheme.borderSubtle),
                    ),
                  ),
                  icon: const Icon(
                    LucideIcons.wallet,
                    size: 16,
                    color: CyberNoirTheme.cyanAccent,
                  ),
                  label: const Text('Open Finance'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({
    required this.module,
    required this.onTap,
  });

  final LifeSolverModule module;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = module.isAvailable
        ? module.accent.withValues(alpha: 0.35)
        : CyberNoirTheme.borderSubtle;

    return Semantics(
      button: true,
      label: module.isAvailable
          ? '${module.name}: ${module.subtitle}'
          : '${module.name}: Coming soon',
      child: Material(
        color: CyberNoirTheme.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: borderColor),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: module.accent.withValues(
                          alpha: module.isAvailable ? 0.16 : 0.10,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        module.icon,
                        size: 20,
                        color: module.isAvailable
                            ? module.accent
                            : module.accent.withValues(alpha: 0.85),
                      ),
                    ),
                    if (!module.isAvailable)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: CyberNoirTheme.surfaceCardElevated,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: CyberNoirTheme.borderSubtle,
                          ),
                        ),
                        child: const Text(
                          'Coming soon',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: CyberNoirTheme.textSecondary,
                          ),
                        ),
                      )
                    else
                      Icon(
                        LucideIcons.arrowUpRight,
                        size: 18,
                        color: module.accent,
                      ),
                  ],
                ),
                const Spacer(),
                Text(
                  module.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: CyberNoirTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  module.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    color: CyberNoirTheme.textSecondary,
                    height: 1.3,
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
