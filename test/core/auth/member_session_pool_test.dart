import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show
        AuthChangeEvent,
        AuthException,
        AuthResponse,
        AuthRetryableFetchException,
        AuthState,
        GoTrueClient,
        Session,
        SupabaseClient,
        User;
import 'package:synapse/core/auth/data/auth_constants.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';

import '../../helpers/in_memory_secure_store.dart';

class _BrokenStore extends InMemorySecureStore {
  @override
  Future<Map<String, String>> readAll(String prefix) async => throw StateError('keychain');
}

class _MockClient extends Mock implements SupabaseClient {}

class _MockAuth extends Mock implements GoTrueClient {}

/// A fake Supabase client: auth events come from [events]; calls are stubbed per test.
class _Fake {
  _Fake() {
    when(() => client.auth).thenReturn(auth);
    when(() => auth.onAuthStateChange).thenAnswer((_) => events.stream);
    when(() => client.dispose()).thenAnswer((_) async {});
  }

  final _MockClient client = _MockClient();
  final _MockAuth auth = _MockAuth();
  final StreamController<AuthState> events = StreamController<AuthState>.broadcast(sync: true);
}

Session _session(String token, {String userId = 'user-1'}) => Session(
  accessToken: token,
  tokenType: 'bearer',
  refreshToken: 'refresh-$token',
  expiresIn: 3600,
  user: User(
    id: userId,
    appMetadata: const <String, dynamic>{},
    userMetadata: const <String, dynamic>{},
    aud: 'authenticated',
    createdAt: '2026-11-11T09:00:00Z',
  ),
);

String _saved(String token) => jsonEncode(_session(token).toJson());

