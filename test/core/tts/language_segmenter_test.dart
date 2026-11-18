import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/tts/domain/rules/language_segmenter.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';

void main() {
  group('LanguageSegmenter.split', () {
    test('plain Arabic is one Arabic run', () {
      expect(LanguageSegmenter.split('المريض شريف فرج'), const <SpeechSegment>[
        SpeechSegment('المريض شريف فرج', TtsLang.ar),
      ]);
    });

    test('plain English is one English run', () {
      expect(LanguageSegmenter.split('Patient Mona Ali'), const <SpeechSegment>[
        SpeechSegment('Patient Mona Ali', TtsLang.en),
      ]);
    });

    test('an Arabic name inside an English sentence goes to the Arabic voice', () {
      expect(LanguageSegmenter.split('Patient شريف فرج please go in'), const <SpeechSegment>[
        SpeechSegment('Patient', TtsLang.en),
        SpeechSegment('شريف فرج', TtsLang.ar),
        SpeechSegment('please go in', TtsLang.en),
      ]);
    });

    test('a Latin name inside an Arabic sentence goes to the English voice', () {
      expect(LanguageSegmenter.split('المريض John Smith اتفضل'), const <SpeechSegment>[
        SpeechSegment('المريض', TtsLang.ar),
        SpeechSegment('John Smith', TtsLang.en),
        SpeechSegment('اتفضل', TtsLang.ar),
      ]);
    });

    test('numbers stay with the words before them', () {
      expect(LanguageSegmenter.split('room 3 غرفة ٣'), const <SpeechSegment>[
        SpeechSegment('room 3', TtsLang.en),
        SpeechSegment('غرفة ٣', TtsLang.ar),
      ]);
    });

    test('a leading number takes the language after it', () {
      expect(LanguageSegmenter.split('3 room'), const <SpeechSegment>[
        SpeechSegment('3 room', TtsLang.en),
      ]);
    });

    test('only digits use the fallback; punctuation alone is dropped', () {
      expect(LanguageSegmenter.split('12'), const <SpeechSegment>[SpeechSegment('12', TtsLang.ar)]);
      expect(LanguageSegmenter.split(' ، - '), isEmpty);
    });
  });
}
