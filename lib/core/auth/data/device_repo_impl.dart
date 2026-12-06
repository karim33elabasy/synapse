import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/data/device_datasource.dart';
import 'package:synapse/core/auth/data/device_registration_model.dart';
import 'package:synapse/core/auth/data/device_remote.dart';
import 'package:synapse/core/auth/domain/entities/branch_entity.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/params/register_device_params.dart';
import 'package:synapse/core/auth/domain/repo/device_repo.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/config/app_env.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/core/utils/clock_service.dart';

class DeviceRepoImpl with RepoExecutor implements DeviceRepo {
  const DeviceRepoImpl({
    required this.local,
    required this.remote,
    required this.clock,
    this._appVersion,
  });

  final MainDeviceDatasource local;
  final DeviceRemote remote;
  final ClockService clock;

  /// This build's version unless a test gives one.
  final String? _appVersion;
  String get appVersion => _appVersion ?? AppEnv.appVersion;

  @override
  Stream<Either<Failure, DeviceRegistrationEntity?>> watchRegistration() =>
      executeStream<DeviceRegistrationEntity?>(local.watchRegistration);

  @override
  Future<Either<Failure, List<BranchEntity>>> fetchBranches({required String memberId}) {
    return execute<List<BranchEntity>>(() => remote.fetchBranches(memberId: memberId));
  }

  @override
  Future<Either<Failure, bool>> hasPracticeData() => execute<bool>(local.hasPracticeData);

  @override
  Future<Either<Failure, DeviceRegistrationEntity>> registerDevice({
    required RegisterDeviceRequest request,
  }) {
    return execute<DeviceRegistrationEntity>(() async {
      final ValidationFailure? invalid = AuthValidators.pcName(request.params.name);
      if (invalid != null) {
        throw invalid;
      }
      final String name = request.params.name.trim();
      // Practice data goes first: if registration then fails the PC is simply empty, and
      // nothing made under the temporary identity can ever be uploaded.
      await local.clearPracticeData();
      final RegisteredDevice device = await remote.registerDevice(
        memberId: request.memberId,
        branchId: request.params.branchId,
        name: name,
        appVersion: appVersion,
      );
      final DeviceRegistrationModel registration = DeviceRegistrationModel(
        orgId: device.orgId,
        branchId: request.params.branchId,
        branchCode: device.branchCode,
        deviceId: device.deviceId,
        deviceCode: device.code,
        deviceName: name,
        registeredAt: clock.now().toUtc(),
        orgName: device.orgName,
        branchName: device.branchName,
      );
      await local.storeRegistration(registration);
      // The Owner who registered the PC also works on it: enrol them here. A failure does not
      // undo the registration; every later sign-in enrols again.
      try {
        await remote.enrollMember(memberId: request.memberId, deviceId: device.deviceId);
      } on Object {
        AppLogger.error('enroll after registration failed');
      }
      return registration;
    });
  }
}
