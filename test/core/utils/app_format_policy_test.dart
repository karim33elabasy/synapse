import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';

import '../../helpers/pump_app.dart';

/// F61 / F63: one numeral and date policy. Digits are Western everywhere, whatever the Arabic form
/// (`ar`, `ar_EG`, `ar-SA`); prose dates read "10 ديسمبر 2026"; the numeric date is 10/12/2026; the
/// currency is written once per language (ج.م in Arabic, EGP in English).
void main() {
  final DateTime d = DateTime(2026, 12, 10, 14, 5);
  final RegExp indic = RegExp('[٠-٩۰-۹]');

  for (final String lang in <String>['ar', 'ar_EG', 'ar-EG', 'ar_SA', 'en']) {
    test('every date text of AppFormat has Western digits ($lang)', () {
      final List<String> texts = <String>[
        AppFormat.date(d, lang),
        AppFormat.dateTime(d, lang),
        AppFormat.weekdayDate(d, lang),
        AppFormat.weekdayDateYear(d, lang),
        AppFormat.monthYear(d, lang),
        AppFormat.dayMonth(d, lang),
        AppFormat.time(d, lang),
        AppFormat.dateNumeric(d),
        AppFormat.dateTimeNumeric(d),
        AppFormat.number(1234567, lang),
      ];
      for (final String t in texts) {
        expect(indic.hasMatch(t), isFalse, reason: '$lang: $t');
      }
    });
  }

  test('Egyptian Arabic reads like Arabic: prose date, numeric date, number', () {
    expect(AppFormat.date(d, 'ar_EG'), '10 ديسمبر 2026');
    expect(AppFormat.date(d, 'ar'), '10 ديسمبر 2026');
    expect(AppFormat.date(d, 'en'), '10 Dec 2026');
    expect(AppFormat.dateNumeric(d), '10/12/2026');
    expect(AppFormat.dateTimeNumeric(d), '10/12/2026 14:05');
    expect(AppFormat.monthYear(d, 'ar_EG'), 'ديسمبر 2026');
    expect(AppFormat.number(1234567, 'ar_EG'), '1,234,567');
  });

  test('the report text uses the same date and the currency label of the language', () {
    final ReportText ar = ReportText(languageCode: 'ar_EG', currency: 'EGP');
    expect(indic.hasMatch(ar.date('2026-12-10')), isFalse);
    expect(ar.date('2026-12-10'), contains('10'));
    expect(ar.date('2026-12-10'), contains('ديسمبر'));
  });

  testWidgets('a money column heading carries the currency label of the language', (
    WidgetTester tester,
  ) async {
    const ReportColumn col = ReportColumn(
      'received',
      ReportStrings.colReceived,
      ReportColumnKind.money,
    );
    await pumpTranslatedComponent(tester, const SizedBox());
    expect(ReportText(languageCode: 'en', currency: 'EGP').heading(col), endsWith('(EGP)'));
    await tester.pumpWidget(const SizedBox());
    await pumpTranslatedComponent(tester, const SizedBox(), locale: const Locale('ar', 'EG'));
    expect(ReportText(languageCode: 'ar', currency: 'EGP').heading(col), endsWith('(ج.م)'));
  });
}
