import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart'
    show FunctionResponse, PostgrestException, SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/sites/domain/failures/sites_failures.dart';
import 'package:synapse/features/sites/domain/sites_config.dart';

/// The online part of Settings › Websites, made with the working member's own session: the member
/// functions of the database (`site_get`, `site_create`, ...) and the Worker's admin API
/// (`POST https://<subdomain>.<root domain>/_admin/{preview|publish|rollback|unpublish}` with the member's access
/// token). Every method throws; no connection or a long wait reads as [NeedsInternetException], a refusal as
/// a [Failure] with its short code.
abstract class SitesRemote {
  /// `site_get`.
  Future<Map<String, dynamic>> get({required String memberId, required String orgId});

  /// `site_templates_list`.
  Future<List<Map<String, dynamic>>> templates({required String memberId});

  /// `site_create`.
  Future<void> create({
    required String memberId,
    required String orgId,
    required String subdomain,
    required String template,
  });

  /// `site_set_languages`.
  Future<void> setLanguages({
    required String memberId,
    required String orgId,
    required String defaultLang,
    required List<String> extra,
  });

  /// `site_apply_template`.
  Future<void> applyTemplate({
    required String memberId,
    required String orgId,
    required String template,
    bool keepExtra = false,
  });

  /// Any other member function of the website (`site_report`, `site_qr_*`, `site_variant_*`, `site_tracking_get`,
  /// `site_pixel_set`): [params] are its named arguments (`p_org` is added). Answers the JSON as it is.
  Future<Object?> call({
    required String memberId,
    required String orgId,
    required String fn,
    Map<String, dynamic> params = const <String, dynamic>{},
  });

  /// `sites-ai` `{action: "quota"}`: the answer's `quota` map (`day_used`, `day_max`, `month_used`, `month_max`, `left`).
  Future<Map<String, dynamic>> aiQuota({required String memberId, required String orgId});

  /// `POST /_admin/<action>` (`preview`, `publish`, `rollback`, `unpublish`, `editor-session`); [number] is the version of a
  /// rollback and [page] the slug of the page `editor-session` opens on (absent: home). Answers the Worker's JSON.
  Future<Map<String, dynamic>> admin({
    required String memberId,
    required String orgId,
    required String subdomain,
    required String action,
    int? number,
    String? page,
  });
}

class SupabaseSitesRemote implements SitesRemote {
  const SupabaseSitesRemote({required this.pool});

  /// Publishing renders every page and writes the files: it may take a while.
  static const Duration timeout = Duration(seconds: 60);
  static const Duration rpcTimeout = Duration(seconds: 20);

  final MemberSessionPool pool;

