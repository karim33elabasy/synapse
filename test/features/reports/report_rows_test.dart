import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/statement_builder.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/specs/cash_debt_specs.dart';
import 'package:synapse/features/reports/domain/specs/daily_summary.dart';
import 'package:synapse/features/reports/domain/specs/doctor_service_specs.dart';
import 'package:synapse/features/reports/domain/specs/income_specs.dart';
import 'package:synapse/features/reports/domain/specs/patient_specs.dart';

/// The report rows agree with each other (specs/015 T014): every grouping of income adds up to the
/// same total, the day's summary equals the closings and the money rows of the day, and the doctors
/// report equals each doctor's statement.
void main() {
  const String day = '2026-11-20';
  ReportFilter on(String from, String to, {ReportGroupBy? g, String? branch, String? doctor}) =>
      ReportFilter(
        period: ReportPeriod(preset: ReportPeriodPreset.custom, fromDay: from, toDay: to),
        groupBy: g,
        branchId: branch,
        doctorId: doctor,
      );

  // Two branches, two doctors, three services. Invoice i1 (Main): check-up 300 by A + crown 2,000
  // by B, paid 1,000 cash then 1,300 card. Invoice i2 (East): scaling 500 by A, paid 500 cash and
  // refunded 200. A deposit of 150 (no invoice). Invoice i3: a line of 0 (follow-up) and 700 by B.
  const List<PaymentFact> payments = <PaymentFact>[
    PaymentFact(
      id: 'p1',
      day: day,
      branchId: 'main',
      amountMinor: 100000,
      methodId: 'cash',
      methodKind: 'cash',
      invoiceId: 'i1',
    ),
    PaymentFact(
      id: 'p2',
      day: day,
      branchId: 'main',
      amountMinor: 130000,
      methodId: 'card',
      methodKind: 'card',
      invoiceId: 'i1',
    ),
    PaymentFact(
      id: 'p3',
      day: '2026-11-19',
      branchId: 'east',
      amountMinor: 50000,
      methodId: 'cash',
      methodKind: 'cash',
      invoiceId: 'i2',
    ),
    PaymentFact(
      id: 'p4',
      day: day,
      branchId: 'east',
      amountMinor: -20000,
      methodId: 'cash',
      methodKind: 'cash',
      invoiceId: 'i2',
    ),
    PaymentFact(
      id: 'p5',
      day: day,
      branchId: 'main',
      amountMinor: 15000,
      methodId: 'cash',
      methodKind: 'cash',
    ),
    PaymentFact(
      id: 'p6',
      day: day,
      branchId: 'main',
      amountMinor: 33333,
      methodId: 'card',
      methodKind: 'card',
      invoiceId: 'i3',
    ),
  ];
  const Map<String, List<LineFact>> lines = <String, List<LineFact>>{
    'i1': <LineFact>[
      LineFact(
        id: 'l1',
        invoiceId: 'i1',
        totalMinor: 30000,
        doctorId: 'A',
        itemId: 'checkup',
        categoryId: 'gp',
      ),
      LineFact(
        id: 'l2',
        invoiceId: 'i1',
        totalMinor: 200000,
        doctorId: 'B',
        itemId: 'crown',
        categoryId: 'dental',
      ),
    ],
    'i2': <LineFact>[
      LineFact(
        id: 'l3',
        invoiceId: 'i2',
        totalMinor: 50000,
        doctorId: 'A',
        itemId: 'scaling',
        categoryId: 'dental',
      ),
    ],
    'i3': <LineFact>[
      LineFact(
        id: 'l4',
        invoiceId: 'i3',
        totalMinor: 0,
        doctorId: 'A',
        itemId: 'checkup',
        categoryId: 'gp',
      ),
      LineFact(
        id: 'l5',
        invoiceId: 'i3',
        totalMinor: 70000,
        doctorId: 'B',
        itemId: 'crown',
        categoryId: 'dental',
      ),
      LineFact(id: 'l6', invoiceId: 'i3', totalMinor: 30001, itemId: 'xray'),
    ],
  };
  const IncomeData income = IncomeData(
    payments: payments,
    lines: lines,
    names: ReportNames(
      doctors: <String, ReportLabel>{'A': ReportLabel.text('A'), 'B': ReportLabel.text('B')},
    ),
  );
  final int paid = payments.fold(0, (int a, PaymentFact p) => a + p.amountMinor);

  group('income', () {
    test('every grouping adds up to the same total, row by row', () {
      const IncomeSpec spec = IncomeSpec();
      for (final ReportGroupBy g in spec.groupBys) {
        final ReportTable t = spec.toRows(income, on('2026-11-19', day, g: g));
        expect(t.intAt(t.totals!, 'income'), paid, reason: '$g total');
        expect(t.sum('income'), paid, reason: '$g rows');
        expect(t.sum('received') - t.sum('refunded'), paid, reason: '$g received − refunded');
        expect(t.intAt(t.totals!, 'payments'), 5, reason: '$g counts each payment once');
      }
    });

    test('by doctor: each doctor gets their lines\' part; money not on a line stands apart', () {
      final ReportTable t = const IncomeSpec().toRows(
        income,
        on('2026-11-19', day, g: ReportGroupBy.doctor),
      );
      final Map<Object?, int> by = <Object?, int>{
        for (final ReportRow r in t.rows) r.cells[0]: t.intAt(r, 'income'),
      };
      // p1 1,000 over 300/2,000 → A 130.43→130, B 869.57→870; p2 1,300 → A 169.57→170, B 1,130.43→1,130.
      // i2: A 500 − 200. i3: 333.33 over 700/300.01 → B 233.33, no doctor 100.00.
      expect(by[const ReportLabel.key('reports.none.doctor')], 10000);
      expect(by[const ReportLabel.key('reports.none.visit')], 15000);
      expect(t.rows.length, 4);
      expect(by.values.fold(0, (int a, int b) => a + b), paid);
    });

    test('a doctor filter keeps only that doctor\'s part', () {
      final ReportTable a = const IncomeSpec().toRows(
        income,
        on('2026-11-19', day, g: ReportGroupBy.service, doctor: 'A'),
      );
      final ReportTable b = const IncomeSpec().toRows(
        income,
        on('2026-11-19', day, g: ReportGroupBy.service, doctor: 'B'),
      );
      final ReportTable all = const IncomeSpec().toRows(
        income,
        on('2026-11-19', day, g: ReportGroupBy.doctor),
      );
      expect(
        a.intAt(a.totals!, 'income') + b.intAt(b.totals!, 'income') + 10000 + 15000,
        all.intAt(all.totals!, 'income'),
      );
    });
  });

  group('daily summary', () {
    final _Source source = _Source(
      incomeData: const IncomeData(
        payments: <PaymentFact>[
          PaymentFact(
            id: 'p1',
            day: day,
            branchId: 'main',
            amountMinor: 100000,
            methodId: 'cash',
            methodKind: 'cash',
          ),
          PaymentFact(
            id: 'p2',
            day: day,
            branchId: 'main',
            amountMinor: 45000,
            methodId: 'card',
            methodKind: 'card',
          ),
          PaymentFact(
            id: 'p3',
            day: day,
            branchId: 'main',
            amountMinor: -5000,
            methodId: 'cash',
            methodKind: 'cash',
          ),
        ],
      ),
      expenseList: const <ExpenseFact>[ExpenseFact(day: day, branchId: 'main', amountMinor: 12000)],
      cashDays: const <CashDayFact>[
        CashDayFact(
          id: 'd1',
          day: day,
          branchId: 'main',
          drawer: ReportLabel.text('PC-1'),
          openingMinor: 50000,
          expectedMinor: 133000,
          countedMinor: 132500,
          differenceMinor: -500,
          closedAt: '2026-11-20T21:00:00Z',
        ),
        CashDayFact(
          id: 'd2',
          day: day,
          branchId: 'main',
          drawer: ReportLabel.text('PC-2'),
          openingMinor: 0,
          expectedMinor: 0,
          countedMinor: 100,
          differenceMinor: 100,
          closedAt: '2026-11-20T21:05:00Z',
        ),
      ],
      visits: const <VisitFact>[
        VisitFact(contactId: 'c1', day: day, firstDay: day),
        VisitFact(contactId: 'c2', day: day, firstDay: '2026-01-01'),
        VisitFact(contactId: 'c2', day: day, firstDay: '2026-01-01'),
      ],
      appts: const <ApptFact>[
        ApptFact(day: day, status: 'done'),
        ApptFact(day: day, status: 'no_show'),
        ApptFact(day: day, status: 'cancelled'),
      ],
      ledger: _ledger,
    );

    test('equals the closings and the money rows of the day', () async {
      final ReportFilter f = on(day, day);
      final DailySummaryData d = await const DailySummarySpec().query(source, f);
      final DailySummary s = d.current;
      final ReportTable cash = const CashDaysSpec().toRows(CashDaysData(days: source.dayList), f);
      expect(s.incomeMinor, 140000);
      expect(s.byMethod.fold(0, (int a, SummaryAmount m) => a + m.amountMinor), s.incomeMinor);
      expect(s.byMethod.first.amountMinor, 95000, reason: 'cash, net of the refund');
      expect(s.expensesMinor, 12000);
      expect(
        s.drawers.fold(0, (int a, SummaryDrawer x) => a + (x.differenceMinor ?? 0)),
        cash.intAt(cash.totals!, 'difference'),
      );
      expect(s.allClosed, isTrue);
      expect(s.patientsSeen, 2);
      expect(s.newPatients, 1);
      expect(s.noShows, 1);
      // The doctors' shares are what the statements of the day say they earned.
      final int earned = <String>['A', 'B'].fold(
        0,
        (int a, String doc) =>
            a +
            _earned(
              const StatementBuilder().build(
                StatementInputs(
                  doctorId: doc,
                  fromDay: day,
                  toDay: day,
                  plans: _ledger.plans,
                  earnings: _ledger.earnings,
                  money: _ledger.money,
                  shifts: _ledger.shifts,
                ),
              ),
            ),
      );
      expect(s.doctorsMinor, earned);
      expect(s.netMinor, 140000 - 12000 - earned);
      final ReportTable t = const DailySummarySpec().toRows(d, f);
      expect(
        t.rows.any((ReportRow r) => r.cells[1] == ReportNumber(s.netMinor, ReportColumnKind.money)),
        isTrue,
      );
      // The patients report of the day agrees.
      final ReportTable p = const PatientsSpec().toRows(source.visitList, f);
      expect(p.intAt(p.totals!, 'seen'), s.patientsSeen);
      expect(p.intAt(p.totals!, 'new'), s.newPatients);
    });
  });

  group('doctors', () {
    test('each row equals that doctor\'s statement', () {
      const String from = '2026-11-01';
      final ReportTable t = const DoctorsSpec().toRows(
        DoctorsData(
          ledger: _ledger,
          names: const ReportNames(
            doctors: <String, ReportLabel>{'A': ReportLabel.text('A'), 'B': ReportLabel.text('B')},
          ),
        ),
        on(from, day),
      );
      expect(t.rows.length, 2);
      int earnedAll = 0;
      for (final String doc in <String>['A', 'B']) {
        final Statement s = const StatementBuilder().build(
          StatementInputs(
            doctorId: doc,
            fromDay: from,
            toDay: day,
            plans: _ledger.plans,
            earnings: _ledger.earnings,
            money: _ledger.money,
            shifts: _ledger.shifts,
          ),
        );
        final ReportRow r = t.rows.firstWhere((ReportRow r) => r.cells[0] == ReportLabel.text(doc));
        expect(t.intAt(r, 'opening'), s.openingMinor);
        expect(t.intAt(r, 'earned'), _earned(s));
        expect(t.intAt(r, 'paid'), s.payoutsMinor);
        expect(t.intAt(r, 'balance'), s.closingMinor);
        expect(t.intAt(r, 'advance_left'), s.advanceLeftMinor);
        expect(
          s.openingMinor + _earned(s) + s.adjustmentsMinor - s.payoutsMinor - s.advancesMinor,
          s.closingMinor,
          reason: 'the row adds up',
        );
        earnedAll += _earned(s);
      }
      expect(t.intAt(t.totals!, 'earned'), earnedAll);
    });
  });

  group('debts and services', () {
    test('debts fall in their age buckets and add up per patient', () {
      final ReportTable t = const DebtsSpec().toRows(const <DebtFact>[
        DebtFact(
          contactId: 'c1',
          patient: ReportLabel.text('Mona'),
          invoiceId: 'a',
          issuedDay: '2026-11-10',
          owedMinor: 100,
        ),
        DebtFact(
          contactId: 'c1',
          patient: ReportLabel.text('Mona'),
          invoiceId: 'b',
          issuedDay: '2026-09-01',
          owedMinor: 200,
        ),
        DebtFact(
          contactId: 'c2',
          patient: ReportLabel.text('Ali'),
          invoiceId: 'c',
          issuedDay: '2026-08-01',
          owedMinor: 50,
        ),
      ], on(day, day));
      expect(t.rows.first.cells.sublist(2), <int>[100, 0, 200, 0, 300]);
      expect(t.rows.last.cells.sublist(2), <int>[0, 0, 0, 50, 50]);
      expect(t.intAt(t.totals!, 'owed'), 350);
    });

    test('services: count, invoiced and the average price', () {
      final ReportTable t = const ServicesSpec().toRows(
        const ServicesData(
          lines: <ServiceLineFact>[
            ServiceLineFact(qty: 2, totalMinor: 60000, itemId: 'checkup'),
            ServiceLineFact(qty: 1, totalMinor: 25000, itemId: 'checkup'),
            ServiceLineFact(qty: 1, totalMinor: 200000, itemId: 'crown'),
          ],
        ),
        on(day, day),
      );
      expect(t.intAt(t.totals!, 'count'), 4);
      expect(t.intAt(t.totals!, 'invoiced'), 285000);
      expect(t.intAt(t.rows.last, 'average'), 28333);
    });
  });
}

