import 'package:equatable/equatable.dart';
import 'package:synapse/features/setup/domain/clinic_kind.dart';

/// When the patient pays the visit fee (`settings.money.fee_due`).
enum FeeDue {
  onArrival('on_arrival'),
  onVisit('on_visit');

  const FeeDue(this.wire);
  final String wire;
}

/// Who takes the money at the front.
enum Collector { front, cashier }

/// How follow-up visits are decided (`settings.booking.follow_up.mode`).
enum FollowUpMode {
  auto('auto'),
  doctorDecides('doctor_decides'),
  none('none');

  const FollowUpMode(this.wire);
  final String wire;
}

class RecipeFollowUp extends Equatable {
  const RecipeFollowUp({required this.mode, this.days, this.paid = false});

  final FollowUpMode mode;
  final int? days;
  final bool paid;

  @override
  List<Object?> get props => <Object?>[mode, days, paid];
}

/// A named working period with its hours (minutes from midnight).
class RecipePeriod extends Equatable {
  const RecipePeriod({required this.key, required this.fromMin, required this.toMin});

  final String key;
  final int fromMin;
  final int toMin;

  @override
  List<Object?> get props => <Object?>[key, fromMin, toMin];
}

/// One staff role the guide suggests adding, and how many.
class StaffSuggestion extends Equatable {
  const StaffSuggestion({required this.role, required this.count});

  /// A role preset key: receptionist, room_assistant, cashier, branch_manager.
  final String role;
  final int count;

  @override
  List<Object?> get props => <Object?>[role, count];
}

/// How the staff suggestion is counted for one role.
class _StaffRule {
  const _StaffRule(this.role, {this.count = 0, this.perExtraBranch = 0, this.perDoctors = 0});

  final String role;
  final int count;
  final int perExtraBranch;
  final int perDoctors;

  int countFor(int branches, int doctors) {
    int n = count;
    if (perExtraBranch > 0) {
      n += perExtraBranch * (branches > 1 ? branches - 1 : 0);
    }
    if (perDoctors > 0 && doctors > 0) {
      n += (doctors + perDoctors - 1) ~/ perDoctors;
    }
    return n;
  }
}

/// A value the guide pre-selects, and whether it is the recipe's recommendation (nothing saved yet).
class Recommended<T> extends Equatable {
  const Recommended(this.value, {required this.isRecommended});

  /// The saved value always wins over the recipe's.
  factory Recommended.pick({required T? saved, required T recipe}) => saved != null
      ? Recommended<T>(saved, isRecommended: false)
      : Recommended<T>(recipe, isRecommended: true);

  final T value;
  final bool isRecommended;

  @override
  List<Object?> get props => <Object?>[value, isRecommended];
}

/// The recommended answers for one kind of clinic (specs/012 research §1.3). The values match
/// `specs/012-setup-wizard/contracts/recipe-cases.json`, which the tests compare against.
class ClinicRecipe extends Equatable {
  const ClinicRecipe._({
    required this.kind,
    required this.feeDue,
    required this.collector,
    required this.policy,
    required this.workMode,
    required this.followUp,
    required this.printSlipOnArrival,
    required this._staff,
    this.slotMinutes,
    this.periodMax,
    this.periods = const <RecipePeriod>[],
  });

  final ClinicKind kind;
  final FeeDue feeDue;
  final Collector collector;

  /// A booking policy wire name: fixed_time, mixed, period, booking_order, walk_in.
  final String policy;
  final int? slotMinutes;
  final int? periodMax;
  final List<RecipePeriod> periods;

  /// reception_all or doctor_records.
  final String workMode;
  final RecipeFollowUp followUp;
  final bool printSlipOnArrival;
  final List<_StaffRule> _staff;

  /// The recipe for [kind]; no answer yet means "Something else".
  static ClinicRecipe of(ClinicKind? kind) => _recipes[kind ?? ClinicKind.other]!;

  /// The staff the guide suggests adding for a clinic with [branches] and [doctors].
  List<StaffSuggestion> staffFor({required int branches, required int doctors}) =>
      <StaffSuggestion>[
        for (final _StaffRule r in _staff)
          if (r.countFor(branches, doctors) > 0)
            StaffSuggestion(role: r.role, count: r.countFor(branches, doctors)),
      ];

