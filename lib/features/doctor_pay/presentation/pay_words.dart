import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/plan_presets.dart';

/// An amount with its currency code (`1,450.00 EGP`), digits left to right.
String payMoney(int minor, CurrencyCode cur) =>
    '${MoneyFormat.amount(Money(minor, cur))} ${cur.code}';

/// Basis points as a percent without trailing zeros (`500` → `5`, `1250` → `12.5`).
String bpText(int bp) {
  final String s = (bp / 100).toStringAsFixed(2);
  return s.replaceFirst(RegExp(r'\.?0+$'), '');
}

/// A plan in words for a card: the preset's name, then its numbers ("Percent after lab · 50%").
String planWords(PayPlan plan, CurrencyCode cur) {
  final List<String> parts = <String>[PlanPresets.of(plan.preset).titleKey.tr()];
  if (plan.fixedKind != PeriodKind.none && plan.fixedMinor > 0) {
    final String m = payMoney(plan.fixedMinor, cur);
    parts.add(switch (plan.fixedKind) {
      PeriodKind.shift => DoctorPayStrings.wordsPerShift.tr(args: <String>[m]),
      PeriodKind.day => DoctorPayStrings.wordsPerDay.tr(args: <String>[m]),
      _ => DoctorPayStrings.wordsPerMonth.tr(args: <String>[m]),
    });
  }
  if (plan.shareKind == ShareKind.percent && plan.shareValue > 0) {
    parts.add(DoctorPayStrings.wordsPercent.tr(args: <String>[bpText(plan.shareValue)]));
  } else if (plan.shareKind == ShareKind.amount && plan.shareValue > 0) {
    parts.add(DoctorPayStrings.wordsPerLine.tr(args: <String>[payMoney(plan.shareValue, cur)]));
  }
  if (plan.guaranteeKind != PeriodKind.none && plan.guaranteeMinor > 0) {
    parts.add(
      DoctorPayStrings.wordsGuarantee.tr(args: <String>[payMoney(plan.guaranteeMinor, cur)]),
    );
  }
  return parts.join(' · ');
}

/// The plan version in force on [day] (`yyyy-MM-dd`) among [plans], or null.
PayPlan? planOn(List<PayPlan> plans, String day) {
  PayPlan? best;
  for (final PayPlan p in plans) {
    if (p.validFrom.compareTo(day) <= 0 &&
        (best == null || p.validFrom.compareTo(best.validFrom) > 0)) {
      best = p;
    }
  }
  return best;
}
