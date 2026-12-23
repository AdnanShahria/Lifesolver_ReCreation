import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_top_nav.dart';
import '../models/focus_enums.dart';
import '../services/focus_sfx.dart';
import 'focus_micro_motion.dart';

/// Sticky single-row frosted glass capsule top navigation rail for Focus OS.
class FocusTopNav extends StatefulWidget {
  const FocusTopNav({
    super.key,
    required this.activeTab,
    required this.onSelectTab,
    required this.onOpenDrawer,
    required this.onOpenZen,
    required this.onNewTimer,
    this.strictModeActive = false,
    this.showMenuButton = true,
    this.onOpenGuide,
  });

  final FocusViewTab activeTab;
  final ValueChanged<FocusViewTab> onSelectTab;
  final VoidCallback onOpenDrawer;
  final VoidCallback onOpenZen;
  final VoidCallback onNewTimer;
  final bool strictModeActive;
  final bool showMenuButton;
  final VoidCallback? onOpenGuide;

  @override
  State<FocusTopNav> createState() => _FocusTopNavState();
}

class _FocusTopNavState extends State<FocusTopNav> {
  final ScrollController _scrollController = ScrollController();
  final Map<FocusViewTab, GlobalKey> _tabKeys = {
    for (final tab in FocusViewTab.values) tab: GlobalKey(),
  };

  @override
  void didUpdateWidget(covariant FocusTopNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeTab != widget.activeTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollActiveIntoView());
    }
  }

  void _scrollActiveIntoView() {
    final ctx = _tabKeys[widget.activeTab]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.5,
        duration: const Duration(milliseconds: 240),
        curve: const Cubic(0.16, 1, 0.3, 1),
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          height: 46,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: c.glassPillBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: c.isDark
                  ? c.glassCardBorder
                  : Colors.white.withValues(alpha: 0.78),
            ),
            boxShadow: [
              BoxShadow(
                color: c.isDark
                    ? Colors.black.withValues(alpha: 0.5)
                    : const Color(0x160F172A),
                blurRadius: 20,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              if (widget.showMenuButton) ...[
                // Drawer / Sidebar trigger
                FocusTactileButton(
                  onTap: widget.onOpenDrawer,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: c.bgSecondary,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.borderButton),
                    ),
                    child: Icon(LucideIcons.menu, size: 15, color: c.textPrimary),
                  ),
                ),
                const SizedBox(width: 6),
              ],

              // Scrollable Pill Tabs
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: FocusViewTab.values.map((tab) {
                      final isActive = widget.activeTab == tab;
                      final activeColor = tab.accentColor(c.isDark);
                      final activeBg = tab.pillBgColor(c.isDark);

                      return GestureDetector(
                        key: _tabKeys[tab],
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          widget.onSelectTab(tab);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: const Cubic(0.16, 1, 0.3, 1),
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          margin: const EdgeInsets.only(right: 4),
                          decoration: BoxDecoration(
                            color: isActive ? activeBg : Colors.transparent,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isActive
                                  ? activeColor.withValues(alpha: 0.35)
                                  : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedFinanceTabIcon(
                                icon: tab.icon,
                                size: 14,
                                color: isActive ? activeColor : c.textSecondary,
                                isActive: isActive,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                tab.shortLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isActive ? activeColor : c.textSecondary,
                                ),
                              ),
                              if (tab == FocusViewTab.shield &&
                                  widget.strictModeActive) ...[
                                const SizedBox(width: 5),
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: c.rose,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

              const SizedBox(width: 4),
              if (widget.onOpenGuide != null) ...[
                FocusTactileButton(
                  onTap: widget.onOpenGuide!,
                  child: Tooltip(
                    message: 'Guide',
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: c.bgSecondary,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.borderButton),
                      ),
                      child: Icon(
                        LucideIcons.circleHelp,
                        size: 14,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              // Zen Fullscreen Button
              FocusTactileButton(
                onTap: widget.onOpenZen,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.borderButton),
                  ),
                  child: Icon(
                    LucideIcons.maximize2,
                    size: 14,
                    color: c.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              // + New Timer Button
              FocusTactileButton(
                onTap: () {
                  FocusSfx.instance.playPop(positive: true);
                  widget.onNewTimer();
                },
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [c.accent, c.accentHover],
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.plus, size: 14, color: Colors.white),
                      SizedBox(width: 3),
                      Text(
                        'New',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
