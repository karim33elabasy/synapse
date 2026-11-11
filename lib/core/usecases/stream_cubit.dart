import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';

abstract class StreamState<T> {
  const StreamState();
}

class LoadingStreamState<T> extends StreamState<T> {
  const LoadingStreamState();
}

class SuccessStreamState<T> extends StreamState<T> {
  const SuccessStreamState(this.data);

  final T data;
}

class FailureStreamState<T> extends StreamState<T> {
  const FailureStreamState(this.failure);

  final Failure failure;
}

/// Base for cubits that only mirror one live query. Subclasses pass the stream.
abstract class StreamCubit<T> extends Cubit<StreamState<T>> {
  StreamCubit() : super(LoadingStreamState<T>());

  StreamSubscription<Either<Failure, T>>? _subscription;

  /// (Re)subscribes to [stream]. Data already shown stays until new data arrives.
  void listenTo(Stream<Either<Failure, T>> stream) {
    _subscription?.cancel();
    _subscription = stream.listen((Either<Failure, T> result) {
      if (isClosed) {
        return;
      }
      result.fold(
        (Failure f) => emit(FailureStreamState<T>(f)),
        (T data) => emit(SuccessStreamState<T>(data)),
      );
    });
  }

  @override
  Future<void> close() {
    _subscription?.cancel();
    return super.close();
  }
}
