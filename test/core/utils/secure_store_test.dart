import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthResponse, AuthState, GoTrueClient, Session, SupabaseClient, User;
import 'package:synapse/core/auth/data/auth_constants.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/db/database_opener.dart';
import 'package:synapse/core/sync/data/clinic_watch.dart';
import 'package:synapse/core/utils/secure_store.dart';

import '../../helpers/in_memory_secure_store.dart';

/// An in-memory keychain that counts every call and can be made to fail or to hold writes.
class _FakeBackend implements SecretBackend {
  _FakeBackend([Map<String, String>? items]) : items = <String, String>{...?items};

  final Map<String, String> items;
  final List<String> reads = <String>[];
  final List<String> writes = <String>[];
  final List<String> deletes = <String>[];

  /// Keys whose read throws (a refused keychain prompt, a locked keychain).
  final Set<String> failRead = <String>{};
  bool failWrite = false;

  /// When set, every write waits for it (to hold writes in flight).
  Completer<void>? gate;
  int _inFlight = 0;
  int maxInFlight = 0;

  void resetCounts() {
    reads.clear();
    writes.clear();
    deletes.clear();
  }

  @override
  Future<String?> read(String key) async {
    reads.add(key);
    if (failRead.contains(key)) {
      throw StateError('read refused');
    }
    return items[key];
  }

  @override
  Future<void> write(String key, String value) async {
    writes.add(key);
    _inFlight++;
    maxInFlight = _inFlight > maxInFlight ? _inFlight : maxInFlight;
    try {
      await gate?.future;
      await Future<void>.delayed(Duration.zero);
      if (failWrite) {
        throw StateError('write refused');
      }
      items[key] = value;
    } finally {
      _inFlight--;
    }
  }

  @override
  Future<void> delete(String key) async {
    deletes.add(key);
    items.remove(key);
  }

  /// The entries held in the vault item.
  Map<String, String> get vault {
    final Map<String, dynamic> decoded =
        jsonDecode(items[SecureVault.vaultKey]!) as Map<String, dynamic>;
    return (decoded['entries'] as Map<String, dynamic>).cast<String, String>();
  }
}

String _vaultOf(Map<String, String> entries) =>
    jsonEncode(<String, Object>{'v': 1, 'entries': entries});

String _index(List<String> keys) => jsonEncode(keys);

class _MockClient extends Mock implements SupabaseClient {}

class _MockAuth extends Mock implements GoTrueClient {}

Session _session(String token) => Session(
  accessToken: token,
  tokenType: 'bearer',
  refreshToken: 'refresh-$token',
  expiresIn: 3600,
  user: User(
    id: 'user-$token',
    appMetadata: const <String, dynamic>{},
    userMetadata: const <String, dynamic>{},
    aud: 'authenticated',
    createdAt: '2026-11-11T09:00:00Z',
  ),
);

