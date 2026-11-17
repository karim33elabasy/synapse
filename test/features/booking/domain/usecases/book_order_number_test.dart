import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/booking/domain/rules/booking_numbers.dart';

/// Booking-order numbering (slice 010 T061/T064): every earlier row counts, so a number is never reused.
void main() {
  ApptLite a(int no, {String status = 'booked', DateTime? deleted}) => ApptLite(
    id: 'a$no',
    doctorId: 'd',
    branchId: 'b',
    date: '2026-11-17',
    status: status,
    periodId: 'p',
    bookingMode: 'booking_order',
    bookingNo: no,
    deletedAt: deleted,
  );

  test('the first booking is #1', () => expect(nextBookingNo(<ApptLite>[], periodId: 'p'), 1));

  test('cancelled, no-show and deleted bookings still hold their number', () {
    expect(
      nextBookingNo(<ApptLite>[
        a(1),
        a(2, status: 'cancelled'),
        a(3, status: 'no_show'),
        a(4, deleted: DateTime(2026)),
      ], periodId: 'p'),
      5,
    );
  });

  test('gaps are not filled', () {
    expect(nextBookingNo(<ApptLite>[a(1), a(18)], periodId: 'p'), 19);
  });
}
