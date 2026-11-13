import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';

/// The online-only server calls of the money screens, made with the session of the member who is
/// working. Every method throws; the 10-second limit becomes "needs the internet".
abstract class BillingRemote {
  /// `set_role_money` (specs/005 research R15).
  Future<void> setRoleMoney({
    required String memberId,
    required String roleId,
    required Map<String, Object?> patch,
  });

  /// `decide_review_flag`: the owner's decision on a "To review" item.
  Future<void> decideReviewFlag({
    required String memberId,
    required String flagId,
    required String decision,
    String? reason,
    String? reversingEntity,
    String? reversingId,
  });
}

class SupabaseBillingRemote implements BillingRemote {
  const SupabaseBillingRemote({required this.pool});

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
  Future<void> setRoleMoney({
    required String memberId,
    required String roleId,
    required Map<String, Object?> patch,
  }) async {
    await _client(memberId)
        .rpc('set_role_money', params: <String, dynamic>{'p_role': roleId, 'p_patch': patch})
        .timeout(timeout);
  }

  @override
  Future<void> decideReviewFlag({
    required String memberId,
    required String flagId,
    required String decision,
    String? reason,
    String? reversingEntity,
    String? reversingId,
  }) async {
    await _client(memberId)
        .rpc(
          'decide_review_flag',
          params: <String, dynamic>{
            'p_id': flagId,
            'p_decision': decision,
            'p_reason': reason,
            'p_reversing_entity': reversingEntity,
            'p_reversing_id': reversingId,
          },
        )
        .timeout(timeout);
  }
}
