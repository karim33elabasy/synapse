import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';

/// A reason as saved: its code (`other` when typed) and the words shown at the time.
typedef MoneyReason = ({String code, String text});

/// The starting reasons for voiding an invoice and for refunding a payment (specs/005 research R6).
/// The owner's own lists replace these in Settings → Money and receipts.
const List<(String, String)> voidReasonCodes = <(String, String)>[
  ('wrong_patient', BillingStrings.reasonWrongPatient),
  ('wrong_service', BillingStrings.reasonWrongService),
  ('entered_twice', BillingStrings.reasonEnteredTwice),
];

const List<(String, String)> refundReasonCodes = <(String, String)>[
  ('patient_returned', BillingStrings.reasonPatientReturned),
  ('overcharged', BillingStrings.reasonOvercharged),
  ('not_done', BillingStrings.reasonNotDone),
];

/// Asks for one of [reasons] or typed words. Returns null when cancelled.
Future<MoneyReason?> pickMoneyReason(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  required List<(String, String)> reasons,
}) async {
  final List<String> labels = <String>[for (final (String _, String key) in reasons) key.tr()];
  final String? picked = await showAppReasonDialog(
    context,
    title: title,
    presets: labels,
    confirmLabel: confirmLabel,
    cancelLabel: CommonStrings.back.tr(),
    typedLabel: BillingStrings.reasonOther.tr(),
  );
  if (picked == null) {
    return null;
  }
  final int i = labels.indexOf(picked);
  return i < 0 ? (code: 'other', text: picked) : (code: reasons[i].$1, text: picked);
}
