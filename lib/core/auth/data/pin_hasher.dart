import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Hashes and checks PINs (research R11).
///
/// Format: `pbkdf2-sha256$<iterations>$<salt base64>$<hash base64>`. The iteration count is
/// stored with each hash, so it can be raised later while older hashes still verify. The work
/// runs in another isolate so the screen never freezes while a PIN is checked.
class PinHasher {
  const PinHasher({this.iterations = defaultIterations});

  static const int defaultIterations = 210000;

  /// The most rounds a stored hash may ask for; more is read as malformed, so a planted hash can never
  /// freeze a PC. The server refuses more too (`set_my_pin`, review D item 9).
  static const int maxIterations = 2000000;
  static const String _scheme = 'pbkdf2-sha256';
  static const int _saltBytes = 16;

  final int iterations;

  /// A new hash with a random salt.
  Future<String> hash(String pin) {
    final Uint8List salt = _randomSalt();
    final int n = iterations;
    return _run(() => _format(n, salt, _pbkdf2(utf8.encode(pin), salt, n)));
  }

  /// True when [pin] produces [stored]. A malformed [stored] never matches.
  Future<bool> verify(String pin, String stored) {
    final _Parsed? parsed = _parse(stored);
    if (parsed == null) {
      return Future<bool>.value(false);
    }
    return _run(() {
      final Uint8List actual = _pbkdf2(utf8.encode(pin), parsed.salt, parsed.iterations);
      return _constantTimeEquals(actual, parsed.hash);
    });
  }

  /// Browsers have no isolates for this: there the work runs on the page, after a frame so a
  /// spinner can show first.
  static Future<T> _run<T>(T Function() work) =>
      kIsWeb ? Future<T>.delayed(const Duration(milliseconds: 16), work) : Isolate.run(work);

  /// Deterministic hash for tests and known vectors. Not for production use.
  static String hashWithSalt(String pin, Uint8List salt, int iterations) =>
      _format(iterations, salt, _pbkdf2(utf8.encode(pin), salt, iterations));

  static Uint8List _randomSalt() {
    final Random random = Random.secure();
    return Uint8List.fromList(List<int>.generate(_saltBytes, (_) => random.nextInt(256)));
  }

  static String _format(int iterations, Uint8List salt, Uint8List hash) =>
      '$_scheme\$$iterations\$${base64.encode(salt)}\$${base64.encode(hash)}';

