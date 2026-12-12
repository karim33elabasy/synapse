import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:synapse/core/app_gate/data/windows_family_name_stub.dart'
    if (dart.library.io) 'package:synapse/core/app_gate/data/windows_family_name_io.dart';
import 'package:synapse/core/app_gate/domain/install_source.dart';

/// The Microsoft Store identity (pubspec.yaml msix_config identity_name): a package family name that starts with it
/// is the Store's package.
const String storeIdentityPrefix = 'KarimElabasy.SynapseMedical_';

/// Reads where this copy was installed from.
///
/// * Windows: the package family name (kernel32 `GetCurrentPackageFamilyName`). None: the installer or the zip
///   (`direct`); ours: the Microsoft Store package (`store`); another: `sideload`. The Store licence itself is not
///   read (it needs WinRT `StoreContext`): see the report.
/// * Android and macOS: the `synapse/install_source` channel (MainActivity.kt, MainFlutterWindow.swift): the installer
///   package (`com.android.vending` = Google Play) and, when asked, a Play Integrity token; the App Store's signed
///   AppTransaction when the app has an App Store receipt.
/// * Linux and anything else: `direct`.
class InstallSourceProbeImpl implements InstallSourceProbe {
  InstallSourceProbeImpl({
    this._channel = const MethodChannel('synapse/install_source'),
    String? os,
    String? Function()? packageFamilyName,
  }) : _os = os ?? (kIsWeb ? 'web' : Platform.operatingSystem),
       _family = packageFamilyName ?? windowsFamilyName;

  final MethodChannel _channel;
  final String _os;
  final String? Function() _family;

  /// Maps a Windows package family name (null when the app has no package identity) to a source.
  static String windowsSource(String? familyName) {
    if (familyName == null || familyName.isEmpty) {
      return InstallSources.direct;
    }
    return familyName.startsWith(storeIdentityPrefix)
        ? InstallSources.store
        : InstallSources.sideload;
  }

  /// Maps what the native side answered to a source.
  static InstallEvidence fromChannel(Object? raw) {
    if (raw is! Map) {
      return InstallEvidence.unknown;
    }
    final Object? source = raw['source'];
    final String s = switch (source) {
      'play' || 'store' || 'appstore' => InstallSources.store,
      'direct' => InstallSources.direct,
      'sideload' => InstallSources.sideload,
      _ => InstallSources.unknown,
    };
    final Object? token = raw['integrity_token'];
    final Object? jws = raw['app_transaction'];
    return InstallEvidence(
      source: s,
      integrityToken: token is String && token.isNotEmpty ? token : null,
      appTransaction: jws is String && jws.isNotEmpty ? jws : null,
    );
  }

  /// The Play Integrity nonce of [deviceId] now: the twin of `integrityNonce` in
  /// supabase/functions/_shared/install_source.ts.
  static String integrityNonce(String deviceId, DateTime at) {
    final int window = at.toUtc().millisecondsSinceEpoch ~/ 600000;
    final Digest d = sha256.convert(utf8.encode('$deviceId:$window'));
    return base64Url.encode(d.bytes).replaceAll('=', '');
  }

  @override
  Future<InstallEvidence> read({String? nonce}) async {
    try {
      switch (_os) {
        case 'windows':
          return InstallEvidence(source: windowsSource(_family()));
        case 'android':
        case 'macos':
        case 'ios':
          return fromChannel(
            await _channel.invokeMethod<Object?>('read', <String, Object?>{'nonce': ?nonce}),
          );
        default:
          return const InstallEvidence(source: InstallSources.direct);
      }
    } on Object {
      return InstallEvidence.unknown;
    }
  }
}
