import 'package:dartz/dartz.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/member_sessions_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/my_panel/domain/my_panel_repo.dart';
import 'package:synapse/features/my_panel/domain/my_profile.dart';

class MyPanelRepoImpl with RepoExecutor implements MyPanelRepo {
  const MyPanelRepoImpl({required this.db, required this.pool});

  static const Duration timeout = Duration(seconds: 10);

  final AppDatabase db;
  final MemberSessionPool pool;

  @override
  Stream<Either<Failure, MyProfile?>> watchProfile({required String memberId}) {
    return executeStream<MyProfile?>(() {
      return db
          .watch(
            'SELECT s.id AS id, '
            'COALESCE(m.display_name, s.${MemberSessionsCols.displayName}) AS display_name, '
            'COALESCE(m.sign_in_name, s.${MemberSessionsCols.signInName}) AS sign_in_name, '
            'COALESCE(r.key, s.${MemberSessionsCols.roleKey}) AS role_key, '
            "CASE WHEN r.key IN ('owner', 'receptionist') THEN NULL ELSE r.name END AS role_name, "
            'COALESCE(m.gender, s.${MemberSessionsCols.gender}) AS gender '
            'FROM ${Tables.memberSessions} s '
            'LEFT JOIN ${Tables.members} m ON m.id = s.id '
            'LEFT JOIN ${Tables.roles} r ON r.id = m.role_id '
            'WHERE s.id = ?',
            parameters: <Object?>[memberId],
          )
          .map((List<DbRow> rows) {
            if (rows.isEmpty) {
              return null;
            }
            final DbRow r = rows.first;
            return MyProfile(
              memberId: memberId,
              displayName: (r['display_name'] as String?) ?? '',
              signInName: (r['sign_in_name'] as String?) ?? '',
              roleKey: RoleKey.fromValue(r['role_key'] as String?),
              roleName: r['role_name'] as String?,
              gender: MemberGender.fromValue(r['gender'] as String?),
            );
          });
    });
  }

  @override
  Future<Either<Failure, Unit>> setMyGender({required SetMyGenderParams params}) {
    return execute<Unit>(() async {
      final SupabaseClient? client = pool.clientFor(params.memberId);
      if (client == null) {
        throw const NoActiveMemberException();
      }
      await client
          .rpc('set_my_gender', params: <String, dynamic>{'p_gender': params.gender.value})
          .timeout(timeout);
      await db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal(
          'UPDATE ${Tables.memberSessions} SET ${MemberSessionsCols.gender} = ? WHERE id = ?',
          <Object?>[params.gender.value, params.memberId],
        );
      });
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> setMyLanguage({required SetMyLanguageParams params}) {
    return execute<Unit>(() async {
      final SupabaseClient? client = pool.clientFor(params.memberId);
      if (client == null) {
        throw const NoActiveMemberException();
      }
      await client
          .rpc('set_my_language', params: <String, dynamic>{'p_language': params.tag})
          .timeout(timeout);
      await db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal(
          'UPDATE ${Tables.memberSessions} SET ${MemberSessionsCols.locale} = ? WHERE id = ?',
          <Object?>[params.tag, params.memberId],
        );
      });
      return unit;
    });
  }
}
