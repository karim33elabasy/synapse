/// Where this copy of the app came from, as the app reads it (migration 20270512010100). Only Play Integrity and the
/// App Store's signed AppTransaction are checked by the server; the rest is what the app reports.
class InstallEvidence {
  const InstallEvidence({required this.source, this.integrityToken, this.appTransaction});

  static const InstallEvidence unknown = InstallEvidence(source: InstallSources.unknown);

  /// One of [InstallSources].
  final String source;

  /// Android: a Play Integrity token bound to this PC (only when the server asks for it).
  final String? integrityToken;

  /// macOS: the App Store's signed AppTransaction (JWS).
  final String? appTransaction;

  Map<String, String> toBody() => <String, String>{
    'source': source,
    'integrity_token': ?integrityToken,
    'app_transaction': ?appTransaction,
  };
}

abstract final class InstallSources {
  static const String store = 'store';
  static const String direct = 'direct';
  static const String sideload = 'sideload';
  static const String unknown = 'unknown';
}

/// Reads [InstallEvidence] on this device.
abstract interface class InstallSourceProbe {
  /// [nonce] is set when the server wants a Play Integrity token (Android).
  Future<InstallEvidence> read({String? nonce});
}
