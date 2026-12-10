import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';

/// The Help switch on the server (specs/013 G2): it follows the person to every PC.
abstract class HelpRemote {
  Future<void> setMode({required String memberId, required String? mode});

  /// Counts one sign-in day; returns the member's count.
  Future<int> noteDay({required String memberId, required String day});
}

class SupabaseHelpRemote implements HelpRemote {
  const SupabaseHelpRemote({required this.pool, this.timeout = const Duration(seconds: 10)});

  final MemberSessionPool pool;
  final Duration timeout;

  SupabaseClient _client(String memberId) {
    final SupabaseClient? c = pool.clientFor(memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    return c;
  }

  @override
  Future<void> setMode({required String memberId, required String? mode}) async {
    await _client(memberId)
        .rpc('set_my_help', params: <String, dynamic>{'p_mode': mode})
        .timeout(timeout);
  }

  @override
  Future<int> noteDay({required String memberId, required String day}) async {
    final Object? r = await _client(memberId)
        .rpc('note_help_day', params: <String, dynamic>{'p_day': day})
        .timeout(timeout);
    return r is num ? r.toInt() : 0;
  }
}
