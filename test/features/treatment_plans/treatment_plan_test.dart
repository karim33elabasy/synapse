import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_tooth_chart.dart';
import 'package:synapse/features/treatment_plans/data/treatment_plans_datasource.dart';
import 'package:synapse/features/treatment_plans/domain/treatment_plan.dart';

// specs/031 treatment plans: FDI numbers, grouping the joined rows, totals and progress.
void main() {
  test('FDI tooth numbers: permanent and milk teeth, nothing else', () {
    expect(ToothNumbers.parse('21, 11 x 99 55 19'), <int>{11, 21, 55});
    expect(ToothNumbers.format(<int>{46, 11, 36}), '11,36,46');
    expect(ToothNumbers.permanentUpper.length + ToothNumbers.permanentLower.length, 32);
    expect(ToothNumbers.primaryUpper.length + ToothNumbers.primaryLower.length, 20);
  });

  Map<String, Object?> row(
    String plan,
    String? step, {
    int stage = 1,
    int price = 0,
    String st = 'planned',
  }) => <String, Object?>{
    'plan_id': plan,
    'title': 'Plan $plan',
    'plan_status': 'accepted',
    'proposed_at': '2026-12-01T10:00:00Z',
    'step_id': step,
    'label': 'Step $step',
    'stage': stage,
    'qty': 1,
    'price_minor': price,
    'step_status': st,
  };

  test('rows become plans with their steps; skipped steps do not count', () {
    final List<TreatmentPlan> plans = TreatmentPlansDatasource.plansOf(<Map<String, Object?>>[
      row('a', 's1', price: 1000, st: 'done'),
      row('a', 's2', stage: 2, price: 2000),
      row('a', 's3', stage: 2, price: 500, st: 'skipped'),
      row('b', null),
    ]);
    expect(plans.length, 2);
    final TreatmentPlan a = plans.first;
    expect(a.totalMinor, 3000);
    expect(a.doneCount, 1);
    expect(a.countedSteps, 2);
    expect(a.isComplete, isFalse);
    expect(a.byStage.keys, <int>[1, 2]);
    expect(plans.last.steps, isEmpty);
  });
}
