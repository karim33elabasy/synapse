import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/dev_tools.dart';

/// Readiness F2: the gallery's tools that write (fill a test clinic, load or clear sample
/// patients) run only in a development build AND only in a sandbox clinic: one whose
/// `organizations.settings` carry `"sandbox": true` (set by the Synapse team, e.g. for the QA
/// clinics). A review build opened in a real clinic writes nothing.
abstract class SandboxGuard {
  /// Throws [NotAllowedFailure] unless both hold.
  static Future<void> check(AppDatabase db) async {
    if (!DevTools.enabled) {
      throw const NotAllowedFailure();
    }
    final DbRow? org = await db.getOptional('SELECT settings FROM ${Tables.organizations} LIMIT 1');
    if (!isSandbox(org?['settings'])) {
      throw const NotAllowedFailure();
    }
  }

  /// True only for settings (a JSON text or map) holding `"sandbox": true`.
  static bool isSandbox(Object? settings) {
    try {
      final Object? v = settings is String ? jsonDecode(settings) : settings;
      return v is Map && v['sandbox'] == true;
    } on Object {
      return false;
    }
  }
}
