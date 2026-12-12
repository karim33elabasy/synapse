import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/time_strings.dart';

import '../helpers/pump_app.dart';

/// F30 / F35: a count in a sentence has its own plural forms (Arabic needs six); no "1 services".
bool _isPlural(Object? v) =>
    v is Map &&
    v.containsKey('other') &&
    v.containsKey('one') &&
    v.values.every((Object? e) => e is String);

void _collect(Object? node, String path, Map<String, Map<String, Object?>> out) {
  if (node is Map) {
    if (_isPlural(node)) {
      out[path] = node.cast<String, Object?>();
      return;
    }
    node.forEach((Object? k, Object? v) => _collect(v, path.isEmpty ? '$k' : '$path.$k', out));
  }
}

Map<String, Map<String, Object?>> _plurals(String lang) {
  final Object? json = jsonDecode(File('assets/translations/$lang.json').readAsStringSync());
  final Map<String, Map<String, Object?>> out = <String, Map<String, Object?>>{};
  _collect(json, '', out);
  return out;
}

void main() {
  test('every plural key exists in all five files with the forms its language needs', () {
    final Map<String, Map<String, Map<String, Object?>>> all =
        <String, Map<String, Map<String, Object?>>>{
          for (final String l in <String>['en', 'ar', 'ar-EG', 'ar-EG-male', 'ar-SA'])
            l: _plurals(l),
        };
    final Set<String> keys = all['en']!.keys.toSet();
    expect(keys.length, greaterThan(20));
    for (final String l in all.keys) {
      expect(all[l]!.keys.toSet().containsAll(keys), isTrue, reason: l);
    }
    for (final String k in keys) {
      for (final String l in <String>['ar', 'ar-EG', 'ar-EG-male', 'ar-SA']) {
        final Map<String, Object?> forms = all[l]![k]!;
        for (final String f in <String>['one', 'two', 'few', 'many', 'other']) {
          expect(forms[f], isA<String>(), reason: '$l $k $f');
        }
      }
    }
  });

  testWidgets(
    'English says 1 service and 2 services; Arabic has its own form for 1, 2, 3-10, 11+',
    (WidgetTester tester) async {
      await pumpTranslatedComponent(tester, const SizedBox());
      expect(CatalogStrings.bulkApply.counted(1), 'Apply to 1 service');
      expect(CatalogStrings.bulkApply.counted(2), 'Apply to 2 services');
      await tester.pumpWidget(const SizedBox());
      await pumpTranslatedComponent(tester, const SizedBox(), locale: const Locale('ar'));
      expect(CatalogStrings.bulkApply.counted(1), contains('خدمة واحدة'));
      expect(CatalogStrings.bulkApply.counted(2), contains('خدمتين'));
      expect(CatalogStrings.bulkApply.counted(3), contains('3 خدمات'));
      expect(CatalogStrings.bulkApply.counted(11), contains('11 خدمة'));
      expect(CatalogStrings.bulkApply.counted(100), contains('100 خدمة'));
    },
  );

  test('every key in kCountedKeys is a plural entry, or has a time unit that is one', () {
    final Map<String, Map<String, Object?>> en = _plurals('en');
    for (final MapEntry<String, CountedKey> e in kCountedKeys.entries) {
      if (e.value.count != null) {
        expect(en.containsKey(e.key), isTrue, reason: 'not a plural entry: ${e.key}');
      }
      for (final String unit in e.value.units.values) {
        expect(en.containsKey(unit), isTrue, reason: 'unit is not a plural entry: $unit');
      }
    }
  });

  testWidgets('a key and its arguments held apart read as plural words and unit words', (
    WidgetTester tester,
  ) async {
    await pumpTranslatedComponent(tester, const SizedBox(), locale: const Locale('ar'));
    expect(trCounted('auth.errors.pin_wait', <String>['2']), contains('ثانيتين'));
    expect(trCounted('auth.errors.pin_wait', <String>['30']), contains('30 ثانية'));
    expect(TimeStrings.unitDay.counted(1), 'يوم واحد');
    expect(trCounted('plans.progress', <String>['1', '2']), contains('خطوتين'));
  });
}
