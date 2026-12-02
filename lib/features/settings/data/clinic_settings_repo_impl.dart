import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/data/idle_lock_repo_impl.dart';
import 'package:synapse/core/auth/domain/entities/clinic_entity.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/settings/data/settings_remote.dart';
import 'package:synapse/features/settings/domain/entities/storage_usage.dart';
import 'package:synapse/features/settings/domain/params/staff_params.dart';
import 'package:synapse/features/settings/domain/repo/clinic_settings_repo.dart';

class ClinicSettingsRepoImpl with RepoExecutor implements ClinicSettingsRepo {
  const ClinicSettingsRepoImpl({required this.db, required this.remote, required this.identity});

  final AppDatabase db;
  final SettingsRemote remote;
  final CurrentIdentity identity;

  @override
  Stream<Either<Failure, ClinicEntity?>> watchClinic() {
    return executeStream<ClinicEntity?>(() {
      return db.watch('SELECT id, name, settings FROM ${Tables.organizations} LIMIT 1').map((
        List<DbRow> rows,
      ) {
        if (rows.isEmpty) {
          return null;
        }
        final DbRow r = rows.first;
        return ClinicEntity(
          id: r['id']! as String,
          name: (r['name'] as String?) ?? '',
          idleLockMinutes: IdleLockRepoImpl.parse(r['settings'] as String?),
        );
      });
    });
  }

  @override
  Future<Either<Failure, Unit>> setIdleLockMinutes({required SetIdleLockParams params}) {
    return execute<Unit>(() async {
      final ValidationFailure? invalid = AuthValidators.idleMinutes(params.minutes);
      if (invalid != null) {
        throw invalid;
      }
      await remote.setIdleLock(
        memberId: identity.memberId,
        orgId: identity.orgId,
        minutes: params.minutes!,
      );
      return unit;
    });
  }

  @override
  Future<Either<Failure, StorageUsage>> storageUsage() {
    return execute<StorageUsage>(() async {
      final Object? answer = await remote.rpc(
        memberId: identity.memberId,
        function: 'org_storage_usage',
        params: <String, dynamic>{'p_org': identity.orgId},
      );
      final StorageUsage? usage = StorageUsage.fromJson(answer);
      if (usage == null) {
        throw const ServerCodeException('server_error');
      }
      return usage;
    });
  }
}
