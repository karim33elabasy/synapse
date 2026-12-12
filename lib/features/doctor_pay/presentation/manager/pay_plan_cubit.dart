import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_usecases.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/pay_links.dart';
import 'package:synapse/features/doctor_pay/domain/rules/doctor_pay_calculator.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/domain/rules/plan_presets.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_plan_state.dart';
import 'package:uuid/uuid.dart';

export 'package:synapse/features/doctor_pay/presentation/manager/pay_plan_state.dart';

/// One doctor's pay plan (specs/015 T019): the versions, the chosen preset and its numbers, the
/// rules, the earliest allowed start (the day after the last payout), and a preview worked out by
/// the same calculator as the real shares on every change. Save writes a dated version: the one
/// starting that day is changed, any other day makes a new version, so earlier months keep the
/// rules they were earned under.
class PayPlanCubit extends Cubit<PayPlanState> {
  PayPlanCubit({
    required this.doctorId,
    required this.today,
    required this.branchId,
    required this.canEdit,
    required this.watchPlans,
    required this.watchRules,
    required this.watchLastPayout,
    required this.savePlan,
    required this.saveRule,
    required this.removeRule,
    required this.calculator,
    this.previewBackfill,
    this.applyBackfill,
    String Function()? newId,
  }) : _newId = newId ?? const Uuid().v4,
       super(
         PayPlanState(
           draft: PayPlan(id: '', doctorId: doctorId, validFrom: today),
         ),
       );

  final String doctorId;

  /// The clinic day (`yyyy-MM-dd`).
  final String today;
  final String branchId;

  /// The owner or `doctors.manage`.
  final bool canEdit;
  final WatchPayPlansUsecase watchPlans;
  final WatchPayRulesUsecase watchRules;
  final WatchLastPayoutUsecase watchLastPayout;
  final SavePayPlanUsecase savePlan;
  final SavePayRuleUsecase saveRule;
  final RemovePayRuleUsecase removeRule;
  final DoctorPayCalculator calculator;
  final PreviewBackfillUsecase? previewBackfill;
  final ApplyBackfillUsecase? applyBackfill;
  final String Function() _newId;
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  /// Set once the user changes anything; until then the draft follows the saved version.
  bool _touched = false;
  bool _plansIn = false;

