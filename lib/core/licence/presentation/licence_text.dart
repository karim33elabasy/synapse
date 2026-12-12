import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/utils/app_format.dart';

/// "1 day", "2 days", "٣ أيام": the day count in the words of the current language.
String licenceDays(int n) {
  final int d = n < 0 ? 0 : n;
  final int last100 = d % 100;
  final String key = d == 1
      ? LicenceStrings.dayOne
      : d == 2
      ? LicenceStrings.dayTwo
      : (last100 >= 3 && last100 <= 10)
      ? LicenceStrings.dayFew
      : (last100 >= 11)
      ? LicenceStrings.dayMany
      : LicenceStrings.dayOther;
  return key.tr(args: <String>['$d']);
}

/// A clinic date in the current language (the date has no time of day). Digits are always
/// Western (0-9), also in Arabic, like every other number in the app.
String licenceDate(BuildContext context, DateTime date) {
  final String text = AppFormat.date(date, context.locale.languageCode);
  final StringBuffer out = StringBuffer();
  for (final int u in text.runes) {
    out.writeCharCode(u >= 0x0660 && u <= 0x0669 ? u - 0x0660 + 0x30 : u);
  }
  return out.toString();
}