int _earned(Statement s) => s.sharesMinor + s.fixedMinor + s.topUpMinor;

Earning _share(String id, String doctor, String on, int share) => Earning(
  id: id,
  doctorId: doctor,
  branchId: 'main',
  earnedOn: on,
  source: share < 0 ? EarningSource.refund : EarningSource.payment,
  sourceId: 'pay_$id',
  role: EarnerRole.doctor,
  baseMinor: share * 2,
  ruleSource: RuleSource.plan,
  rateKind: ShareKind.percent,
  rateValue: 5000,
  planId: 'plan_$doctor',
  shareMinor: share,
);

final PayLedger _ledger = PayLedger(
  plans: const <PayPlan>[
    PayPlan(
      id: 'plan_A',
      doctorId: 'A',
      validFrom: '2026-01-01',
      shareKind: ShareKind.percent,
      shareValue: 5000,
    ),
    PayPlan(
      id: 'plan_B',
      doctorId: 'B',
      validFrom: '2026-01-01',
      shareKind: ShareKind.percent,
      shareValue: 4000,
    ),
  ],
  rules: const <PayRule>[],
  earnings: <Earning>[
    _share('e1', 'A', '2026-11-20', 65000),
    _share('e2', 'B', '2026-11-20', 52000),
    _share('e3', 'A', '2026-11-20', -10000),
    _share('e4', 'A', '2026-11-03', 40000),
    _share('e5', 'A', '2026-10-20', 25000),
  ],
  money: const <DoctorMoney>[
    DoctorMoney(
      id: 'm1',
      doctorId: 'A',
      branchId: 'main',
      kind: DoctorMoneyKind.payout,
      amountMinor: 30000,
      paidAt: '2026-11-05',
    ),
    DoctorMoney(
      id: 'm2',
      doctorId: 'B',
      branchId: 'main',
      kind: DoctorMoneyKind.advance,
      amountMinor: 90000,
      paidAt: '2026-10-15',
      instalments: 3,
    ),
  ],
  shifts: const <ShiftWorked>[],
);

