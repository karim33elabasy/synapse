// Generates the announcer's sample WAVs with the app's own speech pipeline and engine (names
// dictionary, libtashkeel, Arabic/English phonemizer, Piper voices through sherpa-onnx).
//
//   dart run tool/tts_samples.dart --models <dir> --out docs/tts-samples [--ar <voice id>] \
//       [--en <voice id>] [--ort <libonnxruntime.so>] [--speed 0.9] [--only-text] \
//       [--sentences <file, one per line>] [--plain] [--previous] [--standard-numbers]
//
// <dir> holds the unpacked sherpa-onnx archives (see docs/tts-setup.md); voice ids are those of
// TtsVoices (default: the app's default pair); libtashkeel comes from assets/tts. --plain turns
// the clarity chain off, --previous uses the wording before Nov 2026 and --standard-numbers the
// MSA numbers (for before/after checks). Prints one line per sample: text, spoken
// (diacritized) text and phonemes.
import 'dart:convert';
import 'dart:io';

import 'package:synapse/core/tts/data/engine/sherpa_tts_engine.dart';
import 'package:synapse/core/tts/domain/rules/announcement_text.dart';
import 'package:synapse/core/tts/domain/rules/arabic_g2p.dart';
import 'package:synapse/core/tts/domain/rules/audio_mix.dart';
import 'package:synapse/core/tts/domain/rules/english_g2p.dart';
import 'package:synapse/core/tts/domain/rules/names_dictionary.dart';
import 'package:synapse/core/tts/domain/rules/speech_pipeline.dart';
import 'package:synapse/core/tts/domain/tts_engine.dart';
import 'package:synapse/core/tts/domain/tts_voice.dart';

class _EngineDiacritizer implements Diacritizer {
  _EngineDiacritizer(this.engine);
  final TtsEngine engine;
  @override
  Future<String> diacritize(String text) => engine.diacritize(text);
}

String? _arg(List<String> a, String name) {
  final int i = a.indexOf(name);
  return i >= 0 && i + 1 < a.length ? a[i + 1] : null;
}

/// The files of voice [id] inside the unpacked archives under [models].
VoiceFiles _voice(String models, String id) {
  final TtsVoice v = TtsVoices.byId(id) ?? (throw ArgumentError('unknown voice $id'));
  return VoiceFiles(
    files: <String, String>{
      for (final MapEntry<String, String> e in v.pack.files.entries) e.key: '$models/${e.value}',
    },
    kind: v.kind,
    speaker: v.speaker,
    tuning: v.tuning,
  );
}

Future<void> main(List<String> args) async {
  final String models = _arg(args, '--models') ?? 'models';
  final String out = _arg(args, '--out') ?? 'docs/tts-samples';
  final String ar = _arg(args, '--ar') ?? TtsVoices.defaultArabic;
  final String en = _arg(args, '--en') ?? TtsVoices.defaultEnglish;
  final bool plain = args.contains('--plain');
  final double speed = double.parse(_arg(args, '--speed') ?? '0.9');
  final bool onlyText = args.contains('--only-text');
  final bool egyptianJeem = args.contains('--egyptian-jeem');
  final String? sentencesFile = _arg(args, '--sentences');

  final SherpaTtsEngine engine = SherpaTtsEngine(ortLibrary: _arg(args, '--ort'));
  await engine.load(
    EngineFiles(
      arabic: onlyText ? null : _voice(models, ar),
      english: onlyText ? null : _voice(models, en),
      tashkeelModel: File('assets/tts/libtashkeel.onnx').readAsBytesSync(),
      tashkeelMaps: File('assets/tts/libtashkeel.maps.json').readAsStringSync(),
    ),
  );
  final SpeechPipeline pipeline = SpeechPipeline(
    dictionary: NamesDictionary(
      base: NamesDictionary.parseAsset(File('assets/tts/egyptian_names.json').readAsStringSync()),
    ),
    diacritizer: _EngineDiacritizer(engine),
    english: EnglishG2p(
      EnglishG2p.parseLexicon(
        utf8.decode(gzip.decode(File('assets/tts/cmudict.txt.gzbin').readAsBytesSync())),
      ),
    ),
    arabic: ArabicG2p(egyptianJeem: egyptianJeem),
    egyptianNumbers: !args.contains('--standard-numbers'),
  );
  final List<(String, String)> samples = sentencesFile != null
      ? <(String, String)>[
          for (final (int, String) e in File(
            sentencesFile,
          ).readAsLinesSync().where((String l) => l.trim().isNotEmpty).indexed)
            ('line_${(e.$1 + 1).toString().padLeft(2, '0')}', e.$2),
        ]
      : args.contains('--previous')
      ? AnnouncementSamples.withTemplates(
          arabic: AnnouncementText.previousArabic,
          english: AnnouncementText.previousEnglish,
        )
      : AnnouncementSamples.all;
  Directory(out).createSync(recursive: true);
  final List<Map<String, Object?>> report = <Map<String, Object?>>[];
  for (final (String id, String text) in samples) {
    final List<SpeechPhrase> phrases = await pipeline.plan(text);
    final Map<String, Object?> row = <String, Object?>{
      'id': id,
      'text': text,
      'spoken': phrases.map((SpeechPhrase p) => p.spoken).join(' | '),
      'pauses': phrases.map((SpeechPhrase p) => p.pause.name).join(' | '),
      'phonemes': phrases.map((SpeechPhrase p) => '${p.lang.value}:${p.phonemes}').join(' | '),
    };
    if (!onlyText) {
      final Stopwatch sw = Stopwatch()..start();
      final List<Pcm> pcm = <Pcm>[
        for (final SpeechPhrase p in phrases)
          await engine.synthesize(p.lang, phonemes: p.phonemes, text: p.spoken, speed: speed),
      ];
      final Pcm all = AudioMix.announcement(
        phrases: pcm,
        pauses: <Duration>[for (final SpeechPhrase p in phrases) p.pause.duration],
        chime: true,
        clear: !plain,
      );
      row['synth_ms'] = sw.elapsedMilliseconds;
      row['seconds'] = (all.duration.inMilliseconds / 1000).toStringAsFixed(1);
      File('$out/$id.wav').writeAsBytesSync(AudioMix.wav(all));
    }
    report.add(row);
    stdout.writeln(jsonEncode(row));
  }
  File('$out/samples.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
  await engine.dispose();
  exit(0);
}
