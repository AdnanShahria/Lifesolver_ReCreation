import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';

part 'ui_library/obsidian_mind_widgets.dart';
part 'ui_library/aceternity_mind_widgets.dart';
part 'ui_library/board_and_bencho_mind_widgets.dart';

/// Safe modal bottom sheet launcher that captures [ThemeData] BEFORE pushing
/// the modal route, preventing `InheritedElement._dependents.isEmpty` crashes
/// when a parent route rebuilds or deactivates during sheet transitions.
Future<T?> showMindModalSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isDismissible = true,
}) {
  final capturedTheme = Theme.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.48),
    builder: (sheetCtx) => Theme(
      data: capturedTheme,
      child: RepaintBoundary(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
          ),
          child: builder(sheetCtx),
        ),
      ),
    ),
  );
}

// ═════════════════════════════════════════════════════════════════════════════
// 1. OBSIDIAN UI (obsidianui.dev) — Split Showcase Card, Interactive Button, Flip Counter
// ═════════════════════════════════════════════════════════════════════════════

/// ObsidianUI Split-Showcase Card:
/// 2-column split on wide viewports (>= 560dp), stacked on narrow, with a
/// luminous gradient border and soft interactive pointer spotlight sheen.
