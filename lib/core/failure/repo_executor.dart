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

  Stream<Either<Failure, T>> executeStream<T>(Stream<T> Function() source) {
    return source()
        .map<Either<Failure, T>>(Right<Failure, T>.new)
        .handleError(
          (Object e, StackTrace trace) =>
              Left<Failure, T>(FailureMapper.map(e, trace)),
        );
  }
}
