import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/money_glance/data/local_money_glance_datasource.dart';
import 'package:synapse/features/money_glance/domain/money_glance.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';

void main() {
  const ReportLabel a = ReportLabel.text('Amal');
  const ReportLabel b = ReportLabel.text('Badr');

  MoneyGlance build() => MoneyGlance.build(
    fromDay: '2026-12-01',
    toDay: '2026-12-09',
    income: const IncomeData(
      payments: <PaymentFact>[
        PaymentFact(
          id: 'p1',
          day: '2026-12-02',
          branchId: 'br',
          amountMinor: 10000,
          invoiceId: 'i1',
        ),
        // A refund on the same invoice comes off both doctors in proportion.
        PaymentFact(
          id: 'r1',
          day: '2026-12-03',
          branchId: 'br',
          amountMinor: -1000,
          invoiceId: 'i1',
        ),
        // A deposit before any service: no doctor, no service.
        PaymentFact(id: 'p2', day: '2026-12-04', branchId: 'br', amountMinor: 333),
      ],
      lines: <String, List<LineFact>>{
        'i1': <LineFact>[
          LineFact(id: 'l1', invoiceId: 'i1', totalMinor: 6000, doctorId: 'd1', itemId: 's1'),
          LineFact(id: 'l2', invoiceId: 'i1', totalMinor: 4000, doctorId: 'd2', itemId: 's2'),
        ],
      },
    ),
    lines: const <ServiceLineFact>[
      ServiceLineFact(qty: 1, totalMinor: 6000),
      ServiceLineFact(qty: 1, totalMinor: 4000),
      ServiceLineFact(qty: 2, totalMinor: 2550),
    ],
    expenses: const <ExpenseFact>[
      ExpenseFact(day: '2026-12-05', branchId: 'br', amountMinor: 2500),
    ],
    debts: const <DebtFact>[
      DebtFact(
        contactId: 'B',
        patient: b,
        invoiceId: 'x',
        issuedDay: '2026-11-20',
        owedMinor: 7000,
      ),
      DebtFact(contactId: 'A', patient: a, invoiceId: 'y', issuedDay: '2026-12-01', owedMinor: 500),
      DebtFact(
        contactId: 'A',
        patient: a,
        invoiceId: 'z',
        issuedDay: '2026-11-01',
        owedMinor: 3000,
      ),
    ],
    doctorsMinor: 1200,
    cashDays: const <CashDayFact>[
      CashDayFact(
        id: 'c1',
        day: '2026-12-02',
        branchId: 'br',
        drawer: ReportLabel.text('PC1'),
        openingMinor: 0,
        expectedMinor: 5000,
        countedMinor: 4950,
        differenceMinor: -50,
        closedAt: '2026-12-02T20:00:00Z',
      ),
      CashDayFact(
        id: 'c2',
        day: '2026-12-03',
        branchId: 'br',
        drawer: ReportLabel.text('PC1'),
        openingMinor: 0,
        expectedMinor: 100,
        countedMinor: 100,
        differenceMinor: 0,
        closedAt: '2026-12-03T20:00:00Z',
      ),
    ],
    notInvoiced: const <NotInvoicedVisit>[
      NotInvoicedVisit(
        key: 'v1',
        day: '2026-12-08',
        contactId: 'A',
        patientName: 'Amal',
        state: NotInvoicedState.recordedNotBilled,
        expectedMinor: 1500,
      ),
      NotInvoicedVisit(
        key: 'ap2',
        day: '2026-12-09',
        contactId: 'B',
        patientName: 'Badr',
        state: NotInvoicedState.notRecorded,
      ),
    ],
    review: const ReviewCounts(open: 3, held: 1),
    vendorsOwedMinor: 20050,
  );

  test('the figures add up to the piastre', () {
    final MoneyGlance g = build();
    expect(g.collectedMinor, 9333);
    expect(g.billedMinor, 12550);
    expect(g.outstandingMinor, 10500);
    expect(g.expensesMinor, 2500);
    expect(g.netMinor, 9333 - 2500 - 1200);
    expect(g.vendorsOwedMinor, 20050);
    // Per doctor and per service add up to what was collected.
    expect(g.byDoctor.fold(0, (int s, GlanceAmount x) => s + x.amountMinor), g.collectedMinor);
    expect(g.byService.fold(0, (int s, GlanceAmount x) => s + x.amountMinor), g.collectedMinor);
    expect(g.byDoctor.first.id, 'd1');
    expect(g.byDoctor.first.amountMinor, 5400);
    expect(g.byDoctor.firstWhere((GlanceAmount x) => x.id.isEmpty).amountMinor, 333);
  });

  test('who owes: one line per patient, the oldest debt first', () {
    final MoneyGlance g = build();
    expect(g.owing.map((OwingPatient o) => o.contactId), <String>['A', 'B']);
    expect(g.owing.first.owedMinor, 3500);
    expect(g.owing.first.oldestDay, '2026-11-01');
    expect(g.owing.first.invoices, 2);
  });

  test('leaks: visits not invoiced, decisions waiting, cash days that did not match', () {
    final MoneyGlance g = build();
    expect(g.notInvoicedMinor, 1500);
    expect(g.cashDifferences.map((CashDayFact c) => c.id), <String>['c1']);
    expect(g.cashDifferenceMinor, -50);
    expect(g.leakCount, 2 + 2 + 3 + 1);
  });

  test('a recorded visit with nothing to bill is not a leak; one with no services yet is', () {
    expect(
      LocalMoneyGlanceDatasource.notInvoicedOf(<String, Object?>{
        'visit_id': 'v',
        'items_total': 0,
        'contact_id': 'A',
        'day': '2026-12-01',
      }),
      isNull,
    );
    final NotInvoicedVisit? open = LocalMoneyGlanceDatasource.notInvoicedOf(<String, Object?>{
      'appointment_id': 'ap',
      'items_total': 0,
      'contact_id': 'A',
      'day': '2026-12-01',
      'patient_name': 'Amal',
    });
    expect(open?.state, NotInvoicedState.notRecorded);
    expect(open?.key, 'ap');
  });
}
