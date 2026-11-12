import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/data/pin_hasher.dart';

void main() {
  final Uint8List salt = Uint8List.fromList(List<int>.generate(16, (int i) => i));

  test('matches vectors computed independently with Python hashlib', () {
    expect(
      PinHasher.hashWithSalt('2580', salt, 1000),
      r'pbkdf2-sha256$1000$AAECAwQFBgcICQoLDA0ODw==$hdqJm5mLWbCO0Uw/jpVW0QJQAgZLbTYOjkTs67KHQ20=',
    );
    expect(
      PinHasher.hashWithSalt('2580', salt, 210000),
      r'pbkdf2-sha256$210000$AAECAwQFBgcICQoLDA0ODw==$Et4Dgi7lh45EE/EDjfV56XXKi+9+BTVUvkhGMlvwPCk=',
    );
  });

  test('the fast path equals package:crypto for other keys, salts and round counts', () {
    // 6-digit PIN, an odd-length salt, few rounds; computed independently with hashlib.
    expect(
      PinHasher.hashWithSalt('123456', Uint8List.fromList(<int>[1, 2, 3, 4, 5]), 7),
      r'pbkdf2-sha256$7$AQIDBAU=$1QL34aTPKHKEEgsHwEYuWrQP2J2vIhH2OlL4NO29pAo=',
    );
    expect(
      PinHasher.hashWithSalt('0007', salt, 1),
      r'pbkdf2-sha256$1$AAECAwQFBgcICQoLDA0ODw==$U8r/ylx0rgcjPp9nTh0LU12dogLRNBOXsyPdECs1vYI=',
    );
  });

  test('format is scheme, iterations, salt and hash, safe for the server check', () async {
    final String h = await const PinHasher(iterations: 50).hash('2580');
    expect(h, matches(RegExp(r'^pbkdf2-sha256\$50\$[A-Za-z0-9+/=]+\$[A-Za-z0-9+/=]+$')));
    final List<String> parts = h.split(r'$');
    expect(base64.decode(parts[2]), hasLength(16));
    expect(base64.decode(parts[3]), hasLength(32));
  });

  test('the same PIN gives different hashes (random salt) and both verify', () async {
    const PinHasher hasher = PinHasher(iterations: 50);
    final String a = await hasher.hash('2580');
    final String b = await hasher.hash('2580');
    expect(a, isNot(b));
    expect(await hasher.verify('2580', a), isTrue);
    expect(await hasher.verify('2580', b), isTrue);
  });

  test('a wrong PIN does not verify', () async {
    const PinHasher hasher = PinHasher(iterations: 50);
    final String h = await hasher.hash('2580');
    expect(await hasher.verify('2581', h), isFalse);
    expect(await hasher.verify('', h), isFalse);
  });

  test('a hash made with other iterations still verifies', () async {
    final String old = PinHasher.hashWithSalt('2580', salt, 100);
    expect(await const PinHasher(iterations: 999).verify('2580', old), isTrue);
  });

  test('malformed stored values never match and never throw', () async {
    const PinHasher hasher = PinHasher(iterations: 50);
    final List<String> bad = <String>[
      '',
      'x',
      r'md5$1$a$b',
      r'pbkdf2-sha256$0$AA==$AA==',
      r'pbkdf2-sha256$x$AA==$AA==',
      r'pbkdf2-sha256$5$!!$!!',
    ];
    for (final String b in bad) {
      expect(await hasher.verify('2580', b), isFalse, reason: b);
    }
  });

  test('one check at the production cost is fast enough, off the UI isolate', () async {
    final String stored = PinHasher.hashWithSalt('2580', salt, PinHasher.defaultIterations);
    final Stopwatch sw = Stopwatch()..start();
    expect(await const PinHasher().verify('2580', stored), isTrue);
    sw.stop();
    // Debug (JIT) VM; a release build is faster. The measured value goes in notes.md.
    expect(sw.elapsedMilliseconds, lessThan(2500));
    // ignore: avoid_print
    print('PIN check (210000 rounds, test VM): ${sw.elapsedMilliseconds} ms');
  });
}
