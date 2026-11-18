import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:synapse/core/tts/domain/tts_voice.dart';

/// How this PC calls patients aloud (kept on the PC: the speaker, its volume and the voice belong
/// to the waiting room it stands in, not to the clinic).
class TtsSettings extends Equatable {
  const TtsSettings({
    this.enabled = true,
    this.speed = defaultSpeed,
    this.volume = 1,
    this.repeat = defaultRepeat,
    this.chime = true,
    this.english = false,
    this.arabicVoice = TtsVoices.defaultArabic,
    this.englishVoice = TtsVoices.defaultEnglish,
    this.egyptianJeem = false,
    this.arabicTemplate = '',
    this.englishTemplate = '',
    this.autoDownloadOff = false,
  });

  factory TtsSettings.fromJson(String? json) {
    if (json == null || json.isEmpty) {
      return const TtsSettings();
    }
    try {
      final Object? m = jsonDecode(json);
      if (m is! Map) {
        return const TtsSettings();
      }
      double num0(Object? v, double d, double lo, double hi) =>
          v is num && v >= lo && v <= hi ? v.toDouble() : d;
      return TtsSettings(
        enabled: m['enabled'] is bool ? m['enabled'] as bool : true,
        speed: num0(m['speed'], defaultSpeed, minSpeed, maxSpeed),
        volume: num0(m['volume'], 1, 0.1, 1),
        repeat: m['repeat'] is int && (m['repeat'] as int) >= 1 && (m['repeat'] as int) <= maxRepeat
            ? m['repeat'] as int
            : defaultRepeat,
        chime: m['chime'] is bool ? m['chime'] as bool : true,
        english: m['english'] is bool && m['english'] as bool,
        arabicVoice: _strong(m['ar_voice'], TtsVoices.defaultArabic),
        englishVoice: _strong(m['en_voice'], TtsVoices.defaultEnglish),
        egyptianJeem: m['egyptian_jeem'] is bool && m['egyptian_jeem'] as bool,
        arabicTemplate: m['ar_template'] is String ? (m['ar_template'] as String).trim() : '',
        englishTemplate: m['en_template'] is String ? (m['en_template'] as String).trim() : '',
        autoDownloadOff: m['auto_download_off'] is bool && m['auto_download_off'] as bool,
      );
    } on FormatException {
      return const TtsSettings();
    }
  }

  /// The clearer Supertonic voices only (docs/tts-research.md §10–14): an older saved voice moves
  /// to the default (female).
  static String _strong(Object? id, String fallback) {
    final TtsVoice? v = TtsVoices.byId(id);
    return v != null && v.kind == VoiceKind.supertonic ? v.id : fallback;
  }

  /// A little slower than normal speech: clearer over waiting-room noise.
  static const double defaultSpeed = 0.9;
  static const double minSpeed = 0.6;
  static const double maxSpeed = 1.3;
  static const int defaultRepeat = 2;
  static const int maxRepeat = 4;

  /// Off: calls show on screen with no sound.
  final bool enabled;

  /// 1 is the voice's own pace; lower is slower.
  final double speed;

  /// 0.1 to 1, on top of the PC's own volume.
  final double volume;

  /// How many times each call is said.
  final int repeat;

  /// A "ding-dong" before the words, so people look up.
  final bool chime;

  /// Also say the call in English after the Arabic.
  final bool english;
  final String arabicVoice;
  final String englishVoice;

  /// Egyptian "g" for ج (جمال → Gamal) with the Piper voices, which read the app's phonemes
  /// (Supertonic reads text and says ج its own way). Off by default: the Piper Arabic voices
  /// blur it.
  final bool egyptianJeem;

  /// Staff's own sentence; empty uses the app's.
  final String arabicTemplate;
  final String englishTemplate;

  /// The owner cancelled the automatic voice download on this PC: it is not started again (the
  /// download button in the calling settings still works).
  final bool autoDownloadOff;

  String toJson() => jsonEncode(<String, Object?>{
    'enabled': enabled,
    'speed': speed,
    'volume': volume,
    'repeat': repeat,
    'chime': chime,
    'english': english,
    'ar_voice': arabicVoice,
    'en_voice': englishVoice,
    'egyptian_jeem': egyptianJeem,
    'ar_template': arabicTemplate,
    'en_template': englishTemplate,
    'auto_download_off': autoDownloadOff,
  });

  TtsSettings copyWith({
    bool? enabled,
    double? speed,
    double? volume,
    int? repeat,
    bool? chime,
    bool? english,
    String? arabicVoice,
    String? englishVoice,
    bool? egyptianJeem,
    String? arabicTemplate,
    String? englishTemplate,
    bool? autoDownloadOff,
  }) => TtsSettings(
    enabled: enabled ?? this.enabled,
    speed: speed ?? this.speed,
    volume: volume ?? this.volume,
    repeat: repeat ?? this.repeat,
    chime: chime ?? this.chime,
    english: english ?? this.english,
    arabicVoice: arabicVoice ?? this.arabicVoice,
    englishVoice: englishVoice ?? this.englishVoice,
    egyptianJeem: egyptianJeem ?? this.egyptianJeem,
    arabicTemplate: arabicTemplate ?? this.arabicTemplate,
    englishTemplate: englishTemplate ?? this.englishTemplate,
    autoDownloadOff: autoDownloadOff ?? this.autoDownloadOff,
  );

  @override
  List<Object?> get props => <Object?>[
    enabled,
    speed,
    volume,
    repeat,
    chime,
    english,
    arabicVoice,
    englishVoice,
    egyptianJeem,
    arabicTemplate,
    englishTemplate,
    autoDownloadOff,
  ];
}
