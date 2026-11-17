import 'package:dartz/dartz.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_mapper.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/region/policy_resolver.dart';
import 'package:synapse/core/region/policy_sql.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/usecases/combine_latest.dart';

/// The online call that writes one policy value (`set_booking_policy`). Returns rows changed.
abstract class PolicyRemote {
  Future<int> setPolicy({required String memberId, required Map<String, Object?> params});

  /// `set_booking_policy_branches`: one value in several branches, all or none.
  Future<int> setPolicyBranches({required String memberId, required Map<String, Object?> params});
}

class SupabasePolicyRemote implements PolicyRemote {
  const SupabasePolicyRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 10);

  final MemberSessionPool pool;

  @override
  Future<int> setPolicy({required String memberId, required Map<String, Object?> params}) =>
      _call('set_booking_policy', memberId, params);

  @override
  Future<int> setPolicyBranches({required String memberId, required Map<String, Object?> params}) =>
      _call('set_booking_policy_branches', memberId, params);

  Future<int> _call(String fn, String memberId, Map<String, Object?> params) async {
    final SupabaseClient? client = pool.clientFor(memberId);
    if (client == null) {
      throw const NoActiveMemberException();
    }
    final Object? res = await client.rpc(fn, params: params).timeout(timeout);
    return res is Map && res['changed'] is num ? (res['changed'] as num).toInt() : 0;
  }
}

class PolicyRepositoryImpl implements PolicyRepository {
  const PolicyRepositoryImpl({required this.db, required this.remote, required this.identity});

  final AppDatabase db;
  final PolicyRemote remote;
  final CurrentIdentity identity;

  @override
  Stream<List<PolicyRow>> watchRows() =>
      db.watch(PolicySql.rows).map((List<DbRow> rows) => rows.map(PolicySql.row).toList());

  @override
  Stream<BookingSettings> watchFor({required String? branchId, required String doctorId}) {
    return combineLatest2(
      db.watch(PolicySql.rows),
      db.watch(PolicySql.doctorDepartment, parameters: <Object?>[doctorId]),
      (List<DbRow> rows, List<DbRow> dep) => const PolicyResolver().resolve(
        rows: rows.map(PolicySql.row).toList(),
        branchId: branchId,
        doctorId: doctorId,
        departmentId: dep.isEmpty ? null : dep.first['department_id'] as String?,
      ),
    );
  }

  @override
  Future<Either<Failure, int>> set({
    required PolicyLevel level,
    String? branchId,
    String? departmentId,
    String? doctorId,
    required PolicyKey key,
    required Object? value,
    ApplyDown applyDown = ApplyDown.none,
    List<String>? applyIds,
  }) {
    return _guard(
      () => remote.setPolicy(
        memberId: identity.memberId,
        params: <String, Object?>{
          'p_org': identity.orgId,
          'p_level': level.wire,
          'p_branch': branchId,
          'p_department': departmentId,
          'p_doctor': doctorId,
          'p_key': key.wire,
          'p_value': value,
          'p_apply_down': applyDown.wire,
          'p_apply_ids': applyIds,
        },
      ),
    );
  }

  @override
  Future<Either<Failure, int>> setForBranches({
    required List<String> branchIds,
    required PolicyKey key,
    required Object? value,
    ApplyDown applyDown = ApplyDown.none,
  }) {
    return _guard(
      () => remote.setPolicyBranches(
        memberId: identity.memberId,
        params: <String, Object?>{
          'p_org': identity.orgId,
          'p_branches': branchIds,
          'p_key': key.wire,
          'p_value': value,
          'p_apply_down': applyDown.wire,
        },
      ),
    );
  }

  Future<Either<Failure, int>> _guard(Future<int> Function() call) async {
    try {
      return Right<Failure, int>(await call());
    } catch (e, trace) {
      final Failure f = FailureMapper.map(e, trace);
      return Left<Failure, int>(
        f is NeedsInternetFailure
            ? const Failure(
                errorMessage: 'needs_internet',
                messageKey: DeskStrings.deskOfflinePolicy,
              )
            : f,
      );
    }
  }
}
