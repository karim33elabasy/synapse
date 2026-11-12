import 'dart:async';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart' hide StorageException;
import 'package:synapse/core/auth/data/auth_constants.dart';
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
  }) : _clientFactory = clientFactory ?? _defaultCreateClient;

  final SecureStore _secureStore;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final SupabaseClient Function(String url, String key) _clientFactory;

  final Map<String, SupabaseClient> _clients = <String, SupabaseClient>{};
  final Map<String, StreamSubscription<AuthState>> _subscriptions =
      <String, StreamSubscription<AuthState>>{};

  /// Member ids whose session is currently held by this pool.
  List<String> get memberIds => List<String>.unmodifiable(_clients.keys);

  /// The client for [memberId], or null when that member is not signed in here.
  SupabaseClient? clientFor(String memberId) => _clients[memberId];

  /// Restore every saved session without the network (research R3).
  ///
  /// Sessions that fail to restore are dropped; the caller (the app shell)
  /// decides whether to re-sign-in. Restoring never throws.
  Future<void> restoreAll() async {
    final Map<String, String> saved = await _secureStore.readAll(AuthConstants.sessionKeyPrefix);
    for (final MapEntry<String, String> entry in saved.entries) {
      final String memberId = entry.key.substring(AuthConstants.sessionKeyPrefix.length);
      if (_clients.containsKey(memberId)) continue;
      final SupabaseClient client = _newClient();
      try {
        await client.auth.recoverSession(entry.value);
      } on Exception catch (_) {
        // Session is stale/rotated; drop it. The member must sign in again.
        unawaited(client.dispose());
        continue;
      }
      _clients[memberId] = client;
      _subscriptions[memberId] = client.auth.onAuthStateChange.listen(_onAuthStateChange(memberId));
    }
  }

  /// Sign in [email]/[password] for the member whose id is [memberId].
  ///
  /// Returns the client to use for that member. Throws on auth failure; the
  /// caller maps the exception through [FailureMapper].
  Future<SupabaseClient> signIn(String memberId, String email, String password) async {
    final SupabaseClient client = _newClient();
    // Listen before signing in so the `signedIn` save is never missed.
    final StreamSubscription<AuthState> sub = client.auth.onAuthStateChange.listen(
      _onAuthStateChange(memberId),
    );
    final Session? session;
    try {
      final AuthResponse response = await client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      session = response.session;
      if (session == null) {
        throw StateError('supabase sign-in returned no session for $memberId');
      }
    } catch (_) {
      await sub.cancel();
      unawaited(client.dispose());
      rethrow;
    }
    await _secureStore.write(AuthConstants.sessionKey(memberId), jsonEncode(session.toJson()));
    await _subscriptions.remove(memberId)?.cancel();
    final SupabaseClient? previous = _clients[memberId];
    if (previous != null) unawaited(previous.dispose());
    _clients[memberId] = client;
    _subscriptions[memberId] = sub;
    return client;
  }

  /// Remove a member's client and subscription (sign-out / session lost).
  Future<void> remove(String memberId) async {
    final SupabaseClient? client = _clients.remove(memberId);
    await _subscriptions.remove(memberId)?.cancel();
    if (client != null) {
      unawaited(client.dispose());
    }
    await _secureStore.delete(AuthConstants.sessionKey(memberId));
  }

  /// Dispose the whole pool (app shutdown).
  Future<void> dispose() async {
    for (final StreamSubscription<AuthState> sub in _subscriptions.values) {
      await sub.cancel();
    }
    _subscriptions.clear();
    for (final SupabaseClient client in _clients.values) {
      unawaited(client.dispose());
    }
    _clients.clear();
  }

  SupabaseClient _newClient() => _clientFactory(supabaseUrl, supabaseAnonKey);

  static SupabaseClient _defaultCreateClient(String url, String key) => SupabaseClient(url, key);

  void Function(AuthState data) _onAuthStateChange(String memberId) {
    return (AuthState data) {
      final AuthChangeEvent event = data.event;
      if (event == AuthChangeEvent.tokenRefreshed || event == AuthChangeEvent.signedIn) {
        final Session? session = data.session;
        if (session != null) {
          // Save the refreshed session before anything else (research R3).
          unawaited(
            _secureStore.write(AuthConstants.sessionKey(memberId), jsonEncode(session.toJson())),
          );
        }
      } else if (event == AuthChangeEvent.signedOut) {
        unawaited(remove(memberId));
      }
    };
  }
}
