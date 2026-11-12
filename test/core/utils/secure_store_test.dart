import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/secure_store.dart';

import '../../helpers/in_memory_secure_store.dart';

void main() {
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

  group('FlutterSecureStore lists keys through its own index', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues(<String, String>{}));

    test('readAll finds only keys with the prefix; delete removes them from the list', () async {
      const FlutterSecureStore store = FlutterSecureStore();
      await store.write('session.m1', 'a');
      await store.write('session.m2', 'b');
      await store.write('db.key', 'c');
      expect(await store.readAll('session.'), <String, String>{
        'session.m1': 'a',
        'session.m2': 'b',
      });
      await store.delete('session.m1');
      expect(await store.readAll('session.'), <String, String>{'session.m2': 'b'});
      expect(await store.read('db.key'), 'c');
      expect(await store.readAll('nothing.'), isEmpty);
    });

    test('a store with no index reads as empty and does not throw', () async {
      expect(await const FlutterSecureStore().readAll('session.'), isEmpty);
    });
  });
}
