import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/rules/decision_plan.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

void main() {
  final AffectedRow laser = AffectedRow.fake(id: 'laser');
  final AffectedRow consult = AffectedRow.fake(id: 'consult');
  final AffectedRow waiting = AffectedRow.fake(id: 'waiting', ticketStatus: 'waiting');
  const SubstituteOption mona = SubstituteOption(
    doctorId: 'mona',
    name: 'Mona',
    group: SubstituteGroup.onShiftSameDept,
  );

  group('applySameForAll', () {
    test('a substitute fits the rows she can cover; the others say why', () {
      final SameForAllResult r = DecisionPlan.applySameForAll(
        rows: <AffectedRow>[laser, consult, waiting],
        choice: const RowChoice.substitute('mona'),
        rankings: const <String, SubstituteRanking>{
          'consult': SubstituteRanking(options: <SubstituteOption>[mona]),
          'laser': SubstituteRanking(
            excluded: <String, SubstituteExclusion>{'mona': SubstituteExclusion.noService},
          ),
          'waiting': SubstituteRanking(
            excluded: <String, SubstituteExclusion>{'mona': SubstituteExclusion.absent},
          ),
        },
      );
      expect(r.fits.map(((AffectedRow, RowChoice) f) => f.$1.appointmentId), <String>['consult']);
      expect(r.fits.single.$2, const RowChoice.substitute('mona'));
      expect(r.notFit, <(AffectedRow, NotFitReason)>[
        (laser, NotFitReason.substituteNoService),
        (waiting, NotFitReason.substituteAway),
      ]);
    });

    test('a new time takes each free place once and runs out', () {
      final FreePlace p1 = FreePlace(day: DateTime(2026, 11, 26), startsMin: 600, branchId: 'br-1');
      final FreePlace p2 = FreePlace(day: DateTime(2026, 11, 26), startsMin: 630, branchId: 'br-2');
      final AffectedRow third = AffectedRow.fake(id: 'third');
      final SameForAllResult r = DecisionPlan.applySameForAll(
        rows: <AffectedRow>[laser, consult, third, waiting],
        choice: const RowChoice(kind: AbsenceChoiceKind.newTime),
        places: <FreePlace>[p1, p2],
      );
      expect(r.fits.length, 1);
      expect(r.fits.single.$2.place, p1);
      expect(r.notFit, <(AffectedRow, NotFitReason)>[
        (consult, NotFitReason.noFreePlace),
        (third, NotFitReason.noFreePlace),
        (waiting, NotFitReason.notForWalkIn),
      ]);
    });

    test('a period place is shared up to its places left', () {
      final FreePlace evening = FreePlace(
        day: DateTime(2026, 11, 26),
        startsMin: 1080,
        period: const PeriodEntity(
          id: 'p1',
          scheduleId: 's1',
          doctorId: 'doc-1',
          branchId: 'br-1',
          weekday: 4,
          startsMin: 1080,
          endsMin: 1260,
        ),
        left: 2,
      );
      final SameForAllResult r = DecisionPlan.applySameForAll(
        rows: <AffectedRow>[
          laser,
          consult,
          AffectedRow.fake(id: 'third'),
        ],
        choice: const RowChoice(kind: AbsenceChoiceKind.newTime),
        places: <FreePlace>[evening],
      );
      expect(r.fits.length, 2);
      expect(r.notFit.single.$2, NotFitReason.noFreePlace);
    });

    test('cancel is not for a patient here now; send home is only for one', () {
      final SameForAllResult cancel = DecisionPlan.applySameForAll(
        rows: <AffectedRow>[laser, waiting],
        choice: const RowChoice.cancel(),
      );
      expect(cancel.fits.single.$1, laser);
      expect(cancel.notFit.single, (waiting, NotFitReason.notForWalkIn));
      final SameForAllResult home = DecisionPlan.applySameForAll(
        rows: <AffectedRow>[laser, waiting],
        choice: const RowChoice.sendHome(),
      );
      expect(home.fits.single.$1, waiting);
      expect(home.notFit.single, (laser, NotFitReason.notHereNow));
    });
  });

  group('liveDecision', () {
    test('none without decisions', () {
      expect(DecisionPlan.liveDecision(const <AbsenceDecision>[]), isNull);
    });

    test('the latest choice that nothing reverses', () {
      final AbsenceDecision first = AbsenceDecision.fake(id: 'd0');
      expect(DecisionPlan.liveDecision(<AbsenceDecision>[first]), first);
    });

    test('a reversal ("keep") means back to needs a decision', () {
      final AbsenceDecision first = AbsenceDecision.fake(id: 'd0');
      final AbsenceDecision keep = AbsenceDecision.fake(
        id: 'd1',
        kind: AbsenceChoiceKind.keep,
        reversesId: 'd0',
        round: 1,
      );
      expect(DecisionPlan.liveDecision(<AbsenceDecision>[first, keep]), isNull);
      expect(DecisionPlan.latest(<AbsenceDecision>[first, keep]), keep);
    });

    test('a new choice after a reversal is live', () {
      final AbsenceDecision again = AbsenceDecision.fake(
        id: 'd2',
        kind: AbsenceChoiceKind.cancel,
        reversesId: 'd1',
        round: 2,
      );
      expect(
        DecisionPlan.liveDecision(<AbsenceDecision>[
          AbsenceDecision.fake(id: 'd0'),
          AbsenceDecision.fake(id: 'd1', kind: AbsenceChoiceKind.keep, reversesId: 'd0', round: 1),
          again,
        ]),
        again,
      );
    });
  });

  group('rowState', () {
    test('needs a decision, decided, told', () {
      final AbsenceDecision d = AbsenceDecision.fake();
      expect(DecisionPlan.rowState(laser, null), AffectedState.needsDecision);
      expect(DecisionPlan.rowState(laser, d), AffectedState.decided);
      expect(DecisionPlan.rowState(laser, d, told: true), AffectedState.told);
      expect(DecisionPlan.rowState(laser, null, told: true), AffectedState.needsDecision);
    });
  });

  group('attach', () {
    test('a moved booking stays listed at its old place with its choice', () {
      const AbsenceDecision moved = AbsenceDecision(
        id: 'd0',
        absenceId: 'abs-1',
        branchId: 'br-1',
        appointmentId: 'gone',
        contactId: 'c-1',
        kind: AbsenceChoiceKind.newTime,
        newAppointmentId: 'gone',
        wasDate: '2026-11-25',
        wasStartsMin: 600,
      );
      final List<AffectedRow> rows = DecisionPlan.attach(
        found: <AffectedRow>[laser],
        decided: <AffectedRow>[AffectedRow.fake(id: 'gone', date: '2026-12-01', startsMin: 900)],
        decisions: <AbsenceDecision>[moved],
        told: const <String>{'gone'},
      );
      expect(rows.length, 2);
      expect(rows.first.decision, isNull);
      final AffectedRow gone = rows.last;
      expect(gone.decision, moved);
      expect(gone.date, '2026-11-25');
      expect(gone.startsMin, 600);
      expect(gone.state, AffectedState.told);
    });

    test('a reversal whose old time was taken asks again, with a note', () {
      final List<AffectedRow> rows = DecisionPlan.attach(
        found: const <AffectedRow>[],
        decided: <AffectedRow>[AffectedRow.fake(id: 'gone', date: '2026-12-01')],
        decisions: <AbsenceDecision>[
          AbsenceDecision.fake(id: 'd0', appointmentId: 'gone', kind: AbsenceChoiceKind.newTime),
          const AbsenceDecision(
            id: 'd1',
            absenceId: 'abs-1',
            branchId: 'br-1',
            appointmentId: 'gone',
            contactId: 'c-1',
            kind: AbsenceChoiceKind.keep,
            reversesId: 'd0',
            round: 1,
            note: AbsenceDecision.oldTimeTaken,
          ),
        ],
      );
      expect(rows.single.decision, isNull);
      expect(rows.single.oldTimeTaken, isTrue);
      expect(rows.single.state, AffectedState.needsDecision);
    });
  });
}
