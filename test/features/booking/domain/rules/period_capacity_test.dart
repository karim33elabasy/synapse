import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/rules/booking_numbers.dart';
import 'package:synapse/features/booking/domain/rules/period_capacity.dart';

ApptLite _a(
  int n, {
  String status = 'booked',
  bool extra = false,
  bool deleted = false,
  String period = 'p1',
}) => ApptLite(
  id: 'a$n',
  doctorId: 'd',
  branchId: 'b',
  date: '2026-11-20',
  periodId: period,
  bookingNo: n,
  status: status,
  isExtra: extra,
  deletedAt: deleted ? DateTime.utc(2026) : null,
);

void main() {
  test('load counts only active bookings of the period, extras apart', () {
    final PeriodLoad l = load(
      <ApptLite>[
        _a(1),
        _a(2, status: 'cancelled'),
        _a(3, status: 'no_show'),
        _a(4, deleted: true),
        _a(5, extra: true),
        _a(6, period: 'p2'),
      ],
      'p1',
      5,
    );
    expect(l.active, 2);
    expect(l.extras, 1);
    expect(l.max, 5);
  });

  test('no limit or below the limit is ok', () {
    const BookingSettings s = BookingSettings();
    expect(
      decide(const PeriodLoad(active: 99, extras: 0, max: null), s, hasOverbook: false),
      BookDecision.ok,
    );
    expect(
      decide(const PeriodLoad(active: 4, extras: 0, max: 5), s, hasOverbook: false),
      BookDecision.ok,
    );
  });

  test('full and overbooking off', () {
    expect(
      decide(
        const PeriodLoad(active: 5, extras: 0, max: 5),
        const BookingSettings(),
        hasOverbook: true,
      ),
      BookDecision.fullOverbookOff,
    );
  });

  test('full, overbooking on', () {
    const BookingSettings s = BookingSettings(allowOver: true, overMax: 2);
    expect(
      decide(const PeriodLoad(active: 5, extras: 0, max: 5), s, hasOverbook: true),
      BookDecision.fullCanOverbook,
    );
    expect(
      decide(const PeriodLoad(active: 5, extras: 1, max: 5), s, hasOverbook: false),
      BookDecision.fullNeedsApproval,
    );
    expect(
      decide(const PeriodLoad(active: 7, extras: 2, max: 5), s, hasOverbook: true),
      BookDecision.overMaxReached,
    );
  });

  test('wire names are snake_case', () {
    expect(BookDecision.fullNeedsApproval.wire, 'full_needs_approval');
  });
}
