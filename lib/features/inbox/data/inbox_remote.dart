import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException, SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/failures/inbox_failures.dart';

/// The online part of the Inbox, made with the working member's own session: `wa-send` (reply,
/// resend, media) and a few database functions. Every method throws; no connection or a 15-second
/// wait reads as [NeedsInternetException].
abstract class InboxRemote {
  /// Sends a reply; returns the message state (`sent`, or the state a retry found).
  Future<String> reply({
    required String memberId,
    required String conversationId,
    required String clientId,
    required String text,
    String? templateId,
  });

  /// Sends an approved template through `wa-templates` (specs/017 FR-023); returns the message state.
  Future<String> sendTemplate({
    required String memberId,
    required String conversationId,
    required String clientId,
    required String templateId,
    required Map<String, String> values,
  });

  Future<String> resend({
    required String memberId,
    required String messageId,
    required String clientId,
  });

  Future<MediaFile> media({required String memberId, required String messageId});

  /// Rows of `messages` older than [before], newest first.
  Future<List<Map<String, Object?>>> messagesBefore({
    required String memberId,
    required String conversationId,
    required DateTime before,
    int limit = 50,
  });

  /// [reason] is kept in the clinic's audit trail (`p_reason`, sent only when given).
  Future<void> setDoNotMessage({
    required String memberId,
    required String contactId,
    required bool value,
    String? reason,
  });

  /// "WhatsApp on this number" set by hand: `unknown`, `confirmed` or `none` (`set_wa_state`).
  Future<void> setWaState({
    required String memberId,
    required String contactId,
    required String state,
  });

  Future<void> answerPendingPhone({
    required String memberId,
    required String conversationId,
    required bool yes,
  });

  Future<void> attachConversation({
    required String memberId,
    required String conversationId,
    String? contactId,
  });
}

