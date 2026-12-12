import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/sites/data/sites_remote.dart';

/// QA2 F37/F38: the website admin calls ran on dart:io `HttpClient`, which does not exist on the web build
/// (the call threw before any request was made). They go through package:http now, with the same headers.
void main() {
  webGuard();
  test('sites_remote.dart does not use dart:io (it must run on the web build)', () {
    final String src = File('lib/features/sites/data/sites_remote.dart').readAsStringSync();
    expect(src, isNot(contains("import 'dart:io'")));
    expect(src, isNot(contains('HttpClient')));
  });

  test(
    'the admin POST keeps the URL, bearer token, JSON body and answers the Worker JSON',
    () async {
      late http.Request seen;
      final MockClient client = MockClient((http.Request r) async {
        seen = r;
        return http.Response('{"url":"https://x.bondxtech.com/"}', 200);
      });
      final Map<String, dynamic> out = await SupabaseSitesRemote.postAdminForTest(
        client,
        subdomain: 'elmagd',
        action: 'publish',
        token: 'tok.en.value',
        orgId: 'org-1',
        number: 3,
        page: 'about',
      );
      expect(out['url'], 'https://x.bondxtech.com/');
      expect(seen.method, 'POST');
      expect(seen.url.host, startsWith('elmagd.'));
      expect(seen.url.path, '/_admin/publish');
      expect(seen.headers['authorization'], 'Bearer tok.en.value');
      expect(seen.headers['content-type'], contains('application/json'));
      expect(seen.headers['accept'], 'application/json');
      expect(jsonDecode(seen.body), <String, Object?>{
        'org_id': 'org-1',
        'number': 3,
        'page': 'about',
      });
    },
  );

  test('a refusal keeps the Worker code; a network error reads as needs-internet', () async {
    final MockClient refuse = MockClient(
      (http.Request r) async => http.Response('{"code":"origin"}', 403),
    );
    await expectLater(
      SupabaseSitesRemote.postAdminForTest(
        refuse,
        subdomain: 'a',
        action: 'preview',
        token: 't',
        orgId: 'o',
      ),
      throwsA(isA<Failure>()),
    );
    final MockClient down = MockClient((http.Request r) async => throw http.ClientException('x'));
    await expectLater(
      SupabaseSitesRemote.postAdminForTest(
        down,
        subdomain: 'a',
        action: 'preview',
        token: 't',
        orgId: 'o',
      ),
      throwsA(isA<NeedsInternetException>()),
    );
  });
}

/// Guard for the class (QA2 F37): dart:io's HttpClient throws on the web build, so only desktop-only code may use it.
void webGuard() {
  test('no code reachable on the web build uses dart:io HttpClient', () {
    const Set<String> desktopOnly = <String>{
      'lib/core/app_gate/data/app_updater_impl.dart', // the Windows installer download
      'lib/core/tts/data/model_store.dart', // voice packs (not offered on web)
    };
    final List<String> bad = <String>[];
    for (final FileSystemEntity f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart') || desktopOnly.contains(f.path)) {
        continue;
      }
      if (RegExp(r'\bHttpClient\s*\(').hasMatch(f.readAsStringSync())) {
        bad.add(f.path);
      }
    }
    expect(bad, isEmpty, reason: 'use package:http instead of dart:io HttpClient');
  });
}
