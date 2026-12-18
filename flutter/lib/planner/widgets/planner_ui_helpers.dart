import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/api_client.dart';
import '../../_core/theme.dart';
import '../../finance/theme/finance_theme.dart';
import '../models/planner_enums.dart';
import '../models/task.dart';
import '../services/planner_api_service.dart';

/// Returns the CyberNoir accent color for a [PriorityLevel].
Color priorityColor(PriorityLevel priority) {
  switch (priority) {
    case PriorityLevel.urgent:
      return CyberNoirTheme.roseRed;
    case PriorityLevel.high:
      return CyberNoirTheme.amberOrange;
    case PriorityLevel.medium:
      return CyberNoirTheme.primaryViolet;
    case PriorityLevel.low:
    case PriorityLevel.none:
      return CyberNoirTheme.textMuted;
  }
}

/// Returns the TickTick-inspired priority color used in Minimal Mobile Planner
/// (`#E03131` Urgent/High, `#FFB000` Medium/High, `#4D6BFE` Low, `#71717A` None).
Color tickTickPriorityColor(PriorityLevel priority) {
  switch (priority) {
    case PriorityLevel.urgent:
      return PlannerPalette.priorityHigh;
    case PriorityLevel.high:
      return PlannerPalette.priorityMedium;
    case PriorityLevel.medium:
    case PriorityLevel.low:
      return PlannerPalette.accentBlue;
    case PriorityLevel.none:
      return PlannerPalette.priorityNone;
  }
}

/// Theme-adaptive surface & semantic color palette for the minimal Mobile Planner.
class PlannerPalette {
  const PlannerPalette({
    required this.isLight,
    required this.canvas,
    required this.groupedCard,
    required this.elevatedSheet,
    required this.popover,
    required this.inputSurface,
    required this.hairline,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
  });

  factory PlannerPalette.of(BuildContext context) {
    final c = FinanceColors.of(context);
    return PlannerPalette(
      isLight: !c.isDark,
      canvas: c.canvasBg,
      groupedCard: c.bgPrimary,
      elevatedSheet: c.bgFull,
      popover: c.bgPrimary,
      inputSurface: c.bgTertiary,
      hairline: c.separator,
      textPrimary: c.textPrimary,
      textSecondary: c.textSecondary,
      textMuted: c.textTertiary,
    );
  }

  static const Color accentBlue = Color(0xFF8B5CF6);
  static const Color priorityHigh = Color(0xFFE11D48);
  static const Color priorityMedium = Color(0xFFF59E0B);
  static const Color priorityLow = Color(0xFF3B82F6);
  static const Color priorityNone = Color(0xFF71717A);
  static const Color removeCoral = Color(0xFFE11D48);
  static const Color addEmerald = Color(0xFF10B981);

  final bool isLight;
  final Color canvas;
  final Color groupedCard;
  final Color elevatedSheet;
  final Color popover;
  final Color inputSurface;
  final Color hairline;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
}

/// Safely parses a `#RRGGBB` or `RRGGBB` hex string into a [Color].
Color parseHexColor(
  String? hex, {
  Color fallback = CyberNoirTheme.primaryViolet,
}) {
  if (hex == null) return fallback;
  final cleaned = hex.trim().replaceFirst('#', '');
  if (cleaned.length == 6) {
    final parsed = int.tryParse('FF$cleaned', radix: 16);
    if (parsed != null) return Color(parsed);
  } else if (cleaned.length == 8) {
    final parsed = int.tryParse(cleaned, radix: 16);
    if (parsed != null) return Color(parsed);
  }
  return fallback;
}

/// Parses an ISO `YYYY-MM-DD` date string into a local [DateTime], or `null`.
DateTime? tryParseIsoDay(String? isoDate) {
  if (isoDate == null || isoDate.trim().isEmpty) return null;
  final normalized = isoDate.trim().length >= 10
      ? isoDate.trim().substring(0, 10)
      : isoDate.trim();
  final parts = normalized.split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  return DateTime(year, month, day);
}

