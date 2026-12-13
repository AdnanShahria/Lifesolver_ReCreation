import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../_core/theme.dart';
import '../finance/screens/analytics_screen.dart';
import '../finance/screens/budgets_screen.dart';
import '../finance/screens/finance_screen.dart';

/// Hosts the 3 existing Finance screens with a clean back bar to Home Hub.
class FinanceShellScreen extends StatefulWidget {
  const FinanceShellScreen({super.key});

  @override
  State<FinanceShellScreen> createState() => _FinanceShellScreenState();
}

class _FinanceShellScreenState extends State<FinanceShellScreen> {
  int _currentIndex = 0;

  static const List<Widget> _screens = [
    FinanceScreen(),
    AnalyticsScreen(),
    BudgetsScreen(),
  ];

  void _navigateBackToHome() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CyberNoirTheme.bgRoot,
      body: Column(
        children: [
          Material(
            color: CyberNoirTheme.bgRoot,
            child: SafeArea(
              bottom: false,
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: CyberNoirTheme.borderSubtle),
                  ),
                ),
                child: Row(
                  children: [
                    Semantics(
                      button: true,
                      label: 'Back to Home Hub',
                      child: InkWell(
                        onTap: _navigateBackToHome,
                        borderRadius: BorderRadius.circular(12),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.arrowLeft,
                                size: 18,
                                color: CyberNoirTheme.textPrimary,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Home Hub',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: CyberNoirTheme.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: Text(
                        'Finance',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: CyberNoirTheme.goldAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: IndexedStack(
                index: _currentIndex,
                children: _screens,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: CyberNoirTheme.borderSubtle),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) {
            setState(() => _currentIndex = index);
          },
          backgroundColor: CyberNoirTheme.surfaceCard,
          surfaceTintColor: Colors.transparent,
          indicatorColor: const Color(0x33FBBF24),
          destinations: const [
            NavigationDestination(
              icon: Icon(LucideIcons.fileText, size: 20),
              selectedIcon: Icon(
                LucideIcons.fileText,
                size: 20,
                color: CyberNoirTheme.goldAccent,
              ),
              label: 'Records',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.pieChart, size: 20),
              selectedIcon: Icon(
                LucideIcons.pieChart,
                size: 20,
                color: CyberNoirTheme.goldAccent,
              ),
              label: 'Chart',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.barChart2, size: 20),
              selectedIcon: Icon(
                LucideIcons.barChart2,
                size: 20,
                color: CyberNoirTheme.goldAccent,
              ),
              label: 'Reports',
            ),
          ],
        ),
      ),
    );
  }
}
