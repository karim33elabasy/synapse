import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpException, SocketException, gzip;
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/tts/data/announcer.dart';
import 'package:synapse/core/tts/data/model_store.dart';
import 'package:synapse/core/tts/data/tts_local_datasource.dart';
import 'package:synapse/core/tts/domain/rules/announcement_text.dart';
import 'package:synapse/core/tts/domain/rules/arabic_g2p.dart';
import 'package:synapse/core/tts/domain/rules/audio_mix.dart';
import 'package:synapse/core/tts/domain/rules/english_g2p.dart';
import 'package:synapse/core/tts/domain/rules/names_dictionary.dart';
import 'package:synapse/core/tts/domain/rules/speech_pipeline.dart';
import 'package:synapse/core/tts/domain/tts_engine.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';
import 'package:synapse/core/tts/domain/tts_repo.dart';
import 'package:synapse/core/tts/domain/tts_settings.dart';
import 'package:synapse/core/tts/domain/tts_status.dart';
import 'package:synapse/core/tts/domain/tts_voice.dart';
import 'package:synapse/core/utils/app_logger.dart';

/// Translation keys of the announcer's failures.
abstract class TtsErrorKeys {
  static const String noVoice = 'tts.errors.no_voice';
  static const String download = 'tts.errors.download';
  static const String checksum = 'tts.errors.checksum';
  static const String unknownFile = 'tts.errors.unknown_file';
  static const String load = 'tts.errors.load';
  static const String speak = 'tts.errors.speak';
  static const String unsupported = 'tts.errors.unsupported';
}

/// Shipped files the announcer reads (assets/tts).
abstract class TtsAssets {
  static const String names = 'assets/tts/egyptian_names.json';
  // Not ".gz": Android's build drops assets ending in .gz from the app (gzip content all the same).
  static const String lexicon = 'assets/tts/cmudict.txt.gzbin';
  static const String tashkeel = 'assets/tts/libtashkeel.onnx';
  static const String tashkeelMaps = 'assets/tts/libtashkeel.maps.json';
}

/// Automatic tashkeel through the engine. It never stops a call: when it fails or takes too long
/// the text is read as written (names come fully marked from the names dictionary anyway).
class _EngineDiacritizer implements Diacritizer {
  const _EngineDiacritizer(this.engine);
  final TtsEngine engine;

  static const Duration _limit = Duration(seconds: 8);

  @override
  Future<String> diacritize(String text) async {
    try {
      return await engine.diacritize(text).timeout(_limit);
    } on Object catch (e) {
      AppLogger.warn('tts: tashkeel skipped (${e.runtimeType}: $e)');
      return text;
    }
  }
}

class TtsRepoImpl with RepoExecutor implements TtsRepo {
  TtsRepoImpl({
    required this.local,
    required this.store,
    required this.engine,
    required this.announcer,
    required this.loadString,
    required this.loadBytes,
  }) {
    _speakingSub = announcer.speaking.listen((bool s) => _emit(_status.copyWith(speaking: s)));
  }

  final TtsLocalDatasource local;
  final ModelStore store;
  final TtsEngine engine;
  final Announcer announcer;

  /// Reads a shipped text / binary asset (rootBundle in the app).
  final Future<String> Function(String path) loadString;
  final Future<Uint8List> Function(String path) loadBytes;

  TtsStatus _status = const TtsStatus();
  final StreamController<TtsStatus> _statusCtl = StreamController<TtsStatus>.broadcast();
  StreamSubscription<bool>? _speakingSub;
  Future<void>? _starting;
  bool _hasTashkeel = false;
  bool _cancel = false;

  /// Tries of one voice package before giving up (with waits of 3–15 s: about 10 minutes).
  static const int _maxDownloadAttempts = 45;

  // Built once from the assets; the dictionary again after a correction.
  String? _namesJson;
  EnglishG2p? _english;
  NamesDictionary? _dictionary;
  StreamSubscription<Map<String, String>>? _wordsSub;

  void _emit(TtsStatus s) {
    _status = s;
    if (!_statusCtl.isClosed) {
      _statusCtl.add(s);
    }
  }

  @override
  Stream<TtsStatus> watchStatus() async* {
    yield _status;
    yield* _statusCtl.stream;
  }

  @override
  Stream<Either<Failure, TtsSettings>> watchSettings() => executeStream(local.watchSettings);

