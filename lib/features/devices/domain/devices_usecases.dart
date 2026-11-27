import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/devices/domain/clinic_device.dart';
import 'package:synapse/features/devices/domain/devices_repo.dart';

class ListDevicesUsecase extends MainUsecase<List<ClinicDevice>, NoParams> {
  const ListDevicesUsecase({required this.repo});

  final DevicesRepo repo;

  @override
  Future<Either<Failure, List<ClinicDevice>>> call({required NoParams params}) => repo.list();
}

class RenameDeviceParams extends Equatable {
  const RenameDeviceParams({required this.deviceId, required this.name});

  final String deviceId;
  final String name;

  @override
  List<Object?> get props => <Object?>[deviceId, name];
}

class RenameDeviceUsecase extends MainUsecase<Unit, RenameDeviceParams> {
  const RenameDeviceUsecase({required this.repo});

  final DevicesRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required RenameDeviceParams params}) =>
      repo.rename(deviceId: params.deviceId, name: params.name);
}

class RemoveDeviceParams extends Equatable {
  const RemoveDeviceParams({required this.deviceId, required this.reason, required this.mode});

  final String deviceId;
  final String reason;
  final RevokeMode mode;

  @override
  List<Object?> get props => <Object?>[deviceId, reason, mode];
}

class RemoveDeviceUsecase extends MainUsecase<Unit, RemoveDeviceParams> {
  const RemoveDeviceUsecase({required this.repo});

  final DevicesRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required RemoveDeviceParams params}) =>
      repo.remove(deviceId: params.deviceId, reason: params.reason, mode: params.mode);
}
