import 'dart:math' as math;
import 'dart:typed_data';

import 'package:synapse/core/tts/domain/rules/speech_pipeline.dart';
import 'package:synapse/core/tts/domain/tts_engine.dart';

/// Builds the sound of one announcement from synthesized phrases (pure Dart): the chime, the
/// phrases with silence between them, every repeat, then the clarity chain for a noisy waiting
/// room: a high-pass (no boom on small speakers), a presence lift (consonants over the chatter),
/// loudness raised to a common level and a peak limiter, so every voice is equally loud and as
/// loud as the speaker allows without clipping.
abstract class AudioMix {
  /// Output rate of the announcement (the Piper voices speak at 22.05 kHz).
  static const int rate = 22050;

  /// Peak level after normalising: loud but clear of clipping on cheap speakers.
  static const double peak = 0.92;

  /// Speech level after the clarity chain (RMS of the voiced part, dBFS).
  static const double speechRmsDb = -14;

  /// Presence lift above [shelfHz] (dB).
  static const double shelfDb = 7;
  static const double shelfHz = 2500;

  /// Below this the speech is cut (Hz).
  static const double highPassHz = 110;

  /// A soft two-tone "ding-dong" (E5 then C5) with a bell-like decay, about 1.1 s.
  static Pcm chime({int sampleRate = rate}) {
    const double first = 659.25;
    const double second = 523.25;
    const double noteSec = 0.55;
    final int n = (sampleRate * noteSec * 2).round();
    final Float32List out = Float32List(n);
    final int half = n ~/ 2;
    for (int i = 0; i < n; i++) {
      final bool second_ = i >= half;
      final double t = (second_ ? i - half : i) / sampleRate;
      final double f = second_ ? second : first;
      final double env = math.exp(-t * 5.5) * math.min(1, t * 200);
      // Fundamental with a quiet octave and twelfth: a bell rather than a beep.
      final double v =
          math.sin(2 * math.pi * f * t) +
          0.35 * math.sin(4 * math.pi * f * t) +
          0.12 * math.sin(6 * math.pi * f * t);
      out[i] += (v / 1.47) * env * 0.8;
      // Let the first note ring under the second.
      if (second_) {
        final double t1 = i / sampleRate;
        out[i] += math.sin(2 * math.pi * first * t1) * math.exp(-t1 * 5.5) * 0.3;
      }
    }
    return Pcm(out, sampleRate);
  }

  static Pcm silence(Duration d, {int sampleRate = rate}) =>
      Pcm(Float32List(d.inMicroseconds * sampleRate ~/ 1000000), sampleRate);

  /// Linear resampling to [to] (voices of other rates, the chime).
  static Pcm resample(Pcm p, int to) {
    if (p.sampleRate == to || p.samples.isEmpty || p.sampleRate <= 0) {
      return p.sampleRate == to ? p : Pcm(p.samples, to);
    }
    final int n = (p.samples.length * to / p.sampleRate).round();
    final Float32List out = Float32List(n);
    final double step = p.sampleRate / to;
    for (int i = 0; i < n; i++) {
      final double x = i * step;
      final int a = x.floor();
      final int b = math.min(a + 1, p.samples.length - 1);
      final double f = x - a;
      out[i] = p.samples[math.min(a, p.samples.length - 1)] * (1 - f) + p.samples[b] * f;
    }
    return Pcm(out, to);
  }

  /// Scales [p] so its loudest sample is [peak].
  static Pcm normalize(Pcm p, {double to = peak}) {
    double max = 0;
    for (final double v in p.samples) {
      if (v.abs() > max) {
        max = v.abs();
      }
    }
    if (max < 1e-4) {
      return p;
    }
    final double g = to / max;
    return Pcm(
      Float32List.fromList(<double>[for (final double v in p.samples) v * g]),
      p.sampleRate,
    );
  }

  /// Joins parts (resampled to [rate]).
  static Pcm concat(List<Pcm> parts, {int sampleRate = rate}) {
    final List<Pcm> rs = <Pcm>[for (final Pcm p in parts) resample(p, sampleRate)];
    final int n = rs.fold<int>(0, (int a, Pcm p) => a + p.samples.length);
    final Float32List out = Float32List(n);
    int o = 0;
    for (final Pcm p in rs) {
      out.setAll(o, p.samples);
      o += p.samples.length;
    }
    return Pcm(out, sampleRate);
  }

