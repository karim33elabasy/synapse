// Hairline © Lucas Marques, MIT. The licence of the ported engine is credited in every file and on
// the app's licences page (specs/020 FR-034).

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/app/app_licenses.dart';

void main() {
  test('every ported file carries the credit in its header', () {
    final List<File> files = Directory('lib/core/widgets/hairline')
        .listSync(recursive: true)
        .whereType<File>()
        .where((File f) => f.path.endsWith('.dart'))
        .toList();
    expect(files.length, greaterThanOrEqualTo(12));
    for (final File f in files) {
      final String head = f.readAsLinesSync().take(3).join('\n');
      expect(head, contains('Hairline © Lucas Marques, MIT'), reason: f.path);
    }
  });

  test('the licences page lists Hairline with the MIT text', () async {
    registerAppLicenses();
    final List<LicenseEntry> all = await LicenseRegistry.licenses.toList();
    final LicenseEntry entry = all.firstWhere(
      (LicenseEntry e) => e.packages.contains('Hairline (@lucasmarkes/hairline)'),
    );
    final String text = entry.paragraphs.map((LicenseParagraph p) => p.text).join('\n');
    expect(text, contains('MIT License'));
    expect(text, contains('Lucas Marques'));
  });
}
