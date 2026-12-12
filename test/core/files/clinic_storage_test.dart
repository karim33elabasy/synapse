import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:synapse/core/files/clinic_storage.dart';

/// The clinic's storage on R2 against a fake Worker that answers like `sites/worker/files.ts`.
void main() {
  const String key =
      '11111111-1111-4111-8111-111111111111/expenses/33333333-3333-4333-8333-333333333333.jpg';
  late Map<String, Uint8List> stored;
  late List<http.Request> seen;
  late bool full;

  MockClient fakeWorker() => MockClient((http.Request r) async {
    seen.add(r);
    if (r.headers['authorization'] != 'Bearer good') {
      return http.Response('{"code":"unauthorized"}', 401);
    }
    final String path = r.url.path;
    final String k = path.substring(path.indexOf('/', '/_files/'.length) + 1);
    if (path.startsWith('/_files/o/') && r.method == 'PUT') {
      if (full) {
        return http.Response('{"code":"quota"}', 507);
      }
      stored[k] = r.bodyBytes;
      return http.Response('{"ok":true}', 201);
    }
    if (path.startsWith('/_files/o/') && r.method == 'GET') {
      final Uint8List? b = stored[k];
      return b == null ? http.Response('{"code":"not_found"}', 404) : http.Response.bytes(b, 200);
    }
    if (path.startsWith('/_files/o/') && r.method == 'DELETE') {
      stored.remove(k);
      return http.Response('{"ok":true}', 200);
    }
    if (path.startsWith('/_files/link/')) {
      return stored.containsKey(k)
          ? http.Response(
              jsonEncode(<String, String>{'url': 'https://app.bondxtech.com/_files/s/$k?e=1&s=x'}),
              200,
            )
          : http.Response('{"code":"not_found"}', 404);
    }
    return http.Response('{"code":"not_found"}', 404);
  });

  setUp(() {
    stored = <String, Uint8List>{};
    seen = <http.Request>[];
    full = false;
  });

  ClinicStorage storage({String? token = 'good'}) =>
      R2ClinicStorage(client: fakeWorker(), token: () => token);

  test('a file goes up with the member token, comes back, links, and is removed', () async {
    final ClinicStorage s = storage();
    final Uint8List bytes = Uint8List.fromList(<int>[0xff, 0xd8, 0xff, 1, 2, 3]);
    await s.put(key, bytes);
    expect(seen.single.url.toString(), 'https://app.bondxtech.com/_files/o/$key');
    expect(await s.get(key), bytes);
    expect(await s.link(key), startsWith('https://app.bondxtech.com/_files/s/'));
    await s.remove(key);
    expect(await s.get(key), isNull);
    expect(await s.link(key), isNull);
  });

  test('a full clinic is a quota refusal', () async {
    full = true;
    await expectLater(
      storage().put(key, Uint8List(4)),
      throwsA(
        isA<ClinicStorageException>().having(
          (ClinicStorageException e) => e.isQuota,
          'isQuota',
          true,
        ),
      ),
    );
    expect(stored, isEmpty);
  });

  test('nobody signed in: refused before anything is sent', () async {
    await expectLater(
      storage(token: null).put(key, Uint8List(4)),
      throwsA(
        isA<ClinicStorageException>().having((ClinicStorageException e) => e.status, 'status', 401),
      ),
    );
    expect(seen, isEmpty);
  });

  test('a token the server refuses is 401 unauthorized', () async {
    await expectLater(
      storage(token: 'stale').get(key),
      throwsA(
        isA<ClinicStorageException>().having(
          (ClinicStorageException e) => e.code,
          'code',
          'unauthorized',
        ),
      ),
    );
  });

  test('no connection is offline, not a refusal', () async {
    final ClinicStorage s = R2ClinicStorage(
      client: MockClient((_) async => throw http.ClientException('no route')),
      token: () => 'good',
    );
    await expectLater(
      s.put(key, Uint8List(4)),
      throwsA(
        isA<ClinicStorageException>().having(
          (ClinicStorageException e) => e.isOffline,
          'isOffline',
          true,
        ),
      ),
    );
  });
}
