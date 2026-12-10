import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart'
    show FunctionException, PostgrestException, SupabaseClient;
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';

/// A refusal of the AI agent / Meta platform calls, with the server's plain code
/// (`not_configured`, `ai_no_key`, `limit_reached`, `asset_in_use`, `too_large`, ...).
class AiAgentFailure extends Failure {
  const AiAgentFailure(this.code)
    : super(errorMessage: 'ai_agent', messageKey: 'ai_agent.error.generic');

  final String code;

  /// The translation key of [code]; unknown codes read as the generic message.
  String get key => _known.contains(code) ? 'ai_agent.error.$code' : 'ai_agent.error.generic';

  static const Set<String> _known = <String>{
    'not_configured',
    'ai_no_key',
    'limit_reached',
    'limited',
    'asset_in_use',
    'too_large',
    'invalid_input',
    'not_allowed',
    'offline',
    'ai_provider_down',
    'already_done',
    'window_closed',
    'token_expired',
    'permission_missing',
    'rate_limited',
    'shortcut_taken',
  };
}

/// Everything online of Settings › AI agent, Settings › Channels and the Comments page, made with
/// the working member's own session (specs/028). The tables are read through RLS; every write goes
/// through a database function or an Edge Function that checks the member again.
class AiAgentRemote {
  AiAgentRemote({required this.pool, required this.identity});

  static const Duration timeout = Duration(seconds: 20);
  static const Duration slow = Duration(seconds: 90);

  final MemberSessionPool pool;
  final CurrentIdentity identity;

  String get orgId => identity.orgId;

  SupabaseClient get _c {
    final SupabaseClient? c = pool.clientFor(identity.memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    return c;
  }

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on FunctionException catch (e) {
      final Object? d = e.details;
      Object? code = d is Map ? d['code'] : null;
      if (code == null && d is String) {
        try {
          final Object? j = jsonDecode(d);
          code = j is Map ? j['code'] : null;
        } on FormatException {
          code = null;
        }
      }
      if (e.status == 0) {
        throw const AiAgentFailure('offline');
      }
      if (e.status == 401 || e.status == 403) {
        throw const AiAgentFailure('not_allowed');
      }
      throw AiAgentFailure(code is String ? code : 'generic');
    } on PostgrestException catch (e) {
      final String m = e.message;
      final String code = RegExp('^[a-z_]+').stringMatch(m) ?? 'generic';
      throw AiAgentFailure(code);
    } on TimeoutException {
      throw const AiAgentFailure('offline');
    } on AiAgentFailure {
      rethrow;
    } catch (e) {
      final String type = e.runtimeType.toString();
      if (type.contains('Socket') ||
          type.contains('ClientException') ||
          type.contains('Http') ||
          type.contains('Handshake') ||
          type.contains('AuthRetryableFetch')) {
        throw const AiAgentFailure('offline');
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _fn(String name, Map<String, Object?> body, {Duration? wait}) =>
      _guard(() async {
        final dynamic r = await _c.functions
            .invoke(name, body: body)
            .timeout(wait ?? timeout)
            .then((dynamic x) => x.data);
        return r is Map<String, dynamic> ? r : <String, dynamic>{};
      });

  Future<dynamic> _rpc(String name, Map<String, Object?> params) =>
      _guard(() => _c.rpc(name, params: params).timeout(timeout));

  Future<List<Map<String, dynamic>>> _rows(Future<dynamic> Function(SupabaseClient c) q) =>
      _guard(() async {
        final dynamic r = await q(_c).timeout(timeout);
        return (r as List<dynamic>).cast<Map<String, dynamic>>();
      });

  // ── AI agent settings ──────────────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>?> settings() async {
    final List<Map<String, dynamic>> r = await _rows(
      (SupabaseClient c) => c.from('ai_agent_settings').select().eq('org_id', orgId).limit(1),
    );
    return r.isEmpty ? null : r.first;
  }

  Future<void> saveSettings(Map<String, Object?> patch) =>
      _rpc('ai_agent_settings_save', <String, Object?>{'p_org': orgId, 'p': patch});

  Future<Map<String, dynamic>> usage() async {
    final dynamic r = await _rpc('ai_agent_usage_now', <String, Object?>{'p_org': orgId});
    return r is Map<String, dynamic> ? r : <String, dynamic>{};
  }

  /// One turn of the test chat: nothing is sent to Meta and nothing is booked.
  Future<Map<String, dynamic>> test(List<Map<String, String>> turns) => _fn(
    'ai-agent',
    <String, Object?>{'action': 'test', 'org_id': orgId, 'messages': turns},
    wait: slow,
  );

  // ── Knowledge base ─────────────────────────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> knowledge() => _rows(
    (SupabaseClient c) => c
        .from('ai_kb_documents')
        .select('id, kind, title, body, file_name, bytes, status, error, chunk_count, updated_at')
        .eq('org_id', orgId)
        .isFilter('deleted_at', null)
        .order('updated_at', ascending: false),
  );

  Future<void> saveNote({
    String? id,
    required String kind,
    required String title,
    required String body,
  }) => _rpc('ai_kb_save', <String, Object?>{
    'p_id': id,
    'p_org': orgId,
    'p_kind': kind,
    'p_title': title,
    'p_body': body,
  });

  Future<void> deleteKnowledge(String id) => _rpc('ai_kb_delete', <String, Object?>{'p_id': id});

  Future<String> uploadFile({required String name, required Uint8List bytes, String? title}) async {
    final Map<String, dynamic> r = await _fn('ai-agent', <String, Object?>{
      'action': 'kb_file',
      'org_id': orgId,
      'file_name': name,
      'title': title ?? name,
      'data': base64Encode(bytes),
    }, wait: slow);
    return (r['state'] as String?) ?? 'failed';
  }

  // ── Channels (Meta connect) ────────────────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> connections() => _rows(
    (SupabaseClient c) => c
        .from('channel_connections')
        .select(
          'id, channel, status, provider, display_phone, asset_name, verified_name, quality, '
          'messaging_limit, broken_reason, token_expires_at, webhook_subscribed_at, webhook_last_at, '
          'last_error, connected_at, checked_at',
        )
        .eq('org_id', orgId)
        .isFilter('deleted_at', null),
  );

