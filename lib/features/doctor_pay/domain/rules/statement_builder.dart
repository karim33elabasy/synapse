import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/advance_recovery.dart';
import 'package:synapse/features/doctor_pay/domain/rules/doctor_pay_calculator.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/domain/rules/statement_inputs.dart';

export 'package:synapse/features/doctor_pay/domain/rules/statement_inputs.dart';

class _Entry {
  _Entry(
    this.date,
    this.kind,
    this.amount, {
    this.earning,
    this.money,
    this.planId,
    this.count = 0,
    this.ofCount = 0,
  });

  final String date;
  final StatementLineKind kind;
  final int amount;
  final Earning? earning;
  final DoctorMoney? money;
  final String? planId;
  final int count;
  final int ofCount;
  int withholding = 0;
  int recovered = 0;
}

/// Builds a doctor's statement (data-model.md "Statement"; research.md R1, R7). The period parts
/// are worked out here from the stored rows, so they are the same on every PC:
///
/// - **Shift / day fixed:** per shift mark, or once per day with at least one mark, at the plan in
///   force that day.
/// - **Month fixed (salary):** accrued day by day, `round(F × d ÷ D) − round(F × (d−1) ÷ D)`, so a
///   period that is part of a month gets the days it covers (1–10 of a 30-day month: a third) and
///   the pieces of a month always add up to the salary exactly.
/// - **Guarantee, "the higher of":** per day attended (× the day's shifts when per shift) against
///   that day's shares and fixed amounts; per month against the month's total, dated on the
///   month's last day and only once that day is inside the statement.
/// - **Advance recovery:** an advance is split into its instalments (largest remainder), due in the
///   months after the one it was given. Each month takes its due (plus what earlier months could
///   not take) from that month's earnings as they come; the rest carries forward. Recovery moves
///   money from "advance left" to the due amount; it does not change the balance.
class StatementBuilder {
  const StatementBuilder();

  static const List<StatementLineKind> _order = <StatementLineKind>[
    StatementLineKind.share,
    StatementLineKind.stepPay,
    StatementLineKind.fixedFee,
    StatementLineKind.takeBack,
    StatementLineKind.costAdjust,
    StatementLineKind.shiftFixed,
    StatementLineKind.dayFixed,
    StatementLineKind.monthFixed,
    StatementLineKind.guaranteeTopUp,
    StatementLineKind.targetCommission,
    StatementLineKind.adjustment,
    StatementLineKind.advanceRecovery,
    StatementLineKind.advance,
    StatementLineKind.payout,
    StatementLineKind.reversal,
  ];

