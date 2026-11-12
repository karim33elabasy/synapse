import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small secrets (the database key). Backed by the Windows credential store.
abstract class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);

  /// Every entry whose key starts with [prefix], keyed by the full key.
  Future<Map<String, String>> readAll(String prefix);
}

class FlutterSecureStore implements SecureStore {
  const FlutterSecureStore();

  /// macOS: use the classic keychain. The "data protection" keychain needs a keychain
  /// entitlement tied to a signing team and fails with error -34018 on development builds.
  /// The classic keychain needs no entitlement and still keeps the key out of the data file.
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  /// The keychain cannot list items by prefix on every platform (`readAll` fails on the macOS
  /// classic keychain), so the keys written through this store are listed under one more key.
  static const String _indexKey = '_synapse_key_index';

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) async {
    await _storage.write(key: key, value: value);
    final Set<String> index = await _index();
    if (index.add(key)) {
      await _saveIndex(index);
    }
  }

  @override
  Future<void> delete(String key) async {
    await _storage.delete(key: key);
    final Set<String> index = await _index();
    if (index.remove(key)) {
      await _saveIndex(index);
    }
  }

  @override
  Future<Map<String, String>> readAll(String prefix) async {
    final Map<String, String> found = <String, String>{};
    for (final String key in await _index()) {
      if (!key.startsWith(prefix)) {
        continue;
      }
      final String? value = await _storage.read(key: key);
      if (value != null) {
        found[key] = value;
      }
    }
    return found;
  }

  Future<Set<String>> _index() async {
    final String? raw = await _storage.read(key: _indexKey);
    if (raw == null || raw.isEmpty) {
      return <String>{};
    }
    try {
      return (jsonDecode(raw) as List<dynamic>).cast<String>().toSet();
    } on Object {
      return <String>{};
    }
  }

  Future<void> _saveIndex(Set<String> index) =>
      _storage.write(key: _indexKey, value: jsonEncode(index.toList()));
}