  @override
  Future<Either<Failure, void>> saveSettings({required TtsSettings settings}) async {
    final TtsSettings before = await local.readSettings();
    final Either<Failure, void> r = await execute(() => local.saveSettings(settings));
    if (r.isRight() &&
        (before.arabicVoice != settings.arabicVoice ||
            before.englishVoice != settings.englishVoice)) {
      unawaited(start());
    }
    return r;
  }

  /// Ids of the voices whose package is on this PC.
  Future<Set<String>> _installed() async {
    final Set<String> packs = <String>{
      for (final TtsVoicePack p in TtsVoicePacks.all)
        if (await store.isInstalled(p)) p.id,
    };
    return <String>{
      for (final TtsVoice v in TtsVoices.all)
        if (packs.contains(v.pack.id)) v.id,
    };
  }

  /// The chosen voice of [lang] when installed, else any installed voice of that language.
  Future<VoiceFiles?> _voiceFiles(TtsLang lang, String chosen, Set<String> installed) async {
    final TtsVoice? pick = installed.contains(chosen)
        ? TtsVoices.byId(chosen)
        : TtsVoices.forLang(lang).where((TtsVoice v) => installed.contains(v.id)).firstOrNull;
    return pick == null ? null : store.filesOf(pick);
  }

  @override
  Future<Either<Failure, void>> start() async {
    if (!engine.isSupported) {
      _emit(const TtsStatus(phase: TtsPhase.unsupported));
      return const Right<Failure, void>(null);
    }
    // One load at a time; a second call waits for the first and loads again.
    final Future<void>? running = _starting;
    if (running != null) {
      await running;
    }
    final Completer<void> done = Completer<void>();
    _starting = done.future;
    try {
      final TtsSettings s = await local.readSettings();
      final Set<String> installed = await _installed();
      final VoiceFiles? ar = await _voiceFiles(TtsLang.ar, s.arabicVoice, installed);
      final VoiceFiles? en = await _voiceFiles(TtsLang.en, s.englishVoice, installed);
      _emit(_status.copyWith(phase: TtsPhase.loading, installed: installed, clearMessage: true));
      final Stopwatch loadTime = Stopwatch()..start();
      AppLogger.warn('tts: loading voices (ar: ${ar != null}, en: ${en != null})');
      await engine.load(
        EngineFiles(
          arabic: ar,
          english: en,
          tashkeelModel: await loadBytes(TtsAssets.tashkeel),
          tashkeelMaps: await loadString(TtsAssets.tashkeelMaps),
        ),
      );
      _hasTashkeel = true;
      AppLogger.warn('tts: voices loaded in ${loadTime.elapsedMilliseconds} ms');
      _emit(
        _status.copyWith(
          phase: ar == null ? TtsPhase.missing : TtsPhase.ready,
          installed: installed,
        ),
      );
      return const Right<Failure, void>(null);
    } on Object catch (e, trace) {
      AppLogger.error('tts: voices could not be loaded (${e.runtimeType}: $e)', e, trace);
      _emit(_status.copyWith(phase: TtsPhase.failed, messageKey: TtsErrorKeys.load));
      return Left<Failure, void>(TtsFailure(TtsErrorKeys.load, detail: e.runtimeType.toString()));
    } finally {
      done.complete();
      if (identical(_starting, done.future)) {
        _starting = null;
      }
    }
  }