  void _emit(PayPlanState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  void start() {
    void on<T>(Stream<Either<Failure, T>> s, void Function(T v) apply) => _subs.add(
      s.listen(
        (Either<Failure, T> e) =>
            e.fold((Failure f) => _emit(state.copyWith(failure: () => f, loaded: true)), apply),
      ),
    );
    on<List<PayPlan>>(watchPlans(params: doctorId), (List<PayPlan> v) {
      _plansIn = true;
      _emit(state.copyWith(plans: v));
      _load();
    });
    on<List<PayRule>>(watchRules(params: doctorId), (List<PayRule> v) {
      _emit(state.copyWith(rules: v));
      _load();
    });
    on<String?>(watchLastPayout(params: doctorId), (String? v) {
      _emit(state.copyWith(lastPayout: () => v));
      _load();
    });
  }

  /// The version in force today, else the newest (a plan dated ahead is still shown).
  PayPlan? get current =>
      DoctorPayCalculator.planInForce(state.plans, doctorId, today) ??
      (state.plans.isEmpty ? null : state.plans.first);

  /// The draft follows the saved version until the user touches it.
  void _load() {
    if (_touched || !_plansIn) {
      return;
    }
    final PayPlan? cur = current;
    final String from = state.earliest == null ? today : PayDay.max(today, state.earliest!);
    if (cur == null) {
      _set(state.copyWith(loaded: true, draft: state.draft.copyWith(validFrom: from)));
      return;
    }
    _set(
      state.copyWith(
        loaded: true,
        chosen: true,
        draft: cur.copyWith(validFrom: from),
        values: valuesOf(cur),
        draftRules: <PayRule>[
          for (final PayRule r in state.rules)
            if (r.planId == cur.id) r,
        ],
      ),
    );
  }

  /// The preset numbers a saved plan holds.
  static Map<PresetField, int> valuesOf(PayPlan p) => <PresetField, int>{
    if (p.fixedKind == PeriodKind.shift) PresetField.shiftAmount: p.fixedMinor,
    if (p.fixedKind == PeriodKind.month) PresetField.monthlySalary: p.fixedMinor,
    if (p.shareKind == ShareKind.percent) PresetField.percent: p.shareValue,
    if (p.shareKind == ShareKind.amount) PresetField.visitAmount: p.shareValue,
    if (p.guaranteeKind == PeriodKind.day) PresetField.dayGuarantee: p.guaranteeMinor,
    if (p.hasTarget) PresetField.monthTarget: p.targetMinor,
  };

  /// Every change goes through here: the preview is worked out again by the calculator.
  void _set(PayPlanState s) => _emit(
    s.copyWith(
      preview: calculator.preview(s.draft, s.draftRules, s.sample.toDay(branchId)),
      failure: () => null,
    ),
  );

  void _edit(PayPlanState s) {
    _touched = true;
    _set(s);
  }

  void choosePreset(PayPreset p) {
    final PlanPreset preset = PlanPresets.of(p);
    final Map<PresetField, int> values = <PresetField, int>{
      for (final PresetField f in preset.fields) f: state.values[f] ?? preset.defaults[f] ?? 0,
    };
    _edit(state.copyWith(chosen: true, values: values, draft: preset.apply(state.draft, values)));
  }

  /// A preset number; null when what was typed is not a number (Save says so).
  void setValue(PresetField f, int? v) {
    final Map<PresetField, int> values = <PresetField, int>{...state.values, f: v ?? -1};
    final PlanPreset preset = PlanPresets.of(state.draft.preset);
    _edit(
      state.copyWith(
        values: values,
        draft: v == null ? state.draft : preset.apply(state.draft, values),
      ),
    );
  }

  /// An Advanced or custom change; a change of the parts makes the plan "custom".
  void update(PayPlan Function(PayPlan) change) =>
      _edit(state.copyWith(draft: change(state.draft)));

  void setValidFrom(String day) =>
      _edit(state.copyWith(draft: state.draft.copyWith(validFrom: day)));

  void setSample(SampleSettings s) => _set(state.copyWith(sample: s));

  /// Adds or changes a rule of the draft (by scope and target).
  void putRule(
    RuleScope scope,
    String targetId,
    ShareKind kind,
    int value, {
    EarningMode? earningMode,
  }) {
    final List<PayRule> rules = <PayRule>[
      for (final PayRule r in state.draftRules)
        if (!(r.scope == scope && r.targetId == targetId)) r,
      PayRule(
        id: _newId(),
        planId: state.draft.id,
        scope: scope,
        targetId: targetId,
        shareKind: kind,
        shareValue: value,
        earningMode: earningMode,
      ),
    ];
    _edit(state.copyWith(draftRules: rules));
  }

  void dropRule(RuleScope scope, String targetId) => _edit(
    state.copyWith(
      draftRules: <PayRule>[
        for (final PayRule r in state.draftRules)
          if (!(r.scope == scope && r.targetId == targetId)) r,
      ],
    ),
  );

  PlanProblem? get problem {
    final PayPlanState s = state;
    if (!s.loaded) {
      return PlanProblem.loading;
    }
    if (!canEdit) {
      return PlanProblem.noRight;
    }
    if (!s.chosen) {
      return PlanProblem.noPreset;
    }
    if (s.values.values.any((int v) => v < 0) || s.draft.problem() != null) {
      return PlanProblem.field;
    }
    if (s.periodPaid) {
      return PlanProblem.periodPaid;
    }
    return null;
  }

  Future<void> save() async {
    if (state.saving || problem != null) {
      return;
    }
    _emit(state.copyWith(saving: true, failure: () => null));
    final PayPlan? same = state.sameDay;
    final String id = same?.id ?? _newId();
    final PayPlan plan = state.draft.copyWith(id: id);
    final Either<Failure, Unit> saved = await savePlan(params: plan);
    final Failure? f = saved.fold((Failure f) => f, (_) => null) ?? await _saveRules(id, same);
    if (f != null) {
      _emit(state.copyWith(saving: false, failure: () => f));
      return;
    }
    _touched = false;
    _emit(state.copyWith(saving: false, savedAt: state.savedAt + 1, draft: plan));
    _load();
  }

  /// The draft's rules on version [id]: kept ids where scope and target match, the rest new,
  /// and the version's other rules removed.
  Future<Failure?> _saveRules(String id, PayPlan? same) async {
    final List<PayRule> old = <PayRule>[
      for (final PayRule r in state.rules)
        if (same != null && r.planId == id) r,
    ];
    PayRule? match(PayRule r) =>
        old.where((PayRule o) => o.scope == r.scope && o.targetId == r.targetId).firstOrNull;
    for (final PayRule r in state.draftRules) {
      final PayRule? o = match(r);
      final PayRule row = PayRule(
        id: o?.id ?? _newId(),
        planId: id,
        scope: r.scope,
        targetId: r.targetId,
        shareKind: r.shareKind,
        shareValue: r.shareValue,
        earningMode: r.earningMode,
      );
      if (o != null && o == row) {
        continue;
      }
      final Failure? f = (await saveRule(params: row)).fold((Failure f) => f, (_) => null);
      if (f != null) {
        return f;
      }
    }
    for (final PayRule o in old) {
      if (!state.draftRules.any((PayRule r) => r.scope == o.scope && r.targetId == o.targetId)) {
        final Failure? f = (await removeRule(params: o.id)).fold((Failure f) => f, (_) => null);
        if (f != null) {
          return f;
        }
      }
    }
    return null;
  }

  /// "Apply to work since …": counts first (T029).
  Future<void> countBackfill(String fromDay) async {
    final PreviewBackfillUsecase? u = previewBackfill;
    if (u == null || state.backfillBusy) {
      return;
    }
    _emit(state.copyWith(backfillBusy: true, backfilled: () => null));
    final Either<Failure, BackfillPreview> r = await u(
      params: BackfillParams(doctorId: doctorId, fromDay: fromDay),
    );
    r.fold(
      (Failure f) => _emit(state.copyWith(backfillBusy: false, failure: () => f)),
      (BackfillPreview p) => _emit(state.copyWith(backfillBusy: false, backfill: () => p)),
    );
  }

  Future<void> runBackfill() async {
    final ApplyBackfillUsecase? u = applyBackfill;
    final BackfillPreview? p = state.backfill;
    if (u == null || p == null || state.backfillBusy) {
      return;
    }
    _emit(state.copyWith(backfillBusy: true));
    final Either<Failure, int> r = await u(
      params: BackfillParams(doctorId: doctorId, fromDay: p.fromDay),
    );
    r.fold(
      (Failure f) => _emit(state.copyWith(backfillBusy: false, failure: () => f)),
      (int n) =>
          _emit(state.copyWith(backfillBusy: false, backfill: () => null, backfilled: () => n)),
    );
  }

  @override
  Future<void> close() {
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
