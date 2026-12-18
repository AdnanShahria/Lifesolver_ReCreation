import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/focus_timer.dart';
import '../providers/focus_providers.dart';
import '../services/focus_sfx.dart';
import '../widgets/focus_micro_motion.dart';

/// Manual session backfill (+ Add Record) matching Web `AddRecordModal`.
class AddRecordSheet extends ConsumerStatefulWidget {
  const AddRecordSheet({super.key, this.defaultTimerId});

  final String? defaultTimerId;

  static Future<bool?> show(
    BuildContext context, {
    String? defaultTimerId,
  }) {
    return FinanceModalSheet.show<bool>(
      context,
      builder: (_) => AddRecordSheet(defaultTimerId: defaultTimerId),
    );
  }

  @override
  ConsumerState<AddRecordSheet> createState() => _AddRecordSheetState();
}

class _AddRecordSheetState extends ConsumerState<AddRecordSheet> {
  final TextEditingController _labelCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  final TextEditingController _minsCtrl = TextEditingController(text: '40');

  late String? _timerId;
  int _durationMinutes = 40;
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _timerId = widget.defaultTimerId;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _noteCtrl.dispose();
    _minsCtrl.dispose();
    super.dispose();
  }

  void _setDuration(int mins) {
    final safe = mins.clamp(1, 600);
    setState(() {
      _durationMinutes = safe;
      _minsCtrl.text = '$safe';
    });
    FocusSfx.instance.playTick();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (picked != null && mounted) {
      setState(() => _startTime = picked);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final timers = ref.read(focusTimersProvider).valueOrNull ?? const <FocusTimer>[];
      FocusTimer? chosen;
      if (_timerId != null) {
        for (final t in timers) {
          if (t.id == _timerId) {
            chosen = t;
            break;
          }
        }
      }

      final startDt = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _startTime.hour,
        _startTime.minute,
      );
      final endDt = startDt.add(Duration(minutes: _durationMinutes));
      final label = _labelCtrl.text.trim().isNotEmpty
          ? _labelCtrl.text.trim()
          : (chosen?.name ?? 'Manual Focus Record');
      final note = _noteCtrl.text.trim();

      await ref.read(focusSessionsProvider.notifier).createSession({
        'type': chosen?.mode.apiValue ?? 'pomodoro',
        'timerId': _timerId,
        'label': label,
        'durationMinutes': _durationMinutes,
        'durationSeconds': _durationMinutes * 60,
        'plannedSeconds': _durationMinutes * 60,
        'startedAt': startDt.toUtc().toIso8601String(),
        'endedAt': endDt.toUtc().toIso8601String(),
        'status': 'manual',
        'note': note.isNotEmpty ? note : null,
        'deviceType': 'mobile',
      });

      FocusSfx.instance.playCompleteChime();
      if (mounted) Navigator.of(context).pop(true);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('Failed to log record: $err')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final timers = ref.watch(focusTimersProvider).valueOrNull ?? const <FocusTimer>[];
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final timeStr =
        '${_startTime.hour.toString().padLeft(2, '0')}:${_startTime.minute.toString().padLeft(2, '0')}';

    return FinanceModalSheet(
      title: 'Add Focus Record',
      titleLeading: Icon(LucideIcons.history, size: 18, color: c.cyan),
      footer: Row(
        children: [
          Expanded(
            child: BoardButton(
              label: 'Cancel',
              variant: 'secondary',
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: BoardButton(
              label: 'Save Record',
              leadingIcon: LucideIcons.check,
              loading: _saving,
              onPressed: _save,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Backfill an offline or completed focus session to keep your timeline accurate.',
            style: TextStyle(fontSize: 12.5, color: c.textSecondary),
          ),
          const SizedBox(height: 14),
          const FieldLabel('Timer Profile'),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: const Text('General Focus'),
                    selected: _timerId == null,
                    onSelected: (_) {
                      FocusSfx.instance.playTick();
                      setState(() => _timerId = null);
                    },
                  ),
                ),
                ...timers.map((t) {
                  final selected = _timerId == t.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('${t.name} (${t.defaultMinutes}m)'),
                      selected: selected,
                      onSelected: (_) {
                        FocusSfx.instance.playTick();
                        setState(() => _timerId = t.id);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _labelCtrl,
            decoration: const InputDecoration(
              labelText: 'Session Label (optional)',
              hintText: 'e.g. Organic Chemistry Review',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Date'),
                    FocusTactileButton(
                      onTap: _pickDate,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: c.bgTertiary,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.borderButton),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.calendar, size: 15, color: c.accent),
                            const SizedBox(width: 8),
                            Text(
                              dateStr,
                              style: FinanceTypography.mono(
                                fontSize: 13,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Start Time'),
                    FocusTactileButton(
                      onTap: _pickTime,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: c.bgTertiary,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.borderButton),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.clock, size: 15, color: c.cyan),
                            const SizedBox(width: 8),
                            Text(
                              timeStr,
                              style: FinanceTypography.mono(
                                fontSize: 13,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const FieldLabel('Duration (Minutes)'),
          Row(
            children: [
              FocusTactileButton(
                onTap: () => _setDuration(_durationMinutes - 5),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: Icon(LucideIcons.minus, size: 16, color: c.textPrimary),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _minsCtrl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: FinanceTypography.mono(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                  onChanged: (v) {
                    final parsed = int.tryParse(v.trim());
                    if (parsed != null) {
                      _durationMinutes = parsed.clamp(1, 600);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              FocusTactileButton(
                onTap: () => _setDuration(_durationMinutes + 5),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: Icon(LucideIcons.plus, size: 16, color: c.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _noteCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Focus Note (optional)',
              hintText: 'Key takeaway or milestone achieved',
            ),
          ),
        ],
      ),
    );
  }
}