/// A [ReportSource] over lists.
class _Source implements ReportSource {
  _Source({
    required this.incomeData,
    required this.expenseList,
    required List<CashDayFact> cashDays,
    required List<VisitFact> visits,
    required this.appts,
    required this.ledger,
  }) : dayList = cashDays,
       visitList = visits;

  final IncomeData incomeData;
  final List<ExpenseFact> expenseList;
  final List<CashDayFact> dayList;
  final List<VisitFact> visitList;
  final List<ApptFact> appts;
  final PayLedger ledger;

  bool _in(String d, String a, String b) => d.compareTo(a) >= 0 && d.compareTo(b) <= 0;

  @override
  Future<ReportNames> names() async => const ReportNames();

  @override
  Future<IncomeData> income(String fromDay, String toDay, {String? branchId}) async => IncomeData(
    payments: <PaymentFact>[
      for (final PaymentFact p in incomeData.payments)
        if (_in(p.day, fromDay, toDay)) p,
    ],
  );

  @override
  Future<List<ExpenseFact>> expenses(String fromDay, String toDay, {String? branchId}) async =>
      <ExpenseFact>[
        for (final ExpenseFact e in expenseList)
          if (_in(e.day, fromDay, toDay)) e,
      ];

  @override
  Future<PayLedger> payLedger(String toDay, {String? fromDay}) async => ledger;