/// Returns `true` when [task] is incomplete, active, and past today's date.
bool isTaskOverdue(Task task, {String? todayIso}) {
  if (task.completed ||
      task.wontDo ||
      task.status == TaskStatus.done ||
      task.status == TaskStatus.wontDo ||
      task.status == TaskStatus.trashed) {
    return false;
  }
  final due = task.dueDate;
  if (due == null || due.isEmpty) return false;
  final today = todayIso ?? PlannerApiService.formatTodayIso();
  return due.compareTo(today) < 0;
}

/// Formats `YYYY-MM-DD` and optional `HH:mm` into concise relative labels.
String formatDueDateDisplay(String? isoDate, {String? dueTime}) {
  if (isoDate == null || isoDate.isEmpty) {
    return dueTime != null && dueTime.isNotEmpty ? dueTime : '';
  }

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final parsed = tryParseIsoDay(isoDate);

  String dateLabel;
  if (parsed == null) {
    dateLabel = isoDate;
  } else {
    final diff = parsed.difference(today).inDays;
    if (diff == 0) {
      dateLabel = 'Today';
    } else if (diff == 1) {
      dateLabel = 'Tomorrow';
    } else if (diff == -1) {
      dateLabel = 'Yesterday';
    } else if (parsed.year == today.year) {
      dateLabel = DateFormat('MMM d').format(parsed);
    } else {
      dateLabel = DateFormat('MMM d, y').format(parsed);
    }
  }

  if (dueTime != null && dueTime.trim().isNotEmpty) {
    return '$dateLabel · ${dueTime.trim()}';
  }
  return dateLabel;
}

/// Formats a user-facing error message from an [ApiException] or generic error.
String formatPlannerErrorMessage(
  Object error, {
  String fallback = 'Something went wrong. Please try again.',
}) {
  if (error is ApiException) {
    if (error.statusCode == 402) {
      return error.message.isNotEmpty
          ? error.message
          : 'Plan limit reached. Upgrade your plan to add more items.';
    }
    return error.message.isNotEmpty ? error.message : fallback;
  }
  return fallback;
}

/// Displays a high-contrast floating error [SnackBar].
void showPlannerErrorSnackBar(
  BuildContext context,
  Object error, {
  String fallback = 'Something went wrong. Please try again.',
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;

  final isLimitError = error is ApiException && error.statusCode == 402;
  final c = FinanceColors.of(context);
  final accent = isLimitError ? c.amber : c.rose;
  final message = formatPlannerErrorMessage(error, fallback: fallback);

  _showAutoDismiss(messenger,
      SnackBar(
        behavior: SnackBarBehavior.floating,
        persist: false,
        margin: EdgeInsets.fromLTRB(14, 0, 14, MediaQuery.paddingOf(context).bottom + 130),
        backgroundColor: c.bgPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: accent.withValues(alpha: 0.45)),
        ),
        content: Row(
          children: [
            Icon(
              isLimitError ? LucideIcons.alertTriangle : LucideIcons.xCircle,
              size: 18,
              color: accent,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 4),
      ),
    );
}

/// Displays a floating [SnackBar] with an `Undo` action.
void showPlannerUndoSnackBar(
  BuildContext context, {
  required String message,
  required VoidCallback onUndo,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final c = FinanceColors.of(context);

  _showAutoDismiss(messenger,
      SnackBar(
        behavior: SnackBarBehavior.floating,
        persist: false,
        margin: EdgeInsets.fromLTRB(14, 0, 14, MediaQuery.paddingOf(context).bottom + 130),
        backgroundColor: c.bgPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: c.glassCardBorder),
        ),
        content: Text(
          message,
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 13.5,
          ),
        ),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Undo',
          textColor: c.accent,
          onPressed: onUndo,
        ),
      ),
    );
}

/// Displays a simple confirmation [SnackBar].
void showPlannerInfoSnackBar(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final c = FinanceColors.of(context);

  _showAutoDismiss(messenger,
      SnackBar(
        behavior: SnackBarBehavior.floating,
        persist: false,
        margin: EdgeInsets.fromLTRB(14, 0, 14, MediaQuery.paddingOf(context).bottom + 130),
        backgroundColor: c.bgPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: c.glassCardBorder),
        ),
        content: Text(
          message,
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 13.5,
          ),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
}

