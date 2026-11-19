import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/when_closed.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/doctor_day/data/local_absence_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_absence_decisions_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_doctor_day_datasource.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/params/absence_decision_params.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_money_step.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/affected_row_tile.dart';
import 'package:synapse/features/doctors/data/models/doctor_day_status_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/rules/day_status_rules.dart';
import 'package:synapse/features/queue/data/datasources/local_queue_datasource.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/step_history.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/test_database.dart';

/// specs/011 US5 (quickstart Q8): away from now with 2 patients waiting (1 paid), 1 in the room
/// and 4 booked, on a real local database.
void main() {
  late TestDatabase t;
  late LocalQueueDatasource queue;
  late LocalAbsenceDatasource absences;
  const TemporaryIdentity identity = TemporaryIdentity();
  const CurrentMember member = CurrentMember(
    memberId: '00000000-0000-4000-8000-000000000003',
    displayName: 'Mona',
    roleKey: RoleKey.receptionist,
    permissions: <Permission>{Permission.queueManage, Permission.appointmentsManage},
  );

  String today() {
    final DateTime d = ClinicTime.at(t.clock.now(), ClinicTime.clinicZone).date;
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  int minute() => ClinicTime.at(t.clock.now(), ClinicTime.clinicZone).minutes;

  AppointmentEntity appt(String id) => AppointmentEntity(
    id: id,
    branchId: 'b',
    doctorId: 'd',
    contactId: 'c$id',
    kind: AppointmentKind.newVisit,
    source: AppointmentSource.desk,
    date: today(),
    status: AppointmentStatus.booked,
    bookingMode: AppointmentBookingMode.fixedTime,
  );

  Future<void> book(String id, {String? starts}) => t.db.writeTransaction((DbTransaction tx) async {
    await tx.insert('contacts', <String, Object?>{
      'id': 'c$id',
      'code': 'LOC-T-$id',
      'full_name': 'Patient $id',
      'phone_e164': '+2010000000$id',
    });
    await tx.insert('appointments', <String, Object?>{
      'id': id,
      'branch_id': 'b',
      'doctor_id': 'd',
      'contact_id': 'c$id',
      'kind': 'new',
      'booking_mode': 'fixed_time',
      'source': 'desk',
      'date': today(),
      'starts': starts,
      'ends': starts?.replaceRange(3, 5, '30'),
      'status': 'booked',
      'confirm_state': 'none',
    });
  });

  Future<TicketEntity> arrive(String id) async {
    await book(id);
    t.clock.current = t.clock.current.add(const Duration(minutes: 1));
    return queue.arrive(
      ArriveParams(member: member, appointment: appt(id), settings: const BookingSettings()),
    );
  }

  setUp(() async {
    t = await TestDatabase.open();
    queue = LocalQueueDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      numbering: NumberingService(db: t.db, identity: identity),
    );
    absences = LocalAbsenceDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      days: LocalDoctorDayDatasource(db: t.db, identity: identity, clock: t.clock),
    );
  });
  tearDown(() => t.dispose());

  test('here now first, the room patient not listed, the paid amount on the row, no arrival and '
      'no "Next in" for the absent doctor', () async {
    final TicketEntity room = await arrive('1');
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.update('queue_tickets', room.id, <String, Object?>{'status': 'in_room'});
      await tx.update('appointments', '1', <String, Object?>{'status': 'in_room'});
    });
    await arrive('2');
    await arrive('3');
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.insert('invoices', <String, Object?>{
        'id': 'inv-3',
        'appointment_id': '3',
        'contact_id': 'c3',
        'currency': 'EGP',
      });
      await tx.insert('payments', <String, Object?>{
        'id': 'pay-3',
        'invoice_id': 'inv-3',
        'amount_minor': 30000,
        'kind': 'payment',
      });
    });
    for (final String id in <String>['4', '5', '6', '7']) {
      await book(id, starts: '${13 + int.parse(id)}:00');
    }
    final int now = minute();
    final ({String absenceId, int affected}) saved = await absences.record(
      AbsenceDraft(
        doctorId: 'd',
        branchIds: const <String>['b'],
        dayBranchIds: const <String>['b'],
        from: DateTime.parse(today()),
        to: DateTime.parse(today()),
        fromMin: now,
        toMin: 24 * 60,
        reason: DayAbsenceReason.emergency,
      ),
    );
    final List<AffectedRow> rows = await absences.watchAffected(saved.absenceId).first;
    expect(rows.map((AffectedRow r) => r.appointmentId), <String>['2', '3', '4', '5', '6', '7']);
    expect(rows.take(2).every((AffectedRow r) => r.hereNow), isTrue);
    expect(rows[1].paidMinor, 30000);

    final DbRow? day = await t.db.getOptional(DoctorDayStatusModel.one, <Object?>[
      'd',
      'b',
      today(),
    ]);
    final DoctorDayStatus status = DoctorDayStatusModel.fromRow(day!);
    expect(DayStatusRules.canTakeNext(status, WhenClosed.keepBooked, nowMin: now), isFalse);
    expect(DayStatusRules.canAddArrival(status, WhenClosed.keepBooked, nowMin: now), isFalse);
    await expectLater(
      queue.arrive(
        ArriveParams(member: member, appointment: appt('4'), settings: const BookingSettings()),
      ),
      throwsA(isA<DoctorAwayFailure>()),
    );
  });

  test('T069: a waiting patient covered by a substitute keeps the arrival time and number; '
      '"Undo last step" puts him back with the absent doctor', () async {
    final TicketEntity waiting = await arrive('2');
    final ({String absenceId, int affected}) saved = await absences.record(
      AbsenceDraft(
        doctorId: 'd',
        branchIds: const <String>['b'],
        dayBranchIds: const <String>['b'],
        from: DateTime.parse(today()),
        to: DateTime.parse(today()),
        reason: DayAbsenceReason.emergency,
      ),
    );
    final AbsenceEntity a = (await absences.watchAbsence(saved.absenceId).first)!;
    final AffectedRow row = (await absences.watchAffected(a.id).first).single;
    final LocalAbsenceDecisionsDatasource decisions = LocalAbsenceDecisionsDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      booking: LocalBookingDatasource(db: t.db, identity: identity, clock: t.clock),
      queue: queue,
    );
    await decisions.decide(
      DecisionWrite(
        params: DecideRowParams(
          member: member,
          absence: a,
          row: row,
          choice: const RowChoice(kind: AbsenceChoiceKind.substitute, doctorId: 'mona'),
          reasonText: 'Emergency',
        ),
      ),
    );
    final DbRow? moved = await t.db.getOptional(
      'SELECT doctor_id, covered_for_doctor_id, due_key, ticket_no FROM queue_tickets WHERE id = ?',
      <Object?>[waiting.id],
    );
    expect(moved?['doctor_id'], 'mona');
    expect(moved?['covered_for_doctor_id'], 'd');
    expect(moved?['due_key'], waiting.dueKey);
    final LastStep? step = await queue.lastStepOf(waiting.id);
    expect(step, isNotNull);
    await queue.undoLastStep(
      UndoStepParams(member: member, ticketId: waiting.id, expectedKey: step!.key),
    );
    final DbRow? back = await t.db.getOptional(
      'SELECT t.doctor_id, t.covered_for_doctor_id, a.doctor_id AS ad, '
      'a.covered_for_doctor_id AS acf FROM queue_tickets t JOIN appointments a '
      'ON a.id = t.appointment_id WHERE t.id = ?',
      <Object?>[waiting.id],
    );
    expect(back?['doctor_id'], 'd');
    expect(back?['covered_for_doctor_id'], isNull);
    expect(back?['ad'], 'd');
    expect(back?['acf'], isNull);
  });

  testWidgets('a paid patient sent home is offered the money step', (WidgetTester tester) async {
    final AffectedRow paid = AffectedRow.fake().copyWith(
      decision: AbsenceDecision.fake(kind: AbsenceChoiceKind.sendHome),
    );
    expect(needsMoneyStep(paid), isTrue);
    expect(
      needsMoneyStep(
        paid.copyWith(decision: AbsenceDecision.fake(kind: AbsenceChoiceKind.substitute)),
      ),
      isFalse,
    );
    bool pressed = false;
    await pumpApp(
      tester,
      router: GoRouter(
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (BuildContext context, GoRouterState state) =>
                AffectedRowTile(row: paid, onMoney: () => pressed = true),
          ),
        ],
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('affected_money_ap-1')));
    expect(pressed, isTrue);
  });
}
