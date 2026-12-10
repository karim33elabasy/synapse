import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The ready list must fit the server's rules: the server refused the whole list when one
/// specialty had colour 8 (it allows 0-7).
void main() {
  test('every specialty colour of the ready list is 0-7', () {
    final Map<String, dynamic> preset =
        jsonDecode(File('assets/presets/clinic_catalog.json').readAsStringSync())
            as Map<String, dynamic>;
    for (final dynamic s in preset['specialties'] as List<dynamic>) {
      final int c = (s as Map<String, dynamic>)['color_index'] as int;
      expect(c, inInclusiveRange(0, 7), reason: s['key'] as String);
    }
  });
}
