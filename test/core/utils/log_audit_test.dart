import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/safe_code.dart';

/// T093: nothing a person typed or a patient field reaches the logs.
void main() {
  test('every AppLogger call in lib logs a fixed text and at most a type or short code', () {
    final RegExp call = RegExp(r'AppLogger\.(?:error|warn)\(\s*([^;]*?)\);', dotAll: true);
    // Words that name data a log must never carry.
    final RegExp forbidden = RegExp(
      r'(signInName|sign_in_name|password|\bpin\b|pinHash|token|accessToken|refreshToken|'
      r'fullName|full_name|phone|displayName|display_name|\.message\b|toString\(\))',
      caseSensitive: false,
    );
    final List<String> offenders = <String>[];
    for (final FileSystemEntity f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart') || f.path.endsWith('app_logger.dart')) {
        continue;
      }
      for (final RegExpMatch m in call.allMatches(f.readAsStringSync())) {
        final String args = m.group(1)!;
        if (forbidden.hasMatch(args)) {
          offenders.add('${f.path}: $args');
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('only short codes survive as a server code', () {
    expect(safeServerCode('not_allowed'), 'not_allowed');
    expect(safeServerCode('42501'), '42501');
    expect(safeServerCode('  last_owner '), 'last_owner');
    expect(safeServerCode('duplicate key value violates unique constraint (Hala Samir)'), 'other');
    expect(safeServerCode('Key (phone)=(+201012345678) already exists'), 'other');
    expect(safeServerCode(null), 'other');
    expect(safeServerCode(''), 'other');
  });
}
