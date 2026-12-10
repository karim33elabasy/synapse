import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/tts/domain/rules/announcement_text.dart';
import 'package:synapse/core/tts/domain/rules/arabic_g2p.dart';
import 'package:synapse/core/tts/domain/rules/audio_mix.dart';
import 'package:synapse/core/tts/domain/rules/english_g2p.dart';
import 'package:synapse/core/tts/domain/rules/names_dictionary.dart';
import 'package:synapse/core/tts/domain/rules/speech_pipeline.dart';
import 'package:synapse/core/tts/domain/tts_engine.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';
import 'package:synapse/core/tts/domain/tts_settings.dart';

/// Stands in for libtashkeel: adds a fatha on every bare letter and keeps written marks.
class _FathaDiacritizer implements Diacritizer {
  @override
  Future<String> diacritize(String text) async {
    final StringBuffer b = StringBuffer();
    final List<int> r = text.runes.toList();
    for (int i = 0; i < r.length; i++) {
      b.writeCharCode(r[i]);
      final bool letter = r[i] >= 0x0621 && r[i] <= 0x064A;
      final bool marked = i + 1 < r.length && r[i + 1] >= 0x064B && r[i + 1] <= 0x0652;
      if (letter && !marked && r[i] != 0x0627 && r[i] != 0x064A && r[i] != 0x0648) {
        b.write('َ');
      }
    }
    return b.toString();
  }
}

