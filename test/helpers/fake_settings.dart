import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/clinic_entity.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/domain/params/discard_issue_params.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/features/settings/domain/entities/storage_usage.dart';
import 'package:synapse/features/settings/domain/params/staff_params.dart';
import 'package:synapse/features/settings/domain/repo/clinic_settings_repo.dart';
import 'package:synapse/features/settings/domain/repo/staff_repo.dart';

const MemberEntity sampleSara = MemberEntity(
  id: 'sara',
  displayName: 'Sara Owner',
  signInName: 'sara',
  roleKey: RoleKey.owner,
  isActive: true,
  hasPin: true,
  mustChangePassword: false,
);
const MemberEntity sampleMona = MemberEntity(
  id: 'mona',
  displayName: 'Mona Ali',
  signInName: 'mona.ali',
  roleKey: RoleKey.receptionist,
  isActive: true,
  hasPin: true,
  mustChangePassword: false,
);

class FakeStaffRepo implements StaffRepo {
  List<MemberEntity> members = <MemberEntity>[sampleSara, sampleMona];
  Failure? fail;
  final List<String> calls = <String>[];

  Either<Failure, Unit> _result() =>
      fail == null ? const Right<Failure, Unit>(unit) : Left<Failure, Unit>(fail!);

  @override
  Stream<Either<Failure, List<MemberEntity>>> watchStaff() =>
      Stream<Either<Failure, List<MemberEntity>>>.value(
        Right<Failure, List<MemberEntity>>(members),
      );

  @override
  Future<Either<Failure, Unit>> createMember({required CreateStaffParams params}) async {
    calls.add('create:${params.signInName}:${params.roleKey.value}');
    return _result();
  }

  @override
  Future<Either<Failure, Unit>> resetPassword({required ResetPasswordParams params}) async {
    calls.add('reset:${params.memberId}');
    return _result();
  }

  @override
  Future<Either<Failure, Unit>> setDoctor({required SetMemberDoctorParams params}) async {
    calls.add('doctor:${params.memberId}:${params.doctorId}');
    return _result();
  }

  @override
  Future<Either<Failure, Unit>> setAssistsDoctor({required SetMemberDoctorParams params}) async {
    calls.add('assists:${params.memberId}:${params.doctorId}');
    return _result();
  }

  @override
  Future<Either<Failure, Unit>> setPermissions({required SetMemberPermissionsParams params}) async {
    calls.add('perms:${params.memberId}:${params.overrides.length}');
    return _result();
  }

  /// Members whose sign-in is paused (review D item 9).
  Set<String> locked = <String>{};

  @override
  Future<Either<Failure, bool>> signInLocked({required String memberId}) async =>
      Right<Failure, bool>(locked.contains(memberId));

  @override
  Future<Either<Failure, Unit>> unlockSignIn({required UnlockSignInParams params}) async {
    calls.add('unlock:${params.memberId}:${params.reason}');
    locked.remove(params.memberId);
    return _result();
  }

  @override
  Future<Either<Failure, Unit>> setActive({required SetActiveParams params}) async {
    if (!params.isActive && (params.reason ?? '').trim().isEmpty) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'reason', messageKey: 'common.validation.reason_required'),
      );
    }
    calls.add('active:${params.memberId}:${params.isActive}:${params.reason}');
    return _result();
  }

  @override
  Future<Either<Failure, Unit>> setRole({required SetRoleParams params}) async {
    calls.add('role:${params.memberId}:${params.roleKey.value}');
    return _result();
  }

  @override
  Future<Either<Failure, Unit>> setGender({required SetGenderParams params}) async {
    calls.add('gender:${params.memberId}:${params.gender?.value}');
    return _result();
  }
}

class FakeClinicRepo implements ClinicSettingsRepo {
  final List<int?> saved = <int?>[];

  @override
  Stream<Either<Failure, ClinicEntity?>> watchClinic() =>
      Stream<Either<Failure, ClinicEntity?>>.value(
        const Right<Failure, ClinicEntity?>(
          ClinicEntity(id: 'o', name: 'Nile Dental', idleLockMinutes: 5),
        ),
      );

  /// What `storageUsage` answers (a Left when null).
  StorageUsage? usage;

  @override
  Future<Either<Failure, StorageUsage>> storageUsage() async {
    final StorageUsage? u = usage;
    return u == null
        ? const Left<Failure, StorageUsage>(NeedsInternetFailure())
        : Right<Failure, StorageUsage>(u);
  }

  @override
  Future<Either<Failure, Unit>> setIdleLockMinutes({required SetIdleLockParams params}) async {
    saved.add(params.minutes);
    final int? m = params.minutes;
    if (m == null || m < 1 || m > 30) {
      return const Left<Failure, Unit>(
        ValidationFailure(
          field: 'idleMinutes',
          messageKey: 'settings.validation.idle_minutes_range',
        ),
      );
    }
    return const Right<Failure, Unit>(unit);
  }
}

class FakeSyncStatusRepo implements SyncRepo {
  @override
  Future<Either<Failure, Unit>> dismissIssues({required DismissIssuesRequest request}) async =>
      const Right<Failure, Unit>(unit);

  FakeSyncStatusRepo(this.state);

  final SyncState state;

  @override
  Stream<Either<Failure, SyncStatusEntity>> watchStatus() =>
      Stream<Either<Failure, SyncStatusEntity>>.value(
        Right<Failure, SyncStatusEntity>(SyncStatusEntity(state: state)),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
