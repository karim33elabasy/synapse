import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/rules/cash_rules.dart';

void main() {
  test('expected cash ignores card and credit use', () {
    final int expected = CashMath.expected(
      opening: 50000,
      payments: <({int amount, String? methodKind})>[
        (amount: 30000, methodKind: 'cash'),
        (amount: 20000, methodKind: 'card'),
        (amount: -5000, methodKind: null),
      ],
      transfers: const <int>[],
    );
    expect(expected, 80000);
  });

  test('a cash refund lowers expected cash', () {
    final int expected = CashMath.expected(
      opening: 0,
      payments: <({int amount, String? methodKind})>[
        (amount: 30000, methodKind: 'cash'),
        (amount: -5000, methodKind: 'cash'),
      ],
      transfers: const <int>[],
    );
    expect(expected, 25000);
  });

  test('a transfer lowers expected cash and its reversal adds it back', () {
    expect(
      CashMath.expected(
        opening: 100000,
        payments: const <({int amount, String? methodKind})>[],
        transfers: <int>[50000],
      ),
      50000,
    );
    expect(
      CashMath.expected(
        opening: 100000,
        payments: const <({int amount, String? methodKind})>[],
        transfers: <int>[50000, -50000],
      ),
      100000,
    );
  });

  test('the working date before the day change hour is still yesterday', () {
    expect(WorkingDate.of(DateTime(2026, 11, 14, 1, 30), 4), '2026-11-13');
    expect(WorkingDate.of(DateTime(2026, 11, 14, 4, 0), 4), '2026-11-14');
  });

  test('a clock set behind the last server time refuses; an open day blocks a second one', () {
    final DateTime now = DateTime.utc(2026, 11, 14, 10);
    expect(
      DayGuard.check(
        lastServer: now.add(const Duration(hours: 3)),
        now: now,
        open: null,
        today: '2026-11-14',
      ),
      DayGuardResult.clockBehind,
    );
    expect(
      DayGuard.check(
        lastServer: now.subtract(const Duration(hours: 1)),
        now: now,
        open: null,
        today: '2026-11-14',
      ),
      DayGuardResult.ok,
    );
    final CashDay open = CashDay(
      id: 'd',
      branchId: 'b',
      cashAccountId: 'a',
      deviceId: 'x',
      businessDate: '2026-11-13',
      openingMinor: 0,
      previousClosingMinor: null,
      openingDifferenceReason: null,
      openedBy: 'm',
      openedAt: now,
      autoOpened: false,
    );
    expect(
      DayGuard.check(lastServer: null, now: now, open: open, today: '2026-11-14'),
      DayGuardResult.previousOpen,
    );
  });
}