void main() {
  group('ArabicG2p', () {
    const ArabicG2p g = ArabicG2p();

    test('consonants, vowels, long vowels and shadda', () {
      expect(g.word('مُحَمَّد'), 'muħˈammad');
      expect(g.word('شَرِيف'), 'ʃarˈiːf');
      expect(g.word('مَحْمُود'), 'maħmˈuːd');
    });

    test('the shadda reads the same typed before or after its vowel', () {
      expect(g.word('مُحَمَّد'), g.word('مُحَمَّد'));
    });

    test('the article before sun and moon letters', () {
      expect(g.word('الشَّمْس'), 'aʃʃˈams');
      expect(g.word('الْقَمَر'), 'alqˈamar');
    });

    test('ta marbuta: pausal "a", "at" before another word', () {
      expect(g.word('غُرْفَة'), 'ɣˈurfa');
      expect(g.word('غُرْفَة', linked: true), 'ɣˈurfat');
      expect(g.sentence('غُرْفَة رَقَم'), 'ɣˈurfat rˈaqam.');
    });

    test('diphthongs are written the espeak way', () {
      expect(g.word('زَيْنَب'), 'zˈainab');
    });

    test('a phrase starts with a glottal stop, not a bare vowel', () {
      expect(g.sentence('الْمَرِيض'), 'ʔalmarˈiːdˤ.');
    });

    test('Egyptian ج only when asked', () {
      expect(g.word('جَمَال'), 'dʒamˈaːl');
      expect(const ArabicG2p(egyptianJeem: true).word('جَمَال'), 'ɡamˈaːl');
    });

    test('commas and the end of a sentence', () {
      expect(g.sentence('أَحْمَد، حَسَن'), 'ʔˈaħmad, ħˈasan.');
    });
  });

  group('EnglishG2p', () {
    final EnglishG2p e = EnglishG2p(<String, String>{
      'patient': 'P EY1 SH AH0 N T',
      'room': 'R UW1 M',
      'three': 'TH R IY1',
    });

    test('ARPAbet to IPA with stress', () {
      expect(EnglishG2p.fromArpabet('P EY1 SH AH0 N T'), 'pˈeɪʃənt');
    });

    test('numbers become words', () {
      expect(e.sentence('room 3'), 'ɹˈuːm θɹˈiː.');
      expect(EnglishNumbers.words(42), 'forty two');
      expect(EnglishNumbers.words(1205), 'one thousand two hundred five');
    });

    test('Egyptian names in Latin letters', () {
      expect(e.word('Karim'), 'kɑːɹˈiːm');
    });

    test('an unknown word is guessed, not dropped', () {
      expect(e.word('Zizo'), isNotEmpty);
    });
  });

  group('AnnouncementText', () {
    const CallFacts male = CallFacts(
      name: 'شريف فرج',
      doctor: 'أحمد',
      room: '3',
      gender: SpokenGender.male,
    );
    const CallFacts female = CallFacts(
      name: 'منة محمود',
      doctor: 'د. هالة',
      room: '٢',
      gender: SpokenGender.female,
    );

    test('the default Arabic sentence: name first, then doctor and room, by gender', () {
      expect(AnnouncementText.arabic(male), 'الأستاذ شريف فرج. اتفضل عند دكتور أحمد، أوضة رقم 3');
      expect(
        AnnouncementText.arabic(female.copyWith(doctorGender: SpokenGender.female)),
        'الأستاذة منة محمود. اتفضلي عند دكتورة هالة، أوضة رقم ٢',
      );
      // An unknown doctor's gender says "دكتور".
      expect(AnnouncementText.arabic(female), contains('عند دكتور هالة'));
    });

    test('the previous wording is kept for comparisons', () {
      expect(
        AnnouncementText.arabic(male, template: AnnouncementText.previousArabic),
        'المريض شريف فرج، اتفضل لدكتور أحمد، غرفة رقم 3',
      );
    });

    test('a clause with only empty fields is dropped, at a comma or a full stop', () {
      const CallFacts noRoom = CallFacts(name: 'شريف', doctor: 'أحمد', gender: SpokenGender.male);
      expect(AnnouncementText.arabic(noRoom), 'الأستاذ شريف. اتفضل عند دكتور أحمد');
      const CallFacts noDoctor = CallFacts(name: 'شريف', room: '4');
      expect(AnnouncementText.arabic(noDoctor), 'الأستاذ شريف. أوضة رقم 4');
      const CallFacts noName = CallFacts(name: '', doctor: 'أحمد', room: '4');
      expect(AnnouncementText.arabic(noName), 'اتفضل عند دكتور أحمد، أوضة رقم 4');
    });

    test('Arabic and English together: a full stop between the languages', () {
      expect(
        AnnouncementText.call(male, english: true),
        'الأستاذ شريف فرج. اتفضل عند دكتور أحمد، أوضة رقم 3. '
        'Mr. شريف فرج. please go to doctor أحمد, room number 3',
      );
      expect(AnnouncementText.call(male), AnnouncementText.arabic(male));
    });

    test('a room that is not a number is said as written', () {
      const CallFacts f = CallFacts(name: 'زياد', doctor: 'ياسمين', room: 'عيادة الأطفال');
      expect(AnnouncementText.arabic(f), endsWith('، عيادة الأطفال'));
    });

    test("staff's own template", () {
      expect(
        AnnouncementText.arabic(female, template: '{name} - {please} - {room}'),
        'منة محمود - اتفضلي - أوضة رقم ٢',
      );
    });

    test('English sentence and the doctor title', () {
      expect(
        AnnouncementText.english(
          const CallFacts(
            name: 'Mona Ali',
            doctor: 'Dr. Hala',
            room: '2',
            gender: SpokenGender.female,
          ),
        ),
        'Ms. Mona Ali. please go to doctor Hala, room number 2',
      );
      expect(
        AnnouncementText.english(const CallFacts(name: 'Mona Ali', room: '2')),
        'Mona Ali. room number 2',
      );
      expect(AnnouncementText.doctorName('الدكتورة هالة'), 'هالة');
      expect(AnnouncementText.doctorName('دكتور أحمد'), 'أحمد');
    });

    test('there are at least 20 Arabic and 5 English samples', () {
      expect(
        AnnouncementSamples.all.where(((String, String) s) => s.$1.startsWith('ar')).length,
        greaterThanOrEqualTo(20),
      );
      expect(
        AnnouncementSamples.all.where(((String, String) s) => s.$1.startsWith('en')).length,
        greaterThanOrEqualTo(5),
      );
    });
  });

  group('SpeechPipeline', () {
    final SpeechPipeline p = SpeechPipeline(
      dictionary: NamesDictionary(
        base: const <String, String>{'شريف': 'شَرِيف', 'اتفضل': 'اِتْفَضَّل'},
      ),
      diacritizer: _FathaDiacritizer(),
      english: EnglishG2p(const <String, String>{'patient': 'P EY1 SH AH0 N T'}),
    );

    test(
      'dictionary words are kept exactly; the rest is diacritized without case endings',
      () async {
        final String s = await p.diacritizeArabic('شريف فرج');
        expect(s, 'شَرِيف فَرَج');
      },
    );

    test('commas split phrases; each phrase goes to its language', () async {
      final List<SpeechPhrase> ph = await p.plan('Patient شريف، اتفضل غرفة 3');
      expect(ph.map((SpeechPhrase x) => x.lang).toList(), <TtsLang>[
        TtsLang.en,
        TtsLang.ar,
        TtsLang.ar,
      ]);
      expect(ph[2].spoken, contains('تَلَاتَة'));
      expect(ph.every((SpeechPhrase x) => x.phonemes.endsWith('.')), isTrue);
    });

    test('punctuation sets the pause after each phrase; languages inside one join', () async {
      final List<SpeechPhrase> ph = await p.plan('رقم 5... شريف، Patient شريف. اتفضل');
      expect(ph.map((SpeechPhrase x) => x.pause).toList(), <PhrasePause>[
        PhrasePause.long,
        PhrasePause.comma,
        PhrasePause.none,
        PhrasePause.stop,
        PhrasePause.comma,
      ]);
      expect(PhrasePause.long.duration, greaterThan(PhrasePause.stop.duration));
      expect(PhrasePause.stop.duration, greaterThan(PhrasePause.comma.duration));
      expect(PhrasePause.comma.duration, greaterThan(PhrasePause.none.duration));
    });

    test('"د." and "Dr." are titles, not the end of a sentence', () async {
      final List<SpeechPhrase> ph = await p.plan('اتفضل لـ د. هالة');
      expect(ph, hasLength(1));
      expect(ph.single.spoken, contains('هَالَة'));
      final List<SpeechPhrase> en = await p.plan('Ms. Mona. Dr. Hala');
      expect(en.map((SpeechPhrase x) => x.spoken).toList(), <String>['Miss Mona', 'Doctor Hala']);
      expect(SpeechPipeline.pauseOf('،'), PhrasePause.comma);
      expect(SpeechPipeline.pauseOf('.'), PhrasePause.stop);
      expect(SpeechPipeline.pauseOf('…'), PhrasePause.long);
    });

    test('a failing diacritizer falls back to the text as typed', () async {
      final SpeechPipeline q = SpeechPipeline(
        dictionary: NamesDictionary(),
        diacritizer: _Broken(),
        english: EnglishG2p(const <String, String>{}),
      );
      expect(await q.diacritizeArabic('فرج'), 'فرج');
    });
  });

  group('AudioMix', () {
    test('a WAV of the right size', () {
      final Uint8List w = AudioMix.wav(Pcm(Float32List(100), 22050));
      expect(w.length, 44 + 200);
      expect(String.fromCharCodes(w.sublist(0, 4)), 'RIFF');
    });

    test('the announcement repeats the speech with a pause, the chime once', () {
      final Pcm speech = Pcm(Float32List.fromList(List<double>.filled(22050, 0.5)), 22050);
      final Pcm once = AudioMix.announcement(phrases: <Pcm>[speech], chime: false);
      final Pcm twice = AudioMix.announcement(phrases: <Pcm>[speech], chime: false, repeat: 2);
      final Pcm chimed = AudioMix.announcement(phrases: <Pcm>[speech], chime: true, repeat: 2);
      expect(twice.duration - once.duration, greaterThan(const Duration(milliseconds: 2000)));
      expect(chimed.duration - twice.duration, greaterThan(const Duration(milliseconds: 1000)));
    });

    test('the pauses are put in as silence, phrase by phrase', () {
      final Pcm tone = Pcm(
        Float32List.fromList(<double>[for (int i = 0; i < 2205; i++) 0.5 * math.sin(i / 3)]),
        22050,
      );
      final Pcm short = AudioMix.announcement(
        phrases: <Pcm>[tone, tone, tone],
        pauses: const <Duration>[Duration(milliseconds: 100), Duration(milliseconds: 100)],
        chime: false,
      );
      final Pcm long = AudioMix.announcement(
        phrases: <Pcm>[tone, tone, tone],
        pauses: const <Duration>[Duration(milliseconds: 600), Duration(milliseconds: 900)],
        chime: false,
      );
      final int gap = long.samples.length - short.samples.length;
      expect(gap, closeTo(22050 * 1.3, 2));
    });

    test('the clarity chain levels every voice and never clips', () {
      Pcm voice(double level) => Pcm(
        Float32List.fromList(<double>[
          for (int i = 0; i < 22050; i++)
            level * (math.sin(i * 0.05) + 0.6 * math.sin(i * 0.9)) * (i % 4000 < 3000 ? 1 : 0),
        ]),
        22050,
      );
      double rms(Pcm p) {
        double s = 0;
        int n = 0;
        for (final double v in p.samples) {
          if (v.abs() > 0.01) {
            s += v * v;
            n++;
          }
        }
        return math.sqrt(s / n);
      }

      final Pcm quiet = AudioMix.clarity(voice(0.05));
      final Pcm loud = AudioMix.clarity(voice(0.6));
      expect(rms(quiet), closeTo(rms(loud), rms(loud) * 0.05));
      for (final Pcm p in <Pcm>[quiet, loud]) {
        expect(p.samples.every((double v) => v.abs() <= AudioMix.peak + 1e-6), isTrue);
      }
      final Float32List peaks = AudioMix.limit(
        Float32List.fromList(<double>[0.1, 3, -2, 0.1]),
        22050,
      );
      expect(peaks.every((double v) => v.abs() <= AudioMix.peak + 1e-6), isTrue);
    });

    test('normalised to the same peak', () {
      final Pcm quiet = Pcm(Float32List.fromList(<double>[0.1, -0.2, 0.05]), 22050);
      final double max = AudioMix.normalize(quiet).samples
          .map((double v) => v.abs())
          .reduce((double a, double b) => a > b ? a : b);
      expect(max, closeTo(AudioMix.peak, 1e-6));
    });
  });

  group('TtsSettings', () {
    test('round trip and safe defaults', () {
      const TtsSettings s = TtsSettings(
        speed: 0.8,
        repeat: 3,
        english: true,
        arabicTemplate: '{name}',
      );
      expect(TtsSettings.fromJson(s.toJson()), s);
      expect(TtsSettings.fromJson('not json'), const TtsSettings());
      expect(
        TtsSettings.fromJson('{"speed": 9, "repeat": 0, "ar_voice": "nope"}'),
        const TtsSettings(),
      );
    });
  });
}

class _Broken implements Diacritizer {
  @override
  Future<String> diacritize(String text) => Future<String>.error(StateError('broken'));
}
