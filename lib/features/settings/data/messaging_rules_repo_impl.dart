import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/settings/data/messaging_rules_datasource.dart';
import 'package:synapse/features/settings/domain/entities/messaging_rules.dart';
import 'package:synapse/features/settings/domain/repo/messaging_rules_repo.dart';

class MessagingRulesRepoImpl with RepoExecutor implements MessagingRulesRepo {
  const MessagingRulesRepoImpl({required this.local});

  final LocalMessagingRulesDatasource local;

  @override
  Stream<Either<Failure, MessagingRules?>> watch() => executeStream(local.watch);

  @override
  Future<Either<Failure, Unit>> save({required MessagingRules rules}) => execute(() async {
    await local.save(rules);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> setPaused({
    required String id,
    required bool paused,
    String? reason,
  }) => execute(() async {
    await local.setPaused(id, paused: paused, reason: reason);
    return unit;
  });
}
