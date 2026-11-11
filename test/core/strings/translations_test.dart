import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Set<String> _flatten(Map<String, dynamic> map, [String prefix = '']) {
  final Set<String> keys = <String>{};
  map.forEach((String k, dynamic v) {
    final String key = prefix.isEmpty ? k : '$prefix.$k';
    if (v is Map<String, dynamic>) {
      keys.addAll(_flatten(v, key));
    } else {
      keys.add(key);
    }
  });
  return keys;
}

Set<String> _constants() {
  final RegExp re = RegExp(r"static const String \w+\s*=\s*'([^']+)'");
  final Set<String> keys = <String>{};
  for (final FileSystemEntity f in Directory('lib/core/strings').listSync()) {
    if (f is File && f.path.endsWith('_strings.dart')) {
      keys.addAll(
        re.allMatches(f.readAsStringSync()).map((RegExpMatch m) => m.group(1)!),
      );
    }
  }
  for (final FileSystemEntity f in Directory('lib').listSync(recursive: true)) {
    if (f is File &&
        f.path.endsWith('_strings.dart') &&
        !f.path.startsWith('lib/core/strings')) {
      keys.addAll(
        re.allMatches(f.readAsStringSync()).map((RegExpMatch m) => m.group(1)!),
      );
    }
  }
  return keys;
}

void main() {
  final Set<String> ar = _flatten(
    jsonDecode(File('assets/translations/ar.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final Set<String> en = _flatten(
    jsonDecode(File('assets/translations/en.json').readAsStringSync())
        as Map<String, dynamic>,
  );

  test('ar.json and en.json have identical keys', () {
    expect(ar.difference(en), isEmpty, reason: 'in ar but not en');
    expect(en.difference(ar), isEmpty, reason: 'in en but not ar');
  });

  test('every <Feature>Strings constant has an entry in both files', () {
    final Set<String> constants = _constants();
    expect(constants.difference(en), isEmpty, reason: 'constant without entry');
  });

  test('every key in the files has a constant (no orphan translations)', () {
    final Set<String> constants = _constants();
    // Plural and nested sub-keys are referenced through their parent constant.
    final Set<String> orphans = en
        .where(
          (String k) =>
              !constants.contains(k) &&
              !constants.any((String c) => k.startsWith('$c.')),
        )
        .toSet();
    expect(orphans, isEmpty);
  });
}
