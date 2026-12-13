import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../_core/theme.dart';
import '../finance/screens/analytics_screen.dart';
import '../finance/screens/budgets_screen.dart';
import '../finance/screens/finance_screen.dart';
import '../finance/screens/savings_screen.dart';
import '../finance/sheets/add_transaction_sheet.dart';
import '../finance/sheets/manage_account_sheet.dart';
import '../finance/sheets/transfer_funds_sheet.dart';

/// Hosts the Finance screens with a clean back bar to Home Hub and a floating pill dock.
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
    SavingsScreen(),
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
      extendBody: true,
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
                          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.arrowLeft, size: 18, color: CyberNoirTheme.textPrimary),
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
                          color: CyberNoirTheme.emeraldGreen,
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
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // Floating Pill Dock
              Container(
                height: 64,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: CyberNoirTheme.surfaceCardElevated.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: CyberNoirTheme.borderSubtle),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _DockItem(
                      icon: LucideIcons.home,
                      label: 'Home',
                      isSelected: _currentIndex == 0,
                      onTap: () => _selectTab(0),
                    ),
                    _DockItem(
                      icon: LucideIcons.pieChart,
                      label: 'History',
                      isSelected: _currentIndex == 1,
                      onTap: () => _selectTab(1),
                    ),
                    const SizedBox(width: 64),
                    _DockItem(
                      icon: LucideIcons.barChart2,
                      label: 'Budget',
                      isSelected: _currentIndex == 2,
                      onTap: () => _selectTab(2),
                    ),
                    _DockItem(
                      icon: LucideIcons.piggyBank,
                      label: 'Savings',
                      isSelected: _currentIndex == 3,
                      onTap: () => _selectTab(3),
                    ),
                  ],
                ),
              ),

              // Center Elevated Emerald '+ Add' Button
              Positioned(
                top: -10,
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    _showQuickAddSheet(context);
                  },
                  child: Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF10B981), Color(0xFF0F766E)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                      border: Border.all(color: CyberNoirTheme.bgRoot, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: CyberNoirTheme.emeraldGreen.withValues(alpha: 0.4),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.plus, size: 22, color: Colors.white),
                        Text(
                          'Add',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _selectTab(int idx) {
    HapticFeedback.selectionClick();
    setState(() => _currentIndex = idx);
  }

  void _showQuickAddSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: CyberNoirTheme.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: CyberNoirTheme.errorSurface,
                    child: Icon(LucideIcons.arrowUpRight, color: CyberNoirTheme.roseRed),
                  ),
                  title: const Text('Add Expense', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Log daily purchase with category and account', style: TextStyle(fontSize: 12)),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    AddTransactionSheet.show(context, initialType: 'expense');
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: CyberNoirTheme.successSurface,
                    child: Icon(LucideIcons.arrowDownLeft, color: CyberNoirTheme.emeraldGreen),
                  ),
                  title: const Text('Add Income', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Record deposit, salary, or investment return', style: TextStyle(fontSize: 12)),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    AddTransactionSheet.show(context, initialType: 'income');
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: CyberNoirTheme.infoSurface,
                    child: Icon(LucideIcons.arrowRightLeft, color: CyberNoirTheme.cyanAccent),
                  ),
                  title: const Text('Transfer Funds', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Move money between bKash, Bank, Card, or Cash', style: TextStyle(fontSize: 12)),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    TransferFundsSheet.show(context);
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: CyberNoirTheme.violetSurface,
                    child: Icon(LucideIcons.wallet, color: CyberNoirTheme.primaryViolet),
                  ),
                  title: const Text('Create New Account', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Connect a bank, mobile wallet, credit card, FDR, or DPS', style: TextStyle(fontSize: 12)),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    ManageAccountSheet.show(context);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DockItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _DockItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? CyberNoirTheme.emeraldGreen : CyberNoirTheme.textSecondary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: const Cubic(0.16, 1, 0.3, 1),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? CyberNoirTheme.emeraldGreen.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
