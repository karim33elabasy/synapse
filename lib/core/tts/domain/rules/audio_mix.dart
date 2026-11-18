import 'dart:math' as math;
import 'dart:typed_data';

import 'package:synapse/core/tts/domain/tts_engine.dart';

/// Builds the sound of one announcement from synthesized phrases (pure Dart): the chime, the
/// phrases with pauses between them, every repeat, at one loudness.
abstract class AudioMix {
  /// Output rate of the announcement (the Piper voices speak at 22.05 kHz).
  static const int rate = 22050;

  /// Peak level after normalising: loud but clear of clipping on cheap speakers.
  static const double peak = 0.92;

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

  /// The whole announcement: chime, then the spoken phrases with [phrasePause] between them,
  /// all of it [repeat] times with [repeatPause] between.
  static Pcm announcement({
    required List<Pcm> phrases,
    required bool chime,
    int repeat = 1,
    Duration phrasePause = const Duration(milliseconds: 350),
    Duration repeatPause = const Duration(milliseconds: 1200),
    Duration afterChime = const Duration(milliseconds: 250),
  }) {
    final List<Pcm> speech = <Pcm>[];
    for (int i = 0; i < phrases.length; i++) {
      if (i > 0) {
        speech.add(silence(phrasePause));
      }
      speech.add(trim(phrases[i]));
    }
    final Pcm spoken = normalize(concat(speech));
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
