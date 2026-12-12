import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/clinic_entity.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/billing/domain/failures/billing_failures.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/repo/billing_repo.dart';
import 'package:synapse/features/settings/domain/entities/storage_usage.dart';
import 'package:synapse/features/settings/domain/params/staff_params.dart';
import 'package:synapse/features/settings/domain/repo/clinic_settings_repo.dart';
import 'package:synapse/features/settings/domain/repo/staff_repo.dart';

class WatchStaffUsecase extends StreamUsecase<List<MemberEntity>, NoParams> {
  const WatchStaffUsecase({required this.repo});

  final StaffRepo repo;

  @override
  Stream<Either<Failure, List<MemberEntity>>> call({required NoParams params}) => repo.watchStaff();
}

class CreateStaffMemberUsecase extends MainUsecase<Unit, CreateStaffParams> {
  const CreateStaffMemberUsecase({required this.repo});

  final StaffRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required CreateStaffParams params}) =>
      repo.createMember(params: params);
}

class ResetStaffPasswordUsecase extends MainUsecase<Unit, ResetPasswordParams> {
  const ResetStaffPasswordUsecase({required this.repo});

  final StaffRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required ResetPasswordParams params}) =>
      repo.resetPassword(params: params);
}

class SetStaffActiveUsecase extends MainUsecase<Unit, SetActiveParams> {
  const SetStaffActiveUsecase({required this.repo});

  final StaffRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetActiveParams params}) =>
      repo.setActive(params: params);
}

class SetStaffRoleUsecase extends MainUsecase<Unit, SetRoleParams> {
  const SetStaffRoleUsecase({required this.repo});

  final StaffRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetRoleParams params}) =>
      repo.setRole(params: params);
}

class SetStaffGenderUsecase extends MainUsecase<Unit, SetGenderParams> {
  const SetStaffGenderUsecase({required this.repo});

  final StaffRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetGenderParams params}) =>
      repo.setGender(params: params);
}

class SetStaffDoctorUsecase extends MainUsecase<Unit, SetMemberDoctorParams> {
  const SetStaffDoctorUsecase({required this.repo});

  final StaffRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetMemberDoctorParams params}) =>
      repo.setDoctor(params: params);
}

class SetStaffAssistsDoctorUsecase extends MainUsecase<Unit, SetMemberDoctorParams> {
  const SetStaffAssistsDoctorUsecase({required this.repo});

  final StaffRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetMemberDoctorParams params}) =>
      repo.setAssistsDoctor(params: params);
}

class SetStaffPermissionsUsecase extends MainUsecase<Unit, SetMemberPermissionsParams> {
  const SetStaffPermissionsUsecase({required this.repo});

  final StaffRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetMemberPermissionsParams params}) =>
      repo.setPermissions(params: params);
}

class WatchClinicUsecase extends StreamUsecase<ClinicEntity?, NoParams> {
  const WatchClinicUsecase({required this.repo});

  final ClinicSettingsRepo repo;

  @override
  Stream<Either<Failure, ClinicEntity?>> call({required NoParams params}) => repo.watchClinic();
}

/// Settings > Clinic: how full the clinic's storage is. Online only.
class GetStorageUsageUsecase extends MainUsecase<StorageUsage, NoParams> {
  const GetStorageUsageUsecase({required this.repo});

  final ClinicSettingsRepo repo;

  @override
  Future<Either<Failure, StorageUsage>> call({required NoParams params}) => repo.storageUsage();
}

class SetIdleLockMinutesUsecase extends MainUsecase<Unit, SetIdleLockParams> {
  const SetIdleLockMinutesUsecase({required this.repo});

  final ClinicSettingsRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetIdleLockParams params}) =>
      repo.setIdleLockMinutes(params: params);
}

/// Settings → Money and the setup guide: where a non-cash payment method's money goes (specs/012 R9).
/// A local `payment_methods` write that reaches the server through `merge_row` (`settings.clinic`).
class SetMethodDestinationUsecase extends MainUsecase<Unit, Acting<SetMethodDestinationParams>> {
  const SetMethodDestinationUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required Acting<SetMethodDestinationParams> params}) {
    final bool allowed = params.member?.can(Permission.settingsClinic) ?? false;
    if (!allowed) {
      return Future<Either<Failure, Unit>>.value(const Left<Failure, Unit>(NoPermissionFailure()));
    }
    return repo.setMethodDestination(params.params);
  }
}

/// Whether a member's password sign-in is paused after wrong passwords (review D item 9).
class SignInLockedUsecase extends MainUsecase<bool, String> {
  const SignInLockedUsecase({required this.repo});

  final StaffRepo repo;

  @override
  Future<Either<Failure, bool>> call({required String params}) =>
      repo.signInLocked(memberId: params);
}

/// The owner lifts that pause, with a reason (review D item 9).
class UnlockSignInUsecase extends MainUsecase<Unit, UnlockSignInParams> {
  const UnlockSignInUsecase({required this.repo});

  final StaffRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required UnlockSignInParams params}) =>
      repo.unlockSignIn(params: params);
}
