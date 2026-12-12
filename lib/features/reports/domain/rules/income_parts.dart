import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/domain/rules/statement_builder.dart';
import 'package:synapse/features/reports/domain/report_source.dart';

/// The part of one money row that goes to one invoice line (or to no line: a deposit, an opening
/// balance, an invoice with no priced lines).
class IncomePart extends Equatable {
  const IncomePart(this.payment, this.line, this.amountMinor);

  final PaymentFact payment;
  final LineFact? line;
  final int amountMinor;

  @override
  List<Object?> get props => <Object?>[payment, line, amountMinor];
}

/// Spreads income over invoice lines. Each payment (or refund) is split over the lines of its
/// invoice in proportion to the lines' totals, by largest remainder, so the parts of a payment
/// always add up to it and every grouping of the parts adds up to the same total (FR-023).
abstract class IncomeParts {
  static List<IncomePart> of(IncomeData d) {
    final List<IncomePart> out = <IncomePart>[];
    for (final PaymentFact p in d.payments) {
      final List<LineFact> lines = <LineFact>[
        for (final LineFact l in d.lines[p.invoiceId] ?? const <LineFact>[])
          if (l.totalMinor > 0) l,
      ];
      if (lines.isEmpty) {
        out.add(IncomePart(p, null, p.amountMinor));
        continue;
      }
      final List<int> parts = PayMath.spread(p.amountMinor, <int>[
        for (final LineFact l in lines) l.totalMinor,
      ]);
      for (int i = 0; i < lines.length; i++) {
        if (parts[i] != 0) {
          out.add(IncomePart(p, lines[i], parts[i]));
        }
      }
    }
    return out;
  }

  static int total(Iterable<PaymentFact> payments) =>
      payments.fold(0, (int a, PaymentFact p) => a + p.amountMinor);
}

/// The doctors' part of a period, from the stored pay rows through the same [StatementBuilder] as
/// the statements, so the reports and the statements agree (SC-004).
abstract class DoctorShares {
  /// The statement lines that are money the doctors earned (shares, take-backs, cost adjustments,
  /// fixed parts, guarantee top-ups). Adjustments, payouts and advances are not earnings.
  static const Set<StatementLineKind> earnedKinds = <StatementLineKind>{
    StatementLineKind.share,
    StatementLineKind.stepPay,
    StatementLineKind.fixedFee,
    StatementLineKind.takeBack,
    StatementLineKind.costAdjust,
    StatementLineKind.shiftFixed,
    StatementLineKind.dayFixed,
    StatementLineKind.monthFixed,
    StatementLineKind.guaranteeTopUp,
  };

  /// The doctors with any plan or row.
  static List<String> doctorsOf(PayLedger l) => <String>{
    for (final PayPlan p in l.plans) p.doctorId,
    for (final Earning e in l.earnings) e.doctorId,
    for (final DoctorMoney m in l.money) m.doctorId,
  }.toList()..sort();

  /// [l] with only the rows of [branchId] (plans are kept: a monthly salary is not tied to a branch).
  static PayLedger ofBranch(PayLedger l, String? branchId) => branchId == null
      ? l
      : PayLedger(
          plans: l.plans,
          rules: l.rules,
          earnings: <Earning>[
            for (final Earning e in l.earnings)
              if (e.branchId == branchId) e,
          ],
          money: <DoctorMoney>[
            for (final DoctorMoney m in l.money)
              if (m.branchId == branchId) m,
          ],
          shifts: <ShiftWorked>[
            for (final ShiftWorked s in l.shifts)
              if (s.branchId == branchId) s,
          ],
        );

  /// One statement per doctor for `fromDay..toDay`.
  static List<Statement> statements(
    PayLedger l,
    String fromDay,
    String toDay, {
    String? doctorId,
    StatementBuilder builder = const StatementBuilder(),
  }) => <Statement>[
    for (final String d in doctorsOf(l))
      if (doctorId == null || d == doctorId)
        builder.build(
          StatementInputs(
            doctorId: d,
            fromDay: fromDay,
            toDay: toDay,
            plans: l.plans,
            rules: l.rules,
            earnings: l.earnings,
            money: l.money,
            shifts: l.shifts,
          ),
        ),
  ];

  /// What a statement says the doctor earned in its period.
  static int earned(Statement s) => s.sharesMinor + s.fixedMinor + s.topUpMinor;

  /// Earned per day of the period, all the statements together.
  static Map<String, int> byDay(Iterable<Statement> statements) {
    final Map<String, int> out = <String, int>{};
    for (final Statement s in statements) {
      for (final StatementLine line in s.lines) {
        if (earnedKinds.contains(line.kind) &&
            line.date.compareTo(s.fromDay) >= 0 &&
            line.date.compareTo(s.toDay) <= 0) {
          out[line.date] = (out[line.date] ?? 0) + line.amountMinor;
        }
      }
    }
    return out;
  }
}
