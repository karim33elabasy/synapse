import 'package:powersync/powersync.dart' show PowerSyncCredentials;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/utils/app_logger.dart';

/// Which member's session feeds the download (specs/002 research R9): the member who is working
/// now, else the one who worked last, else any other signed in on this PC with a working
/// session. With none the answer is null and the app shows "working offline".
class SyncCredentials {
  const SyncCredentials({
    required this.pool,
    required this.endpoint,
    required this.candidateMemberIds,
  });

  final MemberSessionPool pool;
  final String endpoint;

  /// Member ids in the order to try (current member first, then most recently unlocked).
  final Future<List<String>> Function() candidateMemberIds;

  Future<PowerSyncCredentials?> fetch() async {
    for (final String id in await candidateMemberIds()) {
      try {
        final String? token = await pool.accessToken(id);
        if (token != null) {
          return PowerSyncCredentials(endpoint: endpoint, token: token);
        }
      } on Object {
        // This member's session could not be refreshed (offline, or ended): try the next one.
        AppLogger.error('sync credentials: a member session could not be used');
      }
    }
    return null;
  }

  /// A member id with a session held on this PC, for calls that need any member's session.
  Future<String?> anyMemberWithSession() async {
    for (final String id in await candidateMemberIds()) {
      if (pool.clientFor(id) != null) {
        return id;
      }
    }
    return null;
  }
}
