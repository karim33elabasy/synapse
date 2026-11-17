import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/booking/data/models/appointment_model.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';

void main() {
  Map<String, Object?> base() => <String, Object?>{
    'id': 'a1',
    'branch_id': 'b1',
    'doctor_id': 'd1',
    'contact_id': 'c1',
    'kind': 'new',
    'source': 'desk',
    'date': '2026-11-17',
    'status': 'booked',
  };

  test('old rows read with safe defaults', () {
    final AppointmentEntity a = AppointmentModel.fromRow(base());
    expect(a.bookingMode, AppointmentBookingMode.fixedTime);
    expect(a.isExtra, isFalse);
    expect(a.bookingNo, isNull);
    expect(a.policySnapshot, isNull);
  });

  test('slice 010 columns round-trip and feed the light view', () {
    final AppointmentEntity a = AppointmentModel.fromRow(<String, Object?>{
      ...base(),
      'booking_mode': 'period',
      'period_id': 'p1',
      'booking_no': 3,
      'policy_snapshot': '{"period_max":10}',
      'is_extra': 1,
      'extra_reason_code': 'urgent',
      'extra_by': 'm1',
      'extra_approved_by': 'm2',
      'extra_approval_id': 'ap1',
    });
    expect(a.bookingMode, AppointmentBookingMode.period);
    expect(a.periodId, 'p1');
    expect(a.bookingNo, 3);
    expect(a.policySnapshot, <String, Object?>{'period_max': 10});
    expect(a.isExtra, isTrue);
    expect(a.extraApprovalId, 'ap1');
    final lite = a.toLite();
    expect(lite.bookingNo, 3);
    expect(lite.isExtra, isTrue);
    expect(lite.bookingMode, 'period');
  });

  test('a broken snapshot reads as none', () {
    final AppointmentEntity a = AppointmentModel.fromRow(<String, Object?>{
      ...base(),
      'policy_snapshot': '{oops',
    });
    expect(a.policySnapshot, isNull);
  });
}
