import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const Set<String> _pluralForms = <String>{'zero', 'one', 'two', 'few', 'many', 'other'};

/// A plural entry: `{one, other}` (English) or all six forms (Arabic), every value a string.
bool _isPlural(Map<String, dynamic> m) =>
    m.containsKey('other') &&
    m.keys.every(_pluralForms.contains) &&
    m.values.every((dynamic e) => e is String);

Set<String> _flatten(Map<String, dynamic> map, [String prefix = '']) {
  final Set<String> keys = <String>{};
  map.forEach((String k, dynamic v) {
    final String key = prefix.isEmpty ? k : '$prefix.$k';
    if (v is Map<String, dynamic> && _isPlural(v)) {
      keys.add(key); // One key; read with `.plural(n)`.
    } else if (v is Map<String, dynamic>) {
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
      keys.addAll(re.allMatches(f.readAsStringSync()).map((RegExpMatch m) => m.group(1)!));
    }
  }
  for (final FileSystemEntity f in Directory('lib').listSync(recursive: true)) {
    if (f is File && f.path.endsWith('_strings.dart') && !f.path.startsWith('lib/core/strings')) {
      keys.addAll(re.allMatches(f.readAsStringSync()).map((RegExpMatch m) => m.group(1)!));
    }
  }
  return keys;
}

/// Every `{}` and `{name}` placeholder in [value], in order.
List<String> _placeholders(String value) {
  return RegExp(r'\{[a-zA-Z_]*\}').allMatches(value).map((RegExpMatch m) => m.group(0)!).toList();
}

Map<String, String> _values(Map<String, dynamic> map, [String prefix = '']) {
  final Map<String, String> out = <String, String>{};
  map.forEach((String k, dynamic v) {
    final String key = prefix.isEmpty ? k : '$prefix.$k';
    if (v is Map<String, dynamic> && _isPlural(v)) {
      v.forEach((String f, dynamic t) => out['$key#$f'] = t as String);
    } else if (v is Map<String, dynamic>) {
      out.addAll(_values(v, key));
    } else {
      out[key] = v as String;
    }
  });
  return out;
}

Map<String, dynamic> _json(String path) =>
    jsonDecode(File('assets/translations/$path').readAsStringSync()) as Map<String, dynamic>;

void main() {
  final Set<String> en = _flatten(_json('en.json'));
  // The full Arabic files: the Egyptian base (female forms), the male Egyptian overlay
  // is checked separately, and standard and Saudi Arabic.
  final Map<String, Set<String>> fullArabic = <String, Set<String>>{
    'ar-EG.json': _flatten(_json('ar-EG.json')),
    'ar.json': _flatten(_json('ar.json')),
    'ar-SA.json': _flatten(_json('ar-SA.json')),
  };

  test('every full Arabic file has exactly the English keys', () {
    for (final MapEntry<String, Set<String>> file in fullArabic.entries) {
      expect(file.value.difference(en), isEmpty, reason: '${file.key}: in file but not en');
      expect(en.difference(file.value), isEmpty, reason: '${file.key}: in en but not file');
    }
  });

  test('the male Egyptian overlay only changes keys that exist in the base', () {
    final Set<String> overlay = _flatten(_json('ar-EG-male.json'));
    expect(overlay.difference(en), isEmpty, reason: 'overlay key not in en');
    expect(overlay, isNotEmpty);
  });

  test('placeholders match English in every Arabic file', () {
    final Map<String, String> enValues = _values(_json('en.json'));
    for (final String file in <String>['ar-EG.json', 'ar.json', 'ar-SA.json', 'ar-EG-male.json']) {
      final Map<String, String> values = _values(_json(file));
      for (final MapEntry<String, String> entry in values.entries) {
        final bool plural = entry.key.contains('#');
        final String? reference = plural
            ? enValues['${entry.key.split('#').first}#other']
            : enValues[entry.key];
        if (reference == null) {
          continue;
        }
        final List<String> want = _placeholders(reference);
        final List<String> got = _placeholders(entry.value);
        // "one" / "two" / "zero" may say the number in words ("خدمة واحدة") when it is the only {}.
        final String form = plural ? entry.key.split('#').last : '';
        // With several {} the number may be dropped only when it is the last one (the others keep
        // their order).
        final bool inWords = <String>{'zero', 'one', 'two'}.contains(form);
        final bool droppedLast = inWords && got.length == want.length - 1;
        expect(droppedLast ? want : got, want, reason: '$file: ${entry.key}');
      }
    }
  });

  test('every <Feature>Strings constant has an entry in English', () {
    final Set<String> constants = _constants();
    // A plural entry (`licence.days`) may have one constant per form (`licence.days.one`).
    final Set<String> loose = constants
        .where((String c) => !en.contains(c) && !en.any((String k) => c.startsWith('$k.')))
        .toSet();
    expect(loose, isEmpty, reason: 'constant without entry');
  });

  test('every key in the files has a constant (no orphan translations)', () {
    final Set<String> constants = _constants();
    // Plural and nested sub-keys are referenced through their parent constant.
    final Set<String> orphans = en
        .where(
          (String k) =>
              !constants.contains(k) &&
              !constants.any((String c) => k.startsWith('$c.') || c.startsWith('$k.')),
        )
        .toSet();
    expect(orphans, isEmpty);
  });
}
