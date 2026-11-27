import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/devices/domain/clinic_device.dart';
import 'package:synapse/features/devices/domain/devices_usecases.dart';

class DevicesState extends Equatable {
  const DevicesState({
    this.devices = const <ClinicDevice>[],
    this.loaded = false,
    this.busy = false,
    this.failure,
  });

  final List<ClinicDevice> devices;
  final bool loaded;
  final bool busy;

  /// Why the list could not load or the last action failed.
  final Failure? failure;

  DevicesState copyWith({
    List<ClinicDevice>? devices,
    bool? loaded,
    bool? busy,
    Failure? Function()? failure,
  }) => DevicesState(
    devices: devices ?? this.devices,
    loaded: loaded ?? this.loaded,
    busy: busy ?? this.busy,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[devices, loaded, busy, failure];
}

/// Settings › Devices (review D item 19): the clinic's PCs from the server, rename, remove.
class DevicesCubit extends Cubit<DevicesState> {
  DevicesCubit({
    required this.listUsecase,
    required this.renameUsecase,
    required this.removeUsecase,
  }) : super(const DevicesState());

  final ListDevicesUsecase listUsecase;
  final RenameDeviceUsecase renameUsecase;
  final RemoveDeviceUsecase removeUsecase;

  Future<void> load() async {
    final Either<Failure, List<ClinicDevice>> r = await listUsecase(params: const NoParams());
    if (isClosed) {
      return;
    }
    emit(
      r.fold(
        (Failure f) => state.copyWith(loaded: true, failure: () => f),
        (List<ClinicDevice> d) => state.copyWith(devices: d, loaded: true, failure: () => null),
      ),
    );
  }

  Future<bool> _run(Future<Either<Failure, Unit>> call) async {
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, Unit> r = await call;
    if (isClosed) {
      return false;
    }
    final Failure? f = r.fold((Failure f) => f, (_) => null);
    if (f != null) {
      emit(state.copyWith(busy: false, failure: () => f));
      return false;
    }
    emit(state.copyWith(busy: false));
    await load();
    return true;
  }

  Future<bool> rename(String deviceId, String name) => _run(
    renameUsecase(
      params: RenameDeviceParams(deviceId: deviceId, name: name),
    ),
  );

  Future<bool> remove(String deviceId, String reason, RevokeMode mode) => _run(
    removeUsecase(
      params: RemoveDeviceParams(deviceId: deviceId, reason: reason, mode: mode),
    ),
  );
}
