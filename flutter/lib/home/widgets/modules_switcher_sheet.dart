import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';

void showModulesSwitcherSheet(
  BuildContext context,
  WidgetRef ref, {
  required String currentModuleKey,
}) {
  final c = FinanceColors.of(context);
  final isDark = c.isDark;

  const modules = [
    (
      key: 'planner',
      label: 'Planner',
      sub: 'Tasks & sprints',
      icon: LucideIcons.checkSquare,
      color: Color(0xFF0284C7),
      route: '/planner',
    ),
    (
      key: 'mind',
      label: 'Mind',
      sub: 'Notes, Canvas & Study',
      icon: LucideIcons.brain,
      color: Color(0xFF7C3AED),
      route: '/mind',
    ),
    (
      key: 'finance',
      label: 'Finance',
      sub: 'Ledger & budgets',
      icon: LucideIcons.walletCards,
      color: Color(0xFF059669),
      route: '/finance',
    ),
    (
      key: 'focus',
      label: 'Focus',
      sub: 'Pomodoro & blocks',
      icon: LucideIcons.target,
      color: Color(0xFFD97706),
      route: '/focus',
    ),
    (
      key: 'health',
      label: 'Health',
      sub: 'Workouts & sleep',
      icon: LucideIcons.activity,
      color: Color(0xFFE11D48),
      route: '/module/health',
    ),
    (
      key: 'assets',
      label: 'Assets',
      sub: 'Vault & inventory',
      icon: LucideIcons.layers,
      color: Color(0xFF0D9488),
      route: '/module/assets',
    ),
    (
      key: 'network',
      label: 'Network',
      sub: 'People & CRM',
      icon: LucideIcons.users,
      color: Color(0xFF4F46E5),
      route: '/module/network',
    ),
    (
      key: 'copilot',
      label: 'Copilot',
      sub: 'AI command center',
      icon: LucideIcons.sparkles,
      color: Color(0xFF9333EA),
      route: '/module/copilot',
    ),
  ];

  FinanceModalSheet.show(
    context,
    builder: (sheetCtx) => FinanceModalSheet(
      title: 'LifeSolver Modules',
      titleLeading: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: c.accentSoft,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: c.accent.withValues(alpha: 0.3)),
        ),
        child: Icon(LucideIcons.sparkles, size: 15, color: c.accent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Switch Module & Preferences',
                style: TextStyle(fontSize: 12, color: c.textSecondary),
              ),
              TdPressable(
                onTap: () {
                  ref.read(financeThemeModeProvider.notifier).toggle();
                  Navigator.of(sheetCtx).pop();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isDark ? LucideIcons.sun : LucideIcons.moon,
                        size: 14,
                        color: isDark ? c.amber : c.indigo,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isDark ? 'Light' : 'Dark',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.35,
            ),
            itemCount: modules.length,
            itemBuilder: (_, idx) {
              final v = modules[idx];
              final isCurrent = v.key == currentModuleKey;
              return TdPressable(
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  if (isCurrent) return;
                  context.go(v.route);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isCurrent ? c.accentSoft : c.bgSecondary,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isCurrent ? c.accent : c.borderButton,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(v.icon, size: 17, color: v.color),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              v.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                            Text(
                              v.sub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: c.separator),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _SystemBtn(
                  label: 'Home Hub',
                  icon: LucideIcons.layoutGrid,
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    if (currentModuleKey != 'home') {
                      context.go('/home');
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SystemBtn(
                  label: 'Profile',
                  icon: LucideIcons.user,
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    if (currentModuleKey != 'profile') {
                      context.go('/me');
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _SystemBtn extends StatelessWidget {
  const _SystemBtn({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return TdPressable(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: c.bgSecondary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.borderButton),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: c.textSecondary),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
