import 'package:equatable/equatable.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';

/// A downloadable Piper voice: the sherpa-onnx release archive, checked by SHA-256, from which
/// only the model and its token list are kept.
class TtsVoice extends Equatable {
  const TtsVoice({
    required this.id,
    required this.lang,
    required this.name,
    required this.archive,
    required this.archiveBytes,
    required this.sha256,
    required this.modelPath,
    required this.tokensPath,
    required this.modelBytes,
    this.speaker = 'female',
  });

  final String id;
  final TtsLang lang;

  /// Shown in the voice picker (the voice's own name, not translated).
  final String name;

  /// File name in the sherpa-onnx "tts-models" release.
  final String archive;
  final int archiveBytes;
  final String sha256;

  /// Paths inside the archive.
  final String modelPath;
  final String tokensPath;

  /// Size on disk once installed.
  final int modelBytes;
  final String speaker;

  static const String releaseBase =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models';

  Uri get url => Uri.parse('$releaseBase/$archive');

  /// Folder of this voice under the models folder.
  String get folder => id;

  @override
  List<Object?> get props => <Object?>[id];
}

/// The voices the app knows. Sizes and checksums are the published sherpa-onnx archives
/// (docs/tts-research.md explains the choice).
abstract class TtsVoices {
  static const String defaultArabic = 'ar-miro-v2';
  static const String defaultEnglish = 'en-lessac';

  static const List<TtsVoice> all = <TtsVoice>[
    TtsVoice(
      id: 'ar-miro-v2',
      lang: TtsLang.ar,
      name: 'Miro V2 (high, int8)',
      speaker: 'male',
      archive: 'vits-piper-ar_JO-SA_miro_V2-high-int8.tar.bz2',
      archiveBytes: 21875982,
      sha256: '20f4db99d450986716ea9149a4df068158f69c91bde3859ab28d537ddfc57ce6',
      modelPath: 'vits-piper-ar_JO-SA_miro_V2-high-int8/ar_JO-SA_miro_V2-high.onnx',
      tokensPath: 'vits-piper-ar_JO-SA_miro_V2-high-int8/tokens.txt',
      modelBytes: 18566247,
    ),
    TtsVoice(
      id: 'ar-kareem',
      lang: TtsLang.ar,
      name: 'Kareem (low)',
      speaker: 'male',
      archive: 'vits-piper-ar_JO-kareem-low.tar.bz2',
      archiveBytes: 67117397,
      sha256: '23f17a9ca4ee1f2fb73afe99f4ed90a1dd561e13b635aec9c94031ce20b09fc4',
      modelPath: 'vits-piper-ar_JO-kareem-low/ar_JO-kareem-low.onnx',
      tokensPath: 'vits-piper-ar_JO-kareem-low/tokens.txt',
      modelBytes: 63149190,
    ),
    TtsVoice(
      id: 'ar-dii',
      lang: TtsLang.ar,
      name: 'Dii (high, int8)',
      speaker: 'male',
      archive: 'vits-piper-ar_JO-SA_dii-high-int8.tar.bz2',
      archiveBytes: 21998588,
      sha256: '02f6f990b31323b7f36c8c68c3a5dc7f7c9f3db555c632310693cf7d82b9540e',
      modelPath: 'vits-piper-ar_JO-SA_dii-high-int8/ar_JO-SA_dii-high.onnx',
      tokensPath: 'vits-piper-ar_JO-SA_dii-high-int8/tokens.txt',
      modelBytes: 18566251,
    ),
    TtsVoice(
      id: 'en-lessac',
      lang: TtsLang.en,
      name: 'Lessac (medium, int8)',
      archive: 'vits-piper-en_US-lessac-medium-int8.tar.bz2',
      archiveBytes: 20969179,
      sha256: 'f1c6d0295cf16087b05f80fdca5b44daca5cd78e2c425d419a42ba34929805f9',
      modelPath: 'vits-piper-en_US-lessac-medium-int8/en_US-lessac-medium.onnx',
      tokensPath: 'vits-piper-en_US-lessac-medium-int8/tokens.txt',
      modelBytes: 18579713,
    ),
    TtsVoice(
      id: 'en-hfc-female',
      lang: TtsLang.en,
      name: 'HFC female (medium, int8)',
      archive: 'vits-piper-en_US-hfc_female-medium-int8.tar.bz2',
      archiveBytes: 21021379,
      sha256: '7c467d19054ddf84056a4887a8be75f5f3b2a5d426637b526953a5e488fec5ce',
      modelPath: 'vits-piper-en_US-hfc_female-medium-int8/en_US-hfc_female-medium.onnx',
      tokensPath: 'vits-piper-en_US-hfc_female-medium-int8/tokens.txt',
      modelBytes: 18579715,
    ),
  ];

  static TtsVoice? byId(Object? id) => all.where((TtsVoice v) => v.id == id).firstOrNull;

  static List<TtsVoice> forLang(TtsLang lang) => all.where((TtsVoice v) => v.lang == lang).toList();

  /// The voice an archive file name belongs to (installing from a file).
  static TtsVoice? byArchive(String fileName) =>
      all.where((TtsVoice v) => v.archive == fileName).firstOrNull;
}
