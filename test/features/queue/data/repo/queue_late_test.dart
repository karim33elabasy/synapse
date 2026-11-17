import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/queue/data/datasources/local_queue_datasource.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';

import '../../../../helpers/test_database.dart';

/// Booking-order arrivals (slice 010 T062/T064): the number is copied to the ticket and a patient
/// who comes after the queue passed their number is marked `arrived_late`.
void main() {
  late TestDatabase t;
  late LocalQueueDatasource queue;
  const TemporaryIdentity identity = TemporaryIdentity();
  const CurrentMember member = CurrentMember(
    memberId: '00000000-0000-4000-8000-000000000003',
    displayName: 'Mona',
    roleKey: RoleKey.receptionist,
    permissions: <Permission>{Permission.queueManage},
  );

  setUp(() async {
    t = await TestDatabase.open();
    queue = LocalQueueDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      numbering: NumberingService(db: t.db, identity: identity),
    );
  });
  tearDown(() => t.dispose());

  String today() {
    final DateTime d = ClinicTime.at(t.clock.now(), ClinicTime.clinicZone).date;
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Future<AppointmentEntity> booked(int no) async {
    final String id = await t.db.writeTransaction(
      (DbTransaction tx) => tx.insert('appointments', <String, Object?>{
        'branch_id': 'b',
        'doctor_id': 'd',
        'contact_id': 'c$no',
        'kind': 'new',
        'source': 'desk',
        'date': today(),
        'starts': '09:00',
        'ends': '12:00',
        'status': 'booked',
        'confirm_state': 'none',
        'booking_mode': 'booking_order',
        'period_id': 'p1',
        'booking_no': no,
      }),
    );
    return AppointmentEntity(
      id: id,
      branchId: 'b',
      doctorId: 'd',
      contactId: 'c$no',
      kind: AppointmentKind.newVisit,
      source: AppointmentSource.desk,
      date: today(),
      status: AppointmentStatus.booked,
      startsMin: 540,
      endsMin: 720,
      bookingMode: AppointmentBookingMode.bookingOrder,
      periodId: 'p1',
      bookingNo: no,
    );
  }

  Future<TicketEntity> arrive(AppointmentEntity a) =>
      queue.arrive(ArriveParams(member: member, appointment: a, settings: const BookingSettings()));

  Future<void> setStatus(TicketEntity tk, String status) => t.db.writeTransaction(
    (DbTransaction tx) => tx.update('queue_tickets', tk.id, <String, Object?>{'status': status}),
  );

  test('the booking number is copied to the ticket; on time means no late reason', () async {
    final TicketEntity tk = await arrive(await booked(3));
    final DbRow? row = await t.db.getOptional(
      'SELECT booking_no, late_reason FROM queue_tickets WHERE id = ?',
      <Object?>[tk.id],
    );
    expect(row?['booking_no'], 3);
    expect(row?['late_reason'], isNull);
  });

  test('arriving after the queue passed the number is arrived_late', () async {
    final TicketEntity five = await arrive(await booked(5));
    await setStatus(five, 'in_room');
    final TicketEntity three = await arrive(await booked(3));
    final TicketEntity seven = await arrive(await booked(7));
    expect(three.lateReason, 'arrived_late');
    expect(three.bookingNo, 3);
    expect(seven.lateReason, isNull);
  });

  test('a number already served is not late', () async {
    final TicketEntity one = await arrive(await booked(1));
    await setStatus(one, 'done');
    final TicketEntity two = await arrive(await booked(2));
    expect(two.lateReason, isNull);
    final TicketEntity four = await arrive(await booked(4));
    expect(four.lateReason, isNull);
  });
}
