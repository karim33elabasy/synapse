import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:synapse/core/utils/app_logger.dart';

/// Small secrets: the local database key, one saved session per signed-in member and the
/// "clinic closed" notice. Backed by the operating system's secret store (Windows credential
/// store and DPAPI, the macOS keychain, libsecret on Linux) through [FlutterSecureStore].
abstract class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);

  /// Every entry whose key starts with [prefix], keyed by the full key.
  Future<Map<String, String>> readAll(String prefix);
}

/// The secret store could not be read or its content could not be understood. Nothing has been
/// overwritten: the next call tries again.
class SecureStoreException implements Exception {
  const SecureStoreException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() =>
      cause == null ? 'SecureStoreException: $message' : 'SecureStoreException: $message ($cause)';
}

/// One raw item store (one keychain / credential store namespace). [SecureVault] keeps all of
/// its entries in a single item of a backend; tests use an in-memory backend.
abstract class SecretBackend {
  /// The item's value, or null when there is no such item. Throws when the item exists but
  /// cannot be read (for example the user refused a keychain prompt).
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// A [SecureStore] that keeps every entry in ONE item of [backend], as a JSON object.
///
/// Why: on the macOS file-based keychain every access to an item whose access list does not
/// name the running build asks the user for the login password. One item per secret, plus an
/// index item rewritten on every change, meant a prompt per secret at launch and two more at
/// sign-out. With one item there is at most one read per process and one write per change.
///
/// - The item is read once per process; [read] and [readAll] are then served from memory.
/// - [write] and [delete] update a copy and rewrite the item, one at a time (a queue), so two
///   changes made together can never lose each other. A change that changes nothing writes
///   nothing.
/// - A missing item is an empty store (after the one-time migration below). An item that
///   cannot be read or parsed is an error, never "empty": it is not overwritten, and the next
///   call tries again, so a passing failure can never wipe the database key.
///
/// Migration: when the vault item does not exist yet, the entries of the old layout (one item
/// per key, listed under [legacyIndexKey], plus [legacyExtraKeys] that older versions did not
/// list) are read from [legacyBackend], written as the vault, read back to check, and only then
/// deleted, except [legacyKeptKeys]. If any old item cannot be read, or the old index exists but
/// cannot be parsed (the session items it lists could not be found), nothing is written or
/// deleted and the error is thrown, so the next launch tries again with everything still in
/// place.
///
/// [legacyKeptKeys] (the app passes the database key, `db_key_v1`) are copied into the vault but
/// their old items are left in place, so a downgrade to an older build can still open the
/// encrypted database. Keeping them costs no prompt at a normal launch: once the vault exists the
/// old items are never read again (the migration runs only while the vault item is missing).
class SecureVault implements SecureStore {
  SecureVault({
    required SecretBackend backend,
    SecretBackend? legacyBackend,
    this.legacyExtraKeys = const <String>[],
    this.legacyKeptKeys = const <String>{},
  }) : _backend = backend,
       _legacy = legacyBackend ?? backend;

  /// The key of the single item that holds every entry.
  static const String vaultKey = 'synapse.vault.v1';

  /// The item older versions used to list their keys.
  static const String legacyIndexKey = '_synapse_key_index';

  static const int _formatVersion = 1;

  /// Old items to migrate even when the old index does not list them.
  final List<String> legacyExtraKeys;

  /// Old items copied into the vault but never deleted (an older build still reads them).
  final Set<String> legacyKeptKeys;

  final SecretBackend _backend;
  final SecretBackend _legacy;

  /// The entries as last read or written; null until the vault is loaded.
  Map<String, String>? _entries;
  Future<Map<String, String>>? _loading;

  /// The tail of the queue every operation goes through. It never completes with an error.
  Future<void> _queue = Future<void>.value();

  @override
  Future<String?> read(String key) => _serialized(() async => (await _load())[key]);

  @override
  Future<Map<String, String>> readAll(String prefix) => _serialized(() async {
    final Map<String, String> entries = await _load();
    return <String, String>{
      for (final MapEntry<String, String> e in entries.entries)
        if (e.key.startsWith(prefix)) e.key: e.value,
    };
  });

