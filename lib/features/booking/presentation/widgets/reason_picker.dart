import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/queue_strings.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';

/// A chosen reason: its code (`other` when typed) and the words shown at the time.
typedef PickedReason = ({String code, String text});

/// The words of [r] in [lang]: the owner's own text, or the starting list's glossary key.
String reasonText(Reason r, String list, String lang) =>
    r.textFor(lang) ?? 'booking.reasons.$list.${r.code}'.tr();

/// Asks for a reason from the clinic's [reasons] (the visible ones) or typed text.
Future<PickedReason?> pickReason(
  BuildContext context, {
  required String title,
  required List<Reason> reasons,
  required String list,
}) async {
  final String lang = context.locale.languageCode;
  final List<Reason> visible = reasons.where((Reason r) => !r.hidden).toList();
  final List<String> labels = <String>[for (final Reason r in visible) reasonText(r, list, lang)];
  final String? picked = await showAppReasonDialog(
    context,
    title: title,
    presets: labels,
    confirmLabel: QueueStrings.reasonSave.tr(),
    cancelLabel: CommonStrings.back.tr(),
    typedLabel: QueueStrings.reasonOther.tr(),
  );
  if (picked == null) {
    return null;
  }
  final int i = labels.indexOf(picked);
  return i < 0 ? (code: 'other', text: picked) : (code: visible[i].code, text: picked);
}
