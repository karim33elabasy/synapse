import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:synapse/core/tts/data/audio_out.dart';

/// Plays announcements one after another so two calls never talk over each other. Each job's
/// sound is prepared as soon as it is queued (in order), so the next call starts right after the
/// one playing.
class Announcer {
  Announcer({required this.out});

  final AudioOut out;

  final Queue<_Job> _queue = Queue<_Job>();
  bool _running = false;
  int _generation = 0;
  final StreamController<bool> _speaking = StreamController<bool>.broadcast();

  /// True while something is playing or waiting.
  Stream<bool> get speaking => _speaking.stream;

  bool get isBusy => _running || _queue.isNotEmpty;

  /// Queues a sound; [render] makes the WAV (null skips it). A job with the same [key] as one
  /// still waiting replaces nothing and is dropped (the same call pressed twice).
  Future<void> enqueue(Future<Uint8List?> Function() render, {String? key}) {
    if (key != null && _queue.any((_Job j) => j.key == key)) {
      return Future<void>.value();
    }
    final _Job job = _Job(key, render());
    _queue.add(job);
    unawaited(_pump());
    return job.done.future;
  }

  Future<void> _pump() async {
    if (_running) {
      return;
    }
    _running = true;
    if (!_speaking.isClosed) {
      _speaking.add(true);
    }
    final int gen = _generation;
    try {
      while (_queue.isNotEmpty && gen == _generation) {
        final _Job job = _queue.removeFirst();
        try {
          final Uint8List? wav = await job.sound;
          if (wav != null && gen == _generation) {
            await out.play(wav);
          }
          job.done.complete();
        } on Object catch (e, s) {
          job.done.completeError(e, s);
        }
      }
    } finally {
      _running = false;
      if (_queue.isNotEmpty) {
        // Queued while a stop was ending the previous run.
        unawaited(_pump());
      } else if (!_speaking.isClosed) {
        _speaking.add(false);
      }
    }
  }

  /// Stops the sound playing and drops every waiting call.
  Future<void> stop() async {
    _generation++;
    while (_queue.isNotEmpty) {
      final _Job j = _queue.removeFirst();
      if (!j.done.isCompleted) {
        j.done.complete();
      }
      unawaited(j.sound.then((_) {}, onError: (Object _) {}));
    }
    await out.stop();
  }

  Future<void> dispose() async {
    await stop();
    await _speaking.close();
    await out.dispose();
  }
}

class _Job {
  _Job(this.key, this.sound);

  final String? key;
  final Future<Uint8List?> sound;
  final Completer<void> done = Completer<void>();
}
