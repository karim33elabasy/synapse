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
}
