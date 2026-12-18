import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/focus_enums.dart';
import '../models/focus_settings.dart';
import '../providers/focus_providers.dart';
import '../services/focus_sfx.dart';
import 'focus_micro_motion.dart';

/// Focus Shield (Strict Mode, Allowlist/Blocklist, Dopamine Detox Lock) &
/// Focus Settings view matching Web `FocusShieldSettingsView.tsx`.
class FocusShieldSettingsView extends ConsumerStatefulWidget {
  const FocusShieldSettingsView({super.key, required this.section});

  final FocusViewTab section; // FocusViewTab.shield | FocusViewTab.settings

  @override
  ConsumerState<FocusShieldSettingsView> createState() =>
      _FocusShieldSettingsViewState();
}

class _FocusShieldSettingsViewState
    extends ConsumerState<FocusShieldSettingsView> {
  final TextEditingController _allowCtrl = TextEditingController();
  final TextEditingController _blockCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();

  int _detoxMinutes = 30;
  bool _detoxBusy = false;

  @override
  void dispose() {
    _allowCtrl.dispose();
    _blockCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _updateSetting(String key, dynamic value) async {
    FocusSfx.instance.playPop(positive: value == true || value is! bool);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await ref.read(focusSettingsProvider.notifier).updatePartial({key: value});
    } catch (err) {
      messenger?.showSnackBar(
        SnackBar(content: Text('Failed to save preference: $err')),
      );
    }
  }

  Future<void> _addDomain(
    FocusSettings settings,
    String listKey,
    TextEditingController ctrl,
  ) async {
    final raw = ctrl.text
        .trim()
        .toLowerCase()
        .replaceFirst(RegExp(r'^https?://'), '')
        .split('/')
        .first;
    if (raw.isEmpty) return;

    final current =
        listKey == 'allowlist' ? settings.allowlist : settings.blocklist;
    if (current.contains(raw)) return;

    await _updateSetting(listKey, [...current, raw]);
    ctrl.clear();
  }

  Future<void> _removeDomain(
    FocusSettings settings,
    String listKey,
    String domain,
  ) async {
    FocusSfx.instance.playTick();
    final current =
        listKey == 'allowlist' ? settings.allowlist : settings.blocklist;
    await _updateSetting(
      listKey,
      current.where((d) => d != domain).toList(),
    );
  }

  Future<void> _lockDetox() async {
    setState(() => _detoxBusy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final res =
          await ref.read(focusApiServiceProvider).lockDetox(_detoxMinutes);
      ref.read(focusDetoxStateProvider.notifier).state = (
        lockedUntil: res.lockedUntil,
        codeHint: res.emergencyCode,
      );
      FocusSfx.instance.playStopThud();
      messenger?.showSnackBar(
        SnackBar(content: Text('Dopamine Detox locked for ${res.minutes}m')),
      );
    } catch (err) {
      messenger?.showSnackBar(
        SnackBar(content: Text('Failed to activate detox lock: $err')),
      );
    } finally {
      if (mounted) setState(() => _detoxBusy = false);
    }
  }

  Future<void> _unlockDetox() async {
    final code = _otpCtrl.text.trim();
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (code.length != 6) {
      messenger?.showSnackBar(
        const SnackBar(content: Text('Enter the 6-digit emergency unlock code')),
      );
      return;
    }

    setState(() => _detoxBusy = true);
    try {
      await ref.read(focusApiServiceProvider).unlockDetox(code);
      ref.read(focusDetoxStateProvider.notifier).state = (
        lockedUntil: null,
        codeHint: null,
      );
      _otpCtrl.clear();
      FocusSfx.instance.playCompleteChime();
      ref.invalidate(focusStatsProvider);
      messenger?.showSnackBar(
        const SnackBar(content: Text('Dopamine Detox unlocked')),
      );
    } catch (err) {
      messenger?.showSnackBar(
        SnackBar(content: Text('Invalid unlock code: $err')),
      );
    } finally {
      if (mounted) setState(() => _detoxBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final settings =
        ref.watch(focusSettingsProvider).valueOrNull ?? const FocusSettings();

    if (widget.section == FocusViewTab.shield) {
      return _buildShieldSection(context, c, settings);
    }
    return _buildSettingsSection(context, c, settings);
  }

  Widget _buildShieldSection(
    BuildContext context,
    FinanceColors c,
    FocusSettings settings,
  ) {
    final detox = ref.watch(focusDetoxStateProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Focus Shield & Dopamine Detox',
          style: FinanceTypography.display(fontSize: 19, color: c.textPrimary),
        ),
        const SizedBox(height: 2),
        Text(
          'Enforce Strict Mode, manage Allowlist/Blocklist rules, and activate emergency Detox locks.',
          style: TextStyle(fontSize: 12, color: c.textSecondary),
        ),
        const SizedBox(height: 14),

        // Strict Mode + Allowlist / Blocklist Card
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Strict Mode',
                          style: FinanceTypography.display(
                            fontSize: 15,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Leaving the app or switching to non-allowlisted sites for >4s terminates Focus and marks the record abandoned.',
                          style: TextStyle(fontSize: 12, color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Switch.adaptive(
                    value: settings.strictMode,
                    activeThumbColor: c.rose,
                    activeTrackColor: c.rose.withValues(alpha: 0.45),
                    onChanged: (v) => _updateSetting('strictMode', v),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(height: 1, color: c.separator),
              const SizedBox(height: 14),

              // Allowlist
              Text(
                'Allowlist (Permitted in Strict Mode)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Domains you can safely visit while Strict Mode is active (e.g. docs.rs, github.com).',
                style: TextStyle(fontSize: 11.5, color: c.textTertiary),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _allowCtrl,
                      onSubmitted: (_) =>
                          _addDomain(settings, 'allowlist', _allowCtrl),
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: 'Add domain (e.g. scholar.google.com)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  BoardButton(
                    label: 'Add',
                    height: 38,
                    onPressed: () =>
                        _addDomain(settings, 'allowlist', _allowCtrl),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (settings.allowlist.isEmpty)
                Text(
                  'No allowlisted domains yet',
                  style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: settings.allowlist
                      .map((d) => _DomainChip(
                            domain: d,
                            color: c.emerald,
                            onRemove: () =>
                                _removeDomain(settings, 'allowlist', d),
                          ))
                      .toList(),
                ),

              const SizedBox(height: 16),
              Divider(height: 1, color: c.separator),
              const SizedBox(height: 14),

              // Blocklist
              Text(
                'Extension Distraction Blocklist',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _blockCtrl,
                      onSubmitted: (_) =>
                          _addDomain(settings, 'blocklist', _blockCtrl),
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: 'Block domain (e.g. tiktok.com)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  BoardButton(
                    label: 'Block',
                    variant: 'secondary',
                    height: 38,
                    onPressed: () =>
                        _addDomain(settings, 'blocklist', _blockCtrl),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: settings.blocklist
                    .map((d) => _DomainChip(
                          domain: d,
                          color: c.rose,
                          onRemove: () =>
                              _removeDomain(settings, 'blocklist', d),
                        ))
                    .toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Dopamine Detox Emergency Lock
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.shieldCheck, size: 19, color: c.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Dopamine Detox Emergency Lock',
                      style: FinanceTypography.display(
                        fontSize: 15,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Activate a cooling-period lock across your Focus Shield. Unlocking early requires your 6-digit emergency verification code.',
                style: TextStyle(fontSize: 12, color: c.textSecondary),
              ),
              const SizedBox(height: 14),
              if (detox.lockedUntil == null) ...[
                _StepperRow(
                  label: 'Lock Duration (min)',
                  value: _detoxMinutes,
                  step: 5,
                  min: 5,
                  max: 240,
                  onChanged: (v) {
                    FocusSfx.instance.playTick();
                    setState(() => _detoxMinutes = v);
                  },
                ),
                const SizedBox(height: 12),
                BoardButton(
                  label: 'Activate ${_detoxMinutes}m Detox Lock',
                  leadingIcon: LucideIcons.lock,
                  loading: _detoxBusy,
                  onPressed: _lockDetox,
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.roseSoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.rose.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Detox Lock Active until ${_formatLocalTime(detox.lockedUntil!)}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: c.rose,
                        ),
                      ),
                      if (detox.codeHint != null &&
                          detox.codeHint!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Emergency Recovery Code: ${detox.codeHint}',
                          style: FinanceTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextField(
                        controller: _otpCtrl,
                        maxLength: 6,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: FinanceTypography.mono(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 6,
                          color: c.textPrimary,
                        ),
                        decoration: const InputDecoration(
                          counterText: '',
                          hintText: '6-digit code',
                        ),
                      ),
                      const SizedBox(height: 10),
                      BoardButton(
                        label: 'Verify Code & Unlock',
                        variant: 'secondary',
                        leadingIcon: LucideIcons.unlock,
                        loading: _detoxBusy,
                        onPressed: _unlockDetox,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsSection(
    BuildContext context,
    FinanceColors c,
    FocusSettings settings,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Focus Settings',
          style: FinanceTypography.display(fontSize: 19, color: c.textPrimary),
        ),
        const SizedBox(height: 2),
        Text(
          'Configure Pomodoro intervals, Floating Window style, Anti Burn-in, SFX & Cross-Device Sync.',
          style: TextStyle(fontSize: 12, color: c.textSecondary),
        ),
        const SizedBox(height: 14),

        // Pomo Intervals Card
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pomo Settings',
                style: FinanceTypography.display(
                  fontSize: 15,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _StepperRow(
                label: 'Default Pomo (min)',
                value: settings.pomoMinutes,
                step: 5,
                min: 1,
                max: 360,
                onChanged: (v) => _updateSetting('pomoMinutes', v),
              ),
              const SizedBox(height: 10),
              _StepperRow(
                label: 'Daily Focus Goal (min)',
                value: settings.dailyGoalMinutes,
                step: 15,
                min: 10,
                max: 960,
                onChanged: (v) => _updateSetting('dailyGoalMinutes', v),
              ),
              const SizedBox(height: 10),
              _StepperRow(
                label: 'Short Break (min)',
                value: settings.shortBreakMinutes,
                step: 1,
                min: 1,
                max: 60,
                onChanged: (v) => _updateSetting('shortBreakMinutes', v),
              ),
              const SizedBox(height: 10),
              _StepperRow(
                label: 'Long Break (min)',
                value: settings.longBreakMinutes,
                step: 5,
                min: 5,
                max: 120,
                onChanged: (v) => _updateSetting('longBreakMinutes', v),
              ),
              const SizedBox(height: 10),
              _StepperRow(
                label: 'Long Break Interval (cycles)',
                value: settings.longBreakInterval,
                step: 1,
                min: 1,
                max: 12,
                onChanged: (v) => _updateSetting('longBreakInterval', v),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: c.separator),
              const SizedBox(height: 6),
              _ToggleRow(
                title: 'Auto-start break when Pomodoro finishes',
                value: settings.autoStartBreak,
                onChanged: (v) => _updateSetting('autoStartBreak', v),
              ),
              _ToggleRow(
                title: 'Auto-start next Pomodoro after break',
                value: settings.autoStartNextPomo,
                onChanged: (v) => _updateSetting('autoStartNextPomo', v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Display, Floating Window & Hardware Toggles
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Display, Floating Window & Preferences',
                style: FinanceTypography.display(
                  fontSize: 15,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              const FieldLabel('Floating Window Style'),
              BoardSegmentedControl<FloatingWindowStyle>(
                value: settings.floatingWindowStyle,
                items: const [
                  (
                    value: FloatingWindowStyle.standard,
                    label: 'Standard',
                    icon: null,
                    activeColor: null,
                  ),
                  (
                    value: FloatingWindowStyle.compact,
                    label: 'Compact',
                    icon: null,
                    activeColor: null,
                  ),
                  (
                    value: FloatingWindowStyle.ring,
                    label: 'Ring',
                    icon: null,
                    activeColor: null,
                  ),
                ],
                onChanged: (s) =>
                    _updateSetting('floatingWindowStyle', s.apiValue),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: c.separator),
              const SizedBox(height: 6),
              _ToggleRow(
                title: 'Auto-open Floating Mini-Bar on start',
                value: settings.autoFloatingWindow,
                onChanged: (v) => _updateSetting('autoFloatingWindow', v),
              ),
              _ToggleRow(
                title: 'Auto access Zen Full-Screen 5s after starting',
                value: settings.autoFullscreen,
                onChanged: (v) => _updateSetting('autoFullscreen', v),
              ),
              _ToggleRow(
                title: 'Anti Burn-in (shift Zen elements every 60s)',
                value: settings.antiBurnIn,
                onChanged: (v) => _updateSetting('antiBurnIn', v),
              ),
              _ToggleRow(
                title: 'Sync Focus state across Web, Extension & Mobile',
                value: settings.syncAcrossDevices,
                onChanged: (v) => _updateSetting('syncAcrossDevices', v),
              ),
              _ToggleRow(
                icon: LucideIcons.volume2,
                iconColor: c.accent,
                title: 'UI Micro-SFX & Haptics (clicks, chimes & sliders)',
                value: settings.uiSfxEnabled,
                onChanged: (v) => _updateSetting('uiSfxEnabled', v),
              ),
              _ToggleRow(
                icon: LucideIcons.smartphone,
                iconColor: c.indigo,
                title: 'Flip Start preference (face-down gesture)',
                value: settings.flipStartEnabled,
                onChanged: (v) => _updateSetting('flipStartEnabled', v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatLocalTime(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return DateFormat('HH:mm').format(dt);
  }
}

class _DomainChip extends StatelessWidget {
  const _DomainChip({
    required this.domain,
    required this.color,
    required this.onRemove,
  });

  final String domain;
  final Color color;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            domain,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onRemove,
            child: Icon(LucideIcons.x, size: 13, color: color),
          ),
        ],
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.step,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int step;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: c.bgSecondary,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: c.separator),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
          ),
          FocusTactileButton(
            onTap: value > min
                ? () => onChanged((value - step).clamp(min, max))
                : null,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: c.bgPrimary,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: c.borderButton),
              ),
              child: Icon(LucideIcons.minus, size: 14, color: c.textSecondary),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: FinanceTypography.mono(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
          ),
          FocusTactileButton(
            onTap: value < max
                ? () => onChanged((value + step).clamp(min, max))
                : null,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: c.bgPrimary,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: c.borderButton),
              ),
              child: Icon(LucideIcons.plus, size: 14, color: c.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.icon,
    this.iconColor,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: iconColor ?? c.accent),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: c.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Switch.adaptive(
            value: value,
            activeThumbColor: c.accent,
            activeTrackColor: c.accent.withValues(alpha: 0.45),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
