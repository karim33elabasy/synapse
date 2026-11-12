import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/branch_entity.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/params/register_device_params.dart';
import 'package:synapse/core/failure/failure.dart';

abstract class DeviceRepo {
  /// Live. Null when this PC is not registered.
  Stream<Either<Failure, DeviceRegistrationEntity?>> watchRegistration();

  /// Branches of the signed-in Owner's clinic, fetched online for the registration screen.
  Future<Either<Failure, List<BranchEntity>>> fetchBranches({required String memberId});

  /// Clears practice data (research R15), calls `register_device`, stores `device_registration`.
  Future<Either<Failure, DeviceRegistrationEntity>> registerDevice({
    required RegisterDeviceRequest request,
  });

  Future<Either<Failure, bool>> hasPracticeData();
}