  static const RecipePeriod _morning10 = RecipePeriod(key: 'morning', fromMin: 600, toMin: 840);
  static const RecipePeriod _morning9 = RecipePeriod(key: 'morning', fromMin: 540, toMin: 840);
  static const RecipePeriod _evening17to22 = RecipePeriod(
    key: 'evening',
    fromMin: 1020,
    toMin: 1320,
  );
  static const RecipePeriod _evening17to21 = RecipePeriod(
    key: 'evening',
    fromMin: 1020,
    toMin: 1260,
  );

  static const Map<ClinicKind, ClinicRecipe> _recipes = <ClinicKind, ClinicRecipe>{
    ClinicKind.solo: ClinicRecipe._(
      kind: ClinicKind.solo,
      feeDue: FeeDue.onArrival,
      collector: Collector.front,
      policy: 'booking_order',
      periodMax: 30,
      periods: <RecipePeriod>[_evening17to22],
      workMode: 'reception_all',
      followUp: RecipeFollowUp(mode: FollowUpMode.auto, days: 14),
      printSlipOnArrival: true,
      staff: <_StaffRule>[_StaffRule('room_assistant', count: 1)],
    ),
    ClinicKind.polyclinic: ClinicRecipe._(
      kind: ClinicKind.polyclinic,
      feeDue: FeeDue.onArrival,
      collector: Collector.front,
      policy: 'period',
      periodMax: 20,
      periods: <RecipePeriod>[_morning10, _evening17to22],
      workMode: 'reception_all',
      followUp: RecipeFollowUp(mode: FollowUpMode.auto, days: 14),
      printSlipOnArrival: true,
      staff: <_StaffRule>[
        _StaffRule('receptionist', count: 2),
        _StaffRule('branch_manager', perExtraBranch: 1),
      ],
    ),
    ClinicKind.dental: ClinicRecipe._(
      kind: ClinicKind.dental,
      feeDue: FeeDue.onVisit,
      collector: Collector.front,
      policy: 'fixed_time',
      slotMinutes: 30,
      workMode: 'doctor_records',
      followUp: RecipeFollowUp(mode: FollowUpMode.doctorDecides, days: 30, paid: true),
      printSlipOnArrival: false,
      staff: <_StaffRule>[
        _StaffRule('receptionist', count: 1),
        _StaffRule('room_assistant', perDoctors: 2),
      ],
    ),
    ClinicKind.sessions: ClinicRecipe._(
      kind: ClinicKind.sessions,
      feeDue: FeeDue.onArrival,
      collector: Collector.front,
      policy: 'fixed_time',
      slotMinutes: 45,
      workMode: 'reception_all',
      followUp: RecipeFollowUp(mode: FollowUpMode.none),
      printSlipOnArrival: false,
      staff: <_StaffRule>[_StaffRule('receptionist', count: 1)],
    ),
    ClinicKind.withCashier: ClinicRecipe._(
      kind: ClinicKind.withCashier,
      feeDue: FeeDue.onArrival,
      collector: Collector.cashier,
      policy: 'period',
      periodMax: 25,
      periods: <RecipePeriod>[_morning9, _evening17to21],
      workMode: 'doctor_records',
      followUp: RecipeFollowUp(mode: FollowUpMode.auto, days: 7),
      printSlipOnArrival: true,
      staff: <_StaffRule>[_StaffRule('receptionist', count: 1), _StaffRule('cashier', count: 1)],
    ),
    ClinicKind.charity: ClinicRecipe._(
      kind: ClinicKind.charity,
      feeDue: FeeDue.onArrival,
      collector: Collector.front,
      policy: 'walk_in',
      workMode: 'reception_all',
      followUp: RecipeFollowUp(mode: FollowUpMode.none),
      printSlipOnArrival: true,
      staff: <_StaffRule>[_StaffRule('receptionist', count: 1)],
    ),
    ClinicKind.other: ClinicRecipe._(
      kind: ClinicKind.other,
      feeDue: FeeDue.onArrival,
      collector: Collector.front,
      policy: 'fixed_time',
      slotMinutes: 30,
      workMode: 'reception_all',
      followUp: RecipeFollowUp(mode: FollowUpMode.auto, days: 14),
      printSlipOnArrival: true,
      staff: <_StaffRule>[_StaffRule('receptionist', count: 1)],
    ),
  };

  @override
  List<Object?> get props => <Object?>[
    kind,
    feeDue,
    collector,
    policy,
    slotMinutes,
    periodMax,
    periods,
    workMode,
    followUp,
    printSlipOnArrival,
  ];
}
