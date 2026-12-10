import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/domain/display_size_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// The display size chosen on this PC, in percent. Null while none was chosen: the app then
/// uses this PC's default size (see DisplaySize.platformDefault).
class DisplaySizeCubit extends Cubit<int?> {
  DisplaySizeCubit({required this.watchDisplaySizeUsecase, required this.setDisplaySizeUsecase})
    : super(null);

  final WatchDisplaySizeUsecase watchDisplaySizeUsecase;
  final SetDisplaySizeUsecase setDisplaySizeUsecase;

  StreamSubscription<Either<Failure, int?>>? _subscription;

  void watch() {
    _subscription?.cancel();
    _subscription = watchDisplaySizeUsecase(params: const NoParams())
        .listen((Either<Failure, int?> result) {
          result.fold((Failure _) {}, emit);
        });
  }

  /// Shows [percent] at once and keeps it on this PC; null goes back to the default size.
  Future<void> setSize(int? percent) async {
    emit(percent);
    await setDisplaySizeUsecase(params: percent);
  }

  @override
  Future<void> close() {
    _subscription?.cancel();
    return super.close();
  }
}
