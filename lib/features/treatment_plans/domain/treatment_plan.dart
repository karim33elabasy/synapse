import 'package:equatable/equatable.dart';

enum PlanStatus {
  proposed('proposed'),
  accepted('accepted'),
  declined('declined'),
  done('done'),
  cancelled('cancelled');

  const PlanStatus(this.value);

  final String value;

  static PlanStatus fromValue(Object? v) =>
      values.firstWhere((PlanStatus s) => s.value == v, orElse: () => proposed);

  /// Still being worked on (steps can be added and done).
  bool get isOpen => this == proposed || this == accepted;
}

enum StepStatus {
  planned('planned'),
  done('done'),
  skipped('skipped');

  const StepStatus(this.value);

  final String value;

  static StepStatus fromValue(Object? v) =>
      values.firstWhere((StepStatus s) => s.value == v, orElse: () => planned);
}

/// One step of a plan: a service (or a few words), the teeth, the visit it belongs to, the estimated price.
class PlanStep extends Equatable {
  const PlanStep({
    required this.id,
    required this.planId,
    required this.name,
    required this.stage,
    required this.priceMinor,
    required this.status,
    this.itemId,
    this.site,
    this.qty = 1,
    this.labName,
    this.labDueOn,
    this.labSentOn,
    this.labReceivedOn,
    this.labTryInOn,
  });

  final String id;
  final String planId;

  /// The service's name, or the words typed.
  final String name;
  final String? itemId;

  /// FDI tooth numbers ("11,21") or a few words.
  final String? site;

  /// The visit (1, 2, ...) the step is planned in.
  final int stage;
  final int qty;

  /// Estimated when planned, for all [qty].
  final int priceMinor;
  final StepStatus status;
  final String? labName;
  final DateTime? labDueOn;

  /// specs/031 F-08: the lab case's clinical dates (the lab's bill is a vendor bill, `lib/features/vendors`).
  final DateTime? labSentOn;
  final DateTime? labReceivedOn;
  final DateTime? labTryInOn;

  @override
  List<Object?> get props => <Object?>[
    id,
    name,
    itemId,
    site,
    stage,
    qty,
    priceMinor,
    status,
    labName,
    labDueOn,
    labSentOn,
    labReceivedOn,
    labTryInOn,
  ];
}

class TreatmentPlan extends Equatable {
  const TreatmentPlan({
    required this.id,
    required this.contactId,
    required this.title,
    required this.status,
    required this.proposedAt,
    this.doctorId,
    this.doctorName,
    this.declineReason,
    this.steps = const <PlanStep>[],
  });

  final String id;
  final String contactId;
  final String title;
  final PlanStatus status;
  final DateTime proposedAt;
  final String? doctorId;
  final String? doctorName;
  final String? declineReason;
  final List<PlanStep> steps;

  List<PlanStep> get _counted =>
      steps.where((PlanStep s) => s.status != StepStatus.skipped).toList();

  int get totalMinor => _counted.fold<int>(0, (int a, PlanStep s) => a + s.priceMinor);

  int get doneCount => steps.where((PlanStep s) => s.status == StepStatus.done).length;

  int get countedSteps => _counted.length;

  /// Every counted step is done.
  bool get isComplete => countedSteps > 0 && doneCount == countedSteps;

  /// The visits of the plan in order, each with its steps.
  Map<int, List<PlanStep>> get byStage {
    final Map<int, List<PlanStep>> out = <int, List<PlanStep>>{};
    for (final PlanStep s in steps) {
      out.putIfAbsent(s.stage, () => <PlanStep>[]).add(s);
    }
    return Map<int, List<PlanStep>>.fromEntries(
      out.entries.toList()..sort(
        (MapEntry<int, List<PlanStep>> a, MapEntry<int, List<PlanStep>> b) =>
            a.key.compareTo(b.key),
      ),
    );
  }

  @override
  List<Object?> get props => <Object?>[id, title, status, doctorId, declineReason, steps];
}

/// A service of the catalogue to plan (its name and the default price).
class PlanService extends Equatable {
  const PlanService({required this.id, required this.name, required this.priceMinor});

  final String id;
  final String name;
  final int priceMinor;

  @override
  List<Object?> get props => <Object?>[id, name, priceMinor];
}

/// A doctor who can propose a plan.
class PlanDoctor extends Equatable {
  const PlanDoctor({required this.id, required this.name});

  final String id;
  final String name;

  @override
  List<Object?> get props => <Object?>[id, name];
}
