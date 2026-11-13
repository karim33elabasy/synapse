import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';

/// A reason as saved: its code (`other` when typed) and the words shown at the time.
typedef MoneyReason = ({String code, String text});

/// The words of [r] in [lang]: the owner's own text, or the starting list's glossary key
/// (`booking.reasons.<list>.<code>`).
String reasonLabel(Reason r, String list, String lang) =>
    r.textFor(lang) ?? 'booking.reasons.$list.${r.code}'.tr();

/// Asks for one of [reasons] or typed words. Returns null when cancelled.
Future<MoneyReason?> pickMoneyReason(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  required List<Reason> reasons,
  required String list,
}) async {
  final String lang = context.locale.languageCode;
  final List<Reason> visible = reasons.where((Reason r) => !r.hidden).toList();
  final List<String> labels = <String>[for (final Reason r in visible) reasonLabel(r, list, lang)];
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
  return i < 0 ? (code: 'other', text: picked) : (code: visible[i].code, text: picked);
}