  /// Synthesizes [phrases] one by one with [engine] (a phrase whose language has no voice is
  /// skipped) and mixes the announcement with each phrase's own pause. Null when nothing could
  /// be said.
  static Future<Pcm?> render(
    TtsEngine engine,
    List<SpeechPhrase> phrases, {
    required double speed,
    required bool chime,
    int repeat = 1,
  }) async {
    final List<Pcm> pcm = <Pcm>[];
    final List<Duration> pauses = <Duration>[];
    for (final SpeechPhrase p in phrases) {
      try {
        pcm.add(
          await engine.synthesize(p.lang, phonemes: p.phonemes, text: p.spoken, speed: speed),
        );
        pauses.add(p.pause.duration);
      } on StateError {
        // No voice for this language (English not installed): skip the phrase.
      }
    }
    if (pcm.isEmpty) {
      return null;
    }
    return announcement(phrases: pcm, pauses: pauses, chime: chime, repeat: repeat);
  }

  /// The whole announcement: chime, then the spoken phrases with silence between them
  /// ([pauses]\[i] after phrase i, else [phrasePause]), all of it [repeat] times with
  /// [repeatPause] between. [clear]: the clarity chain (off: plain peak normalising).
  static Pcm announcement({
    required List<Pcm> phrases,
    required bool chime,
    int repeat = 1,
    List<Duration>? pauses,
    Duration phrasePause = const Duration(milliseconds: 450),
    Duration repeatPause = const Duration(milliseconds: 1300),
    Duration afterChime = const Duration(milliseconds: 250),
    bool clear = true,
  }) {
    final List<Pcm> speech = <Pcm>[];
    for (int i = 0; i < phrases.length; i++) {
      if (i > 0) {
        final Duration gap = pauses != null && i - 1 < pauses.length ? pauses[i - 1] : phrasePause;
        speech.add(silence(gap));
      }
      speech.add(trim(phrases[i]));
    }
    final Pcm joined = concat(speech);
    final Pcm spoken = clear ? clarity(joined) : normalize(joined);
    final List<Pcm> all = <Pcm>[];
    for (int r = 0; r < math.max(1, repeat); r++) {
      if (r > 0) {
        all.add(silence(repeatPause));
      }
      if (chime && r == 0) {
        all
          ..add(AudioMix.chime())
          ..add(silence(afterChime));
      }
      all.add(spoken);
    }
    // A short lead-in so a speaker waking from standby does not swallow the first note.
    return concat(<Pcm>[silence(const Duration(milliseconds: 150)), ...all]);
  }

  /// The clarity chain: high-pass, presence lift, speech loudness to [speechRmsDb], limiter at
  /// [peak].
  static Pcm clarity(Pcm p, {double lift = shelfDb, double rmsDb = speechRmsDb}) {
    if (p.samples.isEmpty) {
      return p;
    }
    final int sr = p.sampleRate;
    final Float32List x = Float32List.fromList(p.samples);
    _Biquad.highPass(sr, highPassHz).run(x);
    if (lift != 0) {
      _Biquad.highShelf(sr, shelfHz, lift).run(x);
    }
    // Level of the voiced part only (pauses would pull the average down).
    double max = 0;
    for (final double v in x) {
      max = math.max(max, v.abs());
    }
    if (max < 1e-4) {
      return Pcm(x, sr);
    }
    double sum = 0;
    int n = 0;
    for (final double v in x) {
      if (v.abs() > 0.02 * max) {
        sum += v * v;
        n++;
      }
    }
    final double rms = math.sqrt(sum / math.max(1, n));
    final double gain = math.pow(10, rmsDb / 20) / math.max(rms, 1e-6);
    for (int i = 0; i < x.length; i++) {
      x[i] *= gain;
    }
    return Pcm(limit(x, sr), sr);
  }

