import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_numbers.dart';
import 'package:synapse/features/automation/domain/entities/flow_run.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';
import 'package:synapse/features/automation/domain/repo/flows_repo.dart';
import 'package:synapse/features/automation/domain/rules/flow_rules.dart';

typedef MemberOf = CurrentMember? Function();

Left<Failure, T> _notAllowed<T>() => Left<Failure, T>(const NotAllowedFailure());

class WatchFlowsUsecase extends StreamUsecase<List<FlowEntity>, NoParams> {
  const WatchFlowsUsecase({required this.repo});

  final FlowsRepo repo;

  @override
  Stream<Either<Failure, List<FlowEntity>>> call({required NoParams params}) => repo.watchFlows();
}

class WatchFlowProblemCountUsecase extends StreamUsecase<int, NoParams> {
  const WatchFlowProblemCountUsecase({required this.repo});

  final FlowsRepo repo;

  @override
  Stream<Either<Failure, int>> call({required NoParams params}) => repo.watchProblemCount();
}

class WatchFlowEditorUsecase extends StreamUsecase<FlowEditorData, String> {
  const WatchFlowEditorUsecase({required this.repo});

  final FlowsRepo repo;

  @override
  Stream<Either<Failure, FlowEditorData>> call({required String params}) =>
      repo.watchEditor(flowId: params);
}

class WatchOnlineUsecase extends StreamUsecase<bool, NoParams> {
  const WatchOnlineUsecase({required this.repo});

  final FlowsRepo repo;

  @override
  Stream<Either<Failure, bool>> call({required NoParams params}) => repo.watchOnline();
}

/// The settings sheet (`automation.manage`), offline; a new flow returns its id.
class SaveFlowSettingsUsecase extends MainUsecase<String, FlowSettingsParams> {
  const SaveFlowSettingsUsecase({required this.repo, required this.member});

  final FlowsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, String>> call({required FlowSettingsParams params}) async {
    if (!FlowRules.canManage(member())) {
      return _notAllowed();
    }
    final ValidationFailure? invalid = FlowRules.validate(params);
    return invalid != null ? Left<Failure, String>(invalid) : repo.saveSettings(params: params);
  }
}

/// The editor's **Save** (`automation.manage`), offline.
class SaveFlowStepsUsecase extends MainUsecase<String, SaveStepsParams> {
  const SaveFlowStepsUsecase({required this.repo, required this.member});

  final FlowsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, String>> call({required SaveStepsParams params}) async {
    if (!FlowRules.canManage(member())) {
      return _notAllowed();
    }
    if (params.graph.isEmpty) {
      return const Left<Failure, String>(NotFoundFailure());
    }
    return repo.saveSteps(params: params);
  }
}

/// Activate, Pause, Resume, Archive (`automation.manage`), offline; the server checks an activation on arrival.
class SetFlowStateUsecase extends MainUsecase<Unit, FlowStateParams> {
  const SetFlowStateUsecase({required this.repo, required this.member});

  final FlowsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, Unit>> call({required FlowStateParams params}) async =>
      FlowRules.canManage(member()) ? repo.setState(params: params) : _notAllowed();
}

class EmergencyStopFlowUsecase extends MainUsecase<Unit, EmergencyStopParams> {
  const EmergencyStopFlowUsecase({required this.repo, required this.member});

  final FlowsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, Unit>> call({required EmergencyStopParams params}) async {
    if (!FlowRules.canManage(member())) {
      return _notAllowed();
    }
    if (params.reason.trim().length < 3) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.emergencyStop(params: params);
  }
}

class DuplicateFlowUsecase extends MainUsecase<String, DuplicateFlowParams> {
  const DuplicateFlowUsecase({required this.repo, required this.member});

  final FlowsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, String>> call({required DuplicateFlowParams params}) async =>
      FlowRules.canManage(member()) ? repo.duplicate(params: params) : _notAllowed();
}

class WatchFlowNumbersUsecase extends StreamUsecase<FlowNumbers, FlowNumbersParams> {
  const WatchFlowNumbersUsecase({required this.repo});

  final FlowsRepo repo;

  @override
  Stream<Either<Failure, FlowNumbers>> call({required FlowNumbersParams params}) =>
      repo.watchNumbers(params: params);
}

