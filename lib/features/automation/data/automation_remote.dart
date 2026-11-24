import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException, SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/automation/domain/failures/automation_failures.dart';

/// The online part of Automation, made with the working member's own session: the Edge Function `wa-templates`
/// (specs/017 server contract). Every method throws; no connection or a 20-second wait reads as
/// [NeedsInternetException].
abstract class AutomationRemote {
  /// Sends a draft or rejected template to Meta; returns its status code after Meta's first answer.
  Future<String> submit({required String memberId, required String templateId});

  /// Meta's decisions of one template, or of all the clinic's ([orgId]); returns how many were read.
  Future<int> refresh({required String memberId, String? templateId, String? orgId});

  /// Deletes a template at Meta and here.
  Future<void> delete({required String memberId, required String templateId});
}

class SupabaseAutomationRemote implements AutomationRemote {
  const SupabaseAutomationRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 20);
  static const String function = 'wa-templates';

  final MemberSessionPool pool;

  SupabaseClient _client(String memberId) {
    final SupabaseClient? c = pool.clientFor(memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    return c;
  }

  /// Network trouble of any kind is "needs the internet"; a refusal keeps its code.
  static Never _rethrow(Object e) {
    if (e is FunctionException) {
      if (e.status == 0) {
        throw const NeedsInternetException();
      }
      final Object? d = e.details;
      final Object? code = d is Map ? d['code'] : null;
      if (code == 'not_allowed' || e.status == 401 || e.status == 403) {
        throw const NotAllowedFailure();
      }
      throw AutomationRemoteFailure.of(code is String ? code : 'server_error');
    }
    final String type = e.runtimeType.toString();
    if (e is SocketException ||
        e is HttpException ||
        e is TimeoutException ||
        type == 'ClientException' ||
        type == 'HandshakeException' ||
        type == 'AuthRetryableFetchException') {
      throw const NeedsInternetException();
    }
    throw e;
  }

  Future<Map<String, dynamic>> _invoke(String memberId, Map<String, Object?> body) async {
    try {
      final dynamic data = (await _client(
        memberId,
      ).functions.invoke(function, body: body).timeout(timeout)).data;
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    } on Object catch (e) {
      _rethrow(e);
    }
  }

  @override
  Future<String> submit({required String memberId, required String templateId}) async {
    final Map<String, dynamic> r = await _invoke(memberId, <String, Object?>{
      'action': 'submit',
      'template_id': templateId,
    });
    return (r['status'] as String?) ?? 'submitted';
  }

  @override
  Future<int> refresh({required String memberId, String? templateId, String? orgId}) async {
    final Map<String, dynamic> r = await _invoke(memberId, <String, Object?>{
      'action': 'refresh',
      if (templateId != null) 'template_id': templateId else 'org_id': orgId,
    });
    return (r['updated'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<void> delete({required String memberId, required String templateId}) =>
      _invoke(memberId, <String, Object?>{'action': 'delete', 'template_id': templateId});
}