  Future<List<Map<String, dynamic>>> errors() => _rows(
    (SupabaseClient c) => c
        .from('channel_errors')
        .select('id, kind, code, detail, count, last_at')
        .eq('org_id', orgId)
        .isFilter('resolved_at', null)
        .order('last_at', ascending: false)
        .limit(30),
  );

  Future<void> dismissError(String id) =>
      _rpc('channel_error_dismiss', <String, Object?>{'p_id': id});

  /// Starts a connect session; returns the address the browser opens.
  Future<String> connectStart() async {
    final Map<String, dynamic> r = await _fn('meta-connect', <String, Object?>{
      'action': 'start',
      'org_id': orgId,
    });
    final Object? url = r['url'];
    if (url is! String || !url.startsWith('https://')) {
      throw const AiAgentFailure('generic');
    }
    return url;
  }

  Future<Map<String, dynamic>?> connectStatus() async {
    final Map<String, dynamic> r = await _fn('meta-connect', <String, Object?>{
      'action': 'status',
      'org_id': orgId,
    });
    final Object? s = r['session'];
    return s is Map<String, dynamic> ? s : null;
  }

  /// After the owner saw the names the connect page found: attaches them to this clinic (specs/028 H2). Only the
  /// member who started the connection can confirm it, inside 15 minutes.
  Future<Map<String, dynamic>> connectConfirm(String sessionId) => _fn(
    'meta-connect',
    <String, Object?>{'action': 'confirm', 'org_id': orgId, 'session_id': sessionId},
    wait: slow,
  );

  Future<void> connectCancel(String sessionId) => _fn('meta-connect', <String, Object?>{
    'action': 'cancel',
    'org_id': orgId,
    'session_id': sessionId,
  });

  Future<void> checkHealth() =>
      _fn('meta-connect', <String, Object?>{'action': 'health', 'org_id': orgId}, wait: slow);

  Future<void> disconnect(List<String> channels, String reason) =>
      _fn('meta-connect', <String, Object?>{
        'action': 'disconnect',
        'org_id': orgId,
        'channels': channels,
        'reason': reason,
      });

  // ── Inbox: the AI's state in one conversation ──────────────────────────────────────────────
  /// { ai_state, ai_paused_until, ai_handover_reason } or null when the agent is not on. Read through
  /// `inbox_team` (inbox.view), so a receptionist without the settings permission still sees the strip.
  Future<Map<String, dynamic>?> aiState(String conversationId) async {
    final Map<String, dynamic> t = await team(conversationId);
    final Object? ai = t['ai'];
    if (ai is! Map<String, dynamic>) {
      return null;
    }
    return <String, dynamic>{
      'ai_state': ai['state'],
      'ai_paused_until': ai['paused_until'],
      'ai_handover_reason': ai['reason'],
    };
  }

  /// The clinic's approved WhatsApp templates (the follow-up after the 24 h window).
  Future<List<Map<String, dynamic>>> approvedTemplates() => _rows(
    (SupabaseClient c) => c
        .from('message_templates')
        .select('id, key, name_ar, name_en')
        .eq('org_id', orgId)
        .eq('kind', 'template')
        .eq('status', 'approved')
        .isFilter('deleted_at', null)
        .order('key')
        .limit(100),
  );

