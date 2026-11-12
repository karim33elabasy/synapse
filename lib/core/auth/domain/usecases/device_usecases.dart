import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/branch_entity.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/params/register_device_params.dart';
import 'package:synapse/core/auth/domain/repo/device_repo.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class WatchRegistrationUsecase extends StreamUsecase<DeviceRegistrationEntity?, NoParams> {
  const WatchRegistrationUsecase({required this.repo});

  final DeviceRepo repo;

  @override
  Stream<Either<Failure, DeviceRegistrationEntity?>> call({required NoParams params}) =>
      repo.watchRegistration();
}

class FetchBranchesUsecase extends MainUsecase<List<BranchEntity>, String> {
  const FetchBranchesUsecase({required this.repo});

  final DeviceRepo repo;

  /// [params] is the member id of the Owner who signed in.
  @override
  Future<Either<Failure, List<BranchEntity>>> call({required String params}) =>
      repo.fetchBranches(memberId: params);
}

class RegisterDeviceUsecase extends MainUsecase<DeviceRegistrationEntity, RegisterDeviceRequest> {
  const RegisterDeviceUsecase({required this.repo});

  final DeviceRepo repo;

  @override
  Future<Either<Failure, DeviceRegistrationEntity>> call({required RegisterDeviceRequest params}) =>
      repo.registerDevice(request: params);
}

class HasPracticeDataUsecase extends MainUsecase<bool, NoParams> {
  const HasPracticeDataUsecase({required this.repo});

  final DeviceRepo repo;

  @override
  Future<Either<Failure, bool>> call({required NoParams params}) => repo.hasPracticeData();
}
