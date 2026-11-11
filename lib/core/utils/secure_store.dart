import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small secrets (the database key). Backed by the Windows credential store.
abstract class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class FlutterSecureStore implements SecureStore {
  const FlutterSecureStore();

  /// macOS: use the classic keychain. The "data protection" keychain needs a keychain
  /// entitlement tied to a signing team and fails with error -34018 on development builds.
  /// The classic keychain needs no entitlement and still keeps the key out of the data file.
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);
}
