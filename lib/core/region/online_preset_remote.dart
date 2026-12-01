import 'package:dartz/dartz.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_mapper.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/online_booking.dart';
import 'package:synapse/core/strings/desk_strings.dart';

/// Applies one online-booking preset at one level in one call (`apply_online_preset`, online only,
/// `booking.online_settings`). The new values arrive through the synced policy rows.
abstract class OnlinePresetRemote {
  /// Returns how many stored values changed.
  Future<Either<Failure, int>> apply({
    required PolicyLevel level,
    String? branchId,
    String? departmentId,
    String? doctorId,
    required OnlinePreset preset,
  });
}

class SupabaseOnlinePresetRemote implements OnlinePresetRemote {
  const SupabaseOnlinePresetRemote({required this.pool, required this.identity});

  static const Duration timeout = Duration(seconds: 10);

  final MemberSessionPool pool;
  final CurrentIdentity identity;

  @override
  Future<Either<Failure, int>> apply({
    required PolicyLevel level,
    String? branchId,
    String? departmentId,
    String? doctorId,
    required OnlinePreset preset,
  }) async {
    try {
      final SupabaseClient? client = pool.clientFor(identity.memberId);
      if (client == null) {
        throw const NoActiveMemberException();
      }
      final Object? res = await client
          .rpc(
            'apply_online_preset',
            params: <String, Object?>{
              'p_org': identity.orgId,
              'p_level': level.wire,
              'p_branch': branchId,
              'p_department': departmentId,
              'p_doctor': doctorId,
              'p_preset': preset.wire,
            },
          )
          .timeout(timeout);
      return Right<Failure, int>(
        res is Map && res['changed'] is num ? (res['changed'] as num).toInt() : 0,
      );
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
