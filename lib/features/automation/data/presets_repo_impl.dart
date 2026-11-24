import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/automation/data/presets_remote.dart';
import 'package:synapse/features/automation/domain/entities/preset.dart';
import 'package:synapse/features/automation/domain/failures/automation_failures.dart';
import 'package:synapse/features/automation/domain/params/preset_params.dart';
import 'package:synapse/features/automation/domain/repo/presets_repo.dart';

class PresetsRepoImpl with RepoExecutor implements PresetsRepo {
  const PresetsRepoImpl({required this.db, required this.identity, this.remote});

  final AppDatabase db;
  final CurrentIdentity identity;

  /// Null where nothing reaches the server (tests, the gallery): every action says "needs the internet".
  final PresetsRemote? remote;

  Future<PresetsRemote> _online() async {
    final PresetsRemote? r = remote;
    if (r == null || !(await db.watchConnection().first).connected) {
      throw const NeedsInternetException();
    }
    return r;
  }

  @override
  Future<Either<Failure, List<Preset>>> list() => execute(
    () async => (await _online()).list(memberId: identity.memberId, orgId: identity.orgId),
  );

  @override
  Future<Either<Failure, PresetPreview>> preview({required String presetId}) => execute(
    () async => (await _online()).preview(
      memberId: identity.memberId,
      orgId: identity.orgId,
      presetId: presetId,
    ),
  );

  @override
  Future<Either<Failure, PresetApplied>> apply({required String presetId}) => execute(
    () async => (await _online()).apply(
      memberId: identity.memberId,
      orgId: identity.orgId,
      presetId: presetId,
    ),
  );

  /// The server copies the flow as saved there, so this PC's last edits must have reached it first.
  @override
  Future<Either<Failure, int>> saveFromFlow({required SavePresetParams params}) =>
      execute(() async {
        final PresetsRemote r = await _online();
        try {
          await db
              .watchPendingUploads()
              .firstWhere((int n) => n == 0)
              .timeout(const Duration(seconds: 15));
        } on TimeoutException {
          throw AutomationRemoteFailure.of(AutomationRemoteFailure.notUploaded);
        }
        return r.saveFromFlow(memberId: identity.memberId, orgId: identity.orgId, params: params);
      });
}
