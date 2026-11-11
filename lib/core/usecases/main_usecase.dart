import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';

/// One action = one class. Cubits call use cases only.
abstract class MainUsecase<T, Param> {
  const MainUsecase();

  Future<Either<Failure, T>> call({required Param params});
}

/// A live query: emits again whenever the underlying data changes.
abstract class StreamUsecase<T, Param> {
  const StreamUsecase();

  Stream<Either<Failure, T>> call({required Param params});
}

/// For use cases that need no input.
class NoParams {
  const NoParams();
}