  @override
  Future<void> write(String key, String value) => _serialized(() async {
    final Map<String, String> entries = await _load();
    if (entries[key] == value) {
      return;
    }
    await _save(<String, String>{...entries, key: value});
  });

  @override
  Future<void> delete(String key) => _serialized(() async {
    final Map<String, String> entries = await _load();
    if (!entries.containsKey(key)) {
      return;
    }
    await _save(<String, String>{...entries}..remove(key));
  });

  /// Runs [action] after every operation queued before it has finished.
  Future<T> _serialized<T>(Future<T> Function() action) {
    final Future<T> result = _queue.then((_) => action());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// Writes [next] as the vault, then (only once that succeeded) makes it the cached state.
  Future<void> _save(Map<String, String> next) async {
    await _backend.write(vaultKey, _encode(next));
    _entries = Map<String, String>.unmodifiable(next);
  }

  /// The entries, read from the backend at most once per process. A failed load is not
  /// remembered, so the next call tries again.
  Future<Map<String, String>> _load() {
    final Map<String, String>? entries = _entries;
    if (entries != null) {
      return Future<Map<String, String>>.value(entries);
    }
    return _loading ??= _readVault().then(
      (Map<String, String> loaded) {
        _entries = Map<String, String>.unmodifiable(loaded);
        _loading = null;
        return _entries!;
      },
      onError: (Object error, StackTrace trace) {
        _loading = null;
        AppLogger.error('secure store: could not be loaded', error, trace);
        Error.throwWithStackTrace(error, trace);
      },
    );
  }

  Future<Map<String, String>> _readVault() async {
    final String? raw = await _backend.read(vaultKey);
    if (raw != null) {
      return _decode(raw);
    }
    return _migrate();
  }

  Future<Map<String, String>> _migrate() async {
    // 1. Read everything first. Any failure stops here with nothing written or deleted.
    final Map<String, String> loose = <String, String>{};
    final Set<String> keys = <String>{...legacyExtraKeys};
    final String? rawIndex = await _legacy.read(legacyIndexKey);
    if (rawIndex != null) {
      keys.addAll(_decodeIndex(rawIndex));
    }
    keys
      ..remove(vaultKey)
      ..remove(legacyIndexKey);
    for (final String key in keys) {
      final String? value = await _legacy.read(key);
      if (value != null) {
        loose[key] = value;
      }
    }

    // A vault kept in another keychain (a build that switched keychains) wins over loose
    // items. It is copied, never deleted: an older build may still read it from there.
    final Map<String, String> found = <String, String>{...loose};
    if (!identical(_legacy, _backend)) {
      final String? otherVault = await _legacy.read(vaultKey);
      if (otherVault != null) {
        found.addAll(_decode(otherVault));
      }
    }

    if (found.isEmpty && rawIndex == null) {
      // A fresh install, or one already migrated and emptied. The vault item is created by
      // the first write.
      return found;
    }

    // 2. Write the vault and check it reads back the same before touching the old items.
    final String encoded = _encode(found);
    await _backend.write(vaultKey, encoded);
    final String? check = await _backend.read(vaultKey);
    if (check != encoded) {
      AppLogger.error('secure store: migrated vault did not read back; old items kept');
      return found;
    }

    // 3. Delete the old items but the kept ones. A failure here only leaves a stale copy behind:
    //    the vault now exists, so the old items are never read again.
    for (final String key in <String>[
      ...loose.keys.where((String k) => !legacyKeptKeys.contains(k)),
      if (rawIndex != null) legacyIndexKey,
    ]) {
      try {
        await _legacy.delete(key);
      } on Object catch (error) {
        AppLogger.warn('secure store: an old item could not be deleted (${error.runtimeType})');
      }
    }
    return found;
  }

  static String _encode(Map<String, String> entries) =>
      jsonEncode(<String, Object>{'v': _formatVersion, 'entries': entries});

  static Map<String, String> _decode(String raw) {
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final Object? entries = decoded['entries'];
        if (decoded['v'] == _formatVersion && entries is Map<String, dynamic>) {
          return <String, String>{
            for (final MapEntry<String, dynamic> e in entries.entries) e.key: e.value as String,
          };
        }
      }
    } on Object catch (error) {
      throw SecureStoreException('the secret vault could not be parsed', error.runtimeType);
    }
    throw const SecureStoreException('the secret vault has an unknown format');
  }

