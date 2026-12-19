import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/copilot_models.dart';

/// Action approval card matching Web `ActionPreviewCard.tsx` with inline editable
/// fields for tasks, expenses/income, notes, flashcards, and focus sessions.
class OrbitActionCard extends StatefulWidget {
  const OrbitActionCard({
    super.key,
    required this.item,
    required this.onApprove,
    required this.onDismiss,
    this.onOpenRoute,
  });

  final CopilotActionItem item;
  final ValueChanged<CopilotAction> onApprove;
  final VoidCallback onDismiss;
  final ValueChanged<String>? onOpenRoute;

  @override
  State<OrbitActionCard> createState() => _OrbitActionCardState();
}

class _OrbitActionCardState extends State<OrbitActionCard> {
  late TextEditingController _primaryCtrl;
  late TextEditingController _secondaryCtrl;
  late TextEditingController _tertiaryCtrl;

  @override
  void initState() {
    super.initState();
    final p = widget.item.action.payload;
    switch (widget.item.action.type) {
      case 'create_task':
        _primaryCtrl = TextEditingController(text: p['title']?.toString() ?? '');
        _secondaryCtrl = TextEditingController(text: p['dueDate']?.toString() ?? '');
        _tertiaryCtrl = TextEditingController(text: p['priority']?.toString() ?? 'medium');
      case 'log_expense':
      case 'log_income':
        _primaryCtrl = TextEditingController(text: p['amount']?.toString() ?? '');
        _secondaryCtrl = TextEditingController(text: p['category']?.toString() ?? '');
        _tertiaryCtrl = TextEditingController(text: p['date']?.toString() ?? '');
      case 'create_note':
        _primaryCtrl = TextEditingController(text: p['title']?.toString() ?? '');
        _secondaryCtrl = TextEditingController(text: p['content']?.toString() ?? '');
        _tertiaryCtrl = TextEditingController();
      case 'create_flashcard':
        _primaryCtrl = TextEditingController(text: p['front']?.toString() ?? '');
        _secondaryCtrl = TextEditingController(text: p['back']?.toString() ?? '');
        _tertiaryCtrl = TextEditingController(text: p['deckName']?.toString() ?? 'General');
      case 'start_focus':
        _primaryCtrl = TextEditingController(text: p['minutes']?.toString() ?? '25');
        _secondaryCtrl = TextEditingController(text: p['label']?.toString() ?? 'Focus Session');
        _tertiaryCtrl = TextEditingController();
      default:
        _primaryCtrl = TextEditingController();
        _secondaryCtrl = TextEditingController();
        _tertiaryCtrl = TextEditingController();
    }
  }

  @override
  void dispose() {
    _primaryCtrl.dispose();
    _secondaryCtrl.dispose();
    _tertiaryCtrl.dispose();
    super.dispose();
  }

