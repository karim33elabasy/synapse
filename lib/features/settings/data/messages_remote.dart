import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException, SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/settings/domain/failures/messages_failures.dart';

/// The `wa-send` actions of Settings › Messages, made with the working member's session. Every
/// method throws. The function answers 404 until it is deployed: that reads as
/// [NotAvailableYetFailure].
abstract class MessagesRemote {
  Future<void> sendTest({
    required String memberId,
    required String connectionId,
    required String to,
  });

  Future<void> refreshHealth({required String memberId, required String connectionId});

  /// `meta_connect`: subscribes the app to the clinic's Page and records the Page and Instagram.
  Future<void> connectMeta({required String memberId, required String orgId});
}

class SupabaseMessagesRemote implements MessagesRemote {
  const SupabaseMessagesRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 15);
  static const String function = 'wa-send';

  final MemberSessionPool pool;

  Future<void> _call(String memberId, Map<String, Object?> body) async {
    final SupabaseClient? client = pool.clientFor(memberId);
    if (client == null) {
      throw const NoActiveMemberException();
    }
    try {
      await client.functions.invoke(function, body: body).timeout(timeout);
    } on FunctionException catch (e) {
      throw failureOf(e.status, e.details);
    }
  }

  /// A refusal of `wa-send`: 404 (no function, or no such action yet) is "not available yet".
  static Failure failureOf(int status, Object? details) {
    if (status == 404) {
      return const NotAvailableYetFailure();
    }
    final Object? code = details is Map ? details['code'] : null;
    if (code == 'meta_refused') {
      final Object? p = details is Map ? details['permission'] : null;
      return MetaRefusedFailure(permission: p is String ? p : null);
    }
    if (code == 'ads_not_connected' || code == 'no_page') {
      return const MetaNeedsAdsFailure();
    }
    if (code == 'not_allowed' || status == 401 || status == 403) {
      return const NotAllowedFailure();
    }
    return const Failure(errorMessage: 'wa_send', messageKey: 'errors.generic');
  }

  @override
  Future<void> sendTest({
    required String memberId,
    required String connectionId,
    required String to,
  }) => _call(memberId, <String, Object?>{
    'action': 'test',
    'connection_id': connectionId,
    'to': to.trim(),
  });

  @override
  Future<void> refreshHealth({required String memberId, required String connectionId}) =>
      _call(memberId, <String, Object?>{'action': 'refresh_health', 'connection_id': connectionId});

  @override
  Future<void> connectMeta({required String memberId, required String orgId}) =>
      _call(memberId, <String, Object?>{'action': 'meta_connect', 'org_id': orgId});
}
