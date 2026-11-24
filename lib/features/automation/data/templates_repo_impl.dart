import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/automation/data/automation_remote.dart';
import 'package:synapse/features/automation/data/local_templates_datasource.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/failures/automation_failures.dart';
import 'package:synapse/features/automation/domain/params/template_params.dart';
import 'package:synapse/features/automation/domain/repo/templates_repo.dart';

class TemplatesRepoImpl with RepoExecutor implements TemplatesRepo {
  const TemplatesRepoImpl({
    required this.local,
    required this.db,
    required this.identity,
    this.remote,
  });

  final LocalTemplatesDatasource local;
  final AppDatabase db;
  final CurrentIdentity identity;

  /// Null where nothing reaches the server (tests, the gallery): online actions say "needs the internet".
  final AutomationRemote? remote;

  /// How long a submit waits for this PC's changes to reach the server.
  static const Duration uploadWait = Duration(seconds: 15);

  Future<AutomationRemote> _online() async {
    final AutomationRemote? r = remote;
    if (r == null || !(await db.watchConnection().first).connected) {
      throw const NeedsInternetException();
    }
    return r;
  }

  @override
  Stream<Either<Failure, List<MessageTemplateEntity>>> watchTemplates() =>
      executeStream(local.watchTemplates);

  @override
  Stream<Either<Failure, TemplatesContext>> watchContext() => executeStream(local.watchContext);

  @override
  Future<Either<Failure, String>> save({required SaveTemplateParams params}) =>
      execute(() => local.save(params));

  @override
  Future<Either<Failure, Unit>> delete({required MessageTemplateEntity template}) =>
      execute(() async {
        if (template.isSession || template.metaTemplateId == null) {
          await local.deleteLocal(template.id);
        } else {
          await (await _online()).delete(memberId: identity.memberId, templateId: template.id);
        }
        return unit;
      });

  /// Meta reads the server's copy, so the PC's last edits must have arrived there first.
  @override
  Future<Either<Failure, String>> submit({required String templateId}) => execute(() async {
    final AutomationRemote r = await _online();
    try {
      await db.watchPendingUploads().firstWhere((int n) => n == 0).timeout(uploadWait);
    } on TimeoutException {
      throw AutomationRemoteFailure.of(AutomationRemoteFailure.notUploaded);
    }
    return r.submit(memberId: identity.memberId, templateId: templateId);
  });

  @override
  Future<Either<Failure, int>> refresh({String? templateId}) => execute(
    () async => (await _online()).refresh(
      memberId: identity.memberId,
      templateId: templateId,
      orgId: templateId == null ? identity.orgId : null,
    ),
  );

  @override
  Future<Either<Failure, Map<String, String>>> valuesFor({String? contactId}) =>
      execute(() => local.valuesFor(contactId));
}
