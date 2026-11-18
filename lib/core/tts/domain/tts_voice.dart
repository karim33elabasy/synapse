import 'package:equatable/equatable.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';

/// How a voice package is run: Piper VITS voices take the app's phonemes; the multilingual
/// Supertonic model reads (diacritized) text itself.
enum VoiceKind { piper, supertonic }

/// The voice's gender as the owner chooses it ("Voice: Male / Female").
enum VoiceGender {
  female('female'),
  male('male');

  const VoiceGender(this.value);
  final String value;

  static VoiceGender? of(Object? v) =>
      VoiceGender.values.where((VoiceGender g) => g.value == v).firstOrNull;
}

/// One download: a sherpa-onnx "tts-models" archive, checked by SHA-256, from which only the
/// listed files are kept. One package can hold several voices (Supertonic: ten speakers, Arabic
/// and English).
class TtsVoicePack extends Equatable {
  const TtsVoicePack({
    required this.id,
    required this.kind,
    required this.archive,
    required this.archiveBytes,
    required this.sha256,
    required this.files,
    required this.installedBytes,
    required this.licence,
    required this.commercialUse,
  });

  final String id;
  final VoiceKind kind;

  /// File name in the sherpa-onnx "tts-models" release.
  final String archive;
  final int archiveBytes;
  final String sha256;

  /// Local file name → path inside the archive. Piper: `model.onnx`, `tokens.txt`; Supertonic:
  /// the four models, `tts.json`, `unicode_indexer.bin`, `voice.bin`.
  final Map<String, String> files;

  /// Size on disk once installed.
  final int installedBytes;

  /// The model's licence, as published with it (docs/tts-research.md §10).
  final String licence;

  /// False when the licence (of the model or its training data) does not allow use in a
  /// commercial product: such a voice is never the default and the picker says so.
  final bool commercialUse;

  static const String releaseBase =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models';

  Uri get url => Uri.parse('$releaseBase/$archive');

  /// Folder of this package under the models folder.
  String get folder => id;

  @override
  List<Object?> get props => <Object?>[id];
}

/// Per-voice synthesis settings (sherpa-onnx's VITS noise and length scales, Supertonic's
/// denoising steps), tuned by ear and with the Whisper loop (docs/tts-research.md §11).
class VoiceTuning extends Equatable {
  const VoiceTuning({
    this.noiseScale = 0.667,
    this.noiseScaleW = 0.8,
    this.lengthScale = 1,
    this.steps = 5,
    this.speed = 1,
  });

  /// VITS: variation of the voice (lower is steadier and flatter).
  final double noiseScale;

  /// VITS: variation of the timing.
  final double noiseScaleW;

  /// VITS: slower above 1.
  final double lengthScale;

  /// Supertonic: flow-matching steps (more is cleaner and slower).
  final int steps;

  /// Multiplies the PC's speed setting (voices speak at different natural rates).
  final double speed;

  @override
  List<Object?> get props => <Object?>[noiseScale, noiseScaleW, lengthScale, steps, speed];
}

/// A voice the owner can pick: a speaker of a package, for one language.
class TtsVoice extends Equatable {
  const TtsVoice({
    required this.id,
    required this.lang,
    required this.name,
    required this.gender,
    required this.pack,
    this.speaker = 0,
    this.tuning = const VoiceTuning(),
  });

  final String id;
  final TtsLang lang;

  /// Shown in the voice picker (the voice's own name, not translated).
  final String name;
  final VoiceGender gender;
  final TtsVoicePack pack;

  /// Speaker id inside the package (Supertonic: 0–4 female, 5–9 male).
  final int speaker;
  final VoiceTuning tuning;

  VoiceKind get kind => pack.kind;
  int get archiveBytes => pack.archiveBytes;
  bool get commercialUse => pack.commercialUse;

  @override
  List<Object?> get props => <Object?>[id];
}

