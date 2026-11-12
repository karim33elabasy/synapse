import 'package:synapse/core/auth/domain/usecases/idle_lock_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';

/// The clinic's idle lock time in minutes, live (app-wide).
class IdleLockCubit extends StreamCubit<int> {
  IdleLockCubit({required this.watchIdleLockMinutesUsecase});

  final WatchIdleLockMinutesUsecase watchIdleLockMinutesUsecase;

  void watch() => listenTo(watchIdleLockMinutesUsecase(params: const NoParams()));
}
