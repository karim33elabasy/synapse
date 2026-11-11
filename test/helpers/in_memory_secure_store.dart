import 'package:synapse/core/utils/secure_store.dart';

class InMemorySecureStore implements SecureStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<Map<String, String>> readAll(String prefix) async => <String, String>{
    for (final e in values.entries)
      if (e.key.startsWith(prefix)) e.key: e.value,
  };
}