/// Accessible 44x44 logical px rounded-square TickTick-style checkbox
/// with spring scale feedback and haptic response.
class RoundedSquareTaskCheckbox extends StatefulWidget {
  const RoundedSquareTaskCheckbox({
    super.key,
    required this.checked,
    required this.priority,
    required this.onTap,
    this.wontDo = false,
    this.semanticLabel,
  });

  final bool checked;
  final bool wontDo;
  final PriorityLevel priority;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  State<RoundedSquareTaskCheckbox> createState() =>
      _RoundedSquareTaskCheckboxState();
}

class _RoundedSquareTaskCheckboxState extends State<RoundedSquareTaskCheckbox> {
  bool _pressing = false;

  void _handleTap() {
    HapticFeedback.lightImpact();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final palette = PlannerPalette.of(context);
    final borderColor = widget.wontDo
        ? palette.textMuted
        : widget.priority == PriorityLevel.none
            ? palette.textMuted
            : tickTickPriorityColor(widget.priority);
    final fillColor = widget.checked
        ? (widget.priority == PriorityLevel.none
            ? PlannerPalette.accentBlue
            : tickTickPriorityColor(widget.priority))
        : widget.wontDo
            ? palette.textMuted.withValues(alpha: 0.22)
            : Colors.transparent;

    return Semantics(
      button: true,
      checked: widget.checked,
      label: widget.semanticLabel ??
          (widget.checked ? 'Mark task incomplete' : 'Mark task complete'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          if (!disableAnimations) setState(() => _pressing = true);
        },
        onTapUp: (_) {
          if (_pressing) setState(() => _pressing = false);
        },
        onTapCancel: () {
          if (_pressing) setState(() => _pressing = false);
        },
        onTap: _handleTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: AnimatedScale(
              scale: _pressing ? 0.86 : 1.0,
              duration: disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 140),
              curve: Curves.easeOutBack,
              child: AnimatedContainer(
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: fillColor,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: widget.checked ? fillColor : borderColor,
                    width: 1.75,
                  ),
                ),
                child: widget.checked
                    ? const Icon(
                        LucideIcons.check,
                        size: 12,
                        color: Colors.white,
                      )
                    : widget.wontDo
                        ? Icon(
                            LucideIcons.x,
                            size: 11,
                            color: palette.textSecondary,
                          )
                        : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Accessible 44x44 logical px circular task checkbox colored by priority.
class CircularTaskCheckbox extends StatelessWidget {
  const CircularTaskCheckbox({
    super.key,
    required this.checked,
    required this.priority,
    required this.onTap,
    this.wontDo = false,
    this.colorOverride,
    this.semanticLabel,
  });

  final bool checked;
  final bool wontDo;
  final PriorityLevel priority;
  final VoidCallback onTap;
  final Color? colorOverride;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final ringColor = colorOverride ?? priorityColor(priority);
    final fillColor = checked
        ? ringColor
        : wontDo
            ? CyberNoirTheme.textMuted.withValues(alpha: 0.25)
            : Colors.transparent;

    return Semantics(
      button: true,
      checked: checked,
      label: semanticLabel ??
          (checked ? 'Mark task incomplete' : 'Mark task complete'),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fillColor,
                border: Border.all(
                  color: wontDo ? CyberNoirTheme.textMuted : ringColor,
                  width: 2,
                ),
              ),
              child: checked
                  ? const Icon(
                      LucideIcons.check,
                      size: 13,
                      color: CyberNoirTheme.textPrimary,
                    )
                  : wontDo
                      ? const Icon(
                          LucideIcons.x,
                          size: 12,
                          color: CyberNoirTheme.textSecondary,
                        )
                      : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Preset CyberNoir hex colors used when creating or displaying lists.
const List<String> kPlannerListColorPalette = [
  '#8B5CF6',
  '#06B6D4',
  '#10B981',
  '#F59E0B',
  '#F43F5E',
  '#0284C7',
  '#6366F1',
  '#E11D48',
];

/// Shows [bar] and force-closes it after its duration (some Flutter versions keep action snackbars open).
void _showAutoDismiss(ScaffoldMessengerState messenger, SnackBar bar) {
  messenger.hideCurrentSnackBar();
  final ctrl = messenger.showSnackBar(bar);
  Future<void>.delayed(bar.duration + const Duration(milliseconds: 300), () {
    try {
      ctrl.close();
    } catch (_) {}
  });
}
