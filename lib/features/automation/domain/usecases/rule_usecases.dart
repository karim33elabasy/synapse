import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/entities/next_step.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/rule_params.dart';
import 'package:synapse/features/automation/domain/repo/flows_repo.dart';
import 'package:synapse/features/automation/domain/repo/rules_repo.dart';
import 'package:synapse/features/automation/domain/rules/flow_rules.dart';
import 'package:synapse/features/automation/domain/rules/rule_rules.dart';
import 'package:synapse/features/automation/domain/usecases/flow_usecases.dart';

Left<Failure, T> _notAllowed<T>() => Left<Failure, T>(const NotAllowedFailure());

class WatchRulesUsecase extends StreamUsecase<List<RuleEntity>, NoParams> {
  const WatchRulesUsecase({required this.repo});

  final RulesRepo repo;

  @override
  Stream<Either<Failure, List<RuleEntity>>> call({required NoParams params}) => repo.watchRules();
}

class WatchRuleOptionsUsecase extends StreamUsecase<RuleOptions, NoParams> {
  const WatchRuleOptionsUsecase({required this.repo});

  final RulesRepo repo;

  @override
  Stream<Either<Failure, RuleOptions>> call({required NoParams params}) => repo.watchOptions();
}

/// Saves a rule (`automation.manage`), offline; with [SaveRuleParams.activate] it is switched on too.
class SaveRuleUsecase extends MainUsecase<String, SaveRuleParams> {
  const SaveRuleUsecase({required this.repo, required this.member});

  final RulesRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, String>> call({required SaveRuleParams params}) async {
    if (!RuleRules.canManage(member())) {
      return _notAllowed();
    }
    final ValidationFailure? invalid = RuleRules.validate(params);
    return invalid != null ? Left<Failure, String>(invalid) : repo.save(params: params);
  }
}

/// Switch on, pause or resume (`automation.manage`), offline.
class SetRuleStateUsecase extends MainUsecase<Unit, RuleStateParams> {
  const SetRuleStateUsecase({required this.repo, required this.member});

  final RulesRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, Unit>> call({required RuleStateParams params}) async =>
      RuleRules.canManage(member()) ? repo.setState(params: params) : _notAllowed();
}

class DeleteRuleUsecase extends MainUsecase<Unit, String> {
  const DeleteRuleUsecase({required this.repo, required this.member});

  final RulesRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, Unit>> call({required String params}) async =>
      RuleRules.canManage(member()) ? repo.delete(ruleId: params) : _notAllowed();
}

/// **How many would this affect?** (online, `automation.view`).
class PreviewRuleUsecase extends MainUsecase<EntryPreview, RulePreviewParams> {
  const PreviewRuleUsecase({required this.repo, required this.member});

  final RulesRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, EntryPreview>> call({required RulePreviewParams params}) async =>
      RuleRules.canView(member()) ? repo.preview(params: params) : _notAllowed();
}

/// The activation dialog's count (decision 10, `automation.view`): online from the server, else from this PC.
class BackfillCountUsecase extends MainUsecase<int, BackfillCountParams> {
  const BackfillCountUsecase({required this.repo, required this.member});

  final RulesRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, int>> call({required BackfillCountParams params}) async {
    if (!RuleRules.canView(member())) {
      return _notAllowed();
    }
    return BackfillPeriod.days.contains(params.days)
        ? repo.backfillCount(params: params)
        : const Left<Failure, int>(
            ValidationFailure(field: 'days', messageKey: AutomationStrings.bfCountFailed),
          );
  }
}

/// The coach's "who would enter" of a flow (online, `automation.view`).
class PreviewFlowUsecase extends MainUsecase<EntryPreview, String> {
  const PreviewFlowUsecase({required this.repo, required this.member});

  final FlowsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, EntryPreview>> call({required String params}) async =>
      FlowRules.canView(member()) ? repo.preview(flowId: params) : _notAllowed();
}

/// **Enter into a flow…** for a selection of the patients list (online; `automation.manage` or `inbox.reply`; a
/// reason for more than 20 people).
class EnterFlowManyUsecase extends MainUsecase<EnterManyResult, EnterFlowManyParams> {
  const EnterFlowManyUsecase({required this.repo, required this.member});

  final FlowsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, EnterManyResult>> call({required EnterFlowManyParams params}) async {
    if (!FlowRules.canEnter(member())) {
      return _notAllowed();
    }
    if (params.contactIds.isEmpty || params.contactIds.length > EnterFlowManyParams.max) {
      return const Left<Failure, EnterManyResult>(
        ValidationFailure(field: 'people', messageKey: AutomationStrings.ruleEnterManyCount),
      );
    }
    if (params.needsReason && params.reason.trim().length < 3) {
      return const Left<Failure, EnterManyResult>(
        ValidationFailure(field: 'reason', messageKey: AutomationStrings.ruleEnterManyReasonNeeded),
      );
    }
    return repo.enterMany(params: params);
  }
}

/// The bell notes of rules and flow steps for a member (their own and their role's), newer than a moment.
class WatchEngineNotesUsecase extends StreamUsecase<List<EngineNote>, EngineNotesParams> {
  const WatchEngineNotesUsecase({required this.repo});

  final FlowsRepo repo;

  @override
  Stream<Either<Failure, List<EngineNote>>> call({required EngineNotesParams params}) =>
      repo.watchNotes(memberId: params.memberId, since: params.since);
}

class EngineNotesParams {
  const EngineNotesParams({required this.memberId, required this.since});

  final String memberId;
  final DateTime since;
}

/// The use cases of Automation › Rules (one object, so the route builds it once).
class RulesUsecases {
  const RulesUsecases({
    required this.watch,
    required this.options,
    required this.online,
    required this.save,
    required this.setState,
    required this.delete,
    required this.preview,
    required this.backfillCount,
  });

  final WatchRulesUsecase watch;
  final WatchRuleOptionsUsecase options;
  final WatchOnlineUsecase online;
  final SaveRuleUsecase save;
  final SetRuleStateUsecase setState;
  final DeleteRuleUsecase delete;
  final PreviewRuleUsecase preview;
  final BackfillCountUsecase backfillCount;
}
