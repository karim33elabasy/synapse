import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';
import 'package:synapse/features/roles/domain/params/roles_params.dart';
import 'package:synapse/features/roles/domain/repo/roles_repo.dart';

typedef MemberReader = CurrentMember? Function();

Future<Either<Failure, T>> _needsStaff<T>(
  MemberReader member,
  Future<Either<Failure, T>> Function() run,
) {
  final CurrentMember? m = member();
  if (m == null || !m.can(Permission.staffManage)) {
    return Future<Either<Failure, T>>.value(Left<Failure, T>(const NotAllowedFailure()));
  }
  return run();
}

class WatchRolesUsecase extends StreamUsecase<List<Role>, NoParams> {
  const WatchRolesUsecase({required this.repo});

  final RolesRepo repo;

  @override
  Stream<Either<Failure, List<Role>>> call({required NoParams params}) => repo.watchRoles();
}

class SaveRoleUsecase extends MainUsecase<String, SaveRoleParams> {
  const SaveRoleUsecase({required this.repo, required this.member});

  final RolesRepo repo;
  final MemberReader member;

  @override
  Future<Either<Failure, String>> call({required SaveRoleParams params}) =>
      _needsStaff(member, () => repo.saveRole(params));
}

class CopyRoleUsecase extends MainUsecase<String, CopyRoleParams> {
  const CopyRoleUsecase({required this.repo, required this.member});

  final RolesRepo repo;
  final MemberReader member;

  @override
  Future<Either<Failure, String>> call({required CopyRoleParams params}) =>
      _needsStaff(member, () => repo.copyRole(params));
}

class DeleteRoleReassignUsecase extends MainUsecase<void, DeleteRoleParams> {
  const DeleteRoleReassignUsecase({required this.repo, required this.member});

  final RolesRepo repo;
  final MemberReader member;

  @override
  Future<Either<Failure, void>> call({required DeleteRoleParams params}) =>
      _needsStaff(member, () => repo.deleteRole(params));
}

class SetMemberRoleUsecase extends MainUsecase<void, SetMemberRoleParams> {
  const SetMemberRoleUsecase({required this.repo, required this.member});

  final RolesRepo repo;
  final MemberReader member;

  @override
  Future<Either<Failure, void>> call({required SetMemberRoleParams params}) =>
      _needsStaff(member, () => repo.setMemberRole(params));
}
