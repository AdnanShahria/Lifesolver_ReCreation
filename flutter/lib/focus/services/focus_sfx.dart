import 'package:flutter/services.dart';
import 'focus_audio_engine.dart';

/// Tactile micro-SFX and haptic feedback coordinator for Focus OS.
/// Uses Flutter's built-in [HapticFeedback] + native Android [FocusAudioEngine]
/// chimes gated by `settings.uiSfxEnabled`.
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
    FocusAudioEngine.instance.playChime('tick');
  }

  void playPop({bool positive = true}) {
    if (!_enabled) return;
    if (positive) {
      HapticFeedback.lightImpact();
      FocusAudioEngine.instance.playChime('pop');
    } else {
      HapticFeedback.selectionClick();
      FocusAudioEngine.instance.playChime('tick');
    }
  }

  void playSwoosh() {
    if (!_enabled) return;
    HapticFeedback.selectionClick();
  }

  void playStartChime() {
    if (!_enabled) return;
    HapticFeedback.mediumImpact();
    FocusAudioEngine.instance.playChime('start');
  }

  void playCompleteChime() {
    if (!_enabled) return;
    HapticFeedback.mediumImpact();
    FocusAudioEngine.instance.playChime('complete');
  }

  void playStopThud() {
    if (!_enabled) return;
    HapticFeedback.heavyImpact();
    FocusAudioEngine.instance.playChime('stop');
  }
}
