import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_sheet_common.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

/// The clinic's money when a row has no bill yet (Egypt first).
const String _fallbackCurrency = 'EGP';

/// "300 → 350 EGP" when the price changes with the choice; null otherwise.
String? priceChangeText(int? oldMinor, int? newMinor, String currency) {
  if (oldMinor == null || newMinor == null || oldMinor == newMinor) {
    return null;
  }
  final String cur = currency.isEmpty ? _fallbackCurrency : currency;
  return DoctorsStrings.absPriceChange.tr(
    args: <String>[dayMoneyText(oldMinor, cur), dayMoneyText(newMinor, cur)],
  );
}

/// A free place as words: "Thu 26 Nov · 10:30" or "Thu 26 Nov · Evening".
String placeText(FreePlace p, String lang) {
  final String when = p.period?.label?.trim().isNotEmpty ?? false
      ? p.period!.label!
      : clockText(p.startsMin);
  return '${AppFormat.weekdayDate(p.day, lang)} · $when';
}

/// The words of a saved choice: "Substitute: Dr Mona", "New time: Thu 26 Nov · 10:30", …
String decisionText(AbsenceDecision d, Map<String, String> names, String lang) {
  switch (d.kind) {
    case AbsenceChoiceKind.substitute:
      return DoctorsStrings.absDecSubstitute.tr(args: <String>[names[d.substituteDoctorId] ?? '']);
    case AbsenceChoiceKind.newTime:
      final DateTime? day = DateTime.tryParse(d.newDate ?? '');
      final String when = <String>[
        if (day != null) AppFormat.weekdayDate(day, lang),
        if (d.newStartsMin != null) clockText(d.newStartsMin!),
        if (d.newDoctorId != null && d.newDoctorId != d.wasDoctorId) names[d.newDoctorId] ?? '',
      ].where((String s) => s.isNotEmpty).join(' · ');
      return DoctorsStrings.absDecNewTime.tr(args: <String>[when]);
    case AbsenceChoiceKind.cancel:
      return DoctorsStrings.absDecCancel.tr();
    case AbsenceChoiceKind.sendHome:
      return DoctorsStrings.absDecSendHome.tr();
    case AbsenceChoiceKind.keep:
      return DoctorsStrings.absRowNeeds.tr();
  }
}
