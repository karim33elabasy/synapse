import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';
import 'package:synapse/features/instalments/presentation/instalments_due_screen.dart';

void main() {
  DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

  group('InstalmentSplit.equal', () {
    test('down payment, then equal whole pounds; the last takes the rest, to the piastre', () {
      final List<Instalment> rows = InstalmentSplit.equal(
        totalMinor: 1000000, // 10,000.00
        downMinor: 250000,
        count: 7,
        firstDue: d(2027, 1, 31),
        downOn: d(2026, 12, 9),
        roundMinor: 100,
      );
      expect(rows.length, 8);
      expect(rows.first, Instalment(seq: 0, dueOn: d(2026, 12, 9), amountMinor: 250000));
      // 7,500.00 / 7 = 1,071.428… → 1,071.00 each, the last 1,074.00.
      expect(rows.sublist(1, 7).every((Instalment r) => r.amountMinor == 107100), isTrue);
      expect(rows.last.amountMinor, 750000 - 6 * 107100);
      expect(InstalmentSplit.sum(rows), 1000000);
      expect(InstalmentSplit.check(rows, 1000000), isNull);
    });

    test('monthly dates keep the day, the 31st becomes the month end', () {
      final List<Instalment> rows = InstalmentSplit.equal(
        totalMinor: 3000,
        downMinor: 0,
        count: 3,
        firstDue: d(2027, 1, 31),
      );
      expect(rows.map((Instalment r) => r.dueOn).toList(), <DateTime>[
        d(2027, 1, 31),
        d(2027, 2, 28),
        d(2027, 3, 31),
      ]);
      expect(rows.first.seq, 1);
    });

    test('impossible figures make no rows', () {
      expect(
        InstalmentSplit.equal(totalMinor: 100, downMinor: 200, count: 2, firstDue: d(2027, 1, 1)),
        isEmpty,
      );
      expect(
        InstalmentSplit.equal(totalMinor: 100, downMinor: 0, count: 0, firstDue: d(2027, 1, 1)),
        isEmpty,
      );
      // Rounding cannot go below one unit: tiny totals split by the piastre.
      final List<Instalment> tiny = InstalmentSplit.equal(
        totalMinor: 5,
        downMinor: 0,
        count: 2,
        firstDue: d(2027, 1, 1),
        roundMinor: 100,
      );
      expect(tiny.map((Instalment r) => r.amountMinor).toList(), <int>[2, 3]);
    });

    test('check names what is wrong', () {
      final List<Instalment> rows = <Instalment>[
        Instalment(seq: 1, dueOn: d(2027, 1, 1), amountMinor: 500),
        Instalment(seq: 2, dueOn: d(2027, 2, 1), amountMinor: 400),
      ];
      expect(InstalmentSplit.check(rows, 1000), InstalmentProblem.short);
      expect(InstalmentSplit.check(rows, 800), InstalmentProblem.over);
      expect(InstalmentSplit.check(const <Instalment>[], 800), InstalmentProblem.empty);
      expect(
        InstalmentSplit.check(<Instalment>[rows.first.copyWith(amountMinor: 0)], 0),
        InstalmentProblem.zeroRow,
      );
    });
  });

  group('InstalmentRules.allocate (same rule as payment_schedule_lines)', () {
    final List<Instalment> rows = <Instalment>[
      Instalment(seq: 2, dueOn: d(2027, 3, 1), amountMinor: 3000),
      Instalment(seq: 0, dueOn: d(2027, 1, 1), amountMinor: 3000),
      Instalment(seq: 1, dueOn: d(2027, 2, 1), amountMinor: 3000),
    ];
    List<String> states(int paid, DateTime today, {bool stopped = false}) => <String>[
      for (final InstalmentLine l in InstalmentRules.allocate(
        rows: rows,
        paidMinor: paid,
        today: today,
        stopped: stopped,
      ))
        '${l.state.name}:${l.paidMinor}',
    ];

    test('oldest due first; partly paid; overdue past the day', () {
      expect(states(0, d(2026, 12, 31)), <String>['due:0', 'due:0', 'due:0']);
      expect(states(4500, d(2027, 1, 15)), <String>['paid:3000', 'partlyPaid:1500', 'due:0']);
      expect(states(4500, d(2027, 2, 2)), <String>['paid:3000', 'overdue:1500', 'due:0']);
      // Due today is not overdue yet.
      expect(states(3000, d(2027, 2, 1)), <String>['paid:3000', 'due:0', 'due:0']);
    });

    test('a refund lowers what is paid and re-opens from the latest back; a void stops', () {
      expect(states(9000, d(2027, 4, 1)), <String>['paid:3000', 'paid:3000', 'paid:3000']);
      expect(states(5000, d(2027, 4, 1)), <String>['paid:3000', 'overdue:2000', 'overdue:0']);
      expect(states(-100, d(2027, 1, 2)), <String>['overdue:0', 'due:0', 'due:0']);
      expect(states(3000, d(2027, 4, 1), stopped: true), <String>[
        'stopped:3000',
        'stopped:0',
        'stopped:0',
      ]);
    });

    test('a plan sums overdue, finds the next, the week and the digest', () {
      final InstalmentPlan p = InstalmentPlan(
        id: 's1',
        contactId: 'c1',
        totalMinor: 9000,
        paidMinor: 4500,
        lines: InstalmentRules.allocate(rows: rows, paidMinor: 4500, today: d(2027, 2, 2)),
      );
      expect(p.overdueMinor, 1500);
      expect(p.leftMinor, 4500);
      expect(p.collectNowMinor, 1500);
      expect(p.next?.instalment.seq, 1);
      expect(p.dueBetween(d(2027, 2, 2), d(2027, 3, 1)), 3000);
      expect(p.dueBetween(d(2027, 2, 2), d(2027, 2, 28)), 0);
      final InstalmentDigest digest = InstalmentDigest.of(<InstalmentPlan>[p]);
      expect(digest.overdueMinor, 1500);
      expect(digest.nextAmountMinor, 3000);
      expect(digest.nextDueOn, d(2027, 3, 1));
      expect(
        dueRows(
          <InstalmentPlan>[p],
          DueFilter.overdue,
          today: d(2027, 2, 2),
          weekEnd: d(2027, 2, 5),
        ),
        <InstalmentPlan>[p],
      );
    });
  });

  test('instalments read back from the stored JSON', () {
    final Instalment r = Instalment(seq: 3, dueOn: d(2027, 5, 9), amountMinor: 12345);
    expect(Instalment.fromJson(r.toJson()), r);
    expect(Instalment.fromJson(<String, Object?>{'seq': 1}), isNull);
  });
}
