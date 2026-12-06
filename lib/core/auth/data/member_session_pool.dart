import 'dart:async';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart' hide StorageException;
import 'package:synapse/core/auth/data/auth_constants.dart';
import 'package:synapse/core/config/app_env.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/core/utils/secure_store.dart';

/// Holds one non-singleton [SupabaseClient] per signed-in member (research R3).
///
/// Each client persists its session JSON in the secure store under
/// `session.<member_id>` and saves it again on every `tokenRefreshed` /
/// `signedIn` event **before** anything else. On start the pool restores each
/// saved session without the network; refresh happens when online.
class MemberSessionPool {
  MemberSessionPool({
    required this._secureStore,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    SupabaseClient Function(String url, String key)? clientFactory,
    this.passwordSignIn,
  }) : _clientFactory = clientFactory ?? _defaultCreateClient;

  /// How a name and password become a session. The app passes [signInThroughFunction] (review D item 9:
  /// the `staff-sign-in` Edge Function throttles per account); null (tests) asks Auth directly.
  final Future<AuthResponse> Function(SupabaseClient client, String email, String password)?
  passwordSignIn;

  /// Signs in through the `staff-sign-in` Edge Function and puts the session it returns on [client].
  /// A refused sign-in throws the function's [FunctionException] (`wrong_credentials`,
  /// `sign_in_throttled` with `retry_after_s`, `account_disabled`), mapped by `FailureMapper`.
  static Future<AuthResponse> signInThroughFunction(
    SupabaseClient client,
    String email,
    String password,
  ) async {
    final FunctionResponse r = await client.functions.invoke(
      'staff-sign-in',
      body: <String, dynamic>{'action': 'sign_in', 'email': email, 'password': password},
    );
    final Object? data = r.data;
    final Object? session = data is Map ? data['session'] : null;
    if (session is! Map) {
      throw StateError('staff-sign-in returned no session');
    }
    return client.auth.recoverSession(jsonEncode(session));
  }

  final SecureStore _secureStore;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final SupabaseClient Function(String url, String key) _clientFactory;

  /// Sessions found in the secure store that could not be refreshed yet because the PC is
  /// offline and the access token has expired. Kept (never dropped) and retried by
  /// [recoverPending]. Value: the saved session JSON.
  final Map<String, String> _pending = <String, String>{};

  final StreamController<String> _sessionLost = StreamController<String>.broadcast();

  /// Emits a member id when the server ended that member's session (for example the account
  /// was disabled or the refresh token was revoked). Their saved session is already removed.
  Stream<String> get sessionLost => _sessionLost.stream;

  /// Members whose saved session still has to be refreshed once the PC is online.
  Set<String> get pendingMemberIds => Set<String>.unmodifiable(_pending.keys);

  final Map<String, SupabaseClient> _clients = <String, SupabaseClient>{};

  /// Members whose session lives in memory only (the hidden "Synapse team" member, specs/016 US7):
  /// never written to the secure store, so it is gone when the app closes.
  final Set<String> _inMemory = <String>{};

  /// Whether [memberId]'s session is held in memory only.
  bool isInMemory(String memberId) => _inMemory.contains(memberId);
  final Map<String, StreamSubscription<AuthState>> _subscriptions =
      <String, StreamSubscription<AuthState>>{};

  /// Member ids whose session is currently held by this pool.
  List<String> get memberIds => List<String>.unmodifiable(_clients.keys);

  /// The client for [memberId], or null when that member is not signed in here.
  SupabaseClient? clientFor(String memberId) => _clients[memberId];

  /// Restore every saved session (research R3). Never throws.
  ///
  /// - A session whose access token is still valid is restored with no network.
  /// - An expired one needs a refresh; when that fails only because the PC is offline it is
  ///   kept as pending and retried by [recoverPending] (a member who was offline for hours
  ///   must not lose their session).
  /// - A session the server refuses, or one that cannot be read, is dropped and its key
  ///   deleted; the member must sign in again.
  Future<void> restoreAll() async {
    final Map<String, String> saved;
    try {
      saved = await _secureStore.readAll(AuthConstants.sessionKeyPrefix);
    } on Object {
      // A broken secure store must never stop the app from starting; nobody is signed in.
      AppLogger.error('restore sessions: secure store unavailable');
      return;
    }
    for (final MapEntry<String, String> entry in saved.entries) {
      final String memberId = entry.key.substring(AuthConstants.sessionKeyPrefix.length);
      if (_clients.containsKey(memberId)) continue;
      await _recover(memberId, entry.value);
    }
  }