/// The packages and voices the app knows. Sizes and checksums are the published sherpa-onnx
/// archives (docs/tts-research.md explains the choice and the licences).
abstract class TtsVoicePacks {
  /// Supertonic 3 (int8): one model, 31 languages, 5 female and 5 male speakers. Model weights
  /// BigScience OpenRAIL-M (commercial use allowed with its use restrictions), code MIT.
  static const TtsVoicePack supertonic = TtsVoicePack(
    id: 'supertonic-3',
    kind: VoiceKind.supertonic,
    archive: 'sherpa-onnx-supertonic-3-tts-int8-2026-05-11.tar.bz2',
    archiveBytes: 128774318,
    sha256: '82fa96f91c4ef8abaae3a14a3f4153facf88bed821d1f7331cec2700f432c427',
    files: <String, String>{
      'duration_predictor.onnx':
          'sherpa-onnx-supertonic-3-tts-int8-2026-05-11/duration_predictor.int8.onnx',
      'text_encoder.onnx': 'sherpa-onnx-supertonic-3-tts-int8-2026-05-11/text_encoder.int8.onnx',
      'vector_estimator.onnx':
          'sherpa-onnx-supertonic-3-tts-int8-2026-05-11/vector_estimator.int8.onnx',
      'vocoder.onnx': 'sherpa-onnx-supertonic-3-tts-int8-2026-05-11/vocoder.int8.onnx',
      'tts.json': 'sherpa-onnx-supertonic-3-tts-int8-2026-05-11/tts.json',
      'unicode_indexer.bin': 'sherpa-onnx-supertonic-3-tts-int8-2026-05-11/unicode_indexer.bin',
      'voice.bin': 'sherpa-onnx-supertonic-3-tts-int8-2026-05-11/voice.bin',
    },
    installedBytes: 145295768,
    licence: 'OpenRAIL-M (model), MIT (code)',
    commercialUse: true,
  );

  static const TtsVoicePack kareemMedium = TtsVoicePack(
    id: 'ar-kareem-medium',
    kind: VoiceKind.piper,
    archive: 'vits-piper-ar_JO-kareem-medium-int8.tar.bz2',
    archiveBytes: 20968771,
    sha256: '215910431bbe8236b77242b19d869a4eda6073e9cd424bec45b6d4a59a790d82',
    files: <String, String>{
      'model.onnx': 'vits-piper-ar_JO-kareem-medium-int8/ar_JO-kareem-medium.onnx',
      'tokens.txt': 'vits-piper-ar_JO-kareem-medium-int8/tokens.txt',
    },
    installedBytes: 18580000,
    licence:
        'Piper voice; training data licence not stated, fine-tuned from Lessac (research only)',
    commercialUse: false,
  );

  static const TtsVoicePack miro = TtsVoicePack(
    id: 'ar-miro-v2',
    kind: VoiceKind.piper,
    archive: 'vits-piper-ar_JO-SA_miro_V2-high-int8.tar.bz2',
    archiveBytes: 21875982,
    sha256: '20f4db99d450986716ea9149a4df068158f69c91bde3859ab28d537ddfc57ce6',
    files: <String, String>{
      'model.onnx': 'vits-piper-ar_JO-SA_miro_V2-high-int8/ar_JO-SA_miro_V2-high.onnx',
      'tokens.txt': 'vits-piper-ar_JO-SA_miro_V2-high-int8/tokens.txt',
    },
    installedBytes: 18580000,
    licence: 'CC BY-NC-SA 4.0 (non-commercial)',
    commercialUse: false,
  );

  static const TtsVoicePack kareemLow = TtsVoicePack(
    id: 'ar-kareem',
    kind: VoiceKind.piper,
    archive: 'vits-piper-ar_JO-kareem-low.tar.bz2',
    archiveBytes: 67117397,
    sha256: '23f17a9ca4ee1f2fb73afe99f4ed90a1dd561e13b635aec9c94031ce20b09fc4',
    files: <String, String>{
      'model.onnx': 'vits-piper-ar_JO-kareem-low/ar_JO-kareem-low.onnx',
      'tokens.txt': 'vits-piper-ar_JO-kareem-low/tokens.txt',
    },
    installedBytes: 63149190,
    licence:
        'Piper voice; training data licence not stated, fine-tuned from Lessac (research only)',
    commercialUse: false,
  );

