import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_repo.dart';
import 'package:synapse/features/settings/data/settings_remote.dart';

class ClinicRulesRepoImpl with RepoExecutor implements ClinicRulesRepo {
  const ClinicRulesRepoImpl({required this.db, required this.remote, required this.identity});

  final AppDatabase db;
  final SettingsRemote remote;
  final CurrentIdentity identity;

  @override
  Stream<Either<Failure, ClinicRules>> watchClinicRules() {
    return executeStream<ClinicRules>(() {
      return db
          .watch('SELECT settings, timezone, currency FROM ${Tables.organizations} LIMIT 1')
          .map((List<DbRow> rows) {
            if (rows.isEmpty) {
              return const ClinicRules();
            }
            final DbRow r = rows.first;
            return ClinicRules.fromSettings(
              parseSettings(r['settings'] as String?),
              timezone: r['timezone'] as String?,
              currency: r['currency'] as String?,
            );
          });
    });
  }

  static Map<String, dynamic> parseSettings(String? raw) {
    if (raw == null || raw.isEmpty) {
      return const <String, dynamic>{};
    }
    try {
      final Object? v = jsonDecode(raw);
      return v is Map<String, dynamic> ? v : const <String, dynamic>{};
    } on FormatException {
      return const <String, dynamic>{};
    }
  }

  @override
  Future<Either<Failure, Unit>> saveClinicRules({required Map<String, dynamic> patch}) {
    return execute<Unit>(() async {
      await remote.setClinicRules(memberId: identity.memberId, orgId: identity.orgId, patch: patch);
      return unit;
    });
  }
}
