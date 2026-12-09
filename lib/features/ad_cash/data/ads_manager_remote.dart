import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException, SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';

/// The `meta-ads` Edge Function's clinic entry (specs/029, actions `my_*`), called with the working member's
/// session. Throws [NeedsInternetException] when the server cannot be reached and [ServerCodeException] with the
/// server's short code on a refusal. No token ever comes back.
abstract class AdsManagerRemote {
  Future<Map<String, dynamic>> call({
    required String memberId,
    required String orgId,
    required String action,
    Map<String, Object?> args,
    Duration? timeout,
  });
}

class SupabaseAdsManagerRemote implements AdsManagerRemote {
  const SupabaseAdsManagerRemote({required this.pool});

  static const String function = 'meta-ads';
  static const Duration defaultTimeout = Duration(seconds: 25);

  final MemberSessionPool pool;

  @override
  Future<Map<String, dynamic>> call({
    required String memberId,
    required String orgId,
    required String action,
    Map<String, Object?> args = const <String, Object?>{},
    Duration? timeout,
  }) async {
    final SupabaseClient? client = pool.clientFor(memberId);
    if (client == null) {
      throw const NoActiveMemberException();
    }
    try {
      final dynamic data =
          (await client.functions
                  .invoke(
                    function,
                    body: <String, Object?>{'action': action, 'org_id': orgId, ...args},
                  )
                  .timeout(timeout ?? defaultTimeout))
              .data;
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    } on FunctionException catch (e) {
      if (e.status == 0) {
        throw const NeedsInternetException();
      }
      final Object? d = e.details;
      final Object? code = d is Map ? d['code'] : null;
      throw ServerCodeException(code is String ? code : 'server_error');
    } on TimeoutException {
      throw const NeedsInternetException();
    } on Object catch (e) {
      final String type = e.runtimeType.toString();
      if (type == 'ClientException' ||
          type == 'SocketException' ||
          type == 'HttpException' ||
          type == 'HandshakeException' ||
          type == 'AuthRetryableFetchException') {
        throw const NeedsInternetException();
      }
      rethrow;
    }
  }
}