  /// Peak limiter: never above [ceiling], 3 ms look-ahead, 60 ms release (no clicks, no
  /// pumping on a short announcement).
  static Float32List limit(Float32List x, int sampleRate, {double ceiling = peak}) {
    final int n = x.length;
    final Float32List need = Float32List(n);
    for (int i = 0; i < n; i++) {
      final double a = x[i].abs();
      need[i] = a > ceiling ? ceiling / a : 1;
    }
    // The gain is lowered a little before each peak: minimum over the look-ahead window.
    final int look = math.max(1, sampleRate * 3 ~/ 1000);
    final Float32List g = Float32List(n);
    final List<int> q = <int>[];
    int head = 0;
    for (int i = n - 1; i >= 0; i--) {
      while (q.length > head && need[q.last] >= need[i]) {
        q.removeLast();
      }
      q.add(i);
      while (q[head] > i + look) {
        head++;
      }
      g[i] = need[q[head]];
    }
    final double release = math.exp(-1 / (sampleRate * 0.06));
    double cur = 1;
    final Float32List out = Float32List(n);
    for (int i = 0; i < n; i++) {
      cur = g[i] < cur ? g[i] : g[i] + (cur - g[i]) * release;
      out[i] = (x[i] * cur).clamp(-ceiling, ceiling).toDouble();
    }
    return out;
  }

  /// Cuts leading and trailing near-silence (the voices add some), keeping 60 ms each side.
  static Pcm trim(Pcm p, {double threshold = 0.004}) {
    final Float32List s = p.samples;
    int a = 0;
    while (a < s.length && s[a].abs() < threshold) {
      a++;
    }
    int b = s.length;
    while (b > a && s[b - 1].abs() < threshold) {
      b--;
    }
    final int pad = p.sampleRate * 60 ~/ 1000;
    a = math.max(0, a - pad);
    b = math.min(s.length, b + pad);
    return Pcm(Float32List.sublistView(s, a, b), p.sampleRate);
  }

  /// 16-bit mono WAV bytes of [p], scaled by [volume] (0–1).
  static Uint8List wav(Pcm p, {double volume = 1}) {
    final int n = p.samples.length;
    final ByteData b = ByteData(44 + n * 2);
    void str(int o, String s) {
      for (int i = 0; i < s.length; i++) {
        b.setUint8(o + i, s.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    b.setUint32(4, 36 + n * 2, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    b
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little)
      ..setUint16(22, 1, Endian.little)
      ..setUint32(24, p.sampleRate, Endian.little)
      ..setUint32(28, p.sampleRate * 2, Endian.little)
      ..setUint16(32, 2, Endian.little)
      ..setUint16(34, 16, Endian.little);
    str(36, 'data');
    b.setUint32(40, n * 2, Endian.little);
    final double v = volume.clamp(0, 1).toDouble();
    for (int i = 0; i < n; i++) {
      final double x = (p.samples[i] * v).clamp(-1.0, 1.0);
      b.setInt16(44 + i * 2, (x * 32767).round(), Endian.little);
    }
    return b.buffer.asUint8List();
  }
}

/// A second-order filter (RBJ audio EQ cookbook), run in place.
class _Biquad {
  _Biquad(this.b0, this.b1, this.b2, this.a1, this.a2);

  factory _Biquad.highPass(int sampleRate, double hz) {
    final double w = 2 * math.pi * hz / sampleRate;
    final double alpha = math.sin(w) / (2 * 0.7071);
    final double c = math.cos(w);
    final double a0 = 1 + alpha;
    return _Biquad(
      (1 + c) / 2 / a0,
      -(1 + c) / a0,
      (1 + c) / 2 / a0,
      -2 * c / a0,
      (1 - alpha) / a0,
    );
  }

  factory _Biquad.highShelf(int sampleRate, double hz, double db) {
    final double a = math.pow(10, db / 40).toDouble();
    final double w = 2 * math.pi * hz / sampleRate;
    final double c = math.cos(w);
    final double alpha = math.sin(w) / 2 * math.sqrt2;
    final double sq = 2 * math.sqrt(a) * alpha;
    final double a0 = (a + 1) - (a - 1) * c + sq;
    return _Biquad(
      a * ((a + 1) + (a - 1) * c + sq) / a0,
      -2 * a * ((a - 1) + (a + 1) * c) / a0,
      a * ((a + 1) + (a - 1) * c - sq) / a0,
      2 * ((a - 1) - (a + 1) * c) / a0,
      ((a + 1) - (a - 1) * c - sq) / a0,
    );
  }

  final double b0;
  final double b1;
  final double b2;
  final double a1;
  final double a2;

  void run(Float32List x) {
    double x1 = 0;
    double x2 = 0;
    double y1 = 0;
    double y2 = 0;
    for (int i = 0; i < x.length; i++) {
      final double v = b0 * x[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
      x2 = x1;
      x1 = x[i];
      y2 = y1;
      y1 = v;
      x[i] = v;
    }
  }
}
