import 'focus_enums.dart';

/// User Focus OS configuration matching `/api/focus/settings`.
class FocusSettings {
  const FocusSettings({
    this.pomoMinutes = 25,
    this.shortBreakMinutes = 5,
    this.longBreakMinutes = 15,
    this.longBreakInterval = 4,
    this.autoStartBreak = false,
    this.autoStartNextPomo = false,
    this.quickPresets = const [15, 25, 40, 60],
    this.dailyGoalMinutes = 120,
    this.strictMode = false,
    this.allowlist = const [],
    this.blocklist = const [
      'youtube.com',
      'x.com',
      'twitter.com',
      'facebook.com',
      'instagram.com',
      'reddit.com',
    ],
    this.antiBurnIn = false,
    this.syncAcrossDevices = true,
    this.autoFullscreen = false,
    this.floatingWindowStyle = FloatingWindowStyle.standard,
    this.autoFloatingWindow = false,
    this.flipStartEnabled = false,
    this.uiSfxEnabled = true,
    this.chimeSound = 'zen_bell',
    this.soundscapeMix = const {},
    this.updatedAt,
  });

  final int pomoMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int longBreakInterval;
  final bool autoStartBreak;
  final bool autoStartNextPomo;
  final List<int> quickPresets;
  final int dailyGoalMinutes;
  final bool strictMode;
  final List<String> allowlist;
  final List<String> blocklist;
  final bool antiBurnIn;
  final bool syncAcrossDevices;
  final bool autoFullscreen;
  final FloatingWindowStyle floatingWindowStyle;
  final bool autoFloatingWindow;
  final bool flipStartEnabled;
  final bool uiSfxEnabled;
  final String chimeSound;
  final Map<String, double> soundscapeMix;
  final String? updatedAt;

  static const List<String> defaultBlocklist = [
    'youtube.com',
    'x.com',
    'twitter.com',
    'facebook.com',
    'instagram.com',
    'reddit.com',
  ];

  factory FocusSettings.fromJson(Map<String, dynamic> json) {
    final rawPresets = json['quickPresets'];
    final presets = rawPresets is List
        ? rawPresets
            .map((e) => focusParseInt(e))
            .where((v) => v >= 1 && v <= 360)
            .toList()
        : <int>[15, 25, 40, 60];

    final rawAllow = json['allowlist'];
    final allowlist = rawAllow is List
        ? rawAllow.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList()
        : const <String>[];

    final rawBlock = json['blocklist'];
    final blocklist = rawBlock is List
        ? rawBlock.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList()
        : defaultBlocklist;

    final rawMix = json['soundscapeMix'];
    final mix = <String, double>{};
    if (rawMix is Map) {
      rawMix.forEach((k, v) {
        final vol = focusParseDouble(v).clamp(0.0, 1.0);
        mix[k.toString()] = vol;
      });
    }

    return FocusSettings(
      pomoMinutes: focusParseInt(json['pomoMinutes'], fallback: 25),
      shortBreakMinutes: focusParseInt(json['shortBreakMinutes'], fallback: 5),
      longBreakMinutes: focusParseInt(json['longBreakMinutes'], fallback: 15),
      longBreakInterval: focusParseInt(json['longBreakInterval'], fallback: 4),
      autoStartBreak: focusParseBool(json['autoStartBreak']),
      autoStartNextPomo: focusParseBool(json['autoStartNextPomo']),
      quickPresets: presets.isNotEmpty ? presets : const [15, 25, 40, 60],
      dailyGoalMinutes: focusParseInt(json['dailyGoalMinutes'], fallback: 120),
      strictMode: focusParseBool(json['strictMode']),
      allowlist: allowlist,
      blocklist: blocklist,
      antiBurnIn: focusParseBool(json['antiBurnIn']),
      syncAcrossDevices: focusParseBool(json['syncAcrossDevices'], fallback: true),
      autoFullscreen: focusParseBool(json['autoFullscreen']),
      floatingWindowStyle: FloatingWindowStyle.fromApi(json['floatingWindowStyle']),
      autoFloatingWindow: focusParseBool(json['autoFloatingWindow']),
      flipStartEnabled: focusParseBool(json['flipStartEnabled']),
      uiSfxEnabled: focusParseBool(json['uiSfxEnabled'], fallback: true),
      chimeSound: (json['chimeSound']?.toString().trim().isNotEmpty ?? false)
          ? json['chimeSound'].toString().trim()
          : 'zen_bell',
      soundscapeMix: mix,
      updatedAt: json['updatedAt']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'pomoMinutes': pomoMinutes,
      'shortBreakMinutes': shortBreakMinutes,
      'longBreakMinutes': longBreakMinutes,
      'longBreakInterval': longBreakInterval,
      'autoStartBreak': autoStartBreak,
      'autoStartNextPomo': autoStartNextPomo,
      'quickPresets': quickPresets,
      'dailyGoalMinutes': dailyGoalMinutes,
      'strictMode': strictMode,
      'allowlist': allowlist,
      'blocklist': blocklist,
      'antiBurnIn': antiBurnIn,
      'syncAcrossDevices': syncAcrossDevices,
      'autoFullscreen': autoFullscreen,
      'floatingWindowStyle': floatingWindowStyle.apiValue,
      'autoFloatingWindow': autoFloatingWindow,
      'flipStartEnabled': flipStartEnabled,
      'uiSfxEnabled': uiSfxEnabled,
      'chimeSound': chimeSound,
      'soundscapeMix': soundscapeMix,
    };
  }

