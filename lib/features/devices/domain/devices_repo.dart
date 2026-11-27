import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/devices/domain/clinic_device.dart';

/// Settings › Devices (review D item 19). Online only; the server checks `devices.manage`.
abstract class DevicesRepo {
  Future<Either<Failure, List<ClinicDevice>>> list();
  Future<Either<Failure, Unit>> rename({required String deviceId, required String name});
  Future<Either<Failure, Unit>> remove({
    required String deviceId,
    required String reason,
    required RevokeMode mode,
  });
}
