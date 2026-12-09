import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_mapper.dart';
import 'package:synapse/features/treatment_plans/data/treatment_plans_datasource.dart';
import 'package:synapse/features/treatment_plans/domain/treatment_plan.dart';

class TreatmentPlansState {
  const TreatmentPlansState({
    this.plans = const <TreatmentPlan>[],
    this.loading = true,
    this.currency = 'EGP',
    this.failure,
  });

  final List<TreatmentPlan> plans;
  final bool loading;
  final String currency;
  final Failure? failure;

  TreatmentPlansState copyWith({
    List<TreatmentPlan>? plans,
    bool? loading,
    String? currency,
    Failure? failure,
  }) => TreatmentPlansState(
    plans: plans ?? this.plans,
    loading: loading ?? this.loading,
    currency: currency ?? this.currency,
    failure: failure,
  );
}

/// The treatment plans of one person (specs/031), live from this PC, with the actions on them. Each action
/// answers the failure, or null when it went through.
class TreatmentPlansCubit extends Cubit<TreatmentPlansState> {
  TreatmentPlansCubit({required this.source}) : super(const TreatmentPlansState());

  final TreatmentPlansDatasource source;
  StreamSubscription<List<TreatmentPlan>>? _sub;
  String? _contactId;

  String? get contactId => _contactId;

  void watch(String contactId) {
    if (_contactId == contactId) {
      return;
    }
    _contactId = contactId;
    unawaited(_sub?.cancel());
    unawaited(
      source.currency().then((String c) {
        if (!isClosed) {
          emit(state.copyWith(currency: c));
        }
      }),
    );
    _sub = source
        .watchPlans(contactId)
        .listen(
          (List<TreatmentPlan> p) {
            if (!isClosed) {
              emit(state.copyWith(plans: p, loading: false));
            }
          },
          onError: (Object e, StackTrace t) {
            if (!isClosed) {
              emit(state.copyWith(loading: false, failure: FailureMapper.map(e, t)));
            }
          },
        );
  }

  Future<List<PlanService>> services() => source.services();

  Future<List<PlanDoctor>> doctors() => source.doctors();

  Future<Failure?> _run(Future<void> Function() call) async {
    try {
      await call();
      return null;
    } on Object catch (e, t) {
      return FailureMapper.map(e, t);
    }
  }

  Future<Failure?> createPlan({required String title, String? doctorId}) =>
      _run(() => source.createPlan(contactId: _contactId!, title: title, doctorId: doctorId));

  Future<Failure?> addStep({
    required String planId,
    required int stage,
    required int priceMinor,
    String? itemId,
    String? label,
    String? site,
    int qty = 1,
  }) => _run(
    () => source.addStep(
      qty: qty,
      planId: planId,
      stage: stage,
      priceMinor: priceMinor,
      itemId: itemId,
      label: label,
      site: site,
    ),
  );

  Future<Failure?> setStep(PlanStep step, StepStatus status) =>
      _run(() => source.setStepStatus(planId: step.planId, stepId: step.id, status: status));

  Future<Failure?> accept(String planId) =>
      _run(() => source.decide(planId: planId, accepted: true));

  Future<Failure?> decline(String planId, {required String reason, String? note}) =>
      _run(() => source.decide(planId: planId, accepted: false, reason: reason, note: note));

  Future<Failure?> cancel(String planId) => _run(() => source.cancel(planId));

  @override
  Future<void> close() {
    unawaited(_sub?.cancel());
    return super.close();
  }

  /// specs/031 F-08: the lab case of a step.
  Future<Failure?> setLab(
    PlanStep step, {
    String? labName,
    DateTime? sent,
    DateTime? due,
    DateTime? received,
    DateTime? tryIn,
  }) => _run(
    () => source.setLab(
      stepId: step.id,
      labName: labName,
      sent: sent,
      due: due,
      received: received,
      tryIn: tryIn,
    ),
  );

  Future<List<({String id, String name})>> labs() => source.labs();
}
