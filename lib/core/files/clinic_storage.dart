import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Where the clinic's files live: Cloudflare R2, through the Worker on the app's host (owner rule: all clinic
/// storage on R2, one quota per clinic). Bill photos, vendor bill photos, patient files and the clinic logo all go
/// through this one interface; a key is the file's logical path (`<org>/expenses/<id>.jpg`,
/// `<org>/expenses/vb-<id>.pdf`, `<org>/patients/<contact>/<id>.png`, `<org>/logo.png`).
abstract class ClinicStorage {
  /// Stores [bytes] as [key]. Throws [ClinicStorageException] when refused (full storage, no permission, ...).
  /// A file that is already there counts as stored.
  Future<void> put(String key, Uint8List bytes);

  /// The file's bytes, or null when it is not there. Throws [ClinicStorageException] when refused.
  Future<Uint8List?> get(String key);

  /// A link that opens the file for ten minutes without signing in (for a viewer or the browser), or null when it
  /// is not there.
  Future<String?> link(String key);

  /// Removes the file and gives its space back to the clinic.
  Future<void> remove(String key);
}

/// A refusal of the clinic's storage. [code] is the server's: `quota` (the clinic's storage is full),
/// `not_allowed`, `unauthorized`, `rate_limited`, `wrong_type`, `too_large`, `offline`, ...
class ClinicStorageException implements Exception {
  const ClinicStorageException(this.status, this.code);

  /// The HTTP status, 0 when the server was not reached.
  final int status;
  final String code;

  bool get isQuota => code == 'quota';
  bool get isOffline => status == 0;

  @override
  String toString() => 'ClinicStorageException($status, $code)';
}

/// [ClinicStorage] on the Worker: `https://app.bondxtech.com/_files/...` with the member's own sign-in token.
/// The Worker passes the token on to the database, which decides (clinic, permission, quota); see
/// `sites/worker/files.ts`.
class R2ClinicStorage implements ClinicStorage {
  R2ClinicStorage({
    required this.token,
    http.Client? client,
    Uri? base,
    this.timeout = const Duration(seconds: 60),
  }) : _http = client ?? http.Client(),
       base = base ?? defaultBase;

  /// The app's host, which serves the clinic files too.
  static final Uri defaultBase = Uri.parse('https://app.bondxtech.com/_files/');

  /// The member's access token now (null when nobody is signed in).
  final String? Function() token;
  final Uri base;
  final Duration timeout;
  final http.Client _http;

  Uri _uri(String verb, String key) => base.resolve('$verb/$key');

  Map<String, String> _headers() {
    final String? t = token();
    if (t == null || t.isEmpty) {
      throw const ClinicStorageException(401, 'unauthorized');
    }
    return <String, String>{'authorization': 'Bearer $t'};
  }

  Future<http.Response> _send(Future<http.Response> Function() call) async {
    try {
      return await call().timeout(timeout);
    } on ClinicStorageException {
      rethrow;
    } on Object {
      throw const ClinicStorageException(0, 'offline');
    }
  }

  static ClinicStorageException _refusal(http.Response r) {
    String code = 'http_${r.statusCode}';
    try {
      final Object? body = jsonDecode(r.body);
      if (body is Map && body['code'] is String) {
        code = body['code'] as String;
      }
    } on Object {
      // Not JSON (a proxy page): keep the status.
    }
    return ClinicStorageException(r.statusCode, code);
  }

  @override
  Future<void> put(String key, Uint8List bytes) async {
    final Map<String, String> h = _headers();
    final http.Response r = await _send(() => _http.put(_uri('o', key), headers: h, body: bytes));
    if (r.statusCode != 200 && r.statusCode != 201) {
      throw _refusal(r);
    }
  }

  @override
  Future<Uint8List?> get(String key) async {
    final Map<String, String> h = _headers();
    final http.Response r = await _send(() => _http.get(_uri('o', key), headers: h));
    if (r.statusCode == 404) {
      return null;
    }
    if (r.statusCode != 200) {
      throw _refusal(r);
    }
    return r.bodyBytes;
  }

  @override
  Future<String?> link(String key) async {
    final Map<String, String> h = _headers();
    final http.Response r = await _send(() => _http.post(_uri('link', key), headers: h));
    if (r.statusCode == 404) {
      return null;
    }
    if (r.statusCode != 200) {
      throw _refusal(r);
    }
    final Object? body = jsonDecode(r.body);
    return body is Map && body['url'] is String ? body['url'] as String : null;
  }

  @override
  Future<void> remove(String key) async {
    final Map<String, String> h = _headers();
    final http.Response r = await _send(() => _http.delete(_uri('o', key), headers: h));
    if (r.statusCode != 200 && r.statusCode != 404) {
      throw _refusal(r);
    }
  }
}