  // ── Inbox: team tools in one conversation (specs/028 round 2) ─────────────────────────────
  /// { me, assignee, members[], notes[], ai, window_ends_at, contact, people[], claim } in one call.
  Future<Map<String, dynamic>> team(String conversationId) async {
    final dynamic r = await _rpc('inbox_team', <String, Object?>{'p_conversation': conversationId});
    return r is Map<String, dynamic> ? r : <String, dynamic>{};
  }

  Future<void> assign(String conversationId, String? memberId) => _rpc(
    'inbox_assign',
    <String, Object?>{'p_conversation': conversationId, 'p_member': memberId},
  );

  Future<void> addNote(String conversationId, String body) => _rpc(
    'inbox_note_add',
    <String, Object?>{'p_id': _uuid(), 'p_conversation': conversationId, 'p_body': body},
  );

  Future<void> deleteNote(String id) => _rpc('inbox_note_delete', <String, Object?>{'p_id': id});

  /// Reception confirms who wrote: the conversation moves to that person (a phone typed in a chat is never
  /// linked by itself, specs/028 H1).
  Future<void> confirmClaim(String conversationId, String contactId) => _rpc(
    'inbox_claim_confirm',
    <String, Object?>{'p_conversation': conversationId, 'p_contact': contactId},
  );

  /// The clinic's saved replies (`/shortcut` in the composer).
  Future<List<Map<String, dynamic>>> savedReplies() => _rows(
    (SupabaseClient c) => c
        .from('quick_replies')
        .select('id, shortcut, title, body, sort')
        .eq('org_id', orgId)
        .isFilter('deleted_at', null)
        .order('sort')
        .limit(200),
  );

  Future<void> saveReply(String? id, String shortcut, String title, String body) =>
      _rpc('quick_reply_save', <String, Object?>{
        'p_id': id ?? _uuid(),
        'p_org': orgId,
        'p_shortcut': shortcut,
        'p_title': title,
        'p_body': body,
        'p_sort': 0,
      });

  /// Sends a photo or a PDF in this conversation (wa-send `media_send`): the bytes are already compressed. Returns
  /// the error code of the server, or null when it went.
  Future<String?> sendMedia({
    required String conversationId,
    required String kind,
    required String mime,
    required String filename,
    required Uint8List bytes,
    String caption = '',
  }) async {
    try {
      await _c.functions
          .invoke(
            'wa-send',
            body: <String, Object?>{
              'action': 'media_send',
              'conversation_id': conversationId,
              'client_id': _uuid(),
              'kind': kind,
              'mime': mime,
              'filename': filename,
              'caption': caption,
              'data_base64': base64Encode(bytes),
            },
          )
          .timeout(const Duration(seconds: 60));
      return null;
    } on FunctionException catch (e) {
      final Object? d = e.details;
      return d is Map && d['code'] is String ? d['code'] as String : 'server_error';
    } on Object {
      return 'offline';
    }
  }

  Future<void> deleteReply(String id) => _rpc('quick_reply_delete', <String, Object?>{'p_id': id});

  static String _uuid() {
    final math.Random r = math.Random.secure();
    final List<int> b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final String h = b.map((int x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  /// `take_over` (the AI stops here until given back) or `give_back`.
  Future<void> aiSet(String conversationId, String action) =>
      _rpc('inbox_ai_set', <String, Object?>{'p_conversation': conversationId, 'p_action': action});

  // ── Comments ──────────────────────────────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> comments({required bool queueOnly}) =>
      _rows((SupabaseClient c) {
        final dynamic q = c
            .from('social_comments')
            .select(
              'id, platform, post_id, ad_id, from_name, body, commented_at, category, state, reply_text, '
              'replied_by, replied_at, dm_at, hidden, error',
            )
            .eq('org_id', orgId)
            .isFilter('deleted_at', null);
        return (queueOnly ? q.inFilter('state', <String>['new', 'queued']) : q)
            .order('commented_at', ascending: false)
            .limit(200);
      });

  Future<void> commentAction(String id, String kind, {String? text}) => _fn(
    'ai-agent',
    <String, Object?>{'action': 'comment', 'comment_id': id, 'kind': kind, 'text': ?text},
  );

  Future<List<Map<String, dynamic>>> commentRules() => _rows(
    (SupabaseClient c) => c
        .from('comment_rules')
        .select()
        .eq('org_id', orgId)
        .isFilter('deleted_at', null)
        .order('sort'),
  );

  Future<void> saveCommentRule(String? id, Map<String, Object?> rule) =>
      _rpc('comment_rule_save', <String, Object?>{'p_id': id, 'p_org': orgId, 'p': rule});

  Future<void> deleteCommentRule(String id) =>
      _rpc('comment_rule_delete', <String, Object?>{'p_id': id});
}
