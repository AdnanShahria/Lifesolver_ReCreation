import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/focus_settings.dart';
import '../providers/focus_providers.dart';
import '../widgets/focus_micro_motion.dart';

/// Multi-Layer Ambient Soundscape Mixer modal sheet matching Web `SoundscapeDrawer`.
class SoundMixerSheet extends ConsumerWidget {
  const SoundMixerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return FinanceModalSheet.show<void>(
      context,
      builder: (_) => const SoundMixerSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final engineState = ref.watch(focusEngineProvider);
    final engine = ref.read(focusEngineProvider.notifier);

    return FinanceModalSheet(
      title: 'Ambient Soundscape Mixer',
      titleLeading: Icon(LucideIcons.music, size: 18, color: c.accent),
      footer: Row(
        children: [
          Expanded(
            child: BoardButton(
              label: 'Save Default Mix',
              variant: 'secondary',
              onPressed: () async {
                await engine.saveDefaultSoundMix();
                if (context.mounted) {
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    const SnackBar(content: Text('Default soundscape mix saved')),
                  );
                }
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BoardButton(
              label: 'Done',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Mix acoustic noise, nature ambience, and binaural layers. Syncs seamlessly with Web Audio Engine.',
            style: TextStyle(fontSize: 12, color: c.textSecondary),
          ),
          const SizedBox(height: 12),

          // Master Mute Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: c.bgSecondary,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.separator),
            ),
            child: Row(
              children: [
                Icon(
                  engineState.isSoundMuted
                      ? LucideIcons.volumeX
                      : LucideIcons.volume2,
                  size: 17,
                  color: engineState.isSoundMuted ? c.textTertiary : c.accent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    engineState.isSoundMuted
                        ? 'Soundscape Muted'
                        : 'Soundscape Profile Active',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                BoardButton(
                  label: engineState.isSoundMuted ? 'Unmute' : 'Mute All',
                  variant: 'secondary',
                  height: 34,
                  onPressed: engine.toggleSoundMute,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Quick Presets
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _PresetPill(
                label: 'Night Library',
                onTap: () => engine.applySoundPreset(
                  const {'rain': 0.65, 'brown_noise': 0.35},
                ),
              ),
              _PresetPill(
                label: '40Hz Deep Gamma',
                onTap: () => engine.applySoundPreset(
                  const {'binaural_gamma': 0.45, 'pink_noise': 0.30},
                ),
              ),
              _PresetPill(
                label: 'Calm Flow',
                onTap: () => engine.applySoundPreset(
                  const {'wind': 0.50, 'binaural_alpha': 0.35},
                ),
              ),
              _PresetPill(
                label: 'Clear All',
                subtle: true,
                onTap: () => engine.applySoundPreset(const {}),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 8 Layers with FocusWakeSlider
          ...kFocusSoundLayers.map((layer) {
            final vol = engineState.soundMix[layer.id] ?? 0.0;
            final isActive = vol > 0.01;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                decoration: BoxDecoration(
                  color: isActive ? c.accentSoft : c.bgSecondary,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isActive
                        ? c.accent.withValues(alpha: 0.45)
                        : c.separator,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                layer.name,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                layer.subtitle,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: c.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${(vol * 100).round()}%',
                          style: FinanceTypography.mono(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: isActive ? c.accent : c.textTertiary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    FocusWakeSlider(
                      value: vol,
                      color: c.accent,
                      onChanged: (next) => engine.setSoundVolume(layer.id, next),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _PresetPill extends StatelessWidget {
  const _PresetPill({
    required this.label,
    required this.onTap,
    this.subtle = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FocusTactileButton(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: subtle ? Colors.transparent : c.bgSecondary,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: c.borderButton),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: subtle ? c.textTertiary : c.textPrimary,
          ),
        ),
      ),
    );
  }
}
