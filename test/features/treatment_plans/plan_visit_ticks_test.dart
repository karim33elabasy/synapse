import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/treatment_plans/data/lab_cases.dart';
import 'package:synapse/features/treatment_plans/data/plan_visit_ticks.dart';

import '../../helpers/patients_harness.dart';

void main() {
  const OpenPlanStep crown = OpenPlanStep(
    id: 's1',
    planId: 'p',
    planTitle: 'Plan',
    name: 'Crown',
    stage: 1,
    itemId: 'crown',
    site: '16,26',
  );
  const OpenPlanStep cleaning = OpenPlanStep(
    id: 's2',
    planId: 'p',
    planTitle: 'Plan',
    name: 'Cleaning',
    stage: 1,
    itemId: 'clean',
  );

  test('a step with teeth is done only when the visit names all its teeth', () {
    expect(
      PlanVisitTicks.matches(
        <OpenPlanStep>[crown],
        <({String itemId, String? site})>[(itemId: 'crown', site: '16')],
      ),
      isEmpty,
    );
    expect(
      PlanVisitTicks.matches(
        <OpenPlanStep>[crown],
        <({String itemId, String? site})>[(itemId: 'crown', site: '26, 16')],
      ),
      <OpenPlanStep>[crown],
    );
    expect(
      PlanVisitTicks.matches(
        <OpenPlanStep>[crown],
        <({String itemId, String? site})>[(itemId: 'other', site: '16,26')],
      ),
      isEmpty,
    );
  });

  test('a step without teeth is done by a line of its service', () {
    expect(
      PlanVisitTicks.matches(
        <OpenPlanStep>[cleaning],
        <({String itemId, String? site})>[(itemId: 'clean', site: null)],
      ),
      <OpenPlanStep>[cleaning],
    );
  });

  test('recording the visit ticks the step and finishes the plan', () async {
    final PatientsHarness h = await PatientsHarness.open();
    addTearDown(h.dispose);
    final p = await h.add('Nour Adel', '01000000011');
    await h.t.db.writeTransaction((tx) async {
      await tx.insert(Tables.treatmentPlans, <String, Object?>{
        'id': 'plan',
        'contact_id': p.id,
        'title': 'Crowns',
        'status': 'accepted',
        'proposed_at': '2026-11-01T10:00:00Z',
      });
      await tx.insert(Tables.treatmentPlanItems, <String, Object?>{
        'id': 'step',
        'plan_id': 'plan',
        'item_id': 'crown',
        'site': '16',
        'stage': 1,
        'status': 'planned',
      });
    });
    final List<String> done = await h.t.db.writeTransaction(
      (tx) => PlanVisitTicks.tick(
        tx,
        contactId: p.id,
        visitId: 'visit',
        lines: <({String itemId, String? site})>[(itemId: 'crown', site: '16')],
        now: '2026-11-11T09:00:00Z',
      ),
    );
    expect(done, <String>['step']);
    final row = await h.t.db.getOptional(
      'SELECT i.status AS s, i.visit_id AS v, p.status AS ps FROM ${Tables.treatmentPlanItems} i '
      'JOIN ${Tables.treatmentPlans} p ON p.id = i.plan_id WHERE i.id = ?',
      <Object?>['step'],
    );
    expect(row?['s'], 'done');
    expect(row?['v'], 'visit');
    expect(row?['ps'], 'done');
  });

  test('lab cases: at the lab (late) and back waiting for a try-in; done steps leave', () async {
    final PatientsHarness h = await PatientsHarness.open();
    addTearDown(h.dispose);
    final p = await h.add('Rana Fathy', '01000000012');
    await h.t.db.writeTransaction((tx) async {
      await tx.insert(Tables.treatmentPlans, <String, Object?>{
        'id': 'plan2',
        'contact_id': p.id,
        'title': 'Bridge',
        'status': 'accepted',
        'proposed_at': '2026-11-01T10:00:00Z',
      });
      Future<void> step(String id, Map<String, Object?> lab) =>
          tx.insert(Tables.treatmentPlanItems, <String, Object?>{
            'id': id,
            'plan_id': 'plan2',
            'label': 'Bridge',
            'stage': 1,
            'status': 'planned',
            ...lab,
          });
      await step('late', <String, Object?>{
        'lab_sent_on': '2026-11-01',
        'lab_due_on': '2026-11-05',
      });
      await step('back', <String, Object?>{
        'lab_sent_on': '2026-11-01',
        'lab_received_on': '2026-11-09',
        'lab_try_in_on': '2026-11-13',
      });
      await step('fitted', <String, Object?>{
        'lab_sent_on': '2026-10-01',
        'lab_received_on': '2026-10-09',
        'lab_try_in_on': '2026-10-10',
      });
    });
    final List<LabCase> cases = await LabCases.watch(h.t.db, today: '2026-11-11').first;
    expect(cases.map((LabCase l) => l.stepId), <String>['late', 'back']);
    expect(cases.first.lateOn(DateTime.utc(2026, 11, 11)), isTrue);
  });
}
