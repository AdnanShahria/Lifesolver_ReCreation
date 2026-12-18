import 'package:flutter/services.dart';

/// Tactile micro-SFX and haptic feedback coordinator for Focus OS.
/// Uses Flutter's built-in [HapticFeedback] & [SystemSound] gated by `settings.uiSfxEnabled`.
class FocusSfx {
  FocusSfx._();

  static final FocusSfx instance = FocusSfx._();

  bool _enabled = true;
  bool get enabled => _enabled;

  void setEnabled(bool value) {
    _enabled = value;
  }

  void playTick() {
    if (!_enabled) return;
    HapticFeedback.selectionClick();
  }

  void playPop({bool positive = true}) {
    if (!_enabled) return;
    if (positive) {
      HapticFeedback.lightImpact();
      SystemSound.play(SystemSoundType.click);
    } else {
      HapticFeedback.selectionClick();
    }
  }

  void playSwoosh() {
    if (!_enabled) return;
    HapticFeedback.selectionClick();
  }

  void playStartChime() {
    if (!_enabled) return;
    HapticFeedback.mediumImpact();
    SystemSound.play(SystemSoundType.click);
  }

  void playCompleteChime() {
    if (!_enabled) return;
    HapticFeedback.mediumImpact();
    SystemSound.play(SystemSoundType.click);
  }

  void playStopThud() {
    if (!_enabled) return;
    HapticFeedback.heavyImpact();
  }
}
