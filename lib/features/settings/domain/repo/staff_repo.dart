import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/settings/domain/params/staff_params.dart';

abstract class StaffRepo {
  /// The clinic's members, from the synced copy (readable offline).
  Stream<Either<Failure, List<MemberEntity>>> watchStaff();

  /// The actions below need the internet and the unlocked member's permission `staff.manage`
  /// (checked again on the server).
  Future<Either<Failure, Unit>> createMember({required CreateStaffParams params});
  Future<Either<Failure, Unit>> resetPassword({required ResetPasswordParams params});
  Future<Either<Failure, Unit>> setActive({required SetActiveParams params});
  Future<Either<Failure, Unit>> setRole({required SetRoleParams params});
  Future<Either<Failure, Unit>> setGender({required SetGenderParams params});

  Future<Either<Failure, Unit>> setDoctor({required SetMemberDoctorParams params});

  /// The doctor an assistant works with (specs/031 W-06); several assistants may share one doctor.
  Future<Either<Failure, Unit>> setAssistsDoctor({required SetMemberDoctorParams params});

  /// A member's own permissions on top of the role (specs/031 A; needs roles.edit, never your own, never the owner).
  Future<Either<Failure, Unit>> setPermissions({required SetMemberPermissionsParams params});

  /// Whether [memberId]'s password sign-in waits or is locked after wrong passwords (online; false offline).
  Future<Either<Failure, bool>> signInLocked({required String memberId});

  /// Lifts that wait or lock (`unlock_member_sign_in`, staff.manage, a reason).
  Future<Either<Failure, Unit>> unlockSignIn({required UnlockSignInParams params});
}
