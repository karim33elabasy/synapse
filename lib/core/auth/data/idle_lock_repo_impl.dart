import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/clinic_entity.dart';
import 'package:synapse/core/auth/domain/repo/idle_lock_repo.dart';
import 'package:synapse/core/db/app_database.dart';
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

  @override
  Stream<Either<Failure, int>> watchIdleLockMinutes() {
    return executeStream<int>(() {
      return db
          .watch('SELECT ${OrganizationsCols.settings} FROM ${Tables.organizations} LIMIT 1')
          .map((List<DbRow> rows) => parse(rows.isEmpty ? null : rows.first['settings'] as String?))
          .distinct();
    });
  }
}
