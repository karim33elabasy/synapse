import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';

class _Repo with RepoExecutor {}

void main() {
  final _Repo repo = _Repo();

  test('execute: success is Right, an exception is Left', () async {
    expect((await repo.execute(() async => 1)).isRight(), isTrue);
    final Either<Failure, int> r = await repo.execute<int>(
      () async => throw const NotFoundException(),
    );
    expect(r.fold((Failure f) => f, (_) => null), isA<NotFoundFailure>());
  });

  test(
    'executeStream: an error becomes a Left event and the stream keeps going',
    () async {
      final StreamController<int> c = StreamController<int>();
      final Future<List<Either<Failure, int>>> all = repo
          .executeStream(() => c.stream)
          .toList();
      c.add(1);
      c.addError(const StorageException('X'));
      c.add(2);
      await c.close();
      final List<Either<Failure, int>> events = await all;
      expect(events.length, 3);
      expect(
        events[1].fold((Failure f) => f, (_) => null),
        isA<StorageFailure>(),
      );
      expect(events[2].isRight(), isTrue);
    },
  );
}