class SupabaseInboxRemote implements InboxRemote {
  const SupabaseInboxRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 15);
  static const String function = 'wa-send';

  /// Templates (specs/017): `send_template`.
  static const String templatesFunction = 'wa-templates';

  final MemberSessionPool pool;

  SupabaseClient _client(String memberId) {
    final SupabaseClient? c = pool.clientFor(memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    return c;
  }

  /// Network trouble of any kind is "needs the internet"; anything else keeps its own type.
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
      if (code == 'gone' || e.status == 410) {
        throw const MediaGoneFailure();
      }
      throw InboxSendFailure.of(code is String ? code : 'server_error');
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

  Future<Map<String, dynamic>> _invoke(
    String memberId,
    Map<String, Object?> body, {
    String function = SupabaseInboxRemote.function,
  }) async {
    try {
      final dynamic data = (await _client(
        memberId,
      ).functions.invoke(function, body: body).timeout(timeout)).data;
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    } on Object catch (e) {
      _rethrow(e);
    }
  }

  Future<dynamic> _rpc(String memberId, String fn, Map<String, Object?> params) async {
    try {
      return await _client(memberId).rpc(fn, params: params).timeout(timeout);
    } on Object catch (e) {
      _rethrow(e);
    }
  }

  @override
  Future<String> reply({
    required String memberId,
    required String conversationId,
    required String clientId,
    required String text,
    String? templateId,
  }) async {
    final Map<String, dynamic> r = await _invoke(memberId, <String, Object?>{
      'action': 'reply',
      'conversation_id': conversationId,
      'client_id': clientId,
      'text': text,
      'template_id': ?templateId,
    });
    return (r['state'] as String?) ?? 'sent';
  }

  @override
  Future<String> sendTemplate({
    required String memberId,
    required String conversationId,
    required String clientId,
    required String templateId,
    required Map<String, String> values,
  }) async {
    final Map<String, dynamic> r = await _invoke(memberId, <String, Object?>{
      'action': 'send_template',
      'conversation_id': conversationId,
      'client_id': clientId,
      'template_id': templateId,
      'values': values,
    }, function: templatesFunction);
    return (r['state'] as String?) ?? 'sent';
  }

  @override
  Future<String> resend({
    required String memberId,
    required String messageId,
    required String clientId,
  }) async {
    final Map<String, dynamic> r = await _invoke(memberId, <String, Object?>{
      'action': 'resend',
      'message_id': messageId,
      'client_id': clientId,
    });
    return (r['state'] as String?) ?? 'sent';
  }

  /// The function streams the file with its own type (an image, audio…), which the functions
  /// client cannot hand back as bytes, so this one call is made directly.
  @override
  Future<MediaFile> media({required String memberId, required String messageId}) async {
    final String? token = _client(memberId).auth.currentSession?.accessToken;
    if (token == null) {
      throw const NoActiveMemberException();
    }
    final HttpClient http = HttpClient()..connectionTimeout = timeout;
    try {
      final HttpClientRequest req = await http
          .postUrl(Uri.parse('${pool.supabaseUrl}/functions/v1/$function'))
          .timeout(timeout);
      req.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $token')
        ..set('apikey', pool.supabaseAnonKey)
        ..contentType = ContentType.json;
      req.write(jsonEncode(<String, Object?>{'action': 'media_url', 'message_id': messageId}));
      final HttpClientResponse res = await req.close().timeout(timeout);
      final Uint8List bytes = await _collect(res);
      if (res.statusCode == 410) {
        throw const MediaGoneFailure();
      }
      if (res.statusCode == 401 || res.statusCode == 403) {
        throw const NotAllowedFailure();
      }
      if (res.statusCode != 200) {
        throw const InboxSendFailure(
          code: 'media_failed',
          messageKey: InboxStrings.messageMediaFailed,
        );
      }
      return MediaFile(
        bytes: bytes,
        mime: res.headers.contentType?.mimeType ?? 'application/octet-stream',
      );
    } on Failure {
      rethrow;
    } on Object catch (e) {
      _rethrow(e);
    } finally {
      http.close(force: true);
    }
  }

  static Future<Uint8List> _collect(HttpClientResponse res) async {
    final BytesBuilder b = BytesBuilder(copy: false);
    await for (final List<int> chunk in res.timeout(const Duration(seconds: 60))) {
      b.add(chunk);
    }
    return b.takeBytes();
  }

  @override
  Future<List<Map<String, Object?>>> messagesBefore({
    required String memberId,
    required String conversationId,
    required DateTime before,
    int limit = 50,
  }) async {
    final dynamic rows = await _rpc(memberId, 'messages_before', <String, Object?>{
      'p_conversation': conversationId,
      'p_before': before.toUtc().toIso8601String(),
      'p_limit': limit,
    });
    if (rows is! List) {
      return const <Map<String, Object?>>[];
    }
    return <Map<String, Object?>>[
      for (final dynamic r in rows)
        if (r is Map)
          <String, Object?>{
            for (final MapEntry<dynamic, dynamic> e in r.entries) '${e.key}': e.value,
          },
    ];
  }

  @override
  Future<void> setDoNotMessage({
    required String memberId,
    required String contactId,
    required bool value,
    String? reason,
  }) => _rpc(memberId, 'set_do_not_message', <String, Object?>{
    'p_contact': contactId,
    'p_value': value,
    if (reason != null && reason.trim().isNotEmpty) 'p_reason': reason.trim(),
  });

  @override
  Future<void> setWaState({
    required String memberId,
    required String contactId,
    required String state,
  }) => _rpc(memberId, 'set_wa_state', <String, Object?>{'p_contact': contactId, 'p_state': state});

  @override
  Future<void> answerPendingPhone({
    required String memberId,
    required String conversationId,
    required bool yes,
  }) => _rpc(memberId, 'answer_pending_phone', <String, Object?>{
    'p_conversation': conversationId,
    'p_answer': yes ? 'yes' : 'no',
  });

  @override
  Future<void> attachConversation({
    required String memberId,
    required String conversationId,
    String? contactId,
  }) => _rpc(memberId, 'attach_conversation', <String, Object?>{
    'p_conversation': conversationId,
    'p_contact': contactId,
  });
}
