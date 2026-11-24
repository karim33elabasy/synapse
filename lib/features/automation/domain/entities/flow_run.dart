import 'package:equatable/equatable.dart';

/// One line of a run's log (`flow_runs.test_log` / `send_log`): a step done, a "would do" of a test run, a send
/// skipped, expired or failed with its reason.
class RunLogLine extends Equatable {
  const RunLogLine({required this.at, this.stepId, this.would, this.result, this.reason, this.to});

  final DateTime at;
  final String? stepId;

  /// A test run's side effect that was not applied: `tag_add`, `tag_remove`, `stage`, `task`, `notify`,
  /// `manual_message`, `call_task`, `goto_flow`.
  final String? would;

  /// `started`, `skip`, `expire`, `failed`.
  final String? result;
  final String? reason;

  /// The test number a test run sends to.
  final String? to;

  @override
  List<Object?> get props => <Object?>[at, stepId, would, result, reason, to];
}

/// A message a run sent (from `messages.run_id`), for the test run sheet.
class RunMessage extends Equatable {
  const RunMessage({required this.at, required this.body, required this.state});

  final DateTime at;
  final String body;

  /// `messages.state`: sent, delivered, read, failed…
  final String state;

  @override
  List<Object?> get props => <Object?>[at, body, state];
}

/// One person in one flow (`flow_runs`).
class FlowRunEntity extends Equatable {
  const FlowRunEntity({
    required this.id,
    required this.flowId,
    required this.contactId,
    required this.status,
    required this.enteredAt,
    this.flowNameEn,
    this.flowNameAr,
    this.flowKey = '',
    this.versionId,
    this.contactName,
    this.currentStepId,
    this.stepKind,
    this.stepNumber,
    this.nextAt,
    this.waitingFor,
    this.endedAt,
    this.endReason,
    this.isTest = false,
    this.log = const <RunLogLine>[],
    this.messages = const <RunMessage>[],
  });

  final String id;
  final String flowId;
  final String contactId;

  /// active, waiting, goal, ended, stopped, handed_over, replaced, expired, failed, merged.
  final String status;
  final DateTime enteredAt;
  final String? flowNameEn;
  final String? flowNameAr;
  final String flowKey;
  final String? versionId;
  final String? contactName;
  final String? currentStepId;
  final String? stepKind;
  final int? stepNumber;
  final DateTime? nextAt;
  final String? waitingFor;
  final DateTime? endedAt;
  final String? endReason;
  final bool isTest;

  /// test_log for a test run, send_log for a real one, oldest first.
  final List<RunLogLine> log;
  final List<RunMessage> messages;

  bool get isLive => status == 'active' || status == 'waiting';

  /// An entry that never started (care first, lower priority): shown as "skipped".
  bool get wasSkipped => endReason == 'care_first' || endReason == 'lower_priority';

  String flowName(String lang) {
    final String? a = lang == 'ar' ? flowNameAr : flowNameEn;
    final String? b = lang == 'ar' ? flowNameEn : flowNameAr;
    return (a?.trim().isNotEmpty ?? false)
        ? a!.trim()
        : ((b?.trim().isNotEmpty ?? false) ? b!.trim() : flowKey);
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    flowId,
    contactId,
    status,
    enteredAt,
    flowNameEn,
    flowNameAr,
    flowKey,
    versionId,
    contactName,
    currentStepId,
    stepKind,
    stepNumber,
    nextAt,
    waitingFor,
    endedAt,
    endReason,
    isTest,
    log,
    messages,
  ];
}

/// The person's flows on the profile: live runs, runs ended in 90 days, and the count for members who cannot see
/// runs (`contacts.live_flows`).
class PersonFlows extends Equatable {
  const PersonFlows({
    this.live = const <FlowRunEntity>[],
    this.ended = const <FlowRunEntity>[],
    this.liveCount = 0,
  });

  final List<FlowRunEntity> live;
  final List<FlowRunEntity> ended;
  final int liveCount;

  @override
  List<Object?> get props => <Object?>[live, ended, liveCount];
}
