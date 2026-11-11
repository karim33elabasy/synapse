import 'package:flutter_test/flutter_test.dart';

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
}
