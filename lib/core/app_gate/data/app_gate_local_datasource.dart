import 'dart:convert';

import 'package:synapse/core/app_gate/domain/entities/gate_state.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';

/// The gate's notes in `device_settings` (the encrypted database; they never leave this PC). Every copy of the app
/// on the PC reads the same rows, so a lock noted in one window shows in all of them.
class AppGateLocalDatasource {
  const AppGateLocalDatasource({required this.db});

  final AppDatabase db;

  static const String keyLease = 'gate.lease';
  static const String keyBlocked = 'gate.blocked_build';
  static const String markPrefix = 'gate.mark.';

  Future<String?> read(String key) async {
    final DbRow? row = await db.getOptional(
      'SELECT value FROM ${Tables.deviceSettings} WHERE id = ?',
      <Object?>[key],
    );
    return row?['value'] as String?;
  }

  Future<void> write(String key, String? value) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM ${Tables.deviceSettings} WHERE id = ?', <Object?>[key]);
      if (value != null) {
        await tx.executeLocal(
          'INSERT INTO ${Tables.deviceSettings} (id, value) VALUES (?, ?)',
          <Object?>[key, value],
        );
      }
    });
  }

  /// Emits the gate rows whenever one of them changes.
  Stream<void> watch() {
    return db
        .watch("SELECT id, value FROM ${Tables.deviceSettings} WHERE id LIKE 'gate.%' ORDER BY id")
        .map((List<DbRow> _) {});
  }

  Future<BlockedBuild?> readBlocked() async {
    final String? text = await read(keyBlocked);
    if (text == null) {
      return null;
    }
    try {
      final Object? j = jsonDecode(text);
      if (j is! Map) {
        return null;
      }
      final DateTime? at = DateTime.tryParse('${j['at'] ?? ''}');
      final Object? version = j['version'];
      final Object? required = j['required'];
      if (version is! String || required is! String || at == null) {
        return null;
      }
      return BlockedBuild(version: version, required: required, at: at.toUtc());
    } on FormatException {
      return null;
    }
  }

  Future<void> writeBlocked(BlockedBuild? b) => write(
    keyBlocked,
    b == null
        ? null
        : jsonEncode(<String, String>{
            'version': b.version,
            'required': b.required,
            'at': b.at.toUtc().toIso8601String(),
          }),
  );
}