  Statement build(StatementInputs i) {
    final String doctor = i.doctorId;
    final String from = i.fromDay;
    final String to = i.toDay;
    final List<PayPlan> plans = <PayPlan>[
      for (final PayPlan p in i.plans)
        if (p.doctorId == doctor) p,
    ];
    final List<Earning> earnings = <Earning>[
      for (final Earning e in i.earnings)
        if (e.doctorId == doctor && e.earnedOn.compareTo(to) <= 0) e,
    ];
    final List<DoctorMoney> money = <DoctorMoney>[
      for (final DoctorMoney m in i.money)
        if (m.doctorId == doctor && m.paidAt.compareTo(to) <= 0) m,
    ];
    final Map<String, int> marks = <String, int>{};
    for (final ShiftWorked s in i.shifts) {
      if (s.doctorId == doctor && !s.undone && s.date.compareTo(to) <= 0) {
        marks[s.date] = (marks[s.date] ?? 0) + 1;
      }
    }
    PayPlan? planOn(String day) => DoctorPayCalculator.planInForce(plans, doctor, day);

    final List<_Entry> entries = <_Entry>[];
    final Map<String, int> earnedOn = <String, int>{};
    // A target plan (review C item 20): the shares count only above the month target, so they are
    // gathered per month and one line is added on the month's last day.
    final Map<String, ({int shares, int base, String planId})> targetMonths =
        <String, ({int shares, int base, String planId})>{};
    final Set<String> targetPlans = <String>{
      for (final PayPlan p in plans)
        if (p.hasTarget) p.id,
    };
    for (final Earning e in earnings) {
      final bool caseExtra = e.accrual.isStep || e.accrual.isFixedFee;
      if (!caseExtra && e.role == EarnerRole.doctor && targetPlans.contains(e.planId)) {
        final String m = PayDay.monthStart(e.earnedOn);
        final ({int shares, int base, String planId})? t = targetMonths[m];
        targetMonths[m] = (
          shares: (t?.shares ?? 0) + e.shareMinor,
          base: (t?.base ?? 0) + e.baseMinor - e.costMinor - e.feeMinor,
          planId: e.planId,
        );
        continue;
      }
      final StatementLineKind kind = switch (e) {
        Earning(accrual: EarningAccrual.step) => StatementLineKind.stepPay,
        Earning(accrual: EarningAccrual.stepFee || EarningAccrual.caseFee) =>
          StatementLineKind.fixedFee,
        // The server's correction of a long-treatment line: a take-back when it lowers the share.
        Earning(accrual: EarningAccrual.caseShare) =>
          e.shareMinor < 0 ? StatementLineKind.takeBack : StatementLineKind.share,
        _ when e.source == EarningSource.costLink => StatementLineKind.costAdjust,
        _ => e.source.isTakeBack ? StatementLineKind.takeBack : StatementLineKind.share,
      };
      entries.add(_Entry(e.earnedOn, kind, e.shareMinor, earning: e, planId: e.planId));
      earnedOn[e.earnedOn] = (earnedOn[e.earnedOn] ?? 0) + e.shareMinor;
    }

    // Shift and day fixed parts, then the shift and day guarantees.
    final Map<String, int> fixedOn = <String, int>{};
    final Map<String, int> topUpOn = <String, int>{};
    for (final MapEntry<String, int> m in marks.entries) {
      final PayPlan? p = planOn(m.key);
      if (p == null) {
        continue;
      }
      int fixed = 0;
      if (p.fixedKind == PeriodKind.shift) {
        fixed = p.fixedMinor * m.value;
        entries.add(
          _Entry(m.key, StatementLineKind.shiftFixed, fixed, planId: p.id, count: m.value),
        );
      } else if (p.fixedKind == PeriodKind.day) {
        fixed = p.fixedMinor;
        entries.add(_Entry(m.key, StatementLineKind.dayFixed, fixed, planId: p.id, count: 1));
      }
      fixedOn[m.key] = fixed;
      final int g = switch (p.guaranteeKind) {
        PeriodKind.shift => p.guaranteeMinor * m.value,
        PeriodKind.day => p.guaranteeMinor,
        _ => 0,
      };
      final int top = g - (earnedOn[m.key] ?? 0) - fixed;
      if (g > 0 && top > 0) {
        entries.add(_Entry(m.key, StatementLineKind.guaranteeTopUp, top, planId: p.id));
        topUpOn[m.key] = top;
      }
    }

    // Month fixed parts (split at the period's start) and the month guarantee.
    final Map<String, int> accrualOn = <String, int>{};
    if (plans.isNotEmpty) {
      String first = plans.first.validFrom;
      for (final PayPlan p in plans) {
        first = PayDay.min(first, p.validFrom);
      }
      for (String m = PayDay.monthStart(first); m.compareTo(to) <= 0; m = PayDay.addMonths(m, 1)) {
        final String end = PayDay.monthEnd(m);
        final String last = PayDay.min(end, to);
        int before = 0;
        int inside = 0;
        int insideDays = 0;
        int monthTotal = 0;
        String? planId;
        for (String d = m; d.compareTo(last) <= 0; d = PayDay.add(d, 1)) {
          final PayPlan? p = planOn(d);
          final int a = _dayAccrual(p, d);
          if (a != 0) {
            accrualOn[d] = a;
          }
          if (p != null && p.fixedKind == PeriodKind.month) {
            planId = p.id;
            if (d.compareTo(from) >= 0) {
              inside += a;
              insideDays++;
            } else {
              before += a;
            }
          }
          monthTotal += a + (earnedOn[d] ?? 0) + (fixedOn[d] ?? 0);
        }
        final int days = PayDay.parse(end).day;
        if (before != 0) {
          entries.add(
            _Entry(PayDay.add(from, -1), StatementLineKind.monthFixed, before, planId: planId),
          );
        }
        if (inside != 0) {
          entries.add(
            _Entry(
              last,
              StatementLineKind.monthFixed,
              inside,
              planId: planId,
              count: insideDays,
              ofCount: days,
            ),
          );
        }
        final ({int shares, int base, String planId})? t = targetMonths[m];
        final PayPlan? targetPlan = plans.where((PayPlan p) => p.id == t?.planId).firstOrNull;
        if (t != null && targetPlan != null && end.compareTo(to) <= 0) {
          final int over =
              t.shares - PayMath.ratio(targetPlan.targetMinor * targetPlan.shareValue, 10000);
          if (over > 0) {
            entries.add(
              _Entry(
                end,
                StatementLineKind.targetCommission,
                over,
                planId: targetPlan.id,
                count: t.base,
                ofCount: targetPlan.targetMinor,
              ),
            );
          }
        }
        final PayPlan? atEnd = planOn(end);
        if (end.compareTo(to) <= 0 && atEnd != null && atEnd.guaranteeKind == PeriodKind.month) {
          final int top = atEnd.guaranteeMinor - monthTotal;
          if (top > 0) {
            entries.add(_Entry(end, StatementLineKind.guaranteeTopUp, top, planId: atEnd.id));
            topUpOn[end] = (topUpOn[end] ?? 0) + top;
          }
        }
      }
    }

    // Payouts, advances, adjustments and their reversals.
    final Map<String, DoctorMoney> byId = <String, DoctorMoney>{
      for (final DoctorMoney m in i.money) m.id: m,
    };
    final Set<String> reversed = <String>{
      for (final DoctorMoney m in money)
        if (m.reversesId != null) m.reversesId!,
    };
    final Map<String, int> adjustedOn = <String, int>{};
    for (final DoctorMoney m in money) {
      final bool credit = m.kind == DoctorMoneyKind.adjustment;
      final int amount = credit ? m.amountMinor : -m.amountMinor;
      final StatementLineKind kind = m.isReversal
          ? StatementLineKind.reversal
          : switch (m.kind) {
              DoctorMoneyKind.payout => StatementLineKind.payout,
              DoctorMoneyKind.advance => StatementLineKind.advance,
              DoctorMoneyKind.adjustment => StatementLineKind.adjustment,
            };
      final _Entry entry = _Entry(m.paidAt, kind, amount, money: m);
      if (m.kind == DoctorMoneyKind.payout) {
        entry.withholding = m.isReversal
            ? -(byId[m.reversesId]?.withholdingMinor ?? 0)
            : m.withholdingMinor;
      }
      if (credit) {
        adjustedOn[m.paidAt] = (adjustedOn[m.paidAt] ?? 0) + amount;
      }
      entries.add(entry);
    }

    // Advance recovery.
    final List<DoctorMoney> advances = <DoctorMoney>[
      for (final DoctorMoney m in money)
        if (m.kind == DoctorMoneyKind.advance &&
            !m.isReversal &&
            !reversed.contains(m.id) &&
            m.amountMinor > 0)
          m,
    ];
    int given(bool Function(String paidAt) when) => advances
        .where((DoctorMoney a) => when(a.paidAt))
        .fold<int>(0, (int s, DoctorMoney a) => s + a.amountMinor);
    final ({int before, int through, List<(String, int)> lines}) rec = AdvanceRecovery.compute(
      advances: advances,
      from: from,
      to: to,
      earnedOn: (String d) =>
          (earnedOn[d] ?? 0) +
          (fixedOn[d] ?? 0) +
          (accrualOn[d] ?? 0) +
          (topUpOn[d] ?? 0) +
          (adjustedOn[d] ?? 0),
    );
    for (final (String day, int amount) in rec.lines) {
      entries.add(_Entry(day, StatementLineKind.advanceRecovery, 0)..recovered = amount);
    }

    // Order, split at the period's start, and run the balance.
    final List<int> idx = List<int>.generate(entries.length, (int k) => k)
      ..sort((int a, int b) {
        final _Entry x = entries[a];
        final _Entry y = entries[b];
        final int byDate = x.date.compareTo(y.date);
        if (byDate != 0) {
          return byDate;
        }
        final int byKind = _order.indexOf(x.kind).compareTo(_order.indexOf(y.kind));
        return byKind != 0 ? byKind : a.compareTo(b);
      });
    int opening = 0;
    int running = 0;
    final List<StatementLine> lines = <StatementLine>[];
    final Set<String> planIds = <String>{};
    int shares = 0,
        steps = 0,
        fees = 0,
        fixed = 0,
        topUp = 0,
        adjust = 0,
        payouts = 0,
        withheld = 0,
        advanced = 0,
        recovered = 0;
    for (final int k in idx) {
      final _Entry x = entries[k];
      if (x.date.compareTo(from) < 0) {
        opening += x.amount;
        running = opening;
        continue;
      }
      running += x.amount;
      lines.add(
        StatementLine(
          date: x.date,
          kind: x.kind,
          amountMinor: x.amount,
          runningMinor: running,
          earning: x.earning,
          money: x.money,
          count: x.count,
          ofCount: x.ofCount,
          withholdingMinor: x.withholding,
          recoveredMinor: x.recovered,
        ),
      );
      if (x.planId != null) {
        planIds.add(x.planId!);
      }
      switch (x.kind) {
        case StatementLineKind.share || StatementLineKind.takeBack || StatementLineKind.costAdjust:
          shares += x.amount;
        case StatementLineKind.stepPay:
          steps += x.amount;
        case StatementLineKind.fixedFee:
          fees += x.amount;
        case StatementLineKind.shiftFixed ||
            StatementLineKind.dayFixed ||
            StatementLineKind.monthFixed:
          fixed += x.amount;
        case StatementLineKind.guaranteeTopUp || StatementLineKind.targetCommission:
          topUp += x.amount;
        case StatementLineKind.advanceRecovery:
          recovered += x.recovered;
        case _:
          final DoctorMoney m = x.money!;
          switch (m.kind) {
            case DoctorMoneyKind.adjustment:
              adjust += m.amountMinor;
            case DoctorMoneyKind.payout:
              payouts += m.amountMinor;
              withheld += x.withholding;
            case DoctorMoneyKind.advance:
              advanced += m.amountMinor;
          }
      }
    }
    return Statement(
      doctorId: doctor,
      fromDay: from,
      toDay: to,
      openingMinor: opening,
      closingMinor: running,
      lines: lines,
      targetReachedMinor: targetMonths[PayDay.monthStart(to)]?.base ?? 0,
      targetMinor: planOn(to)?.targetMinor ?? 0,
      sharesMinor: shares,
      fixedMinor: fixed,
      topUpMinor: topUp,
      adjustmentsMinor: adjust,
      payoutsMinor: payouts,
      withheldMinor: withheld,
      advancesMinor: advanced,
      recoveredMinor: recovered,
      advanceLeftOpeningMinor: given((String d) => d.compareTo(from) < 0) - rec.before,
      advanceLeftMinor: given((String d) => d.compareTo(to) <= 0) - rec.through,
      stillToComeMinor:
          DoctorPayCalculator.stillToCome(
            doctorId: doctor,
            owed: i.owed,
            plans: plans,
            rules: i.rules,
          ) +
          i.caseDues.toComeMinor,
      stepsMinor: steps,
      feesMinor: fees,
      instalmentsToComeMinor: i.caseDues.toComeMinor,
      stepsToComeMinor: i.caseDues.stepsToComeMinor,
      feesToComeMinor: i.caseDues.feesToComeMinor,
      planIds: planIds.toList()..sort(),
    );
  }

  /// One day's share of a monthly fixed amount under [p] (0 when [p] has none).
  static int _dayAccrual(PayPlan? p, String day) {
    if (p == null || p.fixedKind != PeriodKind.month || p.fixedMinor == 0) {
      return 0;
    }
    final DateTime d = PayDay.parse(day);
    final int n = PayDay.daysInMonth(d.year, d.month);
    return PayMath.ratio(p.fixedMinor * d.day, n) - PayMath.ratio(p.fixedMinor * (d.day - 1), n);
  }
}
