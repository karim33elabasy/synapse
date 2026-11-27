import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/utils/basis_points.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';

/// A plan in a few plain words ("50% after lab", "250.00 a shift"), for the Money tab, the plan's
/// history and the desk (contracts/ui-contract.md). Null plan: "No pay set".
abstract final class PlanWords {
  static String describe(PayPlan? p, CurrencyCode currency) {
    if (p == null) {
      return DoctorPayStrings.wordsNotSet.tr();
    }
    String m(int minor) => MoneyFormat.amount(Money(minor, currency));
    final String pct = BasisPoints.format(p.shareValue);
    return switch (p.preset) {
      PayPreset.perShift => DoctorPayStrings.wordsPerShift.tr(args: <String>[m(p.fixedMinor)]),
      PayPreset.percent => DoctorPayStrings.wordsPercent.tr(args: <String>[pct]),
      PayPreset.percentAfterLab => DoctorPayStrings.wordsPercentAfterLab.tr(args: <String>[pct]),
      PayPreset.perVisit => DoctorPayStrings.wordsPerVisit.tr(args: <String>[m(p.shareValue)]),
      PayPreset.salaryPercent => DoctorPayStrings.wordsSalaryPercent.tr(
        args: <String>[m(p.fixedMinor), pct],
      ),
      PayPreset.salaryTarget => DoctorPayStrings.wordsSalaryTarget.tr(
        args: <String>[m(p.fixedMinor), pct, m(p.targetMinor)],
      ),
      PayPreset.guaranteePercent => DoctorPayStrings.wordsGuaranteePercent.tr(
        args: <String>[m(p.guaranteeMinor), pct],
      ),
      PayPreset.none => DoctorPayStrings.wordsNone.tr(),
      PayPreset.custom => DoctorPayStrings.wordsCustom.tr(),
    };
  }
}
