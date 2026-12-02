import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/clinic_entity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/features/settings/domain/entities/storage_usage.dart';
import 'package:synapse/features/settings/domain/params/staff_params.dart';
import 'package:synapse/features/settings/domain/usecases/settings_usecases.dart';

class ClinicCubit extends StreamCubit<ClinicEntity?> {
  ClinicCubit({required this.watchClinicUsecase});

  final WatchClinicUsecase watchClinicUsecase;

  void watch() => listenTo(watchClinicUsecase(params: const NoParams()));
}

sealed class IdleSaveState extends Equatable {
  const IdleSaveState();

  @override
  List<Object?> get props => const <Object?>[];
}

class IdleSaveIdle extends IdleSaveState {
  const IdleSaveIdle({this.failure});

  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[failure];
}

class IdleSaveBusy extends IdleSaveState {
  const IdleSaveBusy();
}

class IdleSaveDone extends IdleSaveState {
  const IdleSaveDone();
}

class IdleSaveCubit extends Cubit<IdleSaveState> {
  IdleSaveCubit({required this.setIdleLockMinutesUsecase}) : super(const IdleSaveIdle());

  final SetIdleLockMinutesUsecase setIdleLockMinutesUsecase;

  Future<void> save(int? minutes) async {
    emit(const IdleSaveBusy());
    final Either<Failure, Unit> r = await setIdleLockMinutesUsecase(
      params: SetIdleLockParams(minutes: minutes),
    );
    if (isClosed) {
      return;
    }
    emit(r.fold((Failure f) => IdleSaveIdle(failure: f), (_) => const IdleSaveDone()));
  }
}

sealed class StorageUsageState extends Equatable {
  const StorageUsageState();

  @override
  List<Object?> get props => const <Object?>[];
}

class StorageUsageLoading extends StorageUsageState {
  const StorageUsageLoading();
}

class StorageUsageLoaded extends StorageUsageState {
  const StorageUsageLoaded(this.usage);

  final StorageUsage usage;

  @override
  List<Object?> get props => <Object?>[usage];
}

class StorageUsageFailed extends StorageUsageState {
  const StorageUsageFailed(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => <Object?>[failure];
}

/// Settings > Clinic: reads how full the clinic's storage is (online only; offline it says so, it never guesses).
class StorageUsageCubit extends Cubit<StorageUsageState> {
  StorageUsageCubit({required this.getStorageUsageUsecase}) : super(const StorageUsageLoading());

  final GetStorageUsageUsecase getStorageUsageUsecase;

  Future<void> load() async {
    emit(const StorageUsageLoading());
    final Either<Failure, StorageUsage> r = await getStorageUsageUsecase(params: const NoParams());
    if (isClosed) {
      return;
    }
    emit(r.fold(StorageUsageFailed.new, StorageUsageLoaded.new));
  }
}
