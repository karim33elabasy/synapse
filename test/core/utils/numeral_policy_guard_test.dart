import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Class guard (QA2 F61 / F63): dates and numbers are formatted by `AppFormat` (Western digits, one prose
/// date, one numeric date). A screen that builds its own `DateFormat` with the screen's locale, or
/// passes `context.locale.toString()` / `toLanguageTag()` (`ar_EG`: Arabic-Indic digits) to intl, brings
/// back mixed numerals. Files are listed here only with a reason.
void main() {
  // Technical formats (not shown as prose): a database month key, a day key.
  const Set<String> technical = <String>{
    'lib/main.dart',
    'lib/core/utils/app_format.dart',
    'lib/features/expenses/presentation/month_screen.dart',
    'lib/features/booking/presentation/widgets/patient_appointments_section.dart',
  };
  test('no screen builds dates with DateFormat or feeds intl an Arabic-Egypt locale', () {
    final List<String> offenders = <String>[];
    for (final File f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || technical.contains(f.path)) {
        continue;
      }
      final String src = f.readAsStringSync();
      final List<String> lines = src.split('\n');
      for (int i = 0; i < lines.length; i++) {
        final String l = lines[i];
        if (l.trimLeft().startsWith('//')) {
          continue;
        }
        if (RegExp(r'locale\.toString\(\)|locale\.toLanguageTag\(\)').hasMatch(l) &&
            RegExp(r'DateFormat|NumberFormat').hasMatch(l)) {
          offenders.add('${f.path}:${i + 1}: intl formatted with the full locale');
        }
        if (RegExp(r'NumberFormat[^;]*(languageCode|locale|\blang\b)').hasMatch(l)) {
          offenders.add(
            '${f.path}:${i + 1}: NumberFormat with the screen language (use AppFormat.number)',
          );
        }
        if (RegExp(r'\bDateFormat[.(]').hasMatch(l)) {
          offenders.add('${f.path}:${i + 1}: DateFormat (use AppFormat)');
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