  CopilotAction _buildEditedAction() {
    final base = widget.item.action;
    final nextPayload = Map<String, dynamic>.from(base.payload);
    switch (base.type) {
      case 'create_task':
        if (_primaryCtrl.text.trim().isNotEmpty) {
          nextPayload['title'] = _primaryCtrl.text.trim();
        }
        nextPayload['dueDate'] = _secondaryCtrl.text.trim().isEmpty
            ? null
            : _secondaryCtrl.text.trim();
      case 'log_expense':
      case 'log_income':
        final amt = double.tryParse(_primaryCtrl.text.trim());
        if (amt != null && amt > 0) nextPayload['amount'] = amt;
        if (_secondaryCtrl.text.trim().isNotEmpty) {
          nextPayload['category'] = _secondaryCtrl.text.trim();
        }
        if (_tertiaryCtrl.text.trim().isNotEmpty) {
          nextPayload['date'] = _tertiaryCtrl.text.trim();
        }
      case 'create_note':
        if (_primaryCtrl.text.trim().isNotEmpty) {
          nextPayload['title'] = _primaryCtrl.text.trim();
        }
        nextPayload['content'] = _secondaryCtrl.text;
      case 'create_flashcard':
        if (_primaryCtrl.text.trim().isNotEmpty) {
          nextPayload['front'] = _primaryCtrl.text.trim();
        }
        if (_secondaryCtrl.text.trim().isNotEmpty) {
          nextPayload['back'] = _secondaryCtrl.text.trim();
        }
        if (_tertiaryCtrl.text.trim().isNotEmpty) {
          nextPayload['deckName'] = _tertiaryCtrl.text.trim();
        }
      case 'start_focus':
        final mins = int.tryParse(_primaryCtrl.text.trim());
        if (mins != null && mins > 0) nextPayload['minutes'] = mins.clamp(1, 180);
        if (_secondaryCtrl.text.trim().isNotEmpty) {
          nextPayload['label'] = _secondaryCtrl.text.trim();
        }
    }
    return CopilotAction(
      id: base.id,
      type: base.type,
      label: base.label,
      payload: nextPayload,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final action = widget.item.action;
    final status = widget.item.status;
    final isPending = status == CopilotActionStatus.pending;
    final isExecuting = status == CopilotActionStatus.executing;
    final isExecuted = status == CopilotActionStatus.executed;
    final isDismissed = status == CopilotActionStatus.dismissed;
    final isError = status == CopilotActionStatus.error;

    final accent = isExecuted
        ? c.emerald
        : isError
            ? c.rose
            : c.indigo;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.isDark ? const Color(0xFF0E1320) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isExecuted
              ? c.emerald.withValues(alpha: 0.45)
              : isError
                  ? c.rose.withValues(alpha: 0.45)
                  : c.indigo.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(action.icon, size: 14, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      action.displayTitle,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        color: accent,
                      ),
                    ),
                    Text(
                      action.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              if (isExecuted)
                Icon(LucideIcons.checkCircle2, size: 16, color: c.emerald),
              if (isDismissed)
                Text(
                  'Dismissed',
                  style: TextStyle(fontSize: 11, color: c.textTertiary),
                ),
            ],
          ),

          if (isPending) ...[
            const SizedBox(height: 10),
            if (action.type == 'create_task')
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: _compactField('Task title', _primaryCtrl),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _compactField('Due YYYY-MM-DD', _secondaryCtrl),
                  ),
                ],
              )
            else if (action.type == 'log_expense' ||
                action.type == 'log_income')
              Row(
                children: [
                  Expanded(child: _compactField('Amount', _primaryCtrl)),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: _compactField('Category', _secondaryCtrl),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: _compactField('Date', _tertiaryCtrl)),
                ],
              )
            else if (action.type == 'start_focus')
              Row(
                children: [
                  Expanded(child: _compactField('Minutes', _primaryCtrl)),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: _compactField('Label', _secondaryCtrl),
                  ),
                ],
              )
            else if (action.type == 'create_note') ...[
              _compactField('Note title', _primaryCtrl),
              const SizedBox(height: 6),
              _compactField('Content preview', _secondaryCtrl, maxLines: 2),
            ] else if (action.type == 'create_flashcard') ...[
              _compactField('Front', _primaryCtrl),
              const SizedBox(height: 6),
              _compactField('Back', _secondaryCtrl),
            ],
          ],

          if (isError && widget.item.errorMessage != null) ...[
            const SizedBox(height: 6),
            Text(
              widget.item.errorMessage!,
              style: TextStyle(fontSize: 11.5, color: c.rose),
            ),
          ],

          const SizedBox(height: 10),
          Row(
            children: [
              if (isPending || isError) ...[
                BoardButton(
                  label: isExecuting ? 'Running...' : 'Approve & Run',
                  height: 32,
                  variant: 'primary',
                  loading: isExecuting,
                  leadingIcon: LucideIcons.check,
                  onPressed: () => widget.onApprove(_buildEditedAction()),
                ),
                const SizedBox(width: 8),
                BoardButton(
                  label: 'Dismiss',
                  height: 32,
                  variant: 'secondary',
                  onPressed: widget.onDismiss,
                ),
              ] else if (isExecuting) ...[
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(
                  'Applying action...',
                  style: TextStyle(fontSize: 12, color: c.textSecondary),
                ),
              ] else if (isExecuted && widget.item.resultRoute != null && widget.onOpenRoute != null) ...[
                BoardButton(
                  label: 'Open',
                  height: 30,
                  variant: 'secondary',
                  leadingIcon: LucideIcons.externalLink,
                  onPressed: () => widget.onOpenRoute!(widget.item.resultRoute!),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _compactField(
    String label,
    TextEditingController ctrl, {
    int maxLines = 1,
  }) {
    return TextField(
      controller: ctrl,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 12),
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      ),
    );
  }
}