  @override
  Future<Either<Failure, void>> downloadVoices() async {
    if (!engine.isSupported) {
      return const Left<Failure, void>(TtsFailure(TtsErrorKeys.unsupported));
    }
    final TtsSettings s = await local.readSettings();
    // The packages of the chosen voices, once each (Supertonic serves both languages).
    final Set<String> installed = await _installed();
    final List<TtsVoicePack> missing = TtsVoices.missingPacks(<String>[
      s.arabicVoice,
      s.englishVoice,
    ], installed);
    final int total = missing.fold<int>(0, (int a, TtsVoicePack v) => a + v.archiveBytes);
    int done = 0;
    _cancel = false;
    try {
      for (final TtsVoicePack v in missing) {
        _emit(
          _status.copyWith(
            phase: TtsPhase.downloading,
            progress: total == 0 ? 0 : done / total,
            clearMessage: true,
          ),
        );
        // A dropped connection (Wi-Fi lost, the app sent to the background) is retried: the
        // download continues from the bytes it already has, so nothing is downloaded twice.
        for (int attempt = 1; ; attempt++) {
          try {
            await store.download(
              v,
              cancelled: () => _cancel,
              onInstalling: () {
                AppLogger.warn('tts: ${v.id} downloaded, checking and unpacking');
                _emit(_status.copyWith(phase: TtsPhase.installing, clearMessage: true));
              },
              onProgress: (double p) => _emit(
                _status.copyWith(
                  phase: TtsPhase.downloading,
                  progress: total == 0 ? 0 : (done + p * v.archiveBytes) / total,
                ),
              ),
            );
            break;
          } on Object catch (e) {
            final bool net = e is SocketException || e is HttpException || e is TimeoutException;
            if (!net || _cancel || attempt >= _maxDownloadAttempts) {
              rethrow;
            }
            final Duration wait = Duration(seconds: (attempt * 3).clamp(3, 15));
            AppLogger.warn(
              'tts: ${v.id} download stopped ($e), continuing in ${wait.inSeconds} s '
              '(${await store.partialBytes(v) ~/ 1048576} MB kept)',
            );
            await Future<void>.delayed(wait);
            if (_cancel) {
              throw const VoiceDownloadCancelled();
            }
          }
        }
        done += v.archiveBytes;
      }
    } on VoiceDownloadCancelled {
      // Cancelled: not started again automatically on this PC.
      await local.saveSettings(s.copyWith(autoDownloadOff: true));
      _emit(_status.copyWith(phase: TtsPhase.missing, progress: 0, clearMessage: true));
      return start();
    } on VoiceChecksumException {
      _emit(_status.copyWith(phase: TtsPhase.failed, messageKey: TtsErrorKeys.checksum));
      return const Left<Failure, void>(TtsFailure(TtsErrorKeys.checksum));
    } on Object catch (e) {
      final bool net = e is SocketException || e is HttpException || e is TimeoutException;
      _emit(
        _status.copyWith(
          phase: TtsPhase.failed,
          messageKey: net ? TtsErrorKeys.download : TtsErrorKeys.load,
        ),
      );
      return Left<Failure, void>(
        TtsFailure(
          net ? TtsErrorKeys.download : TtsErrorKeys.load,
          detail: e.runtimeType.toString(),
        ),
      );
    }
    return start();
  }

  @override
  Future<Either<Failure, void>> cancelDownload() async {
    _cancel = true;
    return const Right<Failure, void>(null);
  }

  @override
  Future<Either<Failure, void>> autoDownload() async {
    if (!engine.isSupported || _status.isBusy) {
      return const Right<Failure, void>(null);
    }
    final TtsSettings s = await local.readSettings();
    if (s.autoDownloadOff || !s.enabled) {
      return const Right<Failure, void>(null);
    }
    final List<TtsVoicePack> missing = TtsVoices.missingPacks(<String>[
      s.arabicVoice,
      s.englishVoice,
    ], await _installed());
    return missing.isEmpty ? const Right<Failure, void>(null) : downloadVoices();
  }

  @override
  Future<Either<Failure, void>> installFromFile({required String path}) async {
    if (!engine.isSupported) {
      return const Left<Failure, void>(TtsFailure(TtsErrorKeys.unsupported));
    }
    try {
      _emit(_status.copyWith(phase: TtsPhase.installing, clearMessage: true));
      final TtsVoicePack? v = await store.identify(path);
      if (v == null) {
        _emit(_status.copyWith(phase: TtsPhase.failed, messageKey: TtsErrorKeys.unknownFile));
        return const Left<Failure, void>(TtsFailure(TtsErrorKeys.unknownFile));
      }
      await store.installArchive(v, path);
    } on VoiceChecksumException {
      _emit(_status.copyWith(phase: TtsPhase.failed, messageKey: TtsErrorKeys.checksum));
      return const Left<Failure, void>(TtsFailure(TtsErrorKeys.checksum));
    } on Object catch (e) {
      _emit(_status.copyWith(phase: TtsPhase.failed, messageKey: TtsErrorKeys.load));
      return Left<Failure, void>(TtsFailure(TtsErrorKeys.load, detail: e.runtimeType.toString()));
    }
    return start();
  }

  /// The English dictionary. Missing or broken, English words are spelt by rule and the
  /// Arabic call is not stopped (it was, when the file did not reach the Android build).
  Future<EnglishG2p> _loadEnglish() async {
    try {
      return EnglishG2p(
        EnglishG2p.parseLexicon(utf8.decode(gzip.decode(await loadBytes(TtsAssets.lexicon)))),
      );
    } on Object catch (e) {
      AppLogger.warn('tts: English dictionary not loaded (${e.runtimeType}: $e)');
      return EnglishG2p(const <String, String>{});
    }
  }

