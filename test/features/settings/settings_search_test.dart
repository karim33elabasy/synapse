import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/settings/presentation/search/settings_search.dart';
import 'package:synapse/features/settings/presentation/search/settings_search_index.dart';
import 'package:synapse/features/settings/presentation/search/settings_search_matcher.dart';

Map<String, dynamic> _file(String name) =>
    jsonDecode(File('assets/translations/$name.json').readAsStringSync()) as Map<String, dynamic>;

void main() {
  final Map<String, dynamic> ar = _file('ar-EG');
  final List<SettingsSearchDoc<SettingsSearchEntry>> docs = buildSettingsSearchDocs(
    access: SettingsSearchAccess.values.toSet(),
    translate: (String k) => SettingsSearchLexicon.lookup(ar, k) ?? k,
    languages: <Map<String, dynamic>>[_file('en'), ar],
  );

  String? first(String q) {
    final List<SettingsSearchEntry> r = SettingsSearchMatcher.search(q, docs);
    return r.isEmpty ? null : r.first.id;
  }

  test('every label key in the settings search index has a translation', () {
    for (final SettingsSearchEntry e in SettingsSearchIndex.entries) {
      for (final String k in <String>[e.labelKey, ...e.trail]) {
        expect(SettingsSearchLexicon.lookup(ar, k), isNotNull, reason: k);
      }
      expect(e.route, startsWith('/'));
    }
  });

  test('finds settings by label, synonym, spelling variant, other language and typo', () {
    // Label (Arabic), with and without hamza / taa marbuta / diacritics.
    expect(first('مناداة المرضى'), 'clinic.calling');
    expect(first('مناداه'), 'clinic.calling');
    // Egyptian synonyms.
    expect(first('صوت'), 'clinic.calling');
    expect(first('الصوت'), 'clinic.calling');
    expect(first('خزنة'), 'money.cash');
    // English while the app is in Arabic, and the start of a word.
    expect(first('receipt'), 'money.receipts');
    expect(first('pronun'), 'clinic.pronunciation');
    // A close spelling.
    expect(first('pronounciation'), 'clinic.pronunciation');
    expect(first('الايصالت'), 'money.receipts');
    // Nothing for nonsense; nothing for an empty query.
    expect(first('zzqxw'), isNull);
    expect(SettingsSearchMatcher.search('  ', docs), isEmpty);
  });

  test('edit distance counts a swap of neighbours as one', () {
    expect(SettingsSearchMatcher.distance('abcd', 'abdc'), 1);
    expect(SettingsSearchMatcher.distance('kitten', 'sitting'), 3);
  });

  test('pages the member may not open are not offered', () {
    final List<SettingsSearchDoc<SettingsSearchEntry>> limited = buildSettingsSearchDocs(
      access: <SettingsSearchAccess>{SettingsSearchAccess.everyone},
      translate: (String k) => SettingsSearchLexicon.lookup(ar, k) ?? k,
    );
    expect(SettingsSearchMatcher.search('خزنة', limited), isEmpty);
    expect(SettingsSearchMatcher.search('جهاز', limited).first.id, 'this_pc');
  });
}
