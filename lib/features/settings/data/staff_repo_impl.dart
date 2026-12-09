import 'package:dartz/dartz.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/domain/entities/effective_permissions.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/strings/staff_strings.dart';
import 'package:synapse/features/settings/data/settings_remote.dart';
import 'package:synapse/features/settings/domain/params/staff_params.dart';
import 'package:synapse/features/settings/domain/repo/staff_repo.dart';

/// The last staff list read, per clinic, so the Users page shows it at once when opened again
/// while the live query catches up (it can be slow while sync is busy). Only the clinic signed
/// in now is kept.
final Map<String, List<MemberEntity>> _lastStaff = <String, List<MemberEntity>>{};

class StaffRepoImpl with RepoExecutor implements StaffRepo {
  const StaffRepoImpl({required this.db, required this.remote, required this.identity});

  final AppDatabase db;
  final SettingsRemote remote;
  final CurrentIdentity identity;

  @override
  Stream<Either<Failure, List<MemberEntity>>> watchStaff() async* {
    final String org = identity.orgId;
    final List<MemberEntity>? cached = _lastStaff[org];
    if (cached != null) {
      yield Right<Failure, List<MemberEntity>>(cached);
    }
    yield* _watchLive().map((Either<Failure, List<MemberEntity>> r) {
      r.fold((Failure _) {}, (List<MemberEntity> data) {
        _lastStaff
          ..clear()
          ..[org] = data;
      });
      return r;
    });
  }

  Stream<Either<Failure, List<MemberEntity>>> _watchLive() {
    return executeStream<List<MemberEntity>>(() {
      return db
          .watch(
            'SELECT m.id AS id, m.display_name AS display_name, m.sign_in_name AS sign_in_name, '
            'r.key AS role_key, m.role_id AS role_id, '
            "CASE WHEN r.key IN ('owner', 'receptionist') THEN NULL ELSE r.name END AS role_name, "
            'm.pin_set_at AS pin_set_at, '
            'm.must_change_password AS must_change, m.is_active AS is_active, m.gender AS gender, '
            'm.doctor_id AS doctor_id, m.assists_doctor_id AS assists_doctor_id, '
            'm.permission_overrides AS permission_overrides '
            'FROM ${Tables.members} m LEFT JOIN ${Tables.roles} r ON r.id = m.role_id '
            'WHERE ${SystemMember.staffOnlySql('m')} '
            'ORDER BY m.is_active DESC, m.display_name',
          )
          .map(
            (List<DbRow> rows) => rows
                .map(
                  (DbRow r) => MemberEntity(
                    id: r['id']! as String,
                    displayName: (r['display_name'] as String?) ?? '',
                    signInName: (r['sign_in_name'] as String?) ?? '',
                    roleKey: RoleKey.fromValue(r['role_key'] as String?),
                    isActive: ((r['is_active'] as int?) ?? 1) == 1,
                    hasPin: (r['pin_set_at'] as String?)?.isNotEmpty ?? false,
                    mustChangePassword: ((r['must_change'] as int?) ?? 0) == 1,
                    gender: MemberGender.fromValue(r['gender'] as String?),
                    roleId: r['role_id'] as String?,
                    roleName: r['role_name'] as String?,
                    doctorId: r['doctor_id'] as String?,
                    assistsDoctorId: r['assists_doctor_id'] as String?,
                    permissionOverrides: EffectivePermissions.parse(r['permission_overrides']),
                  ),
                )
                .toList(),
          );
    });
  }

  @override
  Future<Either<Failure, bool>> signInLocked({required String memberId}) {
    return execute<bool>(() async {
      final Object? rows = await remote.rpc(
        memberId: identity.memberId,
        function: 'member_sign_in_locks',
        params: <String, dynamic>{'p_org': identity.orgId},
      );
      return rows is List && rows.any((Object? r) => r is Map && r['member_id'] == memberId);
    });
  }

  @override
  Future<Either<Failure, Unit>> unlockSignIn({required UnlockSignInParams params}) {
    return execute<Unit>(() async {
      final String reason = params.reason.trim();
      if (reason.isEmpty || reason.length > AuthValidators.reasonMax) {
        throw const ValidationFailure(
          field: AuthFields.reason,
          messageKey: 'common.validation.reason_required',
        );
      }
      await remote.rpc(
        memberId: identity.memberId,
        function: 'unlock_member_sign_in',
        params: <String, dynamic>{'p_member': params.memberId, 'p_reason': reason},
      );
      return unit;
    });
  }

  Future<Object?> _act(Map<String, Object?> body) => remote.staffAction(
    memberId: identity.memberId,
    body: <String, Object?>{'org_id': identity.orgId, ...body},
  );