  Future<SpeechPipeline> _pipeline(TtsSettings s) async {
    // A word another PC taught the clinic (synced) rebuilds the dictionary on the next call.
    _wordsSub ??= local
        .watchCorrections()
        .skip(1)
        .listen((_) => _dictionary = null, onError: (Object _) {});
    _namesJson ??= await loadString(TtsAssets.names);
    _dictionary ??= NamesDictionary(
      base: NamesDictionary.parseAsset(_namesJson!),
      overrides: await local.readCorrections(),
      genders: NamesDictionary.parseGenders(_namesJson!),
    );
    _english ??= await _loadEnglish();
    return SpeechPipeline(
      dictionary: _dictionary!,
      diacritizer: _hasTashkeel ? _EngineDiacritizer(engine) : const NoDiacritizer(),
      english: _english!,
      arabic: ArabicG2p(egyptianJeem: s.egyptianJeem),
    );
  }

  /// Synthesizes [phrases] with the voices that are loaded and mixes the announcement.
  Future<Uint8List?> _render(
    List<SpeechPhrase> phrases,
    TtsSettings s, {
    required bool chime,
    required int repeat,
  }) async {
    final Pcm? mixed = await AudioMix.render(
      engine,
      phrases,
      speed: s.speed,
      chime: chime,
      repeat: repeat,
    );
    if (mixed == null) {
      AppLogger.warn('tts: no phrase could be spoken (${phrases.length} phrases), chime only');
      return chime
          ? AudioMix.wav(
              AudioMix.announcement(phrases: const <Pcm>[], chime: true),
              volume: s.volume,
            )
          : null;
    }
    return AudioMix.wav(mixed, volume: s.volume);
  }

  Uint8List _chimeOnly(TtsSettings s) =>
      AudioMix.wav(AudioMix.announcement(phrases: const <Pcm>[], chime: true), volume: s.volume);

  /// Renders [phrases]; when the voice fails the chime still plays (people look at the screen)
  /// and the reason goes to the log and the voice card.
  Future<Uint8List?> _renderOrChime(
    List<SpeechPhrase> phrases,
    TtsSettings s, {
    required bool chime,
    required int repeat,
  }) async {
    final Stopwatch watch = Stopwatch()..start();
    try {
      final Uint8List? wav = await _render(phrases, s, chime: chime, repeat: repeat);
      AppLogger.warn(
        'tts: announcement ready in ${watch.elapsedMilliseconds} ms '
        '(${wav?.length ?? 0} bytes)',
      );
      return wav;
    } on Object catch (e, trace) {
      _onSpeakError(e, trace);
      return chime ? _chimeOnly(s) : null;
    }
  }

  /// A queued call failed to render or play: log the real reason and show it on the voice card,
  /// instead of going quiet after the chime.
  void _onSpeakError(Object e, StackTrace trace) {
    AppLogger.error('tts: speaking failed (${e.runtimeType}: $e)', e, trace);
    debugPrint('tts: speaking failed (${e.runtimeType}: $e)');
    _emit(_status.copyWith(messageKey: TtsErrorKeys.speak, detail: '$e'));
  }

  void _clearSpeakError() {
    if (_status.messageKey == TtsErrorKeys.speak) {
      _emit(_status.copyWith(clearMessage: true));
    }
  }

