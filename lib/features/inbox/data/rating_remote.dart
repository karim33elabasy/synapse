import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException, SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/inbox/domain/failures/inbox_failures.dart';

/// **Rate now** (specs/017 FR-049): `ai-rate` with the working member's own session. The server checks `inbox.view`
/// and the clinic's daily limit. Throws; no connection reads as [NeedsInternetException].
abstract class RatingRemote {
  /// True when the rating finished; false when it goes on in the background ("still running").
  Future<bool> rateNow({required String memberId, required String conversationId});
}

class SupabaseRatingRemote implements RatingRemote {
  const SupabaseRatingRemote({required this.pool});

  static const String function = 'ai-rate';

  /// The function answers within 50 seconds; a little more for the network.
  static const Duration timeout = Duration(seconds: 60);

  final MemberSessionPool pool;

  @override
  Future<bool> rateNow({required String memberId, required String conversationId}) async {
    final SupabaseClient? c = pool.clientFor(memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    try {
      final dynamic data =
          (await c.functions
                  .invoke(
                    function,
                    body: <String, Object?>{
                      'action': 'rate_now',
                      'conversation_id': conversationId,
                    },
                  )
                  .timeout(timeout))
              .data;
      return !(data is Map && data['code'] == 'still_running');
    } on FunctionException catch (e) {
      if (e.status == 0) {
        throw const NeedsInternetException();
      }
      final Object? d = e.details;
      final Object? code = d is Map ? d['code'] : null;
      if (code == 'not_allowed' || e.status == 401 || e.status == 403) {
        throw const NotAllowedFailure();
      }
      throw RateNowFailure.of(code is String ? code : 'server_error');
    } on Object catch (e) {
      final String type = e.runtimeType.toString();
      if (e is SocketException ||
          e is HttpException ||
          e is TimeoutException ||
          type == 'ClientException' ||
          type == 'HandshakeException' ||
          type == 'AuthRetryableFetchException') {
        throw const NeedsInternetException();
      }
      rethrow;
    }
  }
}
