import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

/// Zero-dependency native Android Focus Audio Engine (`app.lifesolver/audio`).
/// Plays real relaxing procedural soundscapes (rain, stream, fireplace, wind,
/// brown/pink/white noise, Tibetan bowl, lo-fi pad, alpha/beta/gamma binaural beats)
/// and crisp UI chimes locally offline with zero bandwidth or extra packages.
class FocusAudioEngine {
  FocusAudioEngine._();

  static final FocusAudioEngine instance = FocusAudioEngine._();
  static const MethodChannel _channel = MethodChannel('app.lifesolver/audio');

  bool get _supported => !kIsWeb && Platform.isAndroid;

  Future<void> applyMix(Map<String, double> mix, {bool muted = false}) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<bool>('applyMix', {
        'mix': mix,
        'muted': muted,
      });
    } catch (_) {}
  }

  Future<void> setMuted(bool muted) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<bool>('setMuted', {'muted': muted});
    } catch (_) {}
  }

  Future<void> stopAll() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<bool>('stopAll');
    } catch (_) {}
  }

  Future<void> playChime(String kind) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<bool>('playChime', {'kind': kind});
    } catch (_) {}
  }
}
