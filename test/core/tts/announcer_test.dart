import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/tts/data/announcer.dart';
import 'package:synapse/core/tts/data/audio_out.dart';

class _FakeOut implements AudioOut {
  final List<int> played = <int>[];
  int playing = 0;
  int maxAtOnce = 0;
  Completer<void>? current;

  @override
  Future<void> play(Uint8List wav) async {
    playing++;
    maxAtOnce = playing > maxAtOnce ? playing : maxAtOnce;
    played.add(wav.first);
    current = Completer<void>();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    playing--;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  test('calls play one after another, in order, never together', () async {
    final _FakeOut out = _FakeOut();
    final Announcer a = Announcer(out: out);
    await Future.wait(<Future<void>>[
      for (int i = 1; i <= 4; i++) a.enqueue(() async => Uint8List.fromList(<int>[i])),
    ]);
    expect(out.played, <int>[1, 2, 3, 4]);
    expect(out.maxAtOnce, 1);
  });

  test('the same call pressed twice while waiting is said once', () async {
    final _FakeOut out = _FakeOut();
    final Announcer a = Announcer(out: out);
    final Future<void> first = a.enqueue(() async => Uint8List.fromList(<int>[1]), key: 'x');
    final Future<void> second = a.enqueue(() async => Uint8List.fromList(<int>[2]), key: 'y');
    final Future<void> dup = a.enqueue(() async => Uint8List.fromList(<int>[3]), key: 'y');
    await Future.wait(<Future<void>>[first, second, dup]);
    expect(out.played, <int>[1, 2]);
  });

  test('stop drops what is waiting, and the next call still plays', () async {
    final _FakeOut out = _FakeOut();
    final Announcer a = Announcer(out: out);
    unawaited(a.enqueue(() async => Uint8List.fromList(<int>[1])));
    unawaited(a.enqueue(() async => Uint8List.fromList(<int>[2])));
    await a.stop();
    await a.enqueue(() async => Uint8List.fromList(<int>[9]));
    expect(out.played.last, 9);
    expect(out.played.contains(2), isFalse);
  });

  test('a failing render does not block the queue', () async {
    final _FakeOut out = _FakeOut();
    final Announcer a = Announcer(out: out);
    final Future<void> bad = a.enqueue(() => Future<Uint8List?>.error(StateError('x')));
    final Future<void> good = a.enqueue(() async => Uint8List.fromList(<int>[5]));
    await expectLater(bad, throwsStateError);
    await good;
    expect(out.played, <int>[5]);
  });
}
