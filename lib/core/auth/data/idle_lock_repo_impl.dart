import 'dart:async';
import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/clinic_entity.dart';
import 'package:synapse/core/auth/domain/repo/idle_lock_repo.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/device_settings_cols.dart';
import 'package:synapse/core/db/cols/organizations_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';

class IdleLockRepoImpl with RepoExecutor implements IdleLockRepo {
  const IdleLockRepoImpl({required this.db});

  final AppDatabase db;

  /// Reads `organizations.settings.idle_lock_minutes`; anything missing or out of range reads
  /// as the default.
  static int parse(String? settingsJson) {
    if (settingsJson == null || settingsJson.isEmpty) {
      return ClinicEntity.defaultIdleLockMinutes;
    }
    try {
      final Object? value = (jsonDecode(settingsJson) as Map<String, dynamic>)['idle_lock_minutes'];
      if (value is num && value == value.truncate() && value >= 1 && value <= 30) {
        return value.toInt();
      }
    } on Object {
      // fall through to the default
    }
    return ClinicEntity.defaultIdleLockMinutes;
  }

  /// This PC's own choice (Settings > Clinic > "This PC"), in `device_settings`; null follows the clinic.
  static const String deviceKey = 'idle_lock_minutes';

  /// Marks that this PC already dropped its own choice of 5 or 10 (the old defaults) once.
  static const String resetMarkerKey = 'idle_lock_default_15_reset';

  /// One time per PC, when the clinic default became 15 for everyone: a PC choice equal to an old
  /// default (5 or 10) follows the clinic again; any other explicit choice stays.
  static Future<void> resetOldDefaultChoice(AppDatabase db) async {
    await db.writeTransaction((DbTransaction tx) async {
      final List<DbRow> done = await tx.getAll(
        'SELECT 1 FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
        <Object?>[resetMarkerKey],
      );
      if (done.isNotEmpty) {
        return;
      }
      await tx.executeLocal(
        'DELETE FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ? '
        "AND ${DeviceSettingsCols.value} IN ('5', '10')",
        <Object?>[deviceKey],
      );
      await tx.executeLocal(
        'INSERT INTO ${Tables.deviceSettings} (${CommonCols.id}, ${DeviceSettingsCols.value}) '
        "VALUES (?, '1')",
        <Object?>[resetMarkerKey],
      );
    });
  }

  /// A PC's own minutes: 1 to 30, else null (follow the clinic).
  static int? parseDevice(String? value) {
    final int? m = int.tryParse(value ?? '');
    return m != null && m >= 1 && m <= 30 ? m : null;
  }

  /// What this PC uses: its own choice when set, else the clinic's.
  @override
  Stream<Either<Failure, int>> watchIdleLockMinutes() {
    return executeStream<int>(() {
      unawaited(resetOldDefaultChoice(db));
      return db
          .watch(
            'SELECT (SELECT ${OrganizationsCols.settings} FROM ${Tables.organizations} LIMIT 1) '
            'AS settings, (SELECT ${DeviceSettingsCols.value} FROM ${Tables.deviceSettings} '
            "WHERE ${CommonCols.id} = '$deviceKey') AS device",
          )
          .map((List<DbRow> rows) {
            final DbRow? r = rows.isEmpty ? null : rows.first;
            return parseDevice(r?['device'] as String?) ?? parse(r?['settings'] as String?);
          })
          .distinct();
    });
  }
}
