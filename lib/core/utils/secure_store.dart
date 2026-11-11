import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small secrets (the database key). Backed by the Windows credential store.
abstract class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class FlutterSecureStore implements SecureStore {
  const FlutterSecureStore();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
}
