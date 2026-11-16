import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';

/// The online-only role calls (specs/007 contracts). Each throws; the repo maps the error.
abstract class RolesRemote {
  Future<void> saveRole({
    required String memberId,
    required String id,
    required String name,
    required List<String> permissions,
    required Map<String, Object?> limits,
  });

  Future<void> copyRole({
    required String memberId,
    required String sourceId,
    required String newId,
    required String name,
  });

  Future<void> deleteRole({
    required String memberId,
    required String roleId,
    String? replacementId,
  });

  Future<void> setMemberRole({
    required String memberId,
    required String targetMemberId,
    required String roleId,
  });
}

class SupabaseRolesRemote implements RolesRemote {
  const SupabaseRolesRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 10);

  final MemberSessionPool pool;

  SupabaseClient _client(String memberId) {
    final SupabaseClient? c = pool.clientFor(memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    return c;
  }

  @override
  Future<void> saveRole({
    required String memberId,
    required String id,
    required String name,
    required List<String> permissions,
    required Map<String, Object?> limits,
  }) async {
    await _client(memberId)
        .rpc(
          'save_role',
          params: <String, dynamic>{
            'p_id': id,
            'p_name': name,
            'p_permissions': permissions,
            'p_limits': limits,
          },
        )
        .timeout(timeout);
  }

  @override
  Future<void> copyRole({
    required String memberId,
    required String sourceId,
    required String newId,
    required String name,
  }) async {
    await _client(memberId)
        .rpc(
          'copy_role',
          params: <String, dynamic>{'p_source': sourceId, 'p_new_id': newId, 'p_name': name},
        )
        .timeout(timeout);
  }

  @override
  Future<void> deleteRole({
    required String memberId,
    required String roleId,
    String? replacementId,
  }) async {
    await _client(memberId)
        .rpc(
          'delete_role_reassign',
          params: <String, dynamic>{'p_role': roleId, 'p_replacement': replacementId},
        )
        .timeout(timeout);
  }

  @override
  Future<void> setMemberRole({
    required String memberId,
    required String targetMemberId,
    required String roleId,
  }) async {
    await _client(memberId)
        .rpc(
          'set_member_role',
          params: <String, dynamic>{'p_member': targetMemberId, 'p_role': roleId},
        )
        .timeout(timeout);
  }
}
