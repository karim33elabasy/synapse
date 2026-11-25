import 'package:equatable/equatable.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/rules/flow_graph.dart';

/// The flow's settings sheet (ui-contract "Settings"). [id] null makes a new draft flow.
class FlowSettingsParams extends Equatable {
  const FlowSettingsParams({
    required this.nameEn,
    required this.nameAr,
    this.id,
    this.descriptionEn,
    this.descriptionAr,
    this.kind = FlowKind.sales,
    this.priority = 5,
    this.goalEvent,
    this.replyStops = true,
    this.reentry = FlowReentry.never,
    this.reentryDays,
    this.dailyEntryCap = 200,
    this.reportGroup,
  });

  final String? id;
  final String nameEn;
  final String nameAr;
  final String? descriptionEn;
  final String? descriptionAr;
  final FlowKind kind;
  final int priority;
  final String? goalEvent;
  final bool replyStops;
  final FlowReentry reentry;
  final int? reentryDays;
  final int dailyEntryCap;

  /// The report group when the member changed it (specs/019); null leaves the stored or suggested one.
  final FlowReportGroup? reportGroup;

  @override
  List<Object?> get props => <Object?>[
    id,
    nameEn,
    nameAr,
    descriptionEn,
    descriptionAr,
    kind,
    priority,
    goalEvent,
    replyStops,
    reentry,
    reentryDays,
    dailyEntryCap,
    reportGroup,
  ];
}

/// Saves the editor's steps as the flow's draft (in place while no run used it, else as a new version).
class SaveStepsParams extends Equatable {
  const SaveStepsParams({required this.flowId, required this.graph});

  final String flowId;
  final FlowGraph graph;

  @override
  List<Object?> get props => <Object?>[flowId, graph];
}

/// Activate, pause or archive a flow; [priority] is the one asked at activation when it was still the default.
class FlowStateParams extends Equatable {
  const FlowStateParams({required this.flowId, required this.state, this.priority});

  final String flowId;
  final FlowState state;
  final int? priority;

  @override
  List<Object?> get props => <Object?>[flowId, state, priority];
}

/// The flow's emergency stop: paused at once, with the reason in the audit log.
class EmergencyStopParams extends Equatable {
  const EmergencyStopParams({required this.flowId, required this.reason, required this.inside});

  final String flowId;
  final String reason;
  final int inside;

  @override
  List<Object?> get props => <Object?>[flowId, reason, inside];
}

/// "Test on my number": the version to test and whose details it uses.
class TestFlowParams extends Equatable {
  const TestFlowParams({required this.flowId, required this.versionId, required this.contactId});

  final String flowId;
  final String versionId;
  final String contactId;

  @override
  List<Object?> get props => <Object?>[flowId, versionId, contactId];
}

/// "Enter into a flow…" on the profile.
class EnterFlowParams extends Equatable {
  const EnterFlowParams({required this.flowId, required this.contactId});

  final String flowId;
  final String contactId;

  @override
  List<Object?> get props => <Object?>[flowId, contactId];
}

/// "Stop for this person", with the reason the audit log keeps.
class StopRunParams extends Equatable {
  const StopRunParams({required this.runId, required this.reason});

  final String runId;
  final String reason;

  @override
  List<Object?> get props => <Object?>[runId, reason];
}

/// "Move people to vN": waiting people of [fromVersionId] go to the step of the same key, or the one chosen.
class MigrateRunsParams extends Equatable {
  const MigrateRunsParams({
    required this.flowId,
    required this.fromVersionId,
    required this.toVersionId,
    required this.map,
  });

  final String flowId;
  final String fromVersionId;
  final String toVersionId;

  /// Old step key → new step key.
  final Map<String, String> map;

  @override
  List<Object?> get props => <Object?>[flowId, fromVersionId, toVersionId, map];
}

/// The flow screen: a flow, the period (7, 30 or 90 days) and a page of the people inside (50 a page).
class FlowNumbersParams extends Equatable {
  const FlowNumbersParams({required this.flowId, this.days = 30, this.page = 0});

  final String flowId;
  final int days;
  final int page;

  static const int pageSize = 50;

  @override
  List<Object?> get props => <Object?>[flowId, days, page];
}

/// **Duplicate**: the copy's names end with [copyWord] ("copy" in the member's language).
class DuplicateFlowParams extends Equatable {
  const DuplicateFlowParams({required this.flowId, required this.copyWord});

  final String flowId;
  final String copyWord;

  @override
  List<Object?> get props => <Object?>[flowId, copyWord];
}