  @override
  Future<Either<Failure, Unit>> createMember({required CreateStaffParams params}) {
    return execute<Unit>(() async {
      final ValidationFailure? invalid =
          AuthValidators.displayName(params.displayName) ??
          AuthValidators.signInName(params.signInName) ??
          AuthValidators.newPassword(params.password, signInName: params.signInName);
      if (invalid != null) {
        throw invalid;
      }
      final Object? answer = await _act(<String, Object?>{
        'action': 'create_member',
        'display_name': params.displayName.trim(),
        'sign_in_name': AuthValidators.tidySignInName(params.signInName),
        'password': params.password,
        'role_key': params.serverRoleKey,
        if (params.gender != null) 'gender': params.gender!.value,
      });
      // A role the owner made (no preset key): the member is created as Reception, then moved to it.
      final String? memberId = answer is Map ? answer['member_id'] as String? : null;
      if (params.roleId != null && memberId != null) {
        await remote.rpc(
          memberId: identity.memberId,
          function: 'set_member_role',
          params: <String, dynamic>{'p_member': memberId, 'p_role': params.roleId},
        );
      }
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> resetPassword({required ResetPasswordParams params}) {
    return execute<Unit>(() async {
      final String name = await _signInNameOf(params.memberId);
      final ValidationFailure? invalid = AuthValidators.newPassword(
        params.temporaryPassword,
        signInName: name,
      );
      if (invalid != null) {
        throw invalid;
      }
      await _act(<String, Object?>{
        'action': 'reset_password',
        'member_id': params.memberId,
        'temporary_password': params.temporaryPassword,
      });
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> setActive({required SetActiveParams params}) {
    return execute<Unit>(() async {
      if (!params.isActive) {
        final ValidationFailure? invalid = AuthValidators.reason(params.reason ?? '');
        if (invalid != null) {
          throw invalid;
        }
      }
      await _act(<String, Object?>{
        'action': 'set_active',
        'member_id': params.memberId,
        'is_active': params.isActive,
        if (!params.isActive) 'reason': params.reason!.trim(),
      });
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> setRole({required SetRoleParams params}) {
    return execute<Unit>(() async {
      await _act(<String, Object?>{
        'action': 'set_role',
        'member_id': params.memberId,
        'role_key': params.roleKey.value,
      });
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> setGender({required SetGenderParams params}) {
    return execute<Unit>(() async {
      await _act(<String, Object?>{
        'action': 'set_gender',
        'member_id': params.memberId,
        'gender': params.gender?.value,
      });
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> setDoctor({required SetMemberDoctorParams params}) {
    return execute<Unit>(() async {
      await _act(<String, Object?>{
        'action': 'set_doctor',
        'member_id': params.memberId,
        'doctor_id': params.doctorId,
      });
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> setAssistsDoctor({required SetMemberDoctorParams params}) {
    return execute<Unit>(() async {
      await _act(<String, Object?>{
        'action': 'set_assists_doctor',
        'member_id': params.memberId,
        'doctor_id': params.doctorId,
      });
      return unit;
    });
  }

  /// Server refusals of `set_member_permissions` shown in the sheet in plain words.
  static const Map<String, String> _permissionCodes = <String, String>{
    'not_allowed_escalation': StaffStrings.ownPermsErrEscalation,
    'owner_protected': StaffStrings.ownPermsErrOwner,
    'own_permissions': StaffStrings.ownPermsErrOwn,
    'missing_dependency': StaffStrings.ownPermsErrDependency,
    'owner_only_permission': StaffStrings.ownPermsErrOwnerOnly,
  };

  @override
  Future<Either<Failure, Unit>> setPermissions({required SetMemberPermissionsParams params}) {
    return execute<Unit>(() async {
      try {
        await remote.rpc(
          memberId: identity.memberId,
          function: 'set_member_permissions',
          params: <String, dynamic>{
            'p_member': params.memberId,
            'p_overrides': EffectivePermissions.toJson(params.overrides),
          },
        );
      } on PostgrestException catch (e) {
        final String code = e.message.trim();
        final String? key = _permissionCodes[code];
        if (key != null) {
          throw Failure(errorMessage: code, messageKey: key);
        }
        rethrow;
      }
      return unit;
    });
  }

  Future<String> _signInNameOf(String memberId) async {
    final DbRow? row = await db.getOptional(
      'SELECT sign_in_name FROM ${Tables.members} WHERE id = ?',
      <Object?>[memberId],
    );
    return (row?['sign_in_name'] as String?) ?? '';
  }
}
