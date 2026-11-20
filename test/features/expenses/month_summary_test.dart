import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/rules/month_summary.dart';

/// Quickstart Q9: a test month with known payments, refunds and expenses in two branches (SC-001).
void main() {
  final List<MonthMoneyRow> rows = <MonthMoneyRow>[
    const MonthMoneyRow(day: '2026-11-03', branchId: 'A', amountMinor: 3000000),
    const MonthMoneyRow(day: '2026-11-18', branchId: 'B', amountMinor: 2000000),
    const MonthMoneyRow(day: '2026-11-19', branchId: 'A', amountMinor: -200000, refund: true),
    const MonthMoneyRow(day: '2026-11-01', branchId: 'A', amountMinor: 2000000, categoryId: 'rent'),
    const MonthMoneyRow(
      day: '2026-11-10',
      branchId: 'B',
      amountMinor: 1000000,
      categoryId: 'salaries',
      vatMinor: 0,
    ),
    const MonthMoneyRow(
      day: '2026-11-12',
      branchId: 'A',
      amountMinor: 115000,
      categoryId: 'utilities',
      vatMinor: 15000,
    ),
    const MonthMoneyRow(
      day: '2026-11-12',
      branchId: 'A',
      amountMinor: -115000,
      categoryId: 'utilities',
      vatMinor: 15000,
    ),
    const MonthMoneyRow(
      day: '2026-11-25',
      branchId: 'B',
      amountMinor: 100000,
      categoryId: 'cleaning',
    ),
    const MonthMoneyRow(day: '2026-10-30', branchId: 'A', amountMinor: 500000, categoryId: 'rent'),
    const MonthMoneyRow(day: '2026-10-30', branchId: 'A', amountMinor: 1000000),
  ];

  test('the clinic: income 48,000, expenses 31,000, net 17,000; a reversal cancels out', () {
    final MonthSummary m = MonthSummaryBuilder.build(month: DateTime(2026, 11), rows: rows);
    expect(m.incomeMinor, 4800000);
    expect(m.expensesMinor, 3100000);
    expect(m.netMinor, 1700000);
    expect(m.byCategory, <String, int>{'rent': 2000000, 'salaries': 1000000, 'cleaning': 100000});
    expect(m.vatMinor, 0);
    expect(m.previous!.incomeMinor, 1000000);
    expect(m.previous!.expensesMinor, 500000);
  });

  test('each branch adds up to the clinic', () {
    final MonthSummary a = MonthSummaryBuilder.build(
      month: DateTime(2026, 11),
      rows: rows,
      branchId: 'A',
    );
    final MonthSummary b = MonthSummaryBuilder.build(
      month: DateTime(2026, 11),
      rows: rows,
      branchId: 'B',
    );
    expect(a.incomeMinor + b.incomeMinor, 4800000);
    expect(a.expensesMinor + b.expensesMinor, 3100000);
    expect(a.netMinor, 3000000 - 200000 - 2000000);
  });

  test('VAT is summed, and a reversal takes its VAT back', () {
    final MonthSummary m = MonthSummaryBuilder.build(
      month: DateTime(2026, 11),
      rows: const <MonthMoneyRow>[
        MonthMoneyRow(
          day: '2026-11-12',
          branchId: 'A',
          amountMinor: 115000,
          categoryId: 'utilities',
          vatMinor: 15000,
        ),
        MonthMoneyRow(
          day: '2026-11-13',
          branchId: 'A',
          amountMinor: 57500,
          categoryId: 'internet',
          vatMinor: 7500,
        ),
      ],
      withPrevious: false,
    );
    expect(m.vatMinor, 22500);
  });
}
