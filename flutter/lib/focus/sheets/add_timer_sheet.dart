import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/focus_enums.dart';
import '../models/focus_timer.dart';
import '../providers/focus_providers.dart';
import '../services/focus_sfx.dart';
import '../widgets/focus_micro_motion.dart';

/// Create or edit a custom Focus Timer matching Web `AddEditTimerModal`.
class AddTimerSheet extends ConsumerStatefulWidget {
  const AddTimerSheet({super.key, this.editingTimer});

  final FocusTimer? editingTimer;

  static Future<FocusTimer?> show(
    BuildContext context, {
    FocusTimer? editingTimer,
  }) {
    return FinanceModalSheet.show<FocusTimer>(
      context,
      builder: (_) => AddTimerSheet(editingTimer: editingTimer),
    );
  }

  @override
  ConsumerState<AddTimerSheet> createState() => _AddTimerSheetState();
}

class _AddTimerSheetState extends ConsumerState<AddTimerSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _monoCtrl;
  late final TextEditingController _minsCtrl;

  late bool _useMonogram;
  late String _icon;
  late String _color;
  late FocusMode _mode;
  late int _defaultMinutes;
  late bool _isPinned;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final t = widget.editingTimer;
    _nameCtrl = TextEditingController(text: t?.name ?? '');
    _useMonogram = t?.monogram != null && t!.monogram!.isNotEmpty;
    _monoCtrl = TextEditingController(
      text: t?.monogram ??
          ((t != null && t.name.isNotEmpty)
              ? t.name.substring(0, 1).toUpperCase()
              : 'S'),
    );
    _icon = t?.icon ?? 'target';
    _color = t?.color ?? '#8b5cf6';
    _mode = t?.mode ?? FocusMode.pomodoro;
    _defaultMinutes = t?.defaultMinutes ?? 25;
    _minsCtrl = TextEditingController(text: '$_defaultMinutes');
    _isPinned = t?.isPinned ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _monoCtrl.dispose();
    _minsCtrl.dispose();
    super.dispose();
  }

  void _setMinutes(int val) {
    final clamped = val.clamp(1, 360);
    setState(() {
      _defaultMinutes = clamped;
      _minsCtrl.text = '$clamped';
    });
    FocusSfx.instance.playTick();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Please enter a timer name')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final mono = _useMonogram
          ? (_monoCtrl.text.trim().isNotEmpty
                  ? _monoCtrl.text.trim()
                  : name.substring(0, 1))
              .substring(0, (_monoCtrl.text.trim().isNotEmpty ? _monoCtrl.text.trim() : name.substring(0, 1)).length.clamp(1, 2))
              .toUpperCase()
          : null;

      final notifier = ref.read(focusTimersProvider.notifier);
      final FocusTimer result;
      if (widget.editingTimer != null) {
        result = await notifier.updateTimer(widget.editingTimer!.id, {
          'name': name,
          'icon': _icon,
          'monogram': mono,
          'color': _color,
          'mode': _mode.apiValue,
          'defaultMinutes': _defaultMinutes,
          'isPinned': _isPinned,
        });
      } else {
        result = await notifier.createTimer(
          name: name,
          icon: _icon,
          monogram: mono,
          color: _color,
          mode: _mode,
          defaultMinutes: _defaultMinutes,
          isPinned: _isPinned,
        );
      }
      FocusSfx.instance.playPop(positive: true);
      if (mounted) Navigator.of(context).pop(result);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('Failed to save timer: $err')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final isEdit = widget.editingTimer != null;

    return FinanceModalSheet(
      title: isEdit ? 'Edit Focus Timer' : 'Add Focus Timer',
      titleLeading: Icon(LucideIcons.flame, size: 18, color: c.amber),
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
              label: isEdit ? 'Save Changes' : 'Create Timer',
              leadingIcon: LucideIcons.check,
              loading: _saving,
              onPressed: _submit,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar preview + Timer Name
          Row(
            children: [
              FocusTimerAvatar(
                icon: _icon,
                monogram: _useMonogram ? _monoCtrl.text : null,
                colorHex: _color,
                size: 52,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Timer Name',
                    hintText: 'e.g. Study, Deep Coding, Exam Prep',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Accent Color Swatches
          const FieldLabel('Accent Color'),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: focusTimerColors.map((hex) {
              final selected = _color.toLowerCase() == hex.toLowerCase();
              final swatch = parseFocusHexColor(hex);
              return GestureDetector(
                onTap: () {
                  FocusSfx.instance.playTick();
                  setState(() => _color = hex);
                },
                child: AnimatedScale(
                  scale: selected ? 1.15 : 1.0,
                  duration: const Duration(milliseconds: 140),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: swatch,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? Colors.white : Colors.transparent,
                        width: 2.5,
                      ),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: swatch.withValues(alpha: 0.5),
                                blurRadius: 8,
                              ),
                            ]
                          : null,
                    ),
                    child: selected
                        ? const Icon(LucideIcons.check, size: 14, color: Colors.white)
                        : null,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Badge Icon vs Letter Monogram
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const FieldLabel('Badge Icon'),
              GestureDetector(
                onTap: () {
                  FocusSfx.instance.playPop(positive: true);
                  setState(() => _useMonogram = !_useMonogram);
                },
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    _useMonogram ? 'Switch to Vector Icons' : 'Use Letter Monogram',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: c.accent,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_useMonogram)
            TextField(
              controller: _monoCtrl,
              maxLength: 2,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Monogram (1-2 chars)',
                hintText: 'S',
                counterText: '',
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.separator),
              ),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: focusTimerIconList.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 8,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                ),
                itemBuilder: (_, idx) {
                  final item = focusTimerIconList[idx];
                  final selected = _icon == item.id;
                  final accentColor = parseFocusHexColor(_color, c.accent);
                  return GestureDetector(
                    onTap: () {
                      FocusSfx.instance.playTick();
                      setState(() => _icon = item.id);
                    },
                    child: Tooltip(
                      message: item.label,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        decoration: BoxDecoration(
                          color: selected
                              ? accentColor.withValues(alpha: 0.20)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected ? accentColor : Colors.transparent,
                          ),
                        ),
                        child: Icon(
                          item.icon,
                          size: 17,
                          color: selected ? accentColor : c.textSecondary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 16),

          // Timer Mode
          const FieldLabel('Timer Mode'),
          BoardSegmentedControl<FocusMode>(
            value: _mode,
            items: const [
              (value: FocusMode.pomodoro, label: 'Pomo', icon: null, activeColor: null),
              (value: FocusMode.stopwatch, label: 'Stopwatch', icon: null, activeColor: null),
              (value: FocusMode.flowtime, label: 'Flowtime', icon: null, activeColor: null),
            ],
            onChanged: (m) {
              FocusSfx.instance.playTick();
              setState(() => _mode = m);
            },
          ),
          const SizedBox(height: 14),

          // Default Duration (when not Stopwatch)
          if (_mode != FocusMode.stopwatch) ...[
            const FieldLabel('Default Duration (Minutes)'),
            Row(
              children: [
                FocusTactileButton(
                  onTap: () => _setMinutes(_defaultMinutes - 5),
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
                        _defaultMinutes = parsed.clamp(1, 360);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                FocusTactileButton(
                  onTap: () => _setMinutes(_defaultMinutes + 5),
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
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [15, 25, 40, 60, 90].map((m) {
                final selected = _defaultMinutes == m;
                return GestureDetector(
                  onTap: () => _setMinutes(m),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: selected ? c.accentSoft : c.bgSecondary,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: selected ? c.accent : c.borderButton,
                      ),
                    ),
                    child: Text(
                      '${m}m',
                      style: FinanceTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected ? c.accent : c.textSecondary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
          ],

          // Pin switch
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: c.bgSecondary,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.separator),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.pin, size: 16, color: c.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Pin to Focus Sidebar Quick Timers',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                Switch.adaptive(
                  value: _isPinned,
                  activeThumbColor: c.accent,
                  activeTrackColor: c.accent.withValues(alpha: 0.45),
                  onChanged: (val) {
                    FocusSfx.instance.playPop(positive: val);
                    setState(() => _isPinned = val);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
