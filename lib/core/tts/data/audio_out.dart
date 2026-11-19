import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:synapse/core/utils/app_logger.dart';

/// Plays a finished WAV on the PC's speaker and completes when it has finished (or was stopped).
abstract class AudioOut {
  Future<void> play(Uint8List wav);
  Future<void> stop();
  Future<void> dispose();
}

/// [AudioOut] on SoLoud (miniaudio): one engine for Windows, macOS, Linux, Android and iOS,
/// playing from memory with no temporary files.
class SoloudAudioOut implements AudioOut {
  SoundHandle? _handle;
  AudioSource? _source;
  Completer<void>? _done;
  int _n = 0;

  Future<SoLoud> _engine() async {
    final SoLoud s = SoLoud.instance;
    if (!s.isInitialized) {
      final Stopwatch w = Stopwatch()..start();
      // A speaker that cannot be opened must fail the call with a reason, not hang the queue.
      await s.init().timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw TimeoutException('the speaker did not open'),
      );
      AppLogger.warn('tts: speaker opened in ${w.elapsedMilliseconds} ms');
    }
    return s;
  }

  @override
  Future<void> play(Uint8List wav) async {
    final SoLoud s = await _engine();
    await stop();
    final AudioSource src = await s.loadMem('call_${_n++}.wav', wav);
    _source = src;
    final Completer<void> done = Completer<void>();
    _done = done;
    _handle = s.play(src);
    final Duration length = s.getLength(src);
    AppLogger.warn('tts: playing ${length.inMilliseconds} ms (volume ${s.getGlobalVolume()})');
    // Ends at the sound's length (plus a little for the device buffer), or earlier on stop().
    final Timer t = Timer(length + const Duration(milliseconds: 150), () {
      if (!done.isCompleted) {
        done.complete();
      }
    });
    await done.future;
    t.cancel();
    if (identical(_source, src)) {
      _source = null;
      _handle = null;
    }
    await s.disposeSource(src);
  }

  @override
  Future<void> stop() async {
    final SoundHandle? h = _handle;
    _handle = null;
    if (h != null && SoLoud.instance.isInitialized) {
      await SoLoud.instance.stop(h);
    }
    final Completer<void>? d = _done;
    if (d != null && !d.isCompleted) {
      d.complete();
    }
  }

  @override
  Future<void> dispose() async {
    await stop();
    if (SoLoud.instance.isInitialized) {
      SoLoud.instance.deinit();
    }
  }
}
