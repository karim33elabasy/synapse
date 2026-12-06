import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:synapse/core/app_gate/domain/app_gate_repository.dart';
import 'package:synapse/core/app_gate/domain/entities/app_lease.dart';

/// The public keys whose leases this build accepts, by key id (Edge Function `app-lease`, `GET` answers the live
/// one). To rotate: add the new key here and ship that build first, then switch the server's seed (APP_LEASE_SEED),
/// then drop the old key in a later build. Public values: they can only check a signature, never make one.
abstract final class LeaseKeys {
  static const Map<String, String> accepted = <String, String>{
    'd40ed3b51fdca72b': 'mjIizMiokWopiNZSglBn8tnRinLBW_o__8tfT2LUsRY',
  };
}

/// Checks the Ed25519 signature over the exact payload bytes, then reads the payload. Never throws.
class Ed25519LeaseVerifier implements LeaseVerifier {
  Ed25519LeaseVerifier({this._keys = LeaseKeys.accepted});

  final Map<String, String> _keys;
  final DartEd25519 _algorithm = DartEd25519();

  @override
  Future<AppLease?> verify(String raw) async {
    try {
      final Object? envelope = jsonDecode(raw);
      if (envelope is! Map) {
        return null;
      }
      final Object? kid = envelope['kid'];
      final Object? payload = envelope['payload'];
      final Object? sig = envelope['sig'];
      if (envelope['v'] != 1 || kid is! String || payload is! String || sig is! String) {
        return null;
      }
      final String? key = _keys[kid];
      if (key == null) {
        return null;
      }
      final List<int> bytes = _b64url(payload);
      final bool ok = await _algorithm.verify(
        bytes,
        signature: Signature(
          _b64url(sig),
          publicKey: SimplePublicKey(_b64url(key), type: KeyPairType.ed25519),
        ),
      );
      if (!ok) {
        return null;
      }
      return AppLease.fromJson(jsonDecode(utf8.decode(bytes)));
    } on Object {
      return null;
    }
  }

  static List<int> _b64url(String text) => base64Url.decode(base64Url.normalize(text));
}
