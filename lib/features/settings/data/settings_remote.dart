import 'package:supabase_flutter/supabase_flutter.dart' show FunctionResponse, SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';

/// The online-only server calls of Staff and Clinic settings, made with the session of the
/// member who is working. Every method throws; the 10-second limit becomes "needs the internet".
abstract class SettingsRemote {
  /// One `staff-admin` action (`create_member`, `reset_password`, `set_active`, `set_role`).
  /// Returns the function's answer (`create_member` answers `{member_id}`).
  Future<Object?> staffAction({required String memberId, required Map<String, Object?> body});

  /// A database function called with the working member's session (review D item 9: the sign-in locks).
  Future<Object?> rpc({
    required String memberId,
    required String function,
    required Map<String, dynamic> params,
  });

  /// `set_idle_lock_minutes`.
  Future<void> setIdleLock({required String memberId, required String orgId, required int minutes});

  /// `set_clinic_rules` (specs/004): merges [patch] into the clinic's settings on the server.
  Future<void> setClinicRules({
    required String memberId,
    required String orgId,
    required Map<String, dynamic> patch,
  });
}

class SupabaseSettingsRemote implements SettingsRemote {
  const SupabaseSettingsRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 10);

  final MemberSessionPool pool;

  SupabaseClient _client(String memberId) {
    final SupabaseClient? client = pool.clientFor(memberId);
    if (client == null) {
      throw const NoActiveMemberException();
    }
    return client;
  }

  @override
  Future<Object?> staffAction({
    required String memberId,
    required Map<String, Object?> body,
  }) async {
    final FunctionResponse res = await _client(memberId).functions
        .invoke('staff-admin', body: body)
        .timeout(timeout);
    if (res.status >= 400) {
      throw ServerCodeException(_code(res.data));
    }
    return res.data;
  }

  @override
  Future<Object?> rpc({
    required String memberId,
    required String function,
    required Map<String, dynamic> params,
  }) => _client(memberId).rpc<Object?>(function, params: params).timeout(timeout);

  static String _code(Object? data) =>
      data is Map && data['code'] is String ? data['code'] as String : 'server_error';

  @override
  Future<void> setIdleLock({
    required String memberId,
    required String orgId,
    required int minutes,
  }) async {
    await _client(memberId)
        .rpc(
          'set_idle_lock_minutes',
          params: <String, dynamic>{'p_org_id': orgId, 'p_minutes': minutes},
        )
        .timeout(timeout);
  }

  @override
  Future<void> setClinicRules({
    required String memberId,
    required String orgId,
    required Map<String, dynamic> patch,
  }) async {
    await _client(memberId)
        .rpc('set_clinic_rules', params: <String, dynamic>{'p_org': orgId, 'p_patch': patch})
        .timeout(timeout);
  }
}