  static const TtsVoicePack dii = TtsVoicePack(
    id: 'ar-dii',
    kind: VoiceKind.piper,
    archive: 'vits-piper-ar_JO-SA_dii-high-int8.tar.bz2',
    archiveBytes: 21998588,
    sha256: '02f6f990b31323b7f36c8c68c3a5dc7f7c9f3db555c632310693cf7d82b9540e',
    files: <String, String>{
      'model.onnx': 'vits-piper-ar_JO-SA_dii-high-int8/ar_JO-SA_dii-high.onnx',
      'tokens.txt': 'vits-piper-ar_JO-SA_dii-high-int8/tokens.txt',
    },
    installedBytes: 18580000,
    licence: 'CC BY-NC-SA 4.0 (non-commercial)',
    commercialUse: false,
  );

  static const TtsVoicePack lessac = TtsVoicePack(
    id: 'en-lessac',
    kind: VoiceKind.piper,
    archive: 'vits-piper-en_US-lessac-medium-int8.tar.bz2',
    archiveBytes: 20969179,
    sha256: 'f1c6d0295cf16087b05f80fdca5b44daca5cd78e2c425d419a42ba34929805f9',
    files: <String, String>{
      'model.onnx': 'vits-piper-en_US-lessac-medium-int8/en_US-lessac-medium.onnx',
      'tokens.txt': 'vits-piper-en_US-lessac-medium-int8/tokens.txt',
    },
    installedBytes: 18580000,
    licence: 'Piper voice; Lessac Blizzard 2013 data, research use only',
    commercialUse: false,
  );

  static const TtsVoicePack hfcFemale = TtsVoicePack(
    id: 'en-hfc-female',
    kind: VoiceKind.piper,
    archive: 'vits-piper-en_US-hfc_female-medium-int8.tar.bz2',
    archiveBytes: 21021379,
    sha256: '7c467d19054ddf84056a4887a8be75f5f3b2a5d426637b526953a5e488fec5ce',
    files: <String, String>{
      'model.onnx': 'vits-piper-en_US-hfc_female-medium-int8/en_US-hfc_female-medium.onnx',
      'tokens.txt': 'vits-piper-en_US-hfc_female-medium-int8/tokens.txt',
    },
    installedBytes: 18580000,
    licence: 'CC BY-NC-SA 4.0 data (non-commercial)',
    commercialUse: false,
  );

  static const List<TtsVoicePack> all = <TtsVoicePack>[
    supertonic,
    kareemMedium,
    miro,
    kareemLow,
    dii,
    lessac,
    hfcFemale,
  ];

  static TtsVoicePack? byId(Object? id) => all.where((TtsVoicePack p) => p.id == id).firstOrNull;

  /// The package an archive file name belongs to (installing from a file).
  static TtsVoicePack? byArchive(String fileName) =>
      all.where((TtsVoicePack p) => p.archive == fileName).firstOrNull;
}

abstract class TtsVoices {
  /// The default pair is matched: a female voice in both languages, from one download.
  static const String defaultArabic = 'ar-supertonic-female';
  static const String defaultEnglish = 'en-supertonic-female';

  static const VoiceGender defaultGender = VoiceGender.female;