void main() {
  setUpAll(() => registerFallbackValue('x'));

  group('InMemorySecureStore (test helper)', () {
    test('delete removes only that key', () async {
      final store = InMemorySecureStore();
      await store.write('a', '1');
      await store.write('b', '2');
      await store.delete('a');
      expect(await store.read('a'), isNull);
      expect(await store.read('b'), '2');
    });

    test('readAll returns only keys with the prefix, keyed by full key', () async {
      final store = InMemorySecureStore();
      await store.write('session.m1', 'x');
      await store.write('session.m2', 'y');
      await store.write('db.key', 'z');
      expect(await store.readAll('session.'), {'session.m1': 'x', 'session.m2': 'y'});
      expect(await store.readAll('nothing.'), isEmpty);
    });
  });

  group('SecureVault', () {
    test('keeps every entry in one item', () async {
      final _FakeBackend backend = _FakeBackend();
      final SecureVault vault = SecureVault(backend: backend);
      await vault.write('db_key_v1', 'k');
      await vault.write('session.m1', 'a');
      await vault.write('clinic.closed', 'Clinic');
      expect(backend.items.keys, <String>[SecureVault.vaultKey]);
      expect(backend.vault, <String, String>{
        'db_key_v1': 'k',
        'session.m1': 'a',
        'clinic.closed': 'Clinic',
      });
    });

    test('reads the item once per process and serves everything else from memory', () async {
      final _FakeBackend backend = _FakeBackend(<String, String>{
        SecureVault.vaultKey: _vaultOf(<String, String>{
          'db_key_v1': 'k',
          'session.m1': 'a',
          'session.m2': 'b',
        }),
      });
      final SecureVault vault = SecureVault(backend: backend, legacyExtraKeys: <String>['x']);
      final List<Object?> results = await Future.wait(<Future<Object?>>[
        vault.read('db_key_v1'),
        vault.readAll('session.'),
        vault.read('missing'),
      ]);
      expect(results, <Object?>[
        'k',
        <String, String>{'session.m1': 'a', 'session.m2': 'b'},
        null,
      ]);
      expect(await vault.read('session.m1'), 'a');
      expect(backend.reads, <String>[SecureVault.vaultKey]);
      expect(backend.writes, isEmpty);
    });

    test('serves the cache even if the item changes behind its back', () async {
      final _FakeBackend backend = _FakeBackend(<String, String>{
        SecureVault.vaultKey: _vaultOf(<String, String>{'a': '1'}),
      });
      final SecureVault vault = SecureVault(backend: backend);
      expect(await vault.read('a'), '1');
      backend.items[SecureVault.vaultKey] = _vaultOf(<String, String>{'a': '2'});
      expect(await vault.read('a'), '1');
    });

    test('readAll returns only keys with the prefix, keyed by full key', () async {
      final SecureVault vault = SecureVault(backend: _FakeBackend());
      await vault.write('session.m1', 'x');
      await vault.write('session.m2', 'y');
      await vault.write('db.key', 'z');
      expect(await vault.readAll('session.'), <String, String>{
        'session.m1': 'x',
        'session.m2': 'y',
      });
      expect(await vault.readAll('nothing.'), isEmpty);
    });

    test('delete removes only that key; deleting a missing key writes nothing', () async {
      final _FakeBackend backend = _FakeBackend();
      final SecureVault vault = SecureVault(backend: backend);
      await vault.write('a', '1');
      await vault.write('b', '2');
      await vault.delete('a');
      expect(await vault.read('a'), isNull);
      expect(await vault.read('b'), '2');
      expect(backend.vault, <String, String>{'b': '2'});
      backend.resetCounts();
      await vault.delete('a');
      expect(backend.writes, isEmpty);
    });

    test('writing the value already stored writes nothing', () async {
      final _FakeBackend backend = _FakeBackend(<String, String>{
        SecureVault.vaultKey: _vaultOf(<String, String>{'a': '1'}),
      });
      final SecureVault vault = SecureVault(backend: backend);
      await vault.write('a', '1');
      expect(backend.writes, isEmpty);
      await vault.write('a', '2');
      expect(backend.writes, <String>[SecureVault.vaultKey]);
    });

    test('changes made together are written one at a time and none is lost', () async {
      final _FakeBackend backend = _FakeBackend(<String, String>{
        SecureVault.vaultKey: _vaultOf(<String, String>{'keep': 'k', 'gone': 'g'}),
      });
      final SecureVault vault = SecureVault(backend: backend);
      backend.gate = Completer<void>();
      final List<Future<void>> changes = <Future<void>>[
        vault.write('session.m1', 'a'),
        vault.write('session.m2', 'b'),
        vault.delete('gone'),
        vault.write('session.m1', 'a2'),
      ];
      final Future<String?> readAfter = vault.read('session.m1');
      await Future<void>.delayed(Duration.zero);
      backend.gate!.complete();
      await Future.wait(changes);
      expect(await readAfter, 'a2');
      expect(backend.maxInFlight, 1);
      expect(backend.writes.length, 4);
      expect(backend.vault, <String, String>{'keep': 'k', 'session.m1': 'a2', 'session.m2': 'b'});
    });

    test('a failed write keeps the old state and does not block later calls', () async {
      final _FakeBackend backend = _FakeBackend(<String, String>{
        SecureVault.vaultKey: _vaultOf(<String, String>{'a': '1'}),
      });
      final SecureVault vault = SecureVault(backend: backend);
      backend.failWrite = true;
      await expectLater(vault.write('a', '2'), throwsStateError);
      expect(await vault.read('a'), '1');
      backend.failWrite = false;
      await vault.write('a', '3');
      expect(backend.vault, <String, String>{'a': '3'});
    });

    test('a fresh install reads nothing old and creates the item on the first write', () async {
      final _FakeBackend backend = _FakeBackend();
      final SecureVault vault = SecureVault(backend: backend, legacyExtraKeys: <String>['db']);
      expect(await vault.read('db'), isNull);
      expect(backend.items, isEmpty);
      expect(backend.writes, isEmpty);
      expect(backend.deletes, isEmpty);
      await vault.write('db', 'k');
      expect(backend.vault, <String, String>{'db': 'k'});
    });

    group('corrupt or unreadable vault', () {
      test('an unparsable vault is an error and is never overwritten', () async {
        final _FakeBackend backend = _FakeBackend(<String, String>{
          SecureVault.vaultKey: '{not json',
          'db_key_v1': 'legacy-copy',
        });
        final SecureVault vault = SecureVault(
          backend: backend,
          legacyExtraKeys: <String>['db_key_v1'],
        );
        await expectLater(vault.read('db_key_v1'), throwsA(isA<SecureStoreException>()));
        await expectLater(vault.write('x', 'y'), throwsA(isA<SecureStoreException>()));
        await expectLater(vault.delete('x'), throwsA(isA<SecureStoreException>()));
        expect(backend.items[SecureVault.vaultKey], '{not json');
        expect(backend.writes, isEmpty);
        expect(backend.deletes, isEmpty);
      });

      test('a vault of an unknown format or with non-text values is an error', () async {
        for (final String raw in <String>[
          jsonEncode(<String, Object>{'v': 99, 'entries': <String, String>{}}),
          jsonEncode(<String, Object>{
            'v': 1,
            'entries': <String, Object>{'a': 1},
          }),
          jsonEncode(<String>['a']),
        ]) {
          final _FakeBackend backend = _FakeBackend(<String, String>{SecureVault.vaultKey: raw});
          final SecureVault vault = SecureVault(backend: backend);
          await expectLater(vault.read('a'), throwsA(isA<SecureStoreException>()));
          expect(backend.writes, isEmpty);
        }
      });

      test('a read that fails is not cached as empty; the next call tries again', () async {
        final _FakeBackend backend = _FakeBackend(<String, String>{
          SecureVault.vaultKey: _vaultOf(<String, String>{'db_key_v1': 'k'}),
        })..failRead.add(SecureVault.vaultKey);
        final SecureVault vault = SecureVault(backend: backend);
        await expectLater(vault.read('db_key_v1'), throwsStateError);
        await expectLater(vault.write('db_key_v1', 'new'), throwsStateError);
        expect(backend.writes, isEmpty);
        backend.failRead.clear();
        expect(await vault.read('db_key_v1'), 'k');
      });
    });

    group('migration from one item per key', () {
      Map<String, String> legacyItems() => <String, String>{
        SecureVault.legacyIndexKey: _index(<String>['session.m1', 'session.m2', 'clinic.closed']),
        'session.m1': 'a',
        'session.m2': 'b',
        'clinic.closed': 'Clinic',
        // Written before the index existed, so not listed in it.
        'db_key_v1': 'dbkey',
      };

      test('moves every old item, including an unlisted database key, into the vault', () async {
        final _FakeBackend backend = _FakeBackend(legacyItems());
        final SecureVault vault = SecureVault(
          backend: backend,
          legacyExtraKeys: <String>['db_key_v1'],
          legacyKeptKeys: <String>{'db_key_v1'},
        );
        expect(await vault.read('db_key_v1'), 'dbkey');
        expect(await vault.readAll('session.'), <String, String>{
          'session.m1': 'a',
          'session.m2': 'b',
        });
        // The old database key item stays, so an older build can still open the database.
        expect(backend.items.keys.toSet(), <String>{SecureVault.vaultKey, 'db_key_v1'});
        expect(backend.items['db_key_v1'], 'dbkey');
        expect(backend.vault, <String, String>{
          'db_key_v1': 'dbkey',
          'session.m1': 'a',
          'session.m2': 'b',
          'clinic.closed': 'Clinic',
        });
        // The old items are deleted only after the vault was written and read back.
        final int vaultWrite = backend.writes.indexOf(SecureVault.vaultKey);
        expect(vaultWrite, 0);
        expect(backend.deletes.toSet(), <String>{
          'session.m1',
          'session.m2',
          'clinic.closed',
          SecureVault.legacyIndexKey,
        });

        // The next launch: one read, no migration; the kept old item is never read (no prompt).
        backend.resetCounts();
        final SecureVault nextLaunch = SecureVault(
          backend: backend,
          legacyExtraKeys: <String>['db_key_v1'],
          legacyKeptKeys: <String>{'db_key_v1'},
        );
        expect(await nextLaunch.read('db_key_v1'), 'dbkey');
        expect(backend.reads, <String>[SecureVault.vaultKey]);
        expect(backend.writes, isEmpty);
        expect(backend.deletes, isEmpty);
      });

      test('an index item that is missing an entry is skipped', () async {
        final _FakeBackend backend = _FakeBackend(<String, String>{
          SecureVault.legacyIndexKey: _index(<String>['session.gone', 'session.m1']),
          'session.m1': 'a',
        });
        final SecureVault vault = SecureVault(backend: backend);
        expect(await vault.readAll('session.'), <String, String>{'session.m1': 'a'});
        expect(backend.items.keys, <String>[SecureVault.vaultKey]);
      });

      test('an old item that cannot be read stops the migration with nothing changed', () async {
        final _FakeBackend backend = _FakeBackend(legacyItems())..failRead.add('db_key_v1');
        final SecureVault vault = SecureVault(
          backend: backend,
          legacyExtraKeys: <String>['db_key_v1'],
        );
        await expectLater(vault.read('session.m1'), throwsStateError);
        expect(backend.items, legacyItems());
        expect(backend.writes, isEmpty);
        expect(backend.deletes, isEmpty);

        // The next try (the next launch, or the next call) migrates everything.
        backend.failRead.clear();
        expect(await vault.read('db_key_v1'), 'dbkey');
        expect(backend.items.keys, <String>[SecureVault.vaultKey]);
      });

      test('a vault write that fails keeps every old item', () async {
        final _FakeBackend backend = _FakeBackend(legacyItems())..failWrite = true;
        final SecureVault vault = SecureVault(
          backend: backend,
          legacyExtraKeys: <String>['db_key_v1'],
        );
        await expectLater(vault.read('db_key_v1'), throwsStateError);
        expect(backend.items, legacyItems());
        expect(backend.deletes, isEmpty);
      });

      test('a vault that does not read back the same keeps every old item', () async {
        final _ForgetfulBackend backend = _ForgetfulBackend(legacyItems());
        final SecureVault vault = SecureVault(
          backend: backend,
          legacyExtraKeys: <String>['db_key_v1'],
        );
        expect(await vault.read('db_key_v1'), 'dbkey');
        expect(backend.deletes, isEmpty);
        expect(backend.items['db_key_v1'], 'dbkey');
      });

      test('an unparsable old index stops the migration with nothing changed', () async {
        final Map<String, String> before = <String, String>{
          SecureVault.legacyIndexKey: 'garbage',
          'session.m1': 'a',
          'db_key_v1': 'dbkey',
        };
        final _FakeBackend backend = _FakeBackend(before);
        final SecureVault vault = SecureVault(
          backend: backend,
          legacyExtraKeys: <String>['db_key_v1'],
          legacyKeptKeys: <String>{'db_key_v1'},
        );
        // Like an item that cannot be read: the session items it lists are never lost.
        await expectLater(vault.read('db_key_v1'), throwsA(isA<SecureStoreException>()));
        expect(backend.items, before);
        expect(backend.writes, isEmpty);
        expect(backend.deletes, isEmpty);
      });

      test('the app keeps the old database key item for older builds', () {
        expect(FlutterSecureStore.legacyKeptKeys, <String>{DatabaseOpener.keyName});
        expect(FlutterSecureStore.legacyExtraKeys, contains(DatabaseOpener.keyName));
      });

      test('a vault in another keychain is copied and left in place', () async {
        final _FakeBackend classic = _FakeBackend(<String, String>{
          SecureVault.vaultKey: _vaultOf(<String, String>{'db_key_v1': 'dbkey', 'session.m1': 'a'}),
        });
        final _FakeBackend dataProtection = _FakeBackend();
        final SecureVault vault = SecureVault(
          backend: dataProtection,
          legacyBackend: classic,
          legacyExtraKeys: <String>['db_key_v1'],
        );
        expect(await vault.read('db_key_v1'), 'dbkey');
        expect(dataProtection.vault, <String, String>{'db_key_v1': 'dbkey', 'session.m1': 'a'});
        expect(classic.items.keys, <String>[SecureVault.vaultKey]);
        expect(classic.deletes, isEmpty);
      });
    });

    group('an earlier vault item', () {
      test('one from the first vault builds is copied with no loose item read; it stays', () async {
        final _FakeBackend backend = _FakeBackend(<String, String>{
          SecureVault.previousVaultKey: _vaultOf(<String, String>{
            'db_key_v1': 'dbkey',
            'session.m1': 'a',
          }),
          // The database key the first vault build left in place for downgrades.
          'db_key_v1': 'dbkey',
        });
        final SecureVault vault = SecureVault(
          backend: backend,
          legacyExtraKeys: FlutterSecureStore.legacyExtraKeys,
          legacyKeptKeys: FlutterSecureStore.legacyKeptKeys,
        );
        expect(await vault.readAll('session.'), <String, String>{'session.m1': 'a'});
        expect(backend.vault, <String, String>{'db_key_v1': 'dbkey', 'session.m1': 'a'});
        expect(backend.reads, isNot(contains('db_key_v1')));
        expect(backend.reads, isNot(contains(SecureVault.legacyIndexKey)));
        expect(backend.deletes, isEmpty);
        expect(backend.items.keys.toSet(), <String>{
          SecureVault.vaultKey,
          SecureVault.previousVaultKey,
          'db_key_v1',
        });

        // The next launch reads only the new item.
        backend.resetCounts();
        final SecureVault next = SecureVault(backend: backend);
        expect(await next.read('db_key_v1'), 'dbkey');
        expect(backend.reads, <String>[SecureVault.vaultKey]);
      });

      test('one in another store (the old keychain item) is copied with one data read', () async {
        final _FakeBackend keychain = _FakeBackend(<String, String>{
          SecureVault.previousVaultKey: _vaultOf(<String, String>{'db_key_v1': 'dbkey'}),
          'db_key_v1': 'dbkey',
        });
        final _FakeBackend file = _FakeBackend();
        final SecureVault vault = SecureVault(
          backend: file,
          legacyBackend: keychain,
          legacyExtraKeys: FlutterSecureStore.legacyExtraKeys,
          legacyKeptKeys: FlutterSecureStore.legacyKeptKeys,
        );
        expect(await vault.read('db_key_v1'), 'dbkey');
        expect(file.vault, <String, String>{'db_key_v1': 'dbkey'});
        // Only the vault items are looked up; the loose database key is never read.
        expect(keychain.reads, <String>[SecureVault.vaultKey, SecureVault.previousVaultKey]);
        expect(keychain.deletes, isEmpty);
      });

      test('one that cannot be read stops the migration with nothing written', () async {
        final _FakeBackend keychain = _FakeBackend(<String, String>{
          SecureVault.previousVaultKey: _vaultOf(<String, String>{'db_key_v1': 'dbkey'}),
        })..failRead.add(SecureVault.previousVaultKey);
        final _FakeBackend file = _FakeBackend();
        final SecureVault vault = SecureVault(backend: file, legacyBackend: keychain);
        await expectLater(vault.read('db_key_v1'), throwsStateError);
        expect(file.writes, isEmpty);
        expect(keychain.deletes, isEmpty);
      });
    });

    test('a launch and a sign-out: one keychain read, then exactly one write', () async {
      final _FakeBackend backend = _FakeBackend(<String, String>{
        SecureVault.vaultKey: _vaultOf(<String, String>{
          DatabaseOpener.keyName: 'dbkey',
          AuthConstants.sessionKey('m1'): jsonEncode(_session('a').toJson()),
          AuthConstants.sessionKey('m2'): jsonEncode(_session('b').toJson()),
        }),
      });
      final SecureVault store = SecureVault(
        backend: backend,
        legacyExtraKeys: FlutterSecureStore.legacyExtraKeys,
      );
      final MemberSessionPool pool = MemberSessionPool(
        secureStore: store,
        supabaseUrl: 'https://example.invalid',
        supabaseAnonKey: 'anon',
        clientFactory: (String url, String key) {
          final _MockClient client = _MockClient();
          final _MockAuth auth = _MockAuth();
          when(() => client.auth).thenReturn(auth);
          when(() => auth.onAuthStateChange).thenAnswer((_) => const Stream<AuthState>.empty());
          when(() => auth.recoverSession(any())).thenAnswer((_) async => AuthResponse());
          when(() => client.dispose()).thenAnswer((_) async {});
          return client;
        },
      );
      addTearDown(pool.dispose);

      // Launch: the database key, every saved session and the clinic notice.
      expect(await store.read(DatabaseOpener.keyName), 'dbkey');
      await pool.restoreAll();
      await ClinicClosedNotice(store: store).load();
      expect(pool.memberIds.toSet(), <String>{'m1', 'm2'});
      expect(backend.reads, <String>[SecureVault.vaultKey]);
      expect(backend.writes, isEmpty);

      // Sign-out of one member.
      backend.resetCounts();
      await pool.remove('m1');
      expect(backend.reads, isEmpty);
      expect(backend.writes, <String>[SecureVault.vaultKey]);
      expect(backend.deletes, isEmpty);
      expect(backend.vault.keys.toSet(), <String>{
        DatabaseOpener.keyName,
        AuthConstants.sessionKey('m2'),
      });
    });
  });

  _fileBackendTests();

  group('FlutterSecureStore', () {
    setUp(FlutterSecureStore.resetForTesting);

    test('migrates the database key when older versions did not list it', () {
      expect(FlutterSecureStore.legacyExtraKeys, contains(DatabaseOpener.keyName));
    });

    test('uses the classic macOS keychain unless the build asks for data protection', () {
      expect(FlutterSecureStore.usesDataProtectionKeychain, isFalse);
    });

    test('names the keychain item SYNAPSE and keeps debug builds off the keychain by default', () {
      expect(FlutterSecureStore.keychainName, 'SYNAPSE');
      expect(FlutterSecureStore.debugUsesKeychain, isFalse);
    });

    test('keeps every entry in the one vault item of the platform store', () async {
      FlutterSecureStorage.setMockInitialValues(<String, String>{});
      const FlutterSecureStore store = FlutterSecureStore();
      await store.write('session.m1', 'a');
      await store.write('session.m2', 'b');
      await store.write('db_key_v1', 'c');
      await store.delete('session.m1');
      expect(await store.readAll('session.'), <String, String>{'session.m2': 'b'});
      expect(await store.read('db_key_v1'), 'c');

      final Map<String, String> platform = await const FlutterSecureStorage().readAll();
      expect(platform.keys, <String>[SecureVault.vaultKey]);

      // A new process reads the same entries back.
      FlutterSecureStore.resetForTesting();
      expect(await store.readAll('session.'), <String, String>{'session.m2': 'b'});
    });

    test('migrates the old one-item-per-key layout of the platform store', () async {
      FlutterSecureStorage.setMockInitialValues(<String, String>{
        SecureVault.legacyIndexKey: _index(<String>['session.m1']),
        'session.m1': 'a',
        'db_key_v1': 'k',
      });
      const FlutterSecureStore store = FlutterSecureStore();
      expect(await store.read('db_key_v1'), 'k');
      expect(await store.readAll('session.'), <String, String>{'session.m1': 'a'});
      final Map<String, String> platform = await const FlutterSecureStorage().readAll();
      // The old database key item is kept for a downgrade; the index and sessions are gone.
      expect(platform.keys.toSet(), <String>{SecureVault.vaultKey, 'db_key_v1'});
      expect(platform['db_key_v1'], 'k');
    });
  });
}

