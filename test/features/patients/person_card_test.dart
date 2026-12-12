import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/patients/data/datasources/person_card_datasource.dart';
import 'package:synapse/features/patients/domain/entities/person_card.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';

import '../../helpers/patients_harness.dart';

void main() {
  group('PersonNextAction (specs/031 section 7)', () {
    final DateTime today = DateTime.utc(2026, 11, 11);
    PersonCardData card({
      PersonStage stage = PersonStage.patient,
      PersonNextBooking? next,
      bool request = false,
      int calls = 0,
      String? plan,
      int steps = 0,
      int owed = 0,
      DateTime? lastVisit,
    }) => PersonCardData(
      id: 'p',
      code: 'P1',
      name: 'Mona',
      phone: '+201000000000',
      stage: stage,
      nextBooking: next,
      openRequest: request,
      openCalls: calls,
      planAwaiting: plan,
      planStepsLeft: steps,
      owedMinor: owed,
      lastVisit: lastVisit,
    );

    test('a waiting website request comes first', () {
      expect(
        PersonNextAction.of(card(request: true, calls: 1, owed: 500), today: today),
        PersonNextAction.confirmRequest,
      );
    });

    test('an unconfirmed booking within two days asks for confirmation; later ones do not', () {
      final PersonNextBooking soon = PersonNextBooking(id: 'a', date: DateTime.utc(2026, 11, 12));
      final PersonNextBooking later = PersonNextBooking(id: 'a', date: DateTime.utc(2026, 11, 20));
      expect(PersonNextAction.of(card(next: soon), today: today), PersonNextAction.confirmBooking);
      expect(PersonNextAction.of(card(next: later), today: today), PersonNextAction.none);
    });

    test('a new lead without a booking is called; a lost one is not', () {
      expect(
        PersonNextAction.of(card(stage: PersonStage.newLead), today: today),
        PersonNextAction.callLead,
      );
      expect(
        PersonNextAction.of(card(stage: PersonStage.lost), today: today),
        PersonNextAction.none,
      );
    });

    test('plans, money (only for who sees money) and recall', () {
      expect(
        PersonNextAction.of(card(plan: 'Implants'), today: today),
        PersonNextAction.answerPlan,
      );
      expect(PersonNextAction.of(card(steps: 2), today: today), PersonNextAction.bookNextStep);
      expect(PersonNextAction.of(card(owed: 1000), today: today), PersonNextAction.none);
      expect(
        PersonNextAction.of(card(owed: 1000), today: today, canSeeMoney: true),
        PersonNextAction.collect,
      );
      final PersonCardData inst = card(
        owed: 1000,
      ).withInstalments(overdueMinor: 0, nextMinor: 500, nextOn: DateTime.utc(2026, 11, 13));
      expect(PersonNextAction.of(inst, today: today), PersonNextAction.none);
      expect(
        PersonNextAction.of(inst, today: today, canSeeMoney: true),
        PersonNextAction.instalmentDue,
      );
      expect(
        PersonNextAction.of(card(lastVisit: DateTime.utc(2026, 3, 1)), today: today),
        PersonNextAction.recall,
      );
      expect(
        PersonNextAction.of(card(lastVisit: DateTime.utc(2026, 9, 1)), today: today),
        PersonNextAction.none,
      );
    });
  });

  group('PersonCardDatasource', () {
    late PatientsHarness h;
    late PersonCardDatasource ds;

    setUp(() async {
      h = await PatientsHarness.open();
      ds = PersonCardDatasource(db: h.t.db, clock: h.t.clock);
    });
    tearDown(() => h.dispose());

    test('reads the card from this PC: next booking, plan, note and a task', () async {
      final p = await h.add('Hoda Samir', '01000000009');
      await h.t.db.writeTransaction((tx) async {
        await tx.insert(Tables.appointments, <String, Object?>{
          'contact_id': p.id,
          'date': '2026-11-12',
          'starts': '10:00',
          'status': 'booked',
        });
        await tx.insert(Tables.treatmentPlans, <String, Object?>{
          'contact_id': p.id,
          'title': 'Crowns',
          'status': 'proposed',
          'proposed_at': '2026-11-01T10:00:00Z',
        });
      });
      await ds.addNote(p.id, 'Prefers evenings');
      await ds.addTask(p.id, title: 'Call back', due: DateTime.utc(2026, 11, 12));
      await ds.logCall(p.id, outcome: 'no_answer');
      final PersonCardData? d = await ds.read(p.id);
      expect(d, isNotNull);
      expect(d!.name, 'Hoda Samir');
      expect(d.nextBooking?.starts, '10:00');
      expect(d.nextBooking?.confirmed, isFalse);
      expect(d.planAwaiting, 'Crowns');
      expect(d.lastNote, 'Prefers evenings');
      expect(d.openCalls, 1);
      expect(d.firstSource.channel, 'walk_in');
      expect(
        PersonNextAction.of(d, today: DateTime.utc(2026, 11, 11)),
        PersonNextAction.confirmBooking,
      );
    });
  });
}
