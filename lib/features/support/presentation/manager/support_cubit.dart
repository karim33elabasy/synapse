import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/support/domain/support_info.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/features/support/domain/params/open_support_params.dart';
import 'package:synapse/features/support/domain/usecases/support_usecases.dart';

/// Settings › Help and support: the live support details and opening one of them.
class SupportCubit extends StreamCubit<SupportInfo> {
  SupportCubit({required this.watchSupportUsecase, required this.openSupportUsecase});

  final WatchSupportUsecase watchSupportUsecase;
  final OpenSupportUsecase openSupportUsecase;

  void watch() => listenTo(watchSupportUsecase(params: const NoParams()));

  /// Opens [params]; returns the failure when it could not be opened (the screen says so).
  Future<Failure?> open(OpenSupportParams params) async {
    final Either<Failure, Unit> r = await openSupportUsecase(params: params);
    return r.fold((Failure f) => f, (_) => null);
  }
}
