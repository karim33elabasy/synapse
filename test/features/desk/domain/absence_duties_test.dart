import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/domain/duties.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';

/// "Do now" per absence (specs/011 R16): two summary lines per absence at the branch, "N patients
/// need a decision about Dr X's absence" and "Call N patients about Dr X's absence", instead of one
/// line per call item; only for who works the call list.
void main() {
  final DateTime now = DateTime.utc(2026, 11, 20, 9);

  CallItem item(String id, String absence, String contact, {bool told = false}) => CallItem(
    id: id,
    branchId: 'br-1',
    appointment: AppointmentEntity(
      id: 'ap-$id',
      branchId: 'br-1',
      doctorId: absence == 'abs-hany' ? 'doc-hany' : 'doc-mona',
      contactId: contact,
      kind: AppointmentKind.newVisit,
      source: AppointmentSource.desk,
      date: '2026-11-24',
      status: AppointmentStatus.booked,
      patientName: 'P $contact',
    ),
    date: '2026-11-24',
    change: CallChange.cancelled,
    createdAt: now.subtract(const Duration(minutes: 30)),
    doctorId: absence == 'abs-hany' ? 'doc-hany' : 'doc-mona',
    doctorName: absence == 'abs-hany' ? 'Dr Hany' : 'Dr Mona',
    absenceId: absence,
    groupKey: '$absence|$contact',
    outcome: told ? CallItemOutcome.told : null,
    closed: told,
  );

  DutyLists lists(DeskDuties d, {bool absences = true}) => dutyItems(
    d,
    now: now,
    clinicMinute: 11 * 60,
    today: '2026-11-20',
    weekday: DateTime.friday,
    viewer: const TaskViewer(memberId: 'm-1', branchId: 'br-1'),
    phones: true,
    absences: absences,
  );

  final DeskDuties duties = DeskDuties(
    absenceNeeds: const <AbsenceNeed>[
      AbsenceNeed(absenceId: 'abs-hany', doctorId: 'doc-hany', doctorName: 'Dr Hany', undecided: 3),
      AbsenceNeed(absenceId: 'abs-mona', doctorId: 'doc-mona', doctorName: 'Dr Mona', undecided: 0),
    ],
    callItems: <CallItem>[
      // Hany: patient c-1 has two bookings (one call), c-2 one, c-3 was told.
      item('1', 'abs-hany', 'c-1'),
      item('2', 'abs-hany', 'c-1'),
      item('3', 'abs-hany', 'c-2'),
      item('4', 'abs-hany', 'c-3', told: true),
      item('5', 'abs-mona', 'c-4'),
    ],
  );

  test('one decision line and one call line per absence, counting patients, not bookings', () {
    final List<DoNowItem> now = lists(duties).now;
    final List<DoNowItem> decide = now
        .where((DoNowItem i) => i.kind == DoNowKind.absenceDecide)
        .toList();
    expect(decide, hasLength(1), reason: 'Mona has no patient without a choice');
    expect(decide.single.subjectId, 'abs-hany');
    expect(decide.single.count, 3);
    expect(decide.single.label, 'Dr Hany');
    expect(decide.single.action, DoNowAction.openAbsence);

    final Map<String, DoNowItem> calls = <String, DoNowItem>{
      for (final DoNowItem i in now.where((DoNowItem i) => i.kind == DoNowKind.absenceCalls))
        i.subjectId: i,
    };
    expect(calls.keys, unorderedEquals(<String>['abs-hany', 'abs-mona']));
    expect(calls['abs-hany']!.count, 2, reason: 'c-1 (two bookings) and c-2; c-3 was told');
    expect(calls['abs-mona']!.count, 1);
    expect(calls['abs-hany']!.action, DoNowAction.openCalls);
  });

  test('absence calls are not listed one by one', () {
    expect(
      lists(duties).now.where((DoNowItem i) => i.kind == DoNowKind.changeCall),
      isEmpty,
    );
  });

  test('a member who does not work the call list sees no summary', () {
    final List<DoNowItem> now = lists(duties, absences: false).now;
    expect(
      now.where(
        (DoNowItem i) => i.kind == DoNowKind.absenceDecide || i.kind == DoNowKind.absenceCalls,
      ),
      isEmpty,
    );
  });

  test('the old "Dr X today" call items keep their own line', () {
    final CallItem old = CallItem(
      id: 'old',
      branchId: 'br-1',
      appointment: const AppointmentEntity(
        id: 'ap-old',
        branchId: 'br-1',
        doctorId: 'doc-hany',
        contactId: 'c-9',
        kind: AppointmentKind.newVisit,
        source: AppointmentSource.desk,
        date: '2026-11-20',
        status: AppointmentStatus.cancelled,
      ),
      date: '2026-11-20',
      change: CallChange.cancelled,
      createdAt: now.subtract(const Duration(minutes: 5)),
      sourceId: 'day-row',
    );
    final List<DoNowItem> now2 = lists(DeskDuties(callItems: <CallItem>[old])).now;
    expect(now2.where((DoNowItem i) => i.kind == DoNowKind.changeCall), hasLength(1));
  });
}