  @override
  Future<List<CashDayFact>> cashDays(String fromDay, String toDay, {String? branchId}) async =>
      <CashDayFact>[
        for (final CashDayFact c in dayList)
          if (_in(c.day, fromDay, toDay)) c,
      ];

  @override
  Future<List<DebtFact>> debts(String asOfDay, {String? branchId, String? doctorId}) async =>
      const <DebtFact>[];

  @override
  Future<List<VisitFact>> visits(
    String fromDay,
    String toDay, {
    String? branchId,
    String? doctorId,
  }) async => <VisitFact>[
    for (final VisitFact v in visitList)
      if (_in(v.day, fromDay, toDay)) v,
  ];

  @override
  Future<List<ApptFact>> appointments(
    String fromDay,
    String toDay, {
    String? branchId,
    String? doctorId,
  }) async => <ApptFact>[
    for (final ApptFact a in appts)
      if (_in(a.day, fromDay, toDay)) a,
  ];

  @override
  Future<List<ServiceLineFact>> serviceLines(
    String fromDay,
    String toDay, {
    String? branchId,
    String? doctorId,
  }) async => const <ServiceLineFact>[];

  @override
  Future<AuditPage> audit(
    String fromDay,
    String toDay, {
    String? memberId,
    String? action,
    int limit = 2000,
  }) async => const AuditPage(rows: <AuditFact>[]);
}