  static _Parsed? _parse(String stored) {
    final List<String> parts = stored.split(r'$');
    if (parts.length != 4 || parts[0] != _scheme) {
      return null;
    }
    final int? iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations < 1 || iterations > maxIterations) {
      return null;
    }
    try {
      return _Parsed(iterations, base64.decode(parts[2]), base64.decode(parts[3]));
    } on FormatException {
      return null;
    }
  }

  /// PBKDF2-HMAC-SHA256 with a 32-byte output: exactly one block, so one chain of HMACs.
  ///
  /// The first round uses `package:crypto`. The remaining rounds (all but one of 210,000) use
  /// a small SHA-256 core with the HMAC key pads already absorbed, so each round is two
  /// compressions instead of four. Both paths give identical bytes (checked against vectors
  /// computed with Python's hashlib in the tests).
  static Uint8List _pbkdf2(List<int> password, List<int> salt, int iterations) {
    final Hmac hmac = Hmac(sha256, password);
    final List<int> first = hmac.convert(<int>[...salt, 0, 0, 0, 1]).bytes;
    if (iterations <= 1) {
      return Uint8List.fromList(first);
    }
    if (password.length > _blockBytes) {
      // Not a PIN: take the straightforward path.
      List<int> u = first;
      final Uint8List t = Uint8List.fromList(u);
      for (int i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (int j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      return t;
    }
    return _fastChain(password, first, iterations);
  }

  static const int _blockBytes = 64;
  static const int _mask = 0xFFFFFFFF;

  static const List<int> _h0 = <int>[
    0x6a09e667,
    0xbb67ae85,
    0x3c6ef372,
    0xa54ff53a,
    0x510e527f,
    0x9b05688c,
    0x1f83d9ab,
    0x5be0cd19,
  ];

  static final Uint32List _k = Uint32List.fromList(<int>[
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
  ]);

  static Uint8List _fastChain(List<int> password, List<int> first, int iterations) {
    final Uint32List ipad = Uint32List(16);
    final Uint32List opad = Uint32List(16);
    for (int i = 0; i < 16; i++) {
      int a = 0;
      int b = 0;
      for (int j = 0; j < 4; j++) {
        final int idx = i * 4 + j;
        final int k = idx < password.length ? password[idx] : 0;
        a = (a << 8) | (k ^ 0x36);
        b = (b << 8) | (k ^ 0x5c);
      }
      ipad[i] = a;
      opad[i] = b;
    }
    final Uint32List w = Uint32List(64);
    final Uint32List inner = Uint32List.fromList(_h0);
    _compress(inner, ipad, w);
    final Uint32List outer = Uint32List.fromList(_h0);
    _compress(outer, opad, w);

    final Uint32List u = Uint32List(8);
    for (int i = 0; i < 8; i++) {
      u[i] =
          (first[i * 4] << 24) |
          (first[i * 4 + 1] << 16) |
          (first[i * 4 + 2] << 8) |
          first[i * 4 + 3];
    }
    final Uint32List t = Uint32List.fromList(u);
    final Uint32List block = Uint32List(16);
    final Uint32List state = Uint32List(8);
    // A 32-byte message after a 64-byte key pad: 0x80, zeros, then the length (96 bytes).
    block[8] = 0x80000000;
    block[15] = 768;
    for (int n = 1; n < iterations; n++) {
      state.setAll(0, inner);
      block.setRange(0, 8, u);
      _compress(state, block, w);
      u.setAll(0, outer);
      block.setRange(0, 8, state);
      _compress(u, block, w);
      for (int i = 0; i < 8; i++) {
        t[i] ^= u[i];
      }
    }
    final Uint8List out = Uint8List(32);
    for (int i = 0; i < 8; i++) {
      out[i * 4] = t[i] >> 24;
      out[i * 4 + 1] = (t[i] >> 16) & 0xff;
      out[i * 4 + 2] = (t[i] >> 8) & 0xff;
      out[i * 4 + 3] = t[i] & 0xff;
    }
    return out;
  }

  static int _rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & _mask;

  /// One SHA-256 compression of [block] (16 big-endian words) into [state]. [w] is scratch.
  static void _compress(Uint32List state, Uint32List block, Uint32List w) {
    for (int t = 0; t < 16; t++) {
      w[t] = block[t];
    }
    for (int t = 16; t < 64; t++) {
      final int x = w[t - 15];
      final int y = w[t - 2];
      final int s0 = _rotr(x, 7) ^ _rotr(x, 18) ^ (x >> 3);
      final int s1 = _rotr(y, 17) ^ _rotr(y, 19) ^ (y >> 10);
      w[t] = (w[t - 16] + s0 + w[t - 7] + s1) & _mask;
    }
    int a = state[0];
    int b = state[1];
    int c = state[2];
    int d = state[3];
    int e = state[4];
    int f = state[5];
    int g = state[6];
    int h = state[7];
    for (int t = 0; t < 64; t++) {
      final int s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
      final int ch = (e & f) ^ ((~e & _mask) & g);
      final int t1 = (h + s1 + ch + _k[t] + w[t]) & _mask;
      final int s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
      final int maj = (a & b) ^ (a & c) ^ (b & c);
      final int t2 = (s0 + maj) & _mask;
      h = g;
      g = f;
      f = e;
      e = (d + t1) & _mask;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & _mask;
    }
    state[0] = (state[0] + a) & _mask;
    state[1] = (state[1] + b) & _mask;
    state[2] = (state[2] + c) & _mask;
    state[3] = (state[3] + d) & _mask;
    state[4] = (state[4] + e) & _mask;
    state[5] = (state[5] + f) & _mask;
    state[6] = (state[6] + g) & _mask;
    state[7] = (state[7] + h) & _mask;
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) {
      return false;
    }
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}

class _Parsed {
  const _Parsed(this.iterations, this.salt, this.hash);

  final int iterations;
  final Uint8List salt;
  final Uint8List hash;
}