  FocusSettings copyWith({
    int? pomoMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? longBreakInterval,
    bool? autoStartBreak,
    bool? autoStartNextPomo,
    List<int>? quickPresets,
    int? dailyGoalMinutes,
    bool? strictMode,
    List<String>? allowlist,
    List<String>? blocklist,
    bool? antiBurnIn,
    bool? syncAcrossDevices,
    bool? autoFullscreen,
    FloatingWindowStyle? floatingWindowStyle,
    bool? autoFloatingWindow,
    bool? flipStartEnabled,
    bool? uiSfxEnabled,
    String? chimeSound,
    Map<String, double>? soundscapeMix,
    String? updatedAt,
  }) {
    return FocusSettings(
      pomoMinutes: pomoMinutes ?? this.pomoMinutes,
      shortBreakMinutes: shortBreakMinutes ?? this.shortBreakMinutes,
      longBreakMinutes: longBreakMinutes ?? this.longBreakMinutes,
      longBreakInterval: longBreakInterval ?? this.longBreakInterval,
      autoStartBreak: autoStartBreak ?? this.autoStartBreak,
      autoStartNextPomo: autoStartNextPomo ?? this.autoStartNextPomo,
      quickPresets: quickPresets ?? this.quickPresets,
      dailyGoalMinutes: dailyGoalMinutes ?? this.dailyGoalMinutes,
      strictMode: strictMode ?? this.strictMode,
      allowlist: allowlist ?? this.allowlist,
      blocklist: blocklist ?? this.blocklist,
      antiBurnIn: antiBurnIn ?? this.antiBurnIn,
      syncAcrossDevices: syncAcrossDevices ?? this.syncAcrossDevices,
      autoFullscreen: autoFullscreen ?? this.autoFullscreen,
      floatingWindowStyle: floatingWindowStyle ?? this.floatingWindowStyle,
      autoFloatingWindow: autoFloatingWindow ?? this.autoFloatingWindow,
      flipStartEnabled: flipStartEnabled ?? this.flipStartEnabled,
      uiSfxEnabled: uiSfxEnabled ?? this.uiSfxEnabled,
      chimeSound: chimeSound ?? this.chimeSound,
      soundscapeMix: soundscapeMix ?? this.soundscapeMix,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class SoundLayerMeta {
  const SoundLayerMeta({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.category,
  });

  final String id;
  final String name;
  final String subtitle;
  final String category; // 'noise' | 'nature' | 'binaural'
}

class StudySoundPreset {
  const StudySoundPreset({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.mix,
  });

  final String id;
  final String name;
  final String subtitle;
  final Map<String, double> mix;
}

const List<SoundLayerMeta> kFocusSoundLayers = [
  SoundLayerMeta(
    id: 'ambient_pad',
    name: 'Warm Lo-Fi Study Pad',
    subtitle: 'Soft major-7th breathing chord',
    category: 'sanctuary',
  ),
  SoundLayerMeta(
    id: 'zen_drone',
    name: 'Tibetan Singing Bowl',
    subtitle: 'Calm 432Hz meditative resonance',
    category: 'sanctuary',
  ),
  SoundLayerMeta(
    id: 'rain',
    name: 'Midnight Rain',
    subtitle: 'Filtered rainfall ambience',
    category: 'nature',
  ),
  SoundLayerMeta(
    id: 'stream',
    name: 'Forest Brook',
    subtitle: 'Gentle flowing creek acoustics',
    category: 'nature',
  ),
  SoundLayerMeta(
    id: 'fireplace',
    name: 'Cozy Hearth',
    subtitle: 'Warm cabin warmth & soft embers',
    category: 'nature',
  ),
  SoundLayerMeta(
    id: 'wind',
    name: 'Alpine Wind',
    subtitle: 'Slow breathing air current',
    category: 'nature',
  ),
  SoundLayerMeta(
    id: 'brown_noise',
    name: 'Deep Brown Noise',
    subtitle: 'Warm low-frequency blanket',
    category: 'noise',
  ),
  SoundLayerMeta(
    id: 'pink_noise',
    name: 'Balanced Pink Noise',
    subtitle: 'Smooth acoustic masking',
    category: 'noise',
  ),
  SoundLayerMeta(
    id: 'white_noise',
    name: 'Crisp White Noise',
    subtitle: 'Full-spectrum isolation',
    category: 'noise',
  ),
  SoundLayerMeta(
    id: 'binaural_gamma',
    name: '40Hz Gamma Focus',
    subtitle: 'High-clarity cognitive bind',
    category: 'binaural',
  ),
  SoundLayerMeta(
    id: 'binaural_beta',
    name: '14Hz Beta Flow',
    subtitle: 'Alert analytical focus',
    category: 'binaural',
  ),
  SoundLayerMeta(
    id: 'binaural_alpha',
    name: '10Hz Alpha Calm',
    subtitle: 'Relaxed creative flow',
    category: 'binaural',
  ),
];

const List<StudySoundPreset> kFocusStudyPresets = [
  StudySoundPreset(
    id: 'deep_sanctuary',
    name: 'Deep Sanctuary',
    subtitle: 'Warm study pad + gentle rain',
    mix: {'ambient_pad': 0.55, 'rain': 0.45},
  ),
  StudySoundPreset(
    id: 'night_library',
    name: 'Night Library',
    subtitle: 'Cozy fireplace + brown noise',
    mix: {'fireplace': 0.55, 'brown_noise': 0.35},
  ),
  StudySoundPreset(
    id: 'zen_clarity',
    name: 'Zen Clarity',
    subtitle: 'Singing bowl + forest brook',
    mix: {'zen_drone': 0.45, 'stream': 0.45},
  ),
  StudySoundPreset(
    id: 'gamma_recall',
    name: '40Hz Gamma',
    subtitle: 'Memory & cognitive recall boost',
    mix: {'binaural_gamma': 0.45, 'pink_noise': 0.30},
  ),
  StudySoundPreset(
    id: 'alpha_calm',
    name: 'Alpha Calm',
    subtitle: '10Hz alpha waves + breeze',
    mix: {'binaural_alpha': 0.40, 'wind': 0.38, 'ambient_pad': 0.25},
  ),
  StudySoundPreset(
    id: 'silent',
    name: 'Silent',
    subtitle: 'Pure quiet focus',
    mix: {},
  ),
];
