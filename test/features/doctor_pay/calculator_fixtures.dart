import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/doctor_pay_calculator.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';
import 'package:synapse/features/doctor_pay/domain/rules/plan_presets.dart';

// The numbers are those of docs/test-sheets/015-doctor-pay.md. Amounts are in piastres (minor
// units): e(300) is 300.00 EGP.
int e(int pounds) => pounds * 100;

const DoctorPayCalculator calc = DoctorPayCalculator(orgId: 'org-1');

PayPlan plan(String doctor, {String from = '2026-10-01', String id = ''}) =>
    PayPlan(id: id.isEmpty ? 'plan-$doctor' : id, doctorId: doctor, validFrom: from);

PayLine line(
  String id,
  int price, {
  String? doctor,
  String? assistant,
  int qty = 1,
  int discount = 0,
  int lab = 0,
  String? item,
  String? category,
}) => PayLine(
  id: id,
  doctorId: doctor,
  assistantId: assistant,
  itemId: item,
  categoryId: category,
  qty: qty,
  unitPriceMinor: price,
  discountMinor: discount,
  totalMinor: qty * price - discount,
  externalCostMinor: lab,
);

PayInvoice invoice(
  List<PayLine> lines, {
  String id = 'inv-1',
  String branch = 'B1',
  String on = '2026-11-03',
}) => PayInvoice(id: id, branchId: branch, issuedOn: on, lines: lines);

PayPayment pay(String id, int amount, {String on = '2026-11-03', bool card = false}) =>
    PayPayment(id: id, kind: PayEventKind.payment, amountMinor: amount, paidOn: on, isCard: card);

/// The sample day of the test sheet (§1): 6 check-ups at 300, a crown at 2,000 with lab 600, a
/// scaling at 500 and a paid follow-up at 100; two shifts.
const SampleDay sampleDay = SampleDay(
  branchId: 'B1',
  shifts: 2,
  lines: <SampleLine>[
    SampleLine(itemId: 'checkup', categoryId: 'CHK', qty: 6, unitPriceMinor: 30000),
    SampleLine(
      itemId: 'crown',
      categoryId: 'PRO',
      unitPriceMinor: 200000,
      externalCostMinor: 60000,
    ),
    SampleLine(itemId: 'scaling', categoryId: 'PRO', unitPriceMinor: 50000),
    SampleLine(itemId: 'followup', categoryId: 'FU', unitPriceMinor: 10000),
  ],
);

PayPlan preset(PayPreset p, String doctor) => PlanPresets.of(p).apply(plan(doctor));
