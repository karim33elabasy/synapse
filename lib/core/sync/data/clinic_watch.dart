import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/core/utils/secure_store.dart';

/// Asks the server whether this PC's clinic still exists. Returns null when the answer is not
/// known (offline, server error): only a clear "no" ever wipes a PC.
typedef ClinicExists = Future<bool?> Function(String orgId);

/// `clinic_exists` through a client with no member session (after a delete the clinic's staff
/// accounts are gone, so no session is left to ask with).
ClinicExists supabaseClinicExists(SupabaseClient Function() client) {
  return (String orgId) async {
    try {
      final dynamic result = await client().rpc(
        'clinic_exists',
        params: <String, dynamic>{'p_org': orgId},
      );
      return result is bool ? result : null;
    } on Object {
      return null;
    }
  };
}

/// Shown on the sign-in screen after this PC was wiped because its clinic was deleted. Kept in
/// the secure store so it survives a restart; cleared once the PC is set up again.
class ClinicClosedNotice {
  ClinicClosedNotice({required this._store});

  static const String key = 'clinic.closed';

  /// Set (with [key]) when this PC was removed from the clinic rather than the clinic deleted (review D item 19).
  static const String pcRemovedKey = 'clinic.pc_removed';

  /// Set (with [key]) when web access was switched off for the clinic (QA round D).
  static const String webOffKey = 'clinic.web_off';

  final SecureStore _store;

  /// The deleted clinic's name ('' when it was not known), or null when there is nothing to say.
  final ValueNotifier<String?> clinic = ValueNotifier<String?>(null);

  /// True when the notice is "this PC was removed from the clinic".
  bool pcRemoved = false;

  /// True when the notice is "the clinic switched web access off".
  bool webOff = false;

  Future<void> load() async {
    try {
      pcRemoved = (await _store.read(pcRemovedKey)) == '1';
      webOff = (await _store.read(webOffKey)) == '1';
      clinic.value = await _store.read(key);
    } on Object {
      clinic.value = null;
    }
  }

  Future<void> show(String clinicName, {bool pcRemoved = false, bool webOff = false}) async {
    this.pcRemoved = pcRemoved;
    this.webOff = webOff;
    clinic.value = clinicName;
    try {
      await _store.write(pcRemovedKey, pcRemoved ? '1' : '0');
      await _store.write(webOffKey, webOff ? '1' : '0');
      await _store.write(key, clinicName);
    } on Object {
      AppLogger.error('clinic notice: could not be saved');
    }
  }

  Future<void> clear() async {
    if (clinic.value == null) {
      return;
    }
    clinic.value = null;
    try {
      await _store.delete(key);
    } on Object {
      AppLogger.error('clinic notice: could not be removed');
    }
  }
}

/// Stops a PC whose clinic was deleted on the server.
///
/// [check] asks the server; when it says the clinic is gone, [wipe] runs once: it removes the
/// clinic's data, the registration and every member session from this PC, so the app goes back
/// to the sign-in screen and nothing of the clinic stays on the PC. Checks never overlap.
class ClinicWatch {
  ClinicWatch({required this.clinicExists, required this.wipe});

  final ClinicExists clinicExists;

  /// Wipes this PC. Receives the deleted clinic's name for the notice.
  final Future<void> Function(String clinicName) wipe;

  bool _checking = false;

  /// Returns true when the clinic was found deleted and the PC was wiped.
  Future<bool> check({required String orgId, required String orgName}) async {
    if (_checking || orgId.isEmpty) {
      return false;
    }
    _checking = true;
    try {
      final bool? exists = await clinicExists(orgId);
      if (exists != false) {
        return false;
      }
      AppLogger.warn('clinic watch: this clinic was deleted on the server; wiping this PC');
      await wipe(orgName);
      return true;
    } on Object {
      AppLogger.error('clinic watch: wiping this PC failed');
      return false;
    } finally {
      _checking = false;
    }
  }
}
