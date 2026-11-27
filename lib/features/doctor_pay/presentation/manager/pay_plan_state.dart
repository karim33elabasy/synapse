import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/pay_links.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/domain/rules/plan_presets.dart';

/// The preview's made-up day (contracts/ui-contract.md "Preview"): some check-ups and one
/// procedure with its lab, all paid in cash, and the shifts attended.
class SampleSettings extends Equatable {
  const SampleSettings({
    this.checkups = 6,
    this.checkupMinor = 30000,
    this.procedureMinor = 200000,
    this.labMinor = 60000,
    this.shifts = 1,
    this.workDays = 26,
    this.month = false,
  });

  /// Working days in a month, for the month view.
  final int workDays;

  /// The preview shows the month instead of one day.
  final bool month;

  final int checkups;
  final int checkupMinor;
  final int procedureMinor;
  final int labMinor;
  final int shifts;

  SampleDay toDay(String branchId) => SampleDay(
    branchId: branchId,
    shifts: shifts,
    lines: <SampleLine>[
      SampleLine(unitPriceMinor: checkupMinor, qty: checkups < 0 ? 0 : checkups),
      SampleLine(unitPriceMinor: procedureMinor, externalCostMinor: labMinor),
    ],
  );

  SampleSettings copyWith({
    int? checkups,
    int? checkupMinor,
    int? procedureMinor,
    int? labMinor,
    int? shifts,
    int? workDays,
    bool? month,
  }) => SampleSettings(
    checkups: checkups ?? this.checkups,
    checkupMinor: checkupMinor ?? this.checkupMinor,
    procedureMinor: procedureMinor ?? this.procedureMinor,
    labMinor: labMinor ?? this.labMinor,
    shifts: shifts ?? this.shifts,
    workDays: workDays ?? this.workDays,
    month: month ?? this.month,
  );

  @override
  List<Object?> get props => <Object?>[
    checkups,
    checkupMinor,
    procedureMinor,
    labMinor,
    shifts,
    workDays,
    month,
  ];
}

/// Why Save cannot save, in the order it is checked.
enum PlanProblem { loading, noRight, noPreset, field, periodPaid }

class PayPlanState extends Equatable {
  const PayPlanState({
    required this.draft,
    this.loaded = false,
    this.chosen = false,
    this.plans = const <PayPlan>[],
    this.rules = const <PayRule>[],
    this.draftRules = const <PayRule>[],
    this.values = const <PresetField, int>{},
    this.lastPayout,
    this.sample = const SampleSettings(),
    this.preview,
    this.saving = false,
    this.savedAt = 0,
    this.failure,
    this.backfill,
    this.backfillBusy = false,
    this.backfilled,
  });

  /// The version being set: a copy of the one in force, or a new one.
  final PayPlan draft;
  final bool loaded;

  /// A way of paying was chosen (a doctor with no plan starts with none).
  final bool chosen;

  /// Every version, newest first.
  final List<PayPlan> plans;

  /// The rules of every version.
  final List<PayRule> rules;

  /// The draft's own rules (the Advanced table).
  final List<PayRule> draftRules;

  /// The numbers of the chosen preset.
  final Map<PresetField, int> values;

  /// The last payout day; a version may not start on or before it.
  final String? lastPayout;
  final SampleSettings sample;
  final PayPreview? preview;
  final bool saving;

  /// Bumped on every save that worked (the screen says "Saved").
  final int savedAt;
  final Failure? failure;

  /// "Apply to work since …": what it would write, before it is written.
  final BackfillPreview? backfill;
  final bool backfillBusy;

  /// How many rows the last backfill wrote.
  final int? backfilled;

  /// The earliest day a new version may start.
  String? get earliest => lastPayout == null ? null : PayDay.add(lastPayout!, 1);

  bool get periodPaid => lastPayout != null && draft.validFrom.compareTo(lastPayout!) <= 0;

  /// The saved version starting on the draft's day (it is changed, not doubled).
  PayPlan? get sameDay => plans.where((PayPlan p) => p.validFrom == draft.validFrom).firstOrNull;

  PayPlanState copyWith({
    PayPlan? draft,
    bool? loaded,
    bool? chosen,
    List<PayPlan>? plans,
    List<PayRule>? rules,
    List<PayRule>? draftRules,
    Map<PresetField, int>? values,
    String? Function()? lastPayout,
    SampleSettings? sample,
    PayPreview? preview,
    bool? saving,
    int? savedAt,
    Failure? Function()? failure,
    BackfillPreview? Function()? backfill,
    bool? backfillBusy,
    int? Function()? backfilled,
  }) => PayPlanState(
    draft: draft ?? this.draft,
    loaded: loaded ?? this.loaded,
    chosen: chosen ?? this.chosen,
    plans: plans ?? this.plans,
    rules: rules ?? this.rules,
    draftRules: draftRules ?? this.draftRules,
    values: values ?? this.values,
    lastPayout: lastPayout == null ? this.lastPayout : lastPayout(),
    sample: sample ?? this.sample,
    preview: preview ?? this.preview,
    saving: saving ?? this.saving,
    savedAt: savedAt ?? this.savedAt,
    failure: failure == null ? this.failure : failure(),
    backfill: backfill == null ? this.backfill : backfill(),
    backfillBusy: backfillBusy ?? this.backfillBusy,
    backfilled: backfilled == null ? this.backfilled : backfilled(),
  );

  @override
  List<Object?> get props => <Object?>[
    draft,
    loaded,
    chosen,
    plans,
    rules,
    draftRules,
    values,
    lastPayout,
    sample,
    preview,
    saving,
    savedAt,
    failure,
    backfill,
    backfillBusy,
    backfilled,
  ];
}