  /// Retries the refresh of a pending session. Returns true when the member's client is ready.
  Future<bool> recoverPending(String memberId) async {
    final String? json = _pending[memberId];
    if (json == null) return _clients.containsKey(memberId);
    final SupabaseClient? client = _clients[memberId];
    if (client != null) {
      try {
        await client.auth.recoverSession(json);
        _pending.remove(memberId);
        return true;
      } on AuthRetryableFetchException {
        return false;
      } on Object {
        await _drop(memberId, lost: true);
        return false;
      }
    }
    return false;
  }

  Future<void> _recover(String memberId, String json) async {
    final SupabaseClient client = _newClient();
    final StreamSubscription<AuthState> sub = client.auth.onAuthStateChange.listen(
      _onAuthStateChange(() => memberId),
      onError: (Object _) {},
    );
    try {
      await client.auth.recoverSession(json);
    } on AuthRetryableFetchException {
      // Offline with an expired access token: keep it, retry when online.
      _pending[memberId] = json;
    } on Object {
      await sub.cancel();
      unawaited(client.dispose());
      await _secureStore.delete(AuthConstants.sessionKey(memberId));
      return;
    }
    _clients[memberId] = client;
    _subscriptions[memberId] = sub;
  }

  Future<void> _drop(String memberId, {required bool lost}) async {
    await remove(memberId);
    if (lost && !_sessionLost.isClosed) _sessionLost.add(memberId);
  }

  /// Sign in [email]/[password] for the member whose id is [memberId].
  ///
  /// [memberId] is a parameter (not derived from the sign-in) because the session is stored
  /// under `session.<member_id>` and a member id is not the Auth user id (data-model.md).
  ///
  /// Returns the client to use for that member. Throws on auth failure; the
  /// caller maps the exception through [FailureMapper].
  Future<SupabaseClient> signIn(String memberId, String email, String password) {
    return signInAs(email, password, (SupabaseClient _) async => memberId);
  }

  /// Like [signIn] for a first sign-in, where the member id is not known yet: signs in on a
  /// fresh client, asks [resolveMemberId] (which reads the member row with that client) and
  /// keeps the client under that id. If [resolveMemberId] throws, the sign-in is undone.
  Future<SupabaseClient> signInAs(
    String email,
    String password,
    Future<String> Function(SupabaseClient client) resolveMemberId,
  ) async {
    final SupabaseClient client = _newClient();
    String? memberId;
    // Listen before signing in so a refresh can never be missed. Until the member id is
    // known there is nothing to save under; the explicit save below covers that moment.
    final StreamSubscription<AuthState> sub = client.auth.onAuthStateChange.listen(
      _onAuthStateChange(() => memberId),
    );
    final Session session;
    try {
      final AuthResponse response = passwordSignIn != null
          ? await passwordSignIn!(client, email, password)
          : await client.auth.signInWithPassword(email: email, password: password);
      final Session? s = response.session;
      if (s == null) {
        throw StateError('supabase sign-in returned no session');
      }
      session = s;
      memberId = await resolveMemberId(client);
    } catch (_) {
      await sub.cancel();
      unawaited(client.dispose());
      rethrow;
    }
    final String id = memberId;
    await _secureStore.write(AuthConstants.sessionKey(id), jsonEncode(session.toJson()));
    await _subscriptions.remove(id)?.cancel();
    _pending.remove(id);
    final SupabaseClient? previous = _clients[id];
    if (previous != null) {
      unawaited(previous.dispose());
    }
    _clients[id] = client;
    _subscriptions[id] = sub;
    return client;
  }

  /// Holds a session the server handed over ([accessToken], [refreshToken]) for [memberId] in memory
  /// only: nothing is written to the secure store, now or when the token is refreshed, so the session
  /// ends with the app. Used for the "Synapse team" entry (specs/016 US7). Throws when the server
  /// refuses the tokens; the caller maps the exception.
  Future<SupabaseClient> adoptInMemory(
    String memberId, {
    required String accessToken,
    required String refreshToken,
  }) async {
    final SupabaseClient client = _newClient();
    final StreamSubscription<AuthState> sub = client.auth.onAuthStateChange.listen(
      _onAuthStateChange(() => memberId),
      onError: (Object _) {},
    );
    _inMemory.add(memberId);
    try {
      await client.auth.setSession(refreshToken, accessToken: accessToken);
    } catch (_) {
      _inMemory.remove(memberId);
      await sub.cancel();
      unawaited(client.dispose());
      rethrow;
    }
    await _subscriptions.remove(memberId)?.cancel();
    _pending.remove(memberId);
    final SupabaseClient? previous = _clients[memberId];
    if (previous != null) {
      unawaited(previous.dispose());
    }
    _clients[memberId] = client;
    _subscriptions[memberId] = sub;
    return client;
  }

