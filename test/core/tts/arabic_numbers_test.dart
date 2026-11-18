import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/tts/domain/rules/arabic_numbers.dart';
import 'package:synapse/core/tts/domain/rules/arabic_text.dart';
import 'package:synapse/core/tts/domain/rules/speech_pipeline.dart';

void main() {
  group('ArabicNumbers.words', () {
    final Map<int, String> cases = <int, String>{
      0: 'صِفْر',
      1: 'وَاحِد',
      2: 'اِثْنَيْن',
      3: 'ثَلَاثَة',
      10: 'عَشَرَة',
      11: 'أَحَدَ عَشَر',
      12: 'اِثْنَا عَشَر',
      15: 'خَمْسَةَ عَشَر',
      20: 'عِشْرِين',
      21: 'وَاحِد وَعِشْرِين',
      35: 'خَمْسَة وَثَلَاثِين',
      100: 'مِئَة',
      200: 'مِئَتَيْن',
      305: 'ثَلَاثُمِئَة وَخَمْسَة',
      1000: 'أَلْف',
      2000: 'أَلْفَيْن',
      3000: 'ثَلَاثَة آلَاف',
      2500: 'أَلْفَيْن وَخَمْسُمِئَة',
      15000: 'خَمْسَةَ عَشَر أَلْف',
    };
    cases.forEach((int n, String w) {
      test('$n', () => expect(ArabicNumbers.words(n), w));
    });

    test('out of range', () {
      expect(ArabicNumbers.words(-1), isNull);
      expect(ArabicNumbers.words(1000000), isNull);
    });
  });

  group('spellOut', () {
    test('Egyptian counting below a thousand', () {
      expect(ArabicNumbers.spellOut('أوضة رقم 3', egyptian: true), 'أوضة رقم تَلَاتَة');
      expect(ArabicNumbers.words(2, egyptian: true), 'اِتْنِين');
      expect(ArabicNumbers.words(11, egyptian: true), 'حِدَاشَر');
      expect(ArabicNumbers.words(25, egyptian: true), 'خَمْسَة وِعِشْرِين');
      expect(ArabicNumbers.words(150, egyptian: true), 'مِيَّة وِخَمْسِين');
      expect(ArabicNumbers.words(2000, egyptian: true), ArabicNumbers.words(2000));
    });

    test('western and Arabic-Indic digits become words', () {
      expect(ArabicNumbers.spellOut('غرفة رقم 3'), 'غرفة رقم ثَلَاثَة');
      expect(ArabicNumbers.spellOut('غرفة رقم ٣'), 'غرفة رقم ثَلَاثَة');
      expect(ArabicNumbers.spellOut('غرفة ۱۲'), 'غرفة اِثْنَا عَشَر');
    });

    test('a number joined to letters is split off', () {
      expect(ArabicNumbers.spellOut('A12'), 'A اِثْنَا عَشَر');
    });

    test('a very long number is read digit by digit', () {
      expect(ArabicNumbers.spellOut('1234567'), contains('وَاحِد اِثْنَيْن ثَلَاثَة'));
    });
  });

  group('normalizeArabic', () {
    test('doctor abbreviation, digits, tatweel and spaces', () {
      expect(SpeechPipeline.normalizeArabic('د. هالة   غرفة ٢'), 'دكتور هالة غرفة اِثْنَيْن');
      expect(SpeechPipeline.normalizeArabic('د/ أحمد'), 'دكتور أحمد');
      expect(SpeechPipeline.normalizeArabic('محمـــد'), 'محمد');
    });
  });

  group('ArabicText', () {
    test('lookupKey ignores marks, hamza forms, ta marbuta and alef maqsura', () {
      expect(ArabicText.lookupKey('أَحْمَد'), ArabicText.lookupKey('احمد'));
      expect(ArabicText.lookupKey('فاطمة'), ArabicText.lookupKey('فاطمه'));
      expect(ArabicText.lookupKey('منى'), ArabicText.lookupKey('مني'));
    });

    test('orderMarks puts shadda first', () {
      const String vowelFirst = 'مُحَمَّد'; // fatha typed before shadda
      final String ordered = ArabicText.orderMarks('مُحَمَّد');
      expect(ordered, 'مُحَمَّد');
      expect(ArabicText.stripMarks(vowelFirst), 'محمد');
    });
  });
}
