import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_mapper.dart';

/// Turns data source exceptions into [Failure]s. It never checks connectivity:
/// local work must not depend on the internet.
mixin RepoExecutor {
  Future<Either<Failure, T>> execute<T>(Future<T> Function() action) async {
    try {
      return Right<Failure, T>(await action());
    } catch (e, trace) {
      return Left<Failure, T>(FailureMapper.map(e, trace));
    }
  }

  /// Errors of a live query become `Left` events, so the screen always hears about them.
  Stream<Either<Failure, T>> executeStream<T>(Stream<T> Function() source) {
    // The data source may return a stream of a subtype (models); widen it first.
    return source()
        .map<T>((T data) => data)
        .transform(
          StreamTransformer<T, Either<Failure, T>>.fromHandlers(
            handleData: (T data, EventSink<Either<Failure, T>> sink) {
              sink.add(Right<Failure, T>(data));
            },
            handleError:
                (
                  Object e,
                  StackTrace trace,
                  EventSink<Either<Failure, T>> sink,
                ) {
                  sink.add(Left<Failure, T>(FailureMapper.map(e, trace)));
                },
          ),
        );
  }
}