  /// A working access token for [memberId], refreshed when it has expired; null when the member
  /// has no usable session on this PC. Throws when a refresh is refused (the caller decides).
  Future<String?> accessToken(String memberId) async {
    if (_pending.containsKey(memberId) && !await recoverPending(memberId)) {
      return null;
    }
    final SupabaseClient? client = _clients[memberId];
    final Session? session = client?.auth.currentSession;
    if (client == null || session == null) {
      return null;
    }
    if (session.isExpired) {
      await client.auth.refreshSession();
    }
    return client.auth.currentSession?.accessToken;
  }

  /// Remove a member's client and subscription (sign-out / session lost).
  Future<void> remove(String memberId) async {
    _pending.remove(memberId);
    final bool inMemory = _inMemory.remove(memberId);
    final SupabaseClient? client = _clients.remove(memberId);
    await _subscriptions.remove(memberId)?.cancel();
    if (client != null) {
      unawaited(client.dispose());
    }
    if (!inMemory) {
      await _secureStore.delete(AuthConstants.sessionKey(memberId));
    }
  }

  /// Dispose the whole pool (app shutdown).
  Future<void> dispose() async {
    for (final StreamSubscription<AuthState> sub in _subscriptions.values) {
      await sub.cancel();
    }
    _subscriptions.clear();
    _pending.clear();
    _inMemory.clear();
    await _sessionLost.close();
    for (final SupabaseClient client in _clients.values) {
      unawaited(client.dispose());
    }
    _clients.clear();
    final SupabaseClient? anonymous = _anonymous;
    _anonymous = null;
    if (anonymous != null) {
      unawaited(anonymous.dispose());
    }
  }

  SupabaseClient? _anonymous;

  /// A client with no member session, for the few calls a PC makes before or after anyone is
  /// signed in (for example asking whether its clinic still exists).
  SupabaseClient get anonymousClient => _anonymous ??= _newClient();

  /// Forget every member on this PC (the clinic was deleted): each held or pending session is
  /// dropped and reported on [sessionLost], and every saved session key is deleted, including
  /// ones not loaded yet.
  Future<void> forgetAll() async {
    final Set<String> ids = <String>{..._clients.keys, ..._pending.keys};
    for (final String id in ids) {
      await _drop(id, lost: true);
    }
    try {
      final Map<String, String> saved = await _secureStore.readAll(AuthConstants.sessionKeyPrefix);
      for (final String key in saved.keys) {
        await _secureStore.delete(key);
      }
    } on Object {
      AppLogger.error('session pool: saved sessions could not be listed');
    }
  }

  SupabaseClient _newClient() => _clientFactory(supabaseUrl, supabaseAnonKey);

  /// Every request names this build's version and platform (the server's version gate).
  static SupabaseClient _defaultCreateClient(String url, String key) =>
      SupabaseClient(url, key, headers: AppEnv.requestHeaders);

  void Function(AuthState data) _onAuthStateChange(String? Function() memberIdOf) {
    return (AuthState data) {
      final String? memberId = memberIdOf();
      if (memberId == null) {
        return;
      }
      final AuthChangeEvent event = data.event;
      if (event == AuthChangeEvent.tokenRefreshed || event == AuthChangeEvent.signedIn) {
        final Session? session = data.session;
        // A session held in memory only is never written down (specs/016 US7).
        if (session != null && !_inMemory.contains(memberId)) {
          // Save the refreshed session before anything else (research R3).
          unawaited(
            _secureStore.write(AuthConstants.sessionKey(memberId), jsonEncode(session.toJson())),
          );
        }
      } else if (event == AuthChangeEvent.signedOut) {
        // The server ended this session (disabled account, revoked token) or the app signed
        // the member out: forget the saved session and tell the app.
        unawaited(_drop(memberId, lost: true));
      }
    };
  }
}