  @override
  Future<Either<Failure, void>> announceCall({required CallFacts facts}) async {
    try {
      final TtsSettings s = await local.readSettings();
      if (!s.enabled || !engine.isSupported) {
        return const Right<Failure, void>(null);
      }
      AppLogger.warn('tts: call ${facts.ticket} (voice ${_status.phase.name})');
      if (!_status.isReady) {
        // No voice yet: the chime still makes people look at the screen.
        if (s.chime) {
          unawaited(announcer.enqueue(() async => _chimeOnly(s)).catchError(_onSpeakError));
        }
        return const Left<Failure, void>(TtsFailure(TtsErrorKeys.noVoice));
      }
      final SpeechPipeline pipeline;
      try {
        pipeline = await _pipeline(s);
      } on Object catch (e, trace) {
        _onSpeakError(e, trace);
        if (s.chime) {
          unawaited(announcer.enqueue(() async => _chimeOnly(s)).catchError(_onSpeakError));
        }
        return Left<Failure, void>(
          TtsFailure(TtsErrorKeys.speak, detail: e.runtimeType.toString()),
        );
      }
      // Genders the file does not give are guessed from the first names (الأستاذة, دكتورة).
      final CallFacts f = facts.copyWith(
        gender: facts.gender == SpokenGender.unknown ? _dictionary!.genderOf(facts.name) : null,
        doctorGender: facts.doctorGender == SpokenGender.unknown
            ? _dictionary!.genderOf(AnnouncementText.doctorName(facts.doctor))
            : null,
      );
      final String text = AnnouncementText.call(
        f,
        arabicTemplate: s.arabicTemplate,
        englishTemplate: s.englishTemplate,
        english: s.english,
      );
      _clearSpeakError();
      unawaited(
        announcer
            .enqueue(() async {
              final List<SpeechPhrase> phrases;
              try {
                phrases = await pipeline.plan(text);
              } on Object catch (e, trace) {
                _onSpeakError(e, trace);
                return s.chime ? _chimeOnly(s) : null;
              }
              return _renderOrChime(phrases, s, chime: s.chime, repeat: s.repeat);
            }, key: 'call:${f.ticket}:${f.name}')
            .catchError(_onSpeakError),
      );
      return const Right<Failure, void>(null);
    } on Object catch (e, trace) {
      _onSpeakError(e, trace);
      return Left<Failure, void>(TtsFailure(TtsErrorKeys.speak, detail: e.runtimeType.toString()));
    }
  }

  static SpokenText _spokenOf(List<SpeechPhrase> phrases) => SpokenText(
    spoken: phrases.map((SpeechPhrase p) => p.spoken).join('، '),
    phonemes: phrases.map((SpeechPhrase p) => '${p.lang.value}: ${p.phonemes}').join('\n'),
  );

  @override
  Future<Either<Failure, SpokenText>> speak({
    required String text,
    SpeakOptions options = const SpeakOptions(),
  }) async {
    if (!engine.isSupported) {
      return const Left<Failure, SpokenText>(TtsFailure(TtsErrorKeys.unsupported));
    }
    if (!_status.isReady) {
      return const Left<Failure, SpokenText>(TtsFailure(TtsErrorKeys.noVoice));
    }
    try {
      final TtsSettings base = await local.readSettings();
      final TtsSettings s = base.copyWith(speed: options.speed, volume: options.volume);
      final List<SpeechPhrase> phrases = await (await _pipeline(s)).plan(text);
      _clearSpeakError();
      unawaited(
        announcer
            .enqueue(
              () => _renderOrChime(
                phrases,
                s,
                chime: options.chime ?? s.chime,
                repeat: options.repeat ?? 1,
              ),
            )
            .catchError(_onSpeakError),
      );
      return Right<Failure, SpokenText>(_spokenOf(phrases));
    } on Object catch (e, trace) {
      _onSpeakError(e, trace);
      return Left<Failure, SpokenText>(
        TtsFailure(TtsErrorKeys.speak, detail: e.runtimeType.toString()),
      );
    }
  }

  @override
  Future<Either<Failure, SpokenText>> preview({required String text}) async {
    try {
      final TtsSettings s = await local.readSettings();
      return Right<Failure, SpokenText>(_spokenOf(await (await _pipeline(s)).plan(text)));
    } on Object catch (e) {
      return Left<Failure, SpokenText>(
        TtsFailure(TtsErrorKeys.speak, detail: e.runtimeType.toString()),
      );
    }
  }

  @override
  Future<Either<Failure, void>> stop() => execute(announcer.stop);

  @override
  Stream<Either<Failure, Map<String, String>>> watchCorrections() =>
      executeStream(local.watchCorrections);

  @override
  Future<Either<Failure, void>> saveCorrection({required String typed, required String spoken}) {
    return execute(() async {
      await local.saveWord(typed.trim(), spoken.trim());
      _dictionary = null;
    });
  }

  @override
  Future<Either<Failure, void>> removeCorrection({required String typed}) {
    return execute(() async {
      await local.saveWord(typed, null);
      _dictionary = null;
    });
  }

  Future<void> dispose() async {
    await _wordsSub?.cancel();
    await _speakingSub?.cancel();
    await announcer.dispose();
    await engine.dispose();
    await _statusCtl.close();
  }
}
