import 'package:dartz/dartz.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';

/// Cancels a visit that was recorded in error (`cancel_visit`): online, needs `billing.void`, a reason, and no
/// live invoice. The server soft-deletes the visit and its items and writes the audit row; sync brings that back
/// and every count leaves the visit out.
class VisitCancelService with RepoExecutor {
  const VisitCancelService({required this.pool, required this.identity});

  static const Duration timeout = Duration(seconds: 15);

  final MemberSessionPool pool;
  final CurrentIdentity identity;

  /// Null when the visit was cancelled, else why not.
  Future<Failure?> cancel(String visitId, String reason) async {
    final Either<Failure, Unit> r = await execute<Unit>(() async {
      final SupabaseClient? c = pool.clientFor(identity.memberId);
      if (c == null) {
        throw const NoActiveMemberException();
      }
      await c
          .rpc('cancel_visit', params: <String, Object?>{'p_visit': visitId, 'p_reason': reason})
          .timeout(timeout);
      return unit;
    });
    return r.fold((Failure f) => f, (_) => null);
  }
}