  static const List<TtsVoice> all = <TtsVoice>[
    TtsVoice(
      id: 'ar-supertonic-female',
      lang: TtsLang.ar,
      name: 'Supertonic · female',
      gender: VoiceGender.female,
      pack: TtsVoicePacks.supertonic,
      speaker: _femaleSpeaker,
      tuning: _supertonicTuning,
    ),
    TtsVoice(
      id: 'ar-supertonic-male',
      lang: TtsLang.ar,
      name: 'Supertonic · male',
      gender: VoiceGender.male,
      pack: TtsVoicePacks.supertonic,
      speaker: _maleSpeaker,
      tuning: _supertonicTuning,
    ),
    TtsVoice(
      id: 'ar-kareem-medium',
      lang: TtsLang.ar,
      name: 'Kareem (medium, int8)',
      gender: VoiceGender.male,
      pack: TtsVoicePacks.kareemMedium,
    ),
    TtsVoice(
      id: 'ar-miro-v2',
      lang: TtsLang.ar,
      name: 'Miro V2 (high, int8)',
      gender: VoiceGender.male,
      pack: TtsVoicePacks.miro,
    ),
    TtsVoice(
      id: 'ar-kareem',
      lang: TtsLang.ar,
      name: 'Kareem (low)',
      gender: VoiceGender.male,
      pack: TtsVoicePacks.kareemLow,
    ),
    TtsVoice(
      id: 'ar-dii',
      lang: TtsLang.ar,
      name: 'Dii (high, int8)',
      gender: VoiceGender.female,
      pack: TtsVoicePacks.dii,
    ),
    TtsVoice(
      id: 'en-supertonic-female',
      lang: TtsLang.en,
      name: 'Supertonic · female',
      gender: VoiceGender.female,
      pack: TtsVoicePacks.supertonic,
      speaker: _femaleSpeaker,
      tuning: _supertonicTuning,
    ),
    TtsVoice(
      id: 'en-supertonic-male',
      lang: TtsLang.en,
      name: 'Supertonic · male',
      gender: VoiceGender.male,
      pack: TtsVoicePacks.supertonic,
      speaker: _maleSpeaker,
      tuning: _supertonicTuning,
    ),
    TtsVoice(
      id: 'en-lessac',
      lang: TtsLang.en,
      name: 'Lessac (medium, int8)',
      gender: VoiceGender.female,
      pack: TtsVoicePacks.lessac,
    ),
    TtsVoice(
      id: 'en-hfc-female',
      lang: TtsLang.en,
      name: 'HFC female (medium, int8)',
      gender: VoiceGender.female,
      pack: TtsVoicePacks.hfcFemale,
    ),
  ];

  // Supertonic F1 and M5: the clearest female and male speakers in the Whisper checks, Arabic and
  // English (docs/tts-research.md §10).
  static const int _femaleSpeaker = 0;
  static const int _maleSpeaker = 9;
  static const VoiceTuning _supertonicTuning = VoiceTuning();

  static TtsVoice? byId(Object? id) => all.where((TtsVoice v) => v.id == id).firstOrNull;

  static List<TtsVoice> forLang(TtsLang lang) => all.where((TtsVoice v) => v.lang == lang).toList();

  /// The recommended voice of [lang] for [gender]: the best one whose licence allows a
  /// commercial product (the first in the list).
  static TtsVoice recommended(TtsLang lang, VoiceGender gender) =>
      all.firstWhere((TtsVoice v) => v.lang == lang && v.gender == gender && v.commercialUse);

  /// The packages still to download for the voices [ids], each once (ids of installed voices in
  /// [installed]).
  static List<TtsVoicePack> missingPacks(Iterable<String> ids, Set<String> installed) {
    final Map<String, TtsVoicePack> out = <String, TtsVoicePack>{};
    for (final String id in ids) {
      final TtsVoice? v = byId(id);
      if (v != null && !installed.contains(v.id)) {
        out[v.pack.id] = v.pack;
      }
    }
    return out.values.toList();
  }

  /// The gender of the chosen pair, or null when the two voices differ.
  static VoiceGender? pairGender(String arabic, String english) {
    final VoiceGender? a = byId(arabic)?.gender;
    return a != null && a == byId(english)?.gender ? a : null;
  }
}
