import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';

/// The server's `account_money` view (specs/012 R9): non-cash money per account and clinic day. Online
/// only, with the session of the member who is working. Throws; the 10-second limit becomes "needs the
/// internet".
abstract class AccountMoneyRemote {
  /// Total minor units per account id on the clinic day [day] (`YYYY-MM-DD`).
  Future<Map<String, int>> totalsOn({
    required String memberId,
    required String orgId,
    required String day,
  });
}

class SupabaseAccountMoneyRemote implements AccountMoneyRemote {
  const SupabaseAccountMoneyRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 10);

  final MemberSessionPool pool;

  @override
  Future<Map<String, int>> totalsOn({
    required String memberId,
    required String orgId,
    required String day,
  }) async {
    final SupabaseClient? client = pool.clientFor(memberId);
    if (client == null) {
      throw const NoActiveMemberException();
    }
    final List<Map<String, dynamic>> rows = await client
        .from('account_money')
        .select('account_id, total_minor')
        .eq('org_id', orgId)
        .eq('day', day)
        .timeout(timeout);
    return <String, int>{
      for (final Map<String, dynamic> r in rows)
        if (r['account_id'] is String)
          r['account_id'] as String: (r['total_minor'] as num?)?.toInt() ?? 0,
    };
  }
}