void _fileBackendTests() {
  group('FileSecretBackend', () {
    late Directory dir;
    late FileSecretBackend backend;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('secrets');
      backend = FileSecretBackend(() async => File('${dir.path}/sub/debug-secrets.json'));
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('a missing file is empty; writes, reads and deletes round-trip', () async {
      expect(await backend.read('a'), isNull);
      await backend.write('a', '1');
      await backend.write('b', '2');
      await backend.delete('a');
      await backend.delete('missing');
      expect(await backend.read('a'), isNull);
      expect(await backend.read('b'), '2');
      expect(File('${dir.path}/sub/debug-secrets.json.tmp').existsSync(), isFalse);
    });

    test('an unparsable file is an error and is not overwritten', () async {
      final File file = File('${dir.path}/sub/debug-secrets.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{not json');
      await expectLater(backend.read('a'), throwsA(isA<SecureStoreException>()));
      await expectLater(backend.write('a', '1'), throwsA(isA<SecureStoreException>()));
      expect(file.readAsStringSync(), '{not json');
    });

    test('holds a SecureVault across processes', () async {
      await SecureVault(backend: backend).write('db_key_v1', 'k');
      expect(await SecureVault(backend: backend).read('db_key_v1'), 'k');
    });
  });
}

/// A backend whose vault item does not read back what was written.
class _ForgetfulBackend extends _FakeBackend {
  _ForgetfulBackend(super.items);

  @override
  Future<String?> read(String key) async {
    final String? value = await super.read(key);
    if (key == SecureVault.vaultKey && value != null) {
      return '$value ';
    }
    return value;
  }
}
