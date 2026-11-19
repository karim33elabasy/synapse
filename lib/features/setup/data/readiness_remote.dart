import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';

/// One row of `staff_readiness()` (specs/012 server contract).
class ReadinessRow {
  const ReadinessRow({required this.memberId, required this.ready, this.firstDeviceAt});

  final String memberId;
  final bool ready;
  final DateTime? firstDeviceAt;

  static ReadinessRow? fromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Object? id = raw['member_id'];
    if (id is! String || id.isEmpty) {
      return null;
    }
    final Object? at = raw['first_device_at'];
    return ReadinessRow(
      memberId: id,
      ready: raw['ready'] == true,
      firstDeviceAt: at is String ? DateTime.tryParse(at)?.toUtc() : null,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'member_id': memberId,
    'ready': ready,
    'first_device_at': firstDeviceAt?.toUtc().toIso8601String(),
  };
}

/// The online-only readiness call, made with the session of the member who is working. It throws;
/// the 10-second limit becomes "needs the internet".
abstract class ReadinessRemote {
  Future<List<ReadinessRow>> staffReadiness({required String memberId});
}

class SupabaseReadinessRemote implements ReadinessRemote {
  const SupabaseReadinessRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 10);

  final MemberSessionPool pool;

  @override
  Future<List<ReadinessRow>> staffReadiness({required String memberId}) async {
    final SupabaseClient? client = pool.clientFor(memberId);
    if (client == null) {
      throw const NoActiveMemberException();
    }
    final Object? data = await client.rpc<Object?>('staff_readiness').timeout(timeout);
    if (data is! List) {
      return const <ReadinessRow>[];
    }
    return <ReadinessRow>[for (final Object? r in data) ?ReadinessRow.fromJson(r)];
  }
}
