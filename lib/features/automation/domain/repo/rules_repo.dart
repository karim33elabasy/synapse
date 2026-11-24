import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/automation/domain/entities/next_step.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/rule_params.dart';

/// The clinic's rules (specs/017 US3). Writing works offline (`merge_row`, `automation.manage`); switching a rule on
/// is checked by the server when it arrives (`activate_rule`; a refusal comes back as `activation_problem`).
/// "How many would this affect?" needs the internet.
abstract class RulesRepo {
  /// Every rule that is not deleted: the clinic's first, then by event and priority.
  Stream<Either<Failure, List<RuleEntity>>> watchRules();

  /// What a rule can name, and whether this PC is online.
  Stream<Either<Failure, RuleOptions>> watchOptions();

  /// Saves; returns the rule's id.
  Future<Either<Failure, String>> save({required SaveRuleParams params});

  Future<Either<Failure, Unit>> setState({required RuleStateParams params});

  /// Removes a rule (it stops at once).
  Future<Either<Failure, Unit>> delete({required String ruleId});

  /// Online: who the conditions match now, the rule's fires of 30 days, WhatsApp states and permission.
  Future<Either<Failure, EntryPreview>> preview({required RulePreviewParams params});

  /// "N patients had this in the last D days": the server's `backfill_count` when online and the rule is saved there,
  /// else the same count from this PC's synced visits.
  Future<Either<Failure, int>> backfillCount({required BackfillCountParams params});
}
