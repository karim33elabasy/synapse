import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';

/// The clinic logo on this PC (specs/006 research R12): downloaded once, and again when the clinic's
/// `brand.logo_path` changes, then read from the app data folder, so printing works offline.
class LogoCache {
  const LogoCache({required this.db, required this.download});

  static const String _key = 'brand_logo';

  final AppDatabase db;

  /// Fetches the file at a storage path. Throws when offline: the cached copy is used then.
  final Future<Uint8List> Function(String path) download;

  Future<String?> _sourcePath() async {
    final DbRow? org = await db.getOptional('SELECT brand FROM ${Tables.organizations} LIMIT 1');
    try {
      final Object? d = jsonDecode((org?['brand'] as String?) ?? '{}');
      final Object? p = d is Map<String, dynamic> ? d['logo_path'] : null;
      return p is String && p.isNotEmpty ? p : null;
    } on Object {
      return null;
    }
  }

  Future<File> _file() async {
    final Directory dir = await getApplicationSupportDirectory();
    return File('${dir.path}/clinic_logo.bin');
  }

  /// The logo bytes, or null when the clinic has none (or it cannot be had yet).
  Future<List<int>?> bytes() async {
    try {
      final String? source = await _sourcePath();
      if (source == null) {
        return null;
      }
      final File f = await _file();
      final DbRow? seen = await db.getOptional(
        'SELECT value FROM ${Tables.deviceSettings} WHERE id = ?',
        <Object?>[_key],
      );
      if (f.existsSync() && seen?['value'] == source) {
        return await f.readAsBytes();
      }
      try {
        final Uint8List fresh = await download(source);
        await f.writeAsBytes(fresh);
        await db.writeTransaction((DbTransaction tx) async {
          await tx.executeLocal('DELETE FROM ${Tables.deviceSettings} WHERE id = ?', <Object?>[
            _key,
          ]);
          await tx.executeLocal(
            'INSERT INTO ${Tables.deviceSettings} (id, value) VALUES (?, ?)',
            <Object?>[_key, source],
          );
        });
        return fresh;
      } on Object {
        // Offline or not allowed: an older copy still prints.
        return f.existsSync() ? await f.readAsBytes() : null;
      }
    } on Object {
      return null;
    }
  }
}
