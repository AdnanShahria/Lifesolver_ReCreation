import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/focus_enums.dart';
import '../providers/focus_providers.dart';
import '../services/focus_sfx.dart';
import '../widgets/focus_micro_motion.dart';

/// Post-Session Flow Rating & Planner Task completion sheet matching Web `CompletionFeedbackModal`.
class CompletionFeedbackSheet extends ConsumerStatefulWidget {
  const CompletionFeedbackSheet({super.key, required this.receipt});

  final CompletedSessionReceipt receipt;

  static Future<void> show(
    BuildContext context, {
    required CompletedSessionReceipt receipt,
  }) {
    return FinanceModalSheet.show<void>(
      context,
      builder: (_) => CompletionFeedbackSheet(receipt: receipt),
    );
  }

  @override
  ConsumerState<CompletionFeedbackSheet> createState() =>
      _CompletionFeedbackSheetState();
}

class _CompletionFeedbackSheetState
    extends ConsumerState<CompletionFeedbackSheet> {
  int _selectedRating = 3;
  bool _markDone = false;
  bool _saving = false;

  Future<void> _submit({required bool takeBreak}) async {
    setState(() => _saving = true);
    try {
      final engine = ref.read(focusEngineProvider.notifier);
      await engine.rateCompletedSession(_selectedRating, markTaskDone: _markDone);
      if (takeBreak) {
        engine.startBreak(minutes: widget.receipt.recommendedBreakMinutes);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final r = widget.receipt;

    return FinanceModalSheet(
      title: 'Session Complete',
      titleLeading: Icon(LucideIcons.sparkles, size: 18, color: c.emerald),
      footer: Row(
        children: [
          Expanded(
            child: BoardButton(
              label: 'Take ${r.recommendedBreakMinutes}m Break',
              variant: 'secondary',
              onPressed: _saving ? null : () => _submit(takeBreak: true),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BoardButton(
              label: 'Save & Continue',
              loading: _saving,
              onPressed: () => _submit(takeBreak: false),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Logged ${formatFocusDurationHuman(r.session.durationMinutes)} on "${r.session.label}".',
            style: TextStyle(fontSize: 13, color: c.textSecondary),
          ),
          const SizedBox(height: 14),
          const FieldLabel('How did your focus feel?'),
          Row(
            children: [
              _RatingOption(
                rating: 3,
                label: 'Deep Flow',
                icon: LucideIcons.flame,
                color: c.accent,
                selected: _selectedRating == 3,
                onTap: () {
                  FocusSfx.instance.playPop(positive: true);
                  setState(() => _selectedRating = 3);
                },
              ),
              const SizedBox(width: 8),
              _RatingOption(
                rating: 2,
                label: 'Steady',
                icon: LucideIcons.sparkles,
                color: c.emerald,
                selected: _selectedRating == 2,
                onTap: () {
                  FocusSfx.instance.playPop(positive: true);
                  setState(() => _selectedRating = 2);
                },
              ),
              const SizedBox(width: 8),
              _RatingOption(
                rating: 1,
                label: 'Distracted',
                icon: LucideIcons.wind,
                color: c.amber,
                selected: _selectedRating == 1,
                onTap: () {
                  FocusSfx.instance.playPop(positive: true);
                  setState(() => _selectedRating = 1);
                },
              ),
            ],
          ),
          if (r.linkedTaskTitle != null) ...[
            const SizedBox(height: 14),
            FocusTactileButton(
              onTap: () {
                FocusSfx.instance.playPop(positive: !_markDone);
                setState(() => _markDone = !_markDone);
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.bgSecondary,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _markDone ? c.emerald : c.separator,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _markDone ? LucideIcons.checkCircle2 : LucideIcons.circleDot,
                      size: 18,
                      color: _markDone ? c.emerald : c.textTertiary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mark "${r.linkedTaskTitle}" Done',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                          Text(
                            'Sync directly with Planner OS',
                            style: TextStyle(fontSize: 11, color: c.textTertiary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RatingOption extends StatelessWidget {
  const _RatingOption({
    required this.rating,
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final int rating;
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Expanded(
      child: FocusTactileButton(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.16) : c.bgSecondary,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? color : c.separator,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: selected ? color : c.textSecondary),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? color : c.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
