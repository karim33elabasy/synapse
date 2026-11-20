import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';
import 'package:synapse/features/doctor_pay/domain/rules/statement_builder.dart';

// The numbers are those of docs/test-sheets/015-doctor-pay.md §7–§11 (piastres: e(300) = 300.00).
int e(int pounds) => pounds * 100;

const String doc = 'S';
const StatementBuilder builder = StatementBuilder();

PayPlan plan({
  String from = '2026-10-01',
  PeriodKind fixed = PeriodKind.none,
  int fixedMinor = 0,
  int percent = 0,
  PeriodKind guarantee = PeriodKind.none,
  int guaranteeMinor = 0,
}) => PayPlan(
  id: 'plan-$from',
  doctorId: doc,
  validFrom: from,
  fixedKind: fixed,
  fixedMinor: fixedMinor,
  shareKind: percent > 0 ? ShareKind.percent : ShareKind.none,
  shareValue: percent,
  guaranteeKind: guarantee,
  guaranteeMinor: guaranteeMinor,
);

int _n = 0;
Earning earn(String on, int share, {EarningSource source = EarningSource.payment}) => Earning(
  id: 'e${_n++}',
  doctorId: doc,
  branchId: 'B1',
  earnedOn: on,
  source: source,
  sourceId: 'src${_n++}',
  invoiceLineId: 'L1',
  role: EarnerRole.doctor,
  baseMinor: share * 2,
  ruleSource: RuleSource.plan,
  rateKind: ShareKind.percent,
  rateValue: 5000,
  planId: 'plan-2026-10-01',
  shareMinor: share,
);

DoctorMoney money(
  String id,
  DoctorMoneyKind kind,
  int amount,
  String on, {
  int withholding = 0,
  int instalments = 1,
  String? reverses,
  String? reason,
}) => DoctorMoney(
  id: id,
  doctorId: doc,
  branchId: 'B1',
  kind: kind,
  amountMinor: amount,
  paidAt: on,
  withholdingMinor: withholding,
  instalments: instalments,
  reversesId: reverses,
  reason: reason,
);

ShiftWorked mark(String on, String period, {bool undone = false}) => ShiftWorked(
  id: '$on|$period',
  doctorId: doc,
  branchId: 'B1',
  date: on,
  periodId: period,
  how: ShiftHow.firstPatient,
  undone: undone,
);

Statement build(
  String from,
  String to, {
  List<PayPlan> plans = const <PayPlan>[],
  List<Earning> earnings = const <Earning>[],
  List<DoctorMoney> moneyRows = const <DoctorMoney>[],
  List<ShiftWorked> shifts = const <ShiftWorked>[],
  List<OwedLine> owed = const <OwedLine>[],
}) {
  final Statement s = builder.build(
    StatementInputs(
      doctorId: doc,
      fromDay: from,
      toDay: to,
      plans: plans,
      earnings: earnings,
      money: moneyRows,
      shifts: shifts,
      owed: owed,
    ),
  );
  // Every statement adds up, line by line.
  int running = s.openingMinor;
  for (final StatementLine l in s.lines) {
    running += l.amountMinor;
    expect(l.runningMinor, running);
  }
  expect(s.closingMinor, running);
  return s;
}

List<StatementLine> of(Statement s, StatementLineKind k) =>
    s.lines.where((StatementLine l) => l.kind == k).toList();