  /// The keys the old index lists. An index that cannot be parsed is treated like an item that
  /// cannot be read: the migration stops with nothing written or deleted, so the session items it
  /// lists are never lost.
  static Iterable<String> _decodeIndex(String raw) {
    try {
      return (jsonDecode(raw) as List<dynamic>).cast<String>().toList();
    } on Object catch (error) {
      throw SecureStoreException('the old key index could not be parsed', error.runtimeType);
    }
  }
}

/// A [SecretBackend] on flutter_secure_storage.
class FlutterSecretBackend implements SecretBackend {
  const FlutterSecretBackend(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// The app's [SecureStore]: one [SecureVault] per process on the platform secret store.
///
/// macOS keychains:
/// - By default the file-based ("classic") login keychain, which needs no entitlement, so
///   ad-hoc signed development builds work. It asks for the login password when a build whose
///   signature is not on the item's access list reads it; with the single vault item that is
///   at most one prompt per launch, and none once the build is signed with a stable identity
///   (docs/macos-signing.md).
/// - With `--dart-define=SYNAPSE_MAC_KEYCHAIN=data_protection` the data protection keychain,
///   which never prompts but needs a build signed by a team with the
///   `keychain-access-groups` entitlement (macos/Runner/ReleaseSigned.entitlements); without
///   it every call fails with error -34018. The first launch copies the classic vault over.
class FlutterSecureStore implements SecureStore {
  const FlutterSecureStore();

  /// Older versions kept the database key (DatabaseOpener.keyName) as its own item and did
  /// not always list it in their index.
  @visibleForTesting
  static const List<String> legacyExtraKeys = <String>['db_key_v1'];

  /// Old items left in place after the migration: the database key, so a downgrade to an older
  /// build (which reads `db_key_v1` itself) can still open the encrypted database. It is never
  /// read again once the vault exists, so keeping it costs no keychain prompt at launch.
  @visibleForTesting
  static const Set<String> legacyKeptKeys = <String>{'db_key_v1'};

  /// Whether this build uses the macOS data protection keychain (see the class comment).
  @visibleForTesting
  static const bool usesDataProtectionKeychain =
      String.fromEnvironment('SYNAPSE_MAC_KEYCHAIN') == 'data_protection';

  /// Options for the vault item. Fixed, so every read and write addresses the same item
  /// (different accessibility or sync options would create a second copy).
  static const MacOsOptions _vaultOptions = MacOsOptions(
    usesDataProtectionKeychain: usesDataProtectionKeychain,
    accessibility: KeychainAccessibility.first_unlock_this_device,
    synchronizable: false,
  );

  /// Exactly the options the old one-item-per-key layout was written with.
  static const MacOsOptions _legacyOptions = MacOsOptions(usesDataProtectionKeychain: false);

  static SecureVault _vault = _newVault();

  static SecureVault _newVault() => SecureVault(
    backend: const FlutterSecretBackend(FlutterSecureStorage(mOptions: _vaultOptions)),
    legacyBackend: const FlutterSecretBackend(FlutterSecureStorage(mOptions: _legacyOptions)),
    legacyExtraKeys: legacyExtraKeys,
    legacyKeptKeys: legacyKeptKeys,
  );

  /// Forgets the loaded vault so the next call reads the platform store again.
  @visibleForTesting
  static void resetForTesting() => _vault = _newVault();

  @override
  Future<String?> read(String key) => _vault.read(key);

  @override
  Future<void> write(String key, String value) => _vault.write(key, value);

  @override
  Future<void> delete(String key) => _vault.delete(key);

  @override
  Future<Map<String, String>> readAll(String prefix) => _vault.readAll(prefix);
}
