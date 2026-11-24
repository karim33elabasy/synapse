import 'package:equatable/equatable.dart';
import 'package:synapse/features/automation/domain/entities/flow_run.dart';

/// One step's numbers over the period, all versions joined by step key (`flow_step_stats`).
class StepNumbers extends Equatable {
  const StepNumbers({
    required this.stepKey,
    required this.kind,
    this.number = 0,
    this.entered = 0,
    this.sent = 0,
    this.delivered = 0,
    this.read = 0,
    this.replied = 0,
    this.failed = 0,
    this.expired = 0,
    this.skipped = const <String, int>{},
  });

  final String stepKey;
  final String kind;

  /// The step's number in the live version (0 when it is no longer there).
  final int number;
  final int entered;
  final int sent;
  final int delivered;
  final int read;
  final int replied;
  final int failed;
  final int expired;

  /// Skipped sends and entries by reason (do_not_message, quiet_hours, care_first…).
  final Map<String, int> skipped;

  int get skippedTotal => skipped.values.fold<int>(0, (int a, int b) => a + b);

  @override
  List<Object?> get props => <Object?>[
    stepKey,
    kind,
    number,
    entered,
    sent,
    delivered,
    read,
    replied,
    failed,
    expired,
    skipped,
  ];
}

/// One side of an A/B split.
class SplitSide extends Equatable {
  const SplitSide({required this.side, this.entered = 0, this.replied = 0, this.booked = 0});

  /// `a` or `b`.
  final String side;
  final int entered;
  final int replied;
  final int booked;

  @override
  List<Object?> get props => <Object?>[side, entered, replied, booked];
}

/// The flow screen (ui-contract "Flow screen") for a period of days.
class FlowNumbers extends Equatable {
  const FlowNumbers({
    this.flowNameEn,
    this.flowNameAr,
    this.entered = 0,
    this.goal = 0,
    this.booked = 0,
    this.paidMinor = 0,
    this.currency = 'EGP',
    this.costUsdMicro = 0,
    this.freeCount = 0,
    this.savedUsdMicro = 0,
    this.steps = const <StepNumbers>[],
    this.sides = const <SplitSide>[],
    this.inside = const <FlowRunEntity>[],
    this.insideTotal = 0,
  });

  final String? flowNameEn;
  final String? flowNameAr;
  final int entered;
  final int goal;
  final int booked;

  /// Money "after the flow": payments by these people within 120 days of entering (decision 9).
  final int paidMinor;
  final String currency;
  final int costUsdMicro;
  final int freeCount;

  /// What the free sends would have cost as utility messages (an estimate).
  final int savedUsdMicro;
  final List<StepNumbers> steps;
  final List<SplitSide> sides;

  /// One page of the people inside now.
  final List<FlowRunEntity> inside;
  final int insideTotal;

  String flowName(String lang) =>
      (lang == 'ar' ? (flowNameAr ?? flowNameEn) : (flowNameEn ?? flowNameAr)) ?? '';

  @override
  List<Object?> get props => <Object?>[
    flowNameEn,
    flowNameAr,
    entered,
    goal,
    booked,
    paidMinor,
    currency,
    costUsdMicro,
    freeCount,
    savedUsdMicro,
    steps,
    sides,
    inside,
    insideTotal,
  ];
}