  SupabaseClient _client(String memberId) {
    final SupabaseClient? c = pool.clientFor(memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    return c;
  }

  /// Network trouble of any kind is "needs the internet"; a refusal of a function keeps its short code.
  static Never _rethrow(Object e) {
    if (e is Failure) {
      throw e;
    }
    if (e is PostgrestException) {
      final String code = e.message.trim();
      if (code == 'not_allowed') {
        throw const NotAllowedFailure();
      }
      throw SitesFailure.addressOf(code) ?? SitesFailure.of(code);
    }
    final String type = e.runtimeType.toString();
    if (e is TimeoutException ||
        type == 'SocketException' ||
        type == 'HttpException' ||
        type == 'ClientException' ||
        type == 'HandshakeException' ||
        type == 'TlsException' ||
        type == 'AuthRetryableFetchException') {
      throw const NeedsInternetException();
    }
    throw e;
  }

  Future<T> _rpc<T>(String memberId, String fn, Map<String, dynamic> params) async {
    try {
      final Object? data = await _client(memberId).rpc(fn, params: params).timeout(rpcTimeout);
      return data as T;
    } on Object catch (e) {
      _rethrow(e);
    }
  }

  @override
  Future<Map<String, dynamic>> get({required String memberId, required String orgId}) async {
    final Object? data = await _rpc<Object?>(memberId, 'site_get', <String, dynamic>{
      'p_org': orgId,
    });
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  @override
  Future<List<Map<String, dynamic>>> templates({required String memberId}) async {
    final Object? data = await _rpc<Object?>(memberId, 'site_templates_list', <String, dynamic>{});
    return data is List
        ? data.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];
  }

  @override
  Future<void> create({
    required String memberId,
    required String orgId,
    required String subdomain,
    required String template,
  }) async {
    await _rpc<Object?>(memberId, 'site_create', <String, dynamic>{
      'p_org': orgId,
      'p_subdomain': subdomain,
      'p_template': template,
    });
  }

  @override
  Future<void> setLanguages({
    required String memberId,
    required String orgId,
    required String defaultLang,
    required List<String> extra,
  }) async {
    await _rpc<Object?>(memberId, 'site_set_languages', <String, dynamic>{
      'p_org': orgId,
      'p_default': defaultLang,
      'p_extra': extra,
    });
  }

  @override
  Future<void> applyTemplate({
    required String memberId,
    required String orgId,
    required String template,
    bool keepExtra = false,
  }) async {
    await _rpc<Object?>(memberId, 'site_apply_template', <String, dynamic>{
      'p_org': orgId,
      'p_template': template,
      // Only sent when asked for, so the two-argument form of an older server still answers.
      if (keepExtra) 'p_keep_extra': true,
    });
  }

  @override
  Future<Object?> call({
    required String memberId,
    required String orgId,
    required String fn,
    Map<String, dynamic> params = const <String, dynamic>{},
  }) => _rpc<Object?>(memberId, fn, <String, dynamic>{'p_org': orgId, ...params});

  @override
  Future<Map<String, dynamic>> aiQuota({required String memberId, required String orgId}) async {
    try {
      final FunctionResponse res = await _client(memberId).functions
          .invoke('sites-ai', body: <String, dynamic>{'org_id': orgId, 'action': 'quota'})
          .timeout(rpcTimeout);
      final Object? data = res.data;
      final Object? quota = data is Map ? data['quota'] : null;
      return quota is Map<String, dynamic> ? quota : <String, dynamic>{};
    } on Object catch (e) {
      _rethrow(e);
    }
  }

  @override
  Future<Map<String, dynamic>> admin({
    required String memberId,
    required String orgId,
    required String subdomain,
    required String action,
    int? number,
    String? page,
  }) async {
    final String? token = _client(memberId).auth.currentSession?.accessToken;
    if (token == null) {
      throw SitesFailure.of('unauthorized');
    }
    final http.Client client = http.Client();
    try {
      return await postAdminForTest(
        client,
        subdomain: subdomain,
        action: action,
        token: token,
        orgId: orgId,
        number: number,
        page: page,
      );
    } finally {
      client.close();
    }
  }

  /// One `POST /_admin/<action>` with [client] (package:http runs on every platform, the web build included). Answers the Worker's JSON or throws its refusal as a [Failure].
  @visibleForTesting
  static Future<Map<String, dynamic>> postAdminForTest(
    http.Client client, {
    required String subdomain,
    required String action,
    required String token,
    required String orgId,
    int? number,
    String? page,
  }) async {
    final http.Response res;
    try {
      res = await client
          .post(
            SitesConfig.admin(subdomain, action),
            headers: <String, String>{
              'authorization': 'Bearer $token',
              'content-type': 'application/json; charset=utf-8',
              'accept': 'application/json',
            },
            body: utf8.encode(
              jsonEncode(<String, Object?>{'org_id': orgId, 'number': ?number, 'page': ?page}),
            ),
          )
          .timeout(timeout);
    } on Object catch (e) {
      _rethrow(e);
    }
    return _answer(res.statusCode, utf8.decode(res.bodyBytes, allowMalformed: true));
  }

  @visibleForTesting
  static Map<String, dynamic> answerForTest(int status, String text) => _answer(status, text);

  /// A 2xx body, or the Worker's refusal as a [Failure] (`{code}` with its status).
  static Map<String, dynamic> _answer(int status, String text) {
    Object? body;
    try {
      body = text.isEmpty ? null : jsonDecode(text);
    } on FormatException {
      body = null;
    }
    final Map<String, dynamic> map = body is Map<String, dynamic> ? body : <String, dynamic>{};
    if (status >= 200 && status < 300) {
      return map;
    }
    final Object? c = map['code'];
    final String code = c is String
        ? c
        : switch (status) {
            401 => 'unauthorized',
            403 => 'not_allowed',
            404 => 'not_found',
            409 => 'version_conflict',
            413 => 'too_large',
            429 => 'limited',
            422 => 'invalid_site',
            _ => 'server_error',
          };
    if (code == 'not_allowed') {
      throw const NotAllowedFailure();
    }
    throw SitesFailure.of(
      code,
      errors: _problems(map['errors']),
      detail: _detail(map['detail']),
      consent: _consent(map['items']),
    );
  }

  /// `items: [{page, section, type, item, code}]` of a `consent_missing` answer: where each is, as the Worker says.
  static List<ConsentGap> _consent(Object? raw) {
    if (raw is! List) {
      return const <ConsentGap>[];
    }
    String? text(Object? v) => v == null ? null : '$v';
    return <ConsentGap>[
      for (final Object? e in raw)
        if (e is Map)
          ConsentGap(
            page: text(e['page']),
            section: text(e['section']),
            type: text(e['type']) ?? '',
            item: text(e['item']),
            code: text(e['code']) ?? 'consent_missing',
          ),
    ];
  }

  /// `errors: [{path, code}]`, as many as the Worker lists (the screen shows the first ones).
  static List<SiteProblem> _problems(Object? raw) {
    if (raw is! List) {
      return const <SiteProblem>[];
    }
    return <SiteProblem>[
      for (final Object? e in raw)
        if (e is Map && e['path'] is String && e['code'] is String)
          SiteProblem(path: e['path'] as String, code: e['code'] as String),
    ];
  }

  /// The Worker's own sentence, cut to a sensible length.
  static String? _detail(Object? raw) {
    if (raw is! String) {
      return null;
    }
    final String t = raw.trim();
    if (t.isEmpty) {
      return null;
    }
    return t.length > 300 ? '${t.substring(0, 300)}…' : t;
  }
}
