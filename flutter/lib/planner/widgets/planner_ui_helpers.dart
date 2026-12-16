import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/api_client.dart';
import '../../_core/theme.dart';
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
  final accent =
      isLimitError ? CyberNoirTheme.amberOrange : CyberNoirTheme.roseRed;
  final message = formatPlannerErrorMessage(error, fallback: fallback);

  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: CyberNoirTheme.surfaceCardElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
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
                style: const TextStyle(
                  color: CyberNoirTheme.textPrimary,
                  fontSize: 14,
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

  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: CyberNoirTheme.surfaceCardElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: CyberNoirTheme.borderSubtle),
        ),
        content: Text(
          message,
          style: const TextStyle(
            color: CyberNoirTheme.textPrimary,
            fontSize: 14,
          ),
        ),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Undo',
          textColor: CyberNoirTheme.primaryViolet,
          onPressed: onUndo,
        ),
      ),
    );
}

/// Displays a simple confirmation [SnackBar].
void showPlannerInfoSnackBar(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;

  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: CyberNoirTheme.surfaceCardElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: CyberNoirTheme.borderSubtle),
        ),
        content: Text(
          message,
          style: const TextStyle(
            color: CyberNoirTheme.textPrimary,
            fontSize: 14,
          ),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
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
