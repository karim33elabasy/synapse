import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/doctor_pay_cols.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';

/// Rows of the five doctor pay tables read back into entities.
abstract final class DoctorPayRows {
  static bool flag(Object? v) => v == 1 || v == true || v == '1' || v == 'true';

  static int intOf(Object? v) => (v as num?)?.toInt() ?? 0;

  static String text(Object? v) => (v as String?) ?? '';

  static PayPlan plan(DbRow r) {
    final int target = intOf(r[DoctorPayPlansCols.targetMinor]);
    final PayPreset preset = PayPreset.of(r[DoctorPayPlansCols.preset] as String?);
    return _plan(r).copyWith(
      preset: preset == PayPreset.salaryPercent && target > 0 ? PayPreset.salaryTarget : preset,
      targetMinor: target,
      payEvery: PayEvery.of(r[DoctorPayPlansCols.payEvery] as String?),
      payDay: () => (r[DoctorPayPlansCols.payDay] as num?)?.toInt(),
    );
  }

  static PayPlan _plan(DbRow r) => PayPlan(
    id: r['id']! as String,
    doctorId: text(r[DoctorPayPlansCols.doctorId]),
    validFrom: text(r[DoctorPayPlansCols.validFrom]),
    preset: PayPreset.of(r[DoctorPayPlansCols.preset] as String?),
    basis: PayBasis.of(r[DoctorPayPlansCols.basis] as String?),
    fixedKind: PeriodKind.of(r[DoctorPayPlansCols.fixedKind] as String?),
    fixedMinor: intOf(r[DoctorPayPlansCols.fixedMinor]),
    shareKind: ShareKind.of(r[DoctorPayPlansCols.shareKind] as String?),
    shareValue: intOf(r[DoctorPayPlansCols.shareValue]),
    discountRule: DiscountRule.of(r[DoctorPayPlansCols.discountRule] as String?),
    deductExternal: flag(r[DoctorPayPlansCols.deductExternal]),
    cardFeeBp: intOf(r[DoctorPayPlansCols.cardFeeBp]),
    guaranteeKind: PeriodKind.of(r[DoctorPayPlansCols.guaranteeKind] as String?),
    guaranteeMinor: intOf(r[DoctorPayPlansCols.guaranteeMinor]),
    withholdingBp: intOf(r[DoctorPayPlansCols.withholdingBp]),
    assistKind: ShareKind.of(r[DoctorPayPlansCols.assistKind] as String?),
    assistValue: intOf(r[DoctorPayPlansCols.assistValue]),
    showStatement: flag(r[DoctorPayPlansCols.showStatement]),
    note: r[DoctorPayPlansCols.note] as String?,
    longMode: EarningMode.of(r[DoctorPayPlansCols.longMode] as String?),
  );

  static PayRule rule(DbRow r) => PayRule(
    id: r['id']! as String,
    planId: text(r[DoctorPayRulesCols.planId]),
    scope: RuleScope.of(r[DoctorPayRulesCols.scope] as String?),
    targetId: text(r[DoctorPayRulesCols.targetId]),
    shareKind: ShareKind.of(r[DoctorPayRulesCols.shareKind] as String?),
    shareValue: intOf(r[DoctorPayRulesCols.shareValue]),
    earningMode: EarningMode.of(r[DoctorPayRulesCols.earningMode] as String?),
  );

  static ShiftWorked shift(DbRow r) => ShiftWorked(
    id: r['id']! as String,
    doctorId: text(r[DoctorShiftsWorkedCols.doctorId]),
    branchId: text(r[DoctorShiftsWorkedCols.branchId]),
    date: text(r[DoctorShiftsWorkedCols.date]),
    periodId: r[DoctorShiftsWorkedCols.periodId] as String?,
    how: ShiftHow.of(r[DoctorShiftsWorkedCols.how] as String?),
    undone: r[CommonCols.deletedAt] != null,
  );

  static Earning earning(DbRow r) => Earning(
    id: r['id']! as String,
    doctorId: text(r[DoctorEarningsCols.doctorId]),
    branchId: text(r[DoctorEarningsCols.branchId]),
    earnedOn: text(r[DoctorEarningsCols.earnedOn]),
    source: EarningSource.of(r[DoctorEarningsCols.source] as String?),
    sourceId: text(r[DoctorEarningsCols.sourceId]),
    invoiceLineId: r[DoctorEarningsCols.invoiceLineId] as String?,
    role: EarnerRole.of(r[DoctorEarningsCols.role] as String?),
    baseMinor: intOf(r[DoctorEarningsCols.baseMinor]),
    costMinor: intOf(r[DoctorEarningsCols.costMinor]),
    feeMinor: intOf(r[DoctorEarningsCols.feeMinor]),
    discountMinor: intOf(r[DoctorEarningsCols.discountMinor]),
    ruleSource: RuleSource.of(r[DoctorEarningsCols.ruleSource] as String?),
    rateKind: ShareKind.of(r[DoctorEarningsCols.rateKind] as String?),
    rateValue: intOf(r[DoctorEarningsCols.rateValue]),
    planId: text(r[DoctorEarningsCols.planId]),
    shareMinor: intOf(r[DoctorEarningsCols.shareMinor]),
    accrual: EarningAccrual.of(r[DoctorEarningsCols.accrual] as String?),
  );

  static DoctorMoney money(DbRow r) => DoctorMoney(
    id: r['id']! as String,
    doctorId: text(r[DoctorMoneyCols.doctorId]),
    branchId: text(r[DoctorMoneyCols.branchId]),
    kind: DoctorMoneyKind.of(r[DoctorMoneyCols.kind] as String?),
    amountMinor: intOf(r[DoctorMoneyCols.amountMinor]),
    withholdingMinor: intOf(r[DoctorMoneyCols.withholdingMinor]),
    currency: text(r[DoctorMoneyCols.currency]),
    accountId: r[DoctorMoneyCols.accountId] as String?,
    cashDayId: r[DoctorMoneyCols.cashDayId] as String?,
    instalments: (r[DoctorMoneyCols.instalments] as num?)?.toInt() ?? 1,
    reason: r[DoctorMoneyCols.reason] as String?,
    periodTo: r[DoctorMoneyCols.periodTo] as String?,
    reversesId: r[DoctorMoneyCols.reversesId] as String?,
    approvalId: r[DoctorMoneyCols.approvalId] as String?,
    paidAt: text(r[DoctorMoneyCols.paidAt]),
    createdAt: DateTime.tryParse(text(r[CommonCols.createdAt])),
  );
}