class WatchPersonFlowsUsecase extends StreamUsecase<PersonFlows, String> {
  const WatchPersonFlowsUsecase({required this.repo});

  final FlowsRepo repo;

  @override
  Stream<Either<Failure, PersonFlows>> call({required String params}) =>
      repo.watchPersonFlows(contactId: params);
}

class WatchFlowRunUsecase extends StreamUsecase<FlowRunEntity?, String> {
  const WatchFlowRunUsecase({required this.repo});

  final FlowsRepo repo;

  @override
  Stream<Either<Failure, FlowRunEntity?>> call({required String params}) =>
      repo.watchRun(runId: params);
}

class SearchFlowPeopleUsecase extends MainUsecase<List<EditorOption>, String> {
  const SearchFlowPeopleUsecase({required this.repo});

  final FlowsRepo repo;

  @override
  Future<Either<Failure, List<EditorOption>>> call({required String params}) =>
      repo.searchPeople(query: params);
}

class ActiveFlowsUsecase extends MainUsecase<List<EditorOption>, NoParams> {
  const ActiveFlowsUsecase({required this.repo});

  final FlowsRepo repo;

  @override
  Future<Either<Failure, List<EditorOption>>> call({required NoParams params}) =>
      repo.activeFlows();
}

/// **Test on my number** (online, `automation.manage`).
class TestFlowUsecase extends MainUsecase<String, TestFlowParams> {
  const TestFlowUsecase({required this.repo, required this.member});

  final FlowsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, String>> call({required TestFlowParams params}) async =>
      FlowRules.canManage(member()) ? repo.testFlow(params: params) : _notAllowed();
}

class StopTestUsecase extends MainUsecase<Unit, String> {
  const StopTestUsecase({required this.repo, required this.member});

  final FlowsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, Unit>> call({required String params}) async =>
      FlowRules.canManage(member()) ? repo.stopTest(runId: params) : _notAllowed();
}

/// **Enter into a flow…** (online; `automation.manage` or `inbox.reply`).
class EnterFlowUsecase extends MainUsecase<String, EnterFlowParams> {
  const EnterFlowUsecase({required this.repo, required this.member});

  final FlowsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, String>> call({required EnterFlowParams params}) async =>
      FlowRules.canEnter(member()) ? repo.enterFlow(params: params) : _notAllowed();
}

/// **Stop for this person** (online; `automation.manage` or `patients.edit`, with a reason).
class StopFlowRunUsecase extends MainUsecase<Unit, StopRunParams> {
  const StopFlowRunUsecase({required this.repo, required this.member});

  final FlowsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, Unit>> call({required StopRunParams params}) async {
    if (!FlowRules.canStop(member()) || params.reason.trim().length < 3) {
      return _notAllowed();
    }
    return repo.stopRun(params: params);
  }
}

/// **Move people to vN** (online, `automation.manage`).
class MigrateFlowRunsUsecase extends MainUsecase<int, MigrateRunsParams> {
  const MigrateFlowRunsUsecase({required this.repo, required this.member});

  final FlowsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, int>> call({required MigrateRunsParams params}) async =>
      FlowRules.canManage(member()) ? repo.migrateRuns(params: params) : _notAllowed();
}

/// The use cases the editor calls (one object, so the route builds it once).
class FlowEditorUsecases {
  const FlowEditorUsecases({
    required this.watch,
    required this.online,
    required this.saveSteps,
    required this.saveSettings,
    required this.setState,
    required this.emergencyStop,
    required this.test,
    required this.stopTest,
    required this.watchRun,
    required this.searchPeople,
    required this.migrate,
    this.preview,
  });

  final WatchFlowEditorUsecase watch;
  final WatchOnlineUsecase online;
  final SaveFlowStepsUsecase saveSteps;
  final SaveFlowSettingsUsecase saveSettings;
  final SetFlowStateUsecase setState;
  final EmergencyStopFlowUsecase emergencyStop;
  final TestFlowUsecase test;
  final StopTestUsecase stopTest;
  final WatchFlowRunUsecase watchRun;
  final SearchFlowPeopleUsecase searchPeople;
  final MigrateFlowRunsUsecase migrate;

  /// The coach's "who would enter" (online); null where it is not set up (tests).
  final MainUsecase<EntryPreview, String>? preview;
}