void main() {
  late InMemorySecureStore store;
  late List<_Fake> made;
  late MemberSessionPool pool;

  setUpAll(() {
    registerFallbackValue('x');
  });

  setUp(() {
    store = InMemorySecureStore();
    made = <_Fake>[];
    pool = MemberSessionPool(
      secureStore: store,
      supabaseUrl: 'https://example.invalid',
      supabaseAnonKey: 'anon',
      clientFactory: (String url, String key) {
        final _Fake f = _Fake();
        made.add(f);
        return f.client;
      },
    );
  });

  tearDown(() => pool.dispose());

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group('restoreAll', () {
    test('restores a valid session with no sign-in call and keeps its key', () async {
      await store.write(AuthConstants.sessionKey('m1'), _saved('a'));
      // The next client made is the one restoreAll uses.
      pool = MemberSessionPool(
        secureStore: store,
        supabaseUrl: 'u',
        supabaseAnonKey: 'k',
        clientFactory: (String url, String key) {
          final _Fake f = _Fake();
          when(() => f.auth.recoverSession(any())).thenAnswer((_) async => AuthResponse());
          made.add(f);
          return f.client;
        },
      );
      await pool.restoreAll();
      expect(pool.memberIds, <String>['m1']);
      expect(pool.clientFor('m1'), same(made.single.client));
      expect(await store.read(AuthConstants.sessionKey('m1')), isNotNull);
      verifyNever(
        () => made.single.auth.signInWithPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
    });

    test('drops a session the server refuses and deletes its key; the good one stays', () async {
      await store.write(AuthConstants.sessionKey('bad'), 'not json');
      await store.write(AuthConstants.sessionKey('good'), _saved('g'));
      int n = 0;
      pool = MemberSessionPool(
        secureStore: store,
        supabaseUrl: 'u',
        supabaseAnonKey: 'k',
        clientFactory: (String url, String key) {
          final _Fake f = _Fake();
          final bool first = n++ == 0;
          // readAll order is insertion order: 'bad' first.
          when(() => f.auth.recoverSession(any())).thenAnswer((_) async {
            if (first) {
              throw const AuthException('refresh token not found', code: 'refresh_token_not_found');
            }
            return AuthResponse();
          });
          made.add(f);
          return f.client;
        },
      );
      await pool.restoreAll();
      expect(pool.memberIds, <String>['good']);
      expect(await store.read(AuthConstants.sessionKey('bad')), isNull);
      expect(await store.read(AuthConstants.sessionKey('good')), isNotNull);
    });

    test('offline with an expired token keeps the session as pending, then recovers', () async {
      await store.write(AuthConstants.sessionKey('m1'), _saved('a'));
      bool online = false;
      pool = MemberSessionPool(
        secureStore: store,
        supabaseUrl: 'u',
        supabaseAnonKey: 'k',
        clientFactory: (String url, String key) {
          final _Fake f = _Fake();
          when(() => f.auth.recoverSession(any())).thenAnswer((_) async {
            if (!online) throw AuthRetryableFetchException(message: 'offline');
            return AuthResponse();
          });
          made.add(f);
          return f.client;
        },
      );
      await pool.restoreAll();
      expect(pool.memberIds, <String>['m1']);
      expect(pool.pendingMemberIds, <String>{'m1'});
      expect(await store.read(AuthConstants.sessionKey('m1')), isNotNull);
      expect(await pool.recoverPending('m1'), isFalse);
      online = true;
      expect(await pool.recoverPending('m1'), isTrue);
      expect(pool.pendingMemberIds, isEmpty);
    });

    test('a pending session the server then refuses is dropped and reported lost', () async {
      await store.write(AuthConstants.sessionKey('m1'), _saved('a'));
      int calls = 0;
      pool = MemberSessionPool(
        secureStore: store,
        supabaseUrl: 'u',
        supabaseAnonKey: 'k',
        clientFactory: (String url, String key) {
          final _Fake f = _Fake();
          when(() => f.auth.recoverSession(any())).thenAnswer((_) async {
            if (calls++ == 0) throw AuthRetryableFetchException(message: 'offline');
            throw const AuthException('revoked', code: 'refresh_token_not_found');
          });
          made.add(f);
          return f.client;
        },
      );
      await pool.restoreAll();
      final Future<String> lost = pool.sessionLost.first;
      expect(await pool.recoverPending('m1'), isFalse);
      expect(await lost, 'm1');
      expect(pool.memberIds, isEmpty);
      expect(await store.read(AuthConstants.sessionKey('m1')), isNull);
    });
  });

  test('restoreAll never throws when the secure store is broken', () async {
    final MemberSessionPool broken = MemberSessionPool(
      secureStore: _BrokenStore(),
      supabaseUrl: 'u',
      supabaseAnonKey: 'k',
      clientFactory: (String url, String key) => _Fake().client,
    );
    await broken.restoreAll();
    expect(broken.memberIds, isEmpty);
    await broken.dispose();
  });

  group('signIn', () {
    test('saves the session under session.<member id> at once and returns the client', () async {
      final Session s = _session('t1');
      pool = MemberSessionPool(
        secureStore: store,
        supabaseUrl: 'u',
        supabaseAnonKey: 'k',
        clientFactory: (String url, String key) {
          final _Fake f = _Fake();
          when(
            () => f.auth.signInWithPassword(
              email: 'mona@staff.synapse.invalid',
              password: 'pw-12345',
            ),
          ).thenAnswer((_) async => AuthResponse(session: s));
          made.add(f);
          return f.client;
        },
      );
      final SupabaseClient c = await pool.signIn(
        'member-9',
        'mona@staff.synapse.invalid',
        'pw-12345',
      );
      expect(c, same(made.single.client));
      expect(pool.clientFor('member-9'), same(c));
      final String? stored = await store.read('session.member-9');
      expect(stored, isNotNull);
      expect(jsonDecode(stored!)['access_token'], 't1');
      // The member id, not the auth user id, is the key.
      expect(await store.read('session.user-1'), isNull);
    });

    test('a failed sign-in leaves nothing behind and rethrows', () async {
      pool = MemberSessionPool(
        secureStore: store,
        supabaseUrl: 'u',
        supabaseAnonKey: 'k',
        clientFactory: (String url, String key) {
          final _Fake f = _Fake();
          when(
            () => f.auth.signInWithPassword(
              email: any(named: 'email'),
              password: any(named: 'password'),
            ),
          ).thenThrow(
            const AuthException('Invalid login credentials', code: 'invalid_credentials'),
          );
          made.add(f);
          return f.client;
        },
      );
      await expectLater(pool.signIn('m1', 'a@b', 'x'), throwsA(isA<AuthException>()));
      expect(pool.memberIds, isEmpty);
      expect(store.values, isEmpty);
    });

    test('a sign-in that returns no session is an error and saves nothing', () async {
      pool = MemberSessionPool(
        secureStore: store,
        supabaseUrl: 'u',
        supabaseAnonKey: 'k',
        clientFactory: (String url, String key) {
          final _Fake f = _Fake();
          when(
            () => f.auth.signInWithPassword(
              email: any(named: 'email'),
              password: any(named: 'password'),
            ),
          ).thenAnswer((_) async => AuthResponse());
          made.add(f);
          return f.client;
        },
      );
      await expectLater(pool.signIn('m1', 'a@b', 'x'), throwsA(isA<StateError>()));
      expect(store.values, isEmpty);
    });
  });

  group('signInAs (first sign-in, member id not known yet)', () {
    MemberSessionPool poolWith(void Function(_Fake) stub) => MemberSessionPool(
      secureStore: store,
      supabaseUrl: 'u',
      supabaseAnonKey: 'k',
      clientFactory: (String url, String key) {
        final _Fake f = _Fake();
        stub(f);
        made.add(f);
        return f.client;
      },
    );

    test('keeps the session under the id the resolver returns', () async {
      pool = poolWith((_Fake f) {
        when(
          () => f.auth.signInWithPassword(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer((_) async => AuthResponse(session: _session('t1')));
      });
      final SupabaseClient c = await pool.signInAs('a@b', 'pw', (SupabaseClient client) async {
        expect(client, same(made.single.client));
        return 'member-7';
      });
      expect(pool.clientFor('member-7'), same(c));
      expect(await store.read('session.member-7'), isNotNull);
      expect(store.values.keys, <String>['session.member-7']);
    });

    test('if the resolver throws, nothing is saved and the client is disposed', () async {
      pool = poolWith((_Fake f) {
        when(
          () => f.auth.signInWithPassword(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer((_) async => AuthResponse(session: _session('t1')));
      });
      await expectLater(
        pool.signInAs('a@b', 'pw', (SupabaseClient _) async => throw StateError('no member')),
        throwsStateError,
      );
      expect(pool.memberIds, isEmpty);
      expect(store.values, isEmpty);
      verify(() => made.single.client.dispose()).called(1);
    });
  });

  group('auth events after sign-in', () {
    Future<_Fake> signedInFake() async {
      pool = MemberSessionPool(
        secureStore: store,
        supabaseUrl: 'u',
        supabaseAnonKey: 'k',
        clientFactory: (String url, String key) {
          final _Fake f = _Fake();
          when(
            () => f.auth.signInWithPassword(
              email: any(named: 'email'),
              password: any(named: 'password'),
            ),
          ).thenAnswer((_) async => AuthResponse(session: _session('t1')));
          made.add(f);
          return f.client;
        },
      );
      await pool.signIn('m1', 'a@b', 'x');
      return made.single;
    }

    test('tokenRefreshed saves the new session at once', () async {
      final _Fake f = await signedInFake();
      f.events.add(AuthState(AuthChangeEvent.tokenRefreshed, _session('t2')));
      await settle();
      expect(jsonDecode((await store.read('session.m1'))!)['access_token'], 't2');
    });

    test('signedOut removes the saved session, the client, and reports it lost', () async {
      final _Fake f = await signedInFake();
      final Future<String> lost = pool.sessionLost.first;
      f.events.add(const AuthState(AuthChangeEvent.signedOut, null));
      expect(await lost, 'm1');
      await settle();
      expect(pool.memberIds, isEmpty);
      expect(await store.read('session.m1'), isNull);
      verify(() => f.client.dispose()).called(1);
    });
  });

  group('adoptInMemory (the Synapse team, specs/016 US7)', () {
    test('holds the session but never writes it, not even after a refresh', () async {
      pool = MemberSessionPool(
        secureStore: store,
        supabaseUrl: 'u',
        supabaseAnonKey: 'k',
        clientFactory: (String url, String key) {
          final _Fake f = _Fake();
          when(
            () => f.auth.setSession(any(), accessToken: any(named: 'accessToken')),
          ).thenAnswer((_) async => AuthResponse(session: _session('t1')));
          made.add(f);
          return f.client;
        },
      );
      await pool.adoptInMemory('team', accessToken: 't1', refreshToken: 'r1');
      final _Fake f = made.single;
      f.events.add(AuthState(AuthChangeEvent.signedIn, _session('t1')));
      f.events.add(AuthState(AuthChangeEvent.tokenRefreshed, _session('t2')));
      await settle();
      expect(pool.clientFor('team'), same(f.client));
      expect(pool.isInMemory('team'), isTrue);
      expect(await store.readAll(AuthConstants.sessionKeyPrefix), isEmpty);
      await pool.remove('team');
      expect(pool.clientFor('team'), isNull);
      expect(pool.isInMemory('team'), isFalse);
    });
  });

  group('remove', () {
    test('deletes the key and the client without reporting a loss', () async {
      await store.write(AuthConstants.sessionKey('m1'), _saved('a'));
      pool = MemberSessionPool(
        secureStore: store,
        supabaseUrl: 'u',
        supabaseAnonKey: 'k',
        clientFactory: (String url, String key) {
          final _Fake f = _Fake();
          when(() => f.auth.recoverSession(any())).thenAnswer((_) async => AuthResponse());
          made.add(f);
          return f.client;
        },
      );
      await pool.restoreAll();
      bool lost = false;
      final StreamSubscription<String> sub = pool.sessionLost.listen((_) => lost = true);
      await pool.remove('m1');
      await settle();
      expect(pool.memberIds, isEmpty);
      expect(pool.clientFor('m1'), isNull);
      expect(await store.read('session.m1'), isNull);
      expect(lost, isFalse);
      await sub.cancel();
    });
  });
}
