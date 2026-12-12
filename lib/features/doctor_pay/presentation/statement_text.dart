import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_lookup.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/presentation/documents/pay_doc_words.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';

/// The words of one statement line, the same on screen, in the PDF and in the Excel file.
class StatementLineText {
  const StatementLineText({
    required this.what,
    this.detail = '',
    this.collected = '',
    this.deductions = '',
    this.rate = '',
  });

  /// The kind ("Share", "Payout", "Shifts attended: 2").
  final String what;

  /// Patient · service, or the reason of an adjustment or a reversal.
  final String detail;
  final String collected;
  final String deductions;
  final String rate;

  static StatementLineText of(
    StatementLine l,
    Map<String, LineLabel> labels,
    CurrencyCode cur, {
    PayDocWords words = PayDocWords.screen,
  }) {
    String m(int minor) => payMoney(minor, cur);
    final Earning? e = l.earning;
    final LineLabel? label = e?.invoiceLineId == null ? null : labels[e!.invoiceLineId];
    final String reason = (l.money?.reason ?? '').trim();
    String rateOf(Earning x) => x.rateKind == ShareKind.percent
        ? words.t(DoctorPayStrings.wordsPercent, args: <String>[bpText(x.rateValue)])
        : x.rateKind == ShareKind.amount
        ? m(x.rateValue)
        : '';
    final String what = switch (l.kind) {
      StatementLineKind.share => words.t(DoctorPayStrings.kindShare),
      StatementLineKind.stepPay => words.t(DoctorPayStrings.kindStep),
      StatementLineKind.fixedFee => words.t(DoctorPayStrings.kindFixedFee),
      StatementLineKind.takeBack => words.t(DoctorPayStrings.kindTakeBack),
      StatementLineKind.costAdjust => words.t(DoctorPayStrings.kindCostAdjust),
      StatementLineKind.shiftFixed => words.t(
        DoctorPayStrings.kindShift,
        args: <String>['${l.count}'],
      ),
      StatementLineKind.dayFixed => words.t(DoctorPayStrings.kindDay),
      StatementLineKind.monthFixed => words.t(
        DoctorPayStrings.kindMonth,
        args: <String>['${l.count}', '${l.ofCount}'],
      ),
      StatementLineKind.guaranteeTopUp => words.t(DoctorPayStrings.kindTopUp),
      StatementLineKind.targetCommission => words.t(
        DoctorPayStrings.kindTargetCommission,
        args: <String>[m(l.count), m(l.ofCount)],
      ),
      StatementLineKind.adjustment => words.t(DoctorPayStrings.kindAdjustment),
      StatementLineKind.payout => words.t(DoctorPayStrings.kindPayout),
      StatementLineKind.advance => words.t(DoctorPayStrings.kindAdvance),
      StatementLineKind.advanceRecovery => words.t(
        DoctorPayStrings.kindRecovery,
        args: <String>[m(l.recoveredMinor)],
      ),
      StatementLineKind.reversal => words.t(DoctorPayStrings.kindReversal),
    };
    final String detail = label != null
        ? <String>[label.patient, label.service].where((String s) => s.isNotEmpty).join(' · ')
        : reason;
    if (e == null) {
      return StatementLineText(
        what: what,
        detail: detail,
        deductions: l.withholdingMinor != 0
            ? '${words.t(DoctorPayStrings.totWithheld)} ${m(l.withholdingMinor)}'
            : '',
      );
    }
    final int deductions = e.costMinor + e.feeMinor + e.discountMinor;
    return StatementLineText(
      what: what,
      detail: detail,
      collected: e.baseMinor == 0 ? '' : m(e.baseMinor),
      deductions: deductions == 0 ? '' : m(deductions),
      rate: rateOf(e),
    );
  }
}
