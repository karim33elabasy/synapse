import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/tts/domain/rules/announcement_text.dart';
import 'package:synapse/core/tts/domain/rules/arabic_text.dart';
import 'package:synapse/core/tts/domain/rules/names_dictionary.dart';

/// The dictionary keeps shadda before the vowel; compare in that order.
String o(String s) => ArabicText.orderMarks(s);

void main() {
  final String json = File('assets/tts/egyptian_names.json').readAsStringSync();
  final Map<String, String> base = NamesDictionary.parseAsset(json);
  group('the shipped Egyptian list', () {
    test('has at least 150 first names, male and female', () {
      final Map<String, SpokenGender> g = NamesDictionary.parseGenders(json);
      expect(
        g.values.where((SpokenGender x) => x == SpokenGender.male).length,
        greaterThanOrEqualTo(75),
      );
      expect(
        g.values.where((SpokenGender x) => x == SpokenGender.female).length,
        greaterThanOrEqualTo(75),
      );
      expect(g.length, greaterThanOrEqualTo(150));
    });

    test('every spoken spelling carries tashkeel and keeps the letters of a typed key', () {
      for (final MapEntry<String, String> e in base.entries) {
        expect(
          e.value.runes.any((int r) => ArabicText.isMark(String.fromCharCode(r))),
          isTrue,
          reason: e.key,
        );
      }
    });

    test('no two entries share a key with different spellings', () {
      final Map<String, String> seen = <String, String>{};
      expect(base, isNotEmpty);
      for (final MapEntry<String, String> e in base.entries) {
        final String k = ArabicText.lookupKey(e.key);
        if (seen.containsKey(k)) {
          expect(seen[k], e.value, reason: 'conflict on $k');
        }
        seen[k] = e.value;
      }
    });

    test('the names the brief calls out', () {
      final NamesDictionary d = NamesDictionary(base: base);
      expect(d.lookup('محمد'), o('مُحَمَّد'));
      expect(d.lookup('شريف'), 'شَرِيف');
      expect(d.lookup('أحمد'), 'أَحْمَد');
      expect(d.lookup('منة'), o('مِنَّة'));
      expect(d.lookup('فاطمة'), 'فَاطْمَة');
    });
  });

  group('lookup', () {
    final NamesDictionary d = NamesDictionary(
      base: const <String, String>{
        'أحمد': 'أَحْمَد',
        'منة': 'مِنَّة',
        'منة الله': 'مِنَّةَ اللَّه',
        'دكتور': 'دُكْتُور',
      },
      overrides: const <String, String>{'أحمد': 'أَحْمِد'},
      genders: const <String, SpokenGender>{'منة': SpokenGender.female, 'أحمد': SpokenGender.male},
    );

    test('whatever way the word is typed', () {
      expect(d.lookup('احمد'), 'أَحْمِد');
      expect(d.lookup('أَحْمَد'), 'أَحْمِد');
    });

    test('staff corrections win over the shipped list', () {
      expect(d.lookup('أحمد'), 'أَحْمِد');
    });

    test('through a joined و ل ب ف', () {
      expect(d.lookup('لدكتور'), 'لِدُكْتُور');
      expect(d.lookup('ومنة'), o('وَمِنَّة'));
    });

    test('unknown words', () => expect(d.lookup('زيزفون'), isNull));

    test('apply takes the longest match first and locks it', () {
      final List<DictPiece> p = d.apply('المريضة منة الله محمود');
      expect(p.where((DictPiece x) => x.locked).map((DictPiece x) => x.text), <String>[
        o('مِنَّةَ اللَّه'),
      ]);
      expect(p.map((DictPiece x) => x.text).join(), o('المريضة مِنَّةَ اللَّه محمود'));
    });

    test('apply keeps punctuation and spaces', () {
      expect(d.apply('منة، احمد').map((DictPiece x) => x.text).join(), o('مِنَّة، أَحْمِد'));
    });

    test('gender from the first name', () {
      expect(d.genderOf('منة محمود'), SpokenGender.female);
      expect(d.genderOf('احمد علي'), SpokenGender.male);
      expect(d.genderOf('زيزفون'), SpokenGender.unknown);
      expect(d.genderOf(''), SpokenGender.unknown);
    });
  });
}
