import 'package:supabase_flutter/supabase_flutter.dart' show FunctionResponse, SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';

/// The online-only server calls of Staff and Clinic settings, made with the session of the
/// member who is working. Every method throws; the 10-second limit becomes "needs the internet".
abstract class SettingsRemote {
  /// One `staff-admin` action (`create_member`, `reset_password`, `set_active`, `set_role`).
  Future<void> staffAction({required String memberId, required Map<String, Object?> body});

  /// `set_idle_lock_minutes`.
  Future<void> setIdleLock({required String memberId, required String orgId, required int minutes});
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
  Future<void> staffAction({required String memberId, required Map<String, Object?> body}) async {
    final FunctionResponse res = await _client(
      memberId,
    ).functions.invoke('staff-admin', body: body).timeout(timeout);
    if (res.status >= 400) {
      throw ServerCodeException(_code(res.data));
    }
  }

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
}
