import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/automation/data/flows_remote.dart';
import 'package:synapse/features/automation/data/local_rules_datasource.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/rule_params.dart';
import 'package:synapse/features/automation/domain/repo/rules_repo.dart';

class RulesRepoImpl with RepoExecutor implements RulesRepo {
  const RulesRepoImpl({required this.local, required this.db, required this.identity, this.remote});

  final LocalRulesDatasource local;
  final AppDatabase db;
  final CurrentIdentity identity;

  /// Null where nothing reaches the server (tests, the gallery): the preview says "needs the internet".
  final FlowsRemote? remote;

  @override
  Stream<Either<Failure, List<RuleEntity>>> watchRules() => executeStream(local.watchRules);

  @override
  Stream<Either<Failure, RuleOptions>> watchOptions() => executeStream(local.watchOptions);

  @override
  Future<Either<Failure, String>> save({required SaveRuleParams params}) =>
      execute(() => local.save(params));

  @override
  Future<Either<Failure, Unit>> setState({required RuleStateParams params}) => execute(() async {
    await local.setState(params);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> delete({required String ruleId}) => execute(() async {
    await local.delete(ruleId);
    return unit;
  });

  /// The conditions as edited go with the request, so nothing needs to be saved or uploaded first.
  @override
  Future<Either<Failure, EntryPreview>> preview({required RulePreviewParams params}) =>
      execute(() async {
        final FlowsRemote? r = remote;
        if (r == null || !(await db.watchConnection().first).connected) {
          throw const NeedsInternetException();
        }
        return EntryPreview.fromJson(
          await r.rulePreview(
            memberId: identity.memberId,
            orgId: identity.orgId,
            conditions: params.conditions,
            ruleId: params.ruleId,
          ),
        );
      });
}
