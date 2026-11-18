import 'package:equatable/equatable.dart';
import 'package:synapse/core/tts/domain/rules/arabic_g2p.dart';
import 'package:synapse/core/tts/domain/rules/arabic_numbers.dart';
import 'package:synapse/core/tts/domain/rules/arabic_text.dart';
import 'package:synapse/core/tts/domain/rules/english_g2p.dart';
import 'package:synapse/core/tts/domain/rules/language_segmenter.dart';
import 'package:synapse/core/tts/domain/rules/names_dictionary.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';

/// Fills in the missing tashkeel of Arabic text and keeps the marks already there (libtashkeel).
abstract class Diacritizer {
  Future<String> diacritize(String text);
}

/// Leaves the text as it is: used when the diacritizer model is not installed.
class NoDiacritizer implements Diacritizer {
  const NoDiacritizer();

  @override
  Future<String> diacritize(String text) async => text;
}

/// How long the announcer stays silent after a phrase (inserted as silence in the sound, not
/// left to the voice's reading of punctuation, which varies from voice to voice).
enum PhrasePause {
  /// Between two languages inside one phrase.
  none(Duration(milliseconds: 80)),

  /// After "،" / "," (and ؛ ; :).
  comma(Duration(milliseconds: 450)),

  /// After "." / "!" / "?" / a new line.
  stop(Duration(milliseconds: 650)),

  /// After "..." / "…": a deliberate wait (before the name, say).
  long(Duration(milliseconds: 900));

  const PhrasePause(this.duration);
  final Duration duration;
}

/// One phrase ready for a voice: the text as it will be said (diacritized for Arabic), its
/// phonemes, and the pause that follows it.
class SpeechPhrase extends Equatable {
  const SpeechPhrase({
    required this.lang,
    required this.spoken,
    required this.phonemes,
    this.pause = PhrasePause.comma,
  });

  final TtsLang lang;
  final String spoken;
  final String phonemes;
  final PhrasePause pause;

  @override
  List<Object?> get props => <Object?>[lang, spoken, phonemes, pause];
}

/// Text → phrases for the voices: language runs, numbers as words, the names dictionary, the
/// diacritizer for the rest, case endings dropped (the way Egyptians speak), then phonemes.
/// Punctuation splits a sentence into phrases, each synthesized on its own, and sets the silence
/// after each one ([PhrasePause]).
class SpeechPipeline {
  SpeechPipeline({
    required this.dictionary,
    required this.diacritizer,
    required this.english,
    this.arabic = const ArabicG2p(),
    this.egyptianNumbers = true,
  });

  final NamesDictionary dictionary;
  final Diacritizer diacritizer;
  final EnglishG2p english;
  final ArabicG2p arabic;

  /// Numbers the Egyptian way (أوضة تَلَاتَة، رقم خَمْسَة وِعِشْرِين) instead of standard Arabic.
  final bool egyptianNumbers;

  static final RegExp _phraseBreak = RegExp(r'\.{2,}|…|[،,؛;:]+|[.!?؟\n]+|\s[–—-]\s');

  /// The pause a separator asks for (the strongest mark in it wins).
  static PhrasePause pauseOf(String separator) {
    if (separator.contains('..') || separator.contains('…')) {
      return PhrasePause.long;
    }
    if (RegExp(r'[.!?؟\n]').hasMatch(separator)) {
      return PhrasePause.stop;
    }
    return PhrasePause.comma;
  }

  Future<List<SpeechPhrase>> plan(String raw) async {
    // Titles with a dot are words, not the end of a sentence.
    final String text = raw
        .replaceAllMapped(RegExp(r'(^|\s)د\s*[./]\s*'), (Match m) => '${m[1]}دكتور ')
        .replaceAll(RegExp(r'\bDr\b\.?\s*', caseSensitive: false), 'Doctor ')
        // Said as words by every voice (Supertonic reads "Ms" letter by letter).
        .replaceAllMapped(
          RegExp(r'\b(Mr|Mrs|Ms)\b\.?\s*', caseSensitive: false),
          (Match m) => switch (m[1]!.toLowerCase()) {
            'mr' => 'Mister ',
            'mrs' => 'Missus ',
            _ => 'Miss ',
          },
        );
    final List<SpeechPhrase> out = <SpeechPhrase>[];
    int start = 0;
    final List<(String, PhrasePause)> phrases = <(String, PhrasePause)>[];
    for (final RegExpMatch m in _phraseBreak.allMatches(text)) {
      phrases.add((text.substring(start, m.start), pauseOf(m[0]!)));
      start = m.end;
    }
    phrases.add((text.substring(start), PhrasePause.comma));
    for (final (String phrase, PhrasePause after) in phrases) {
      if (phrase.trim().isEmpty) {
        // "،..." or a separator at the start: keep the stronger pause on the phrase before.
        if (out.isNotEmpty && after.index > out.last.pause.index) {
          final SpeechPhrase last = out.removeLast();
          out.add(
            SpeechPhrase(
              lang: last.lang,
              spoken: last.spoken,
              phonemes: last.phonemes,
              pause: after,
            ),
          );
        }
        continue;
      }
      final int first = out.length;
      for (final SpeechSegment seg in LanguageSegmenter.split(phrase)) {
        if (seg.lang == TtsLang.ar) {
          final String spoken = await diacritizeArabic(seg.text);
          final String ph = arabic.sentence(spoken);
          if (ph.isNotEmpty) {
            out.add(
              SpeechPhrase(
                lang: TtsLang.ar,
                spoken: spoken,
                phonemes: _joinElided(ph),
                pause: PhrasePause.none,
              ),
            );
          }
        } else {
          final String ph = english.sentence(seg.text);
          if (ph.isNotEmpty) {
            out.add(
              SpeechPhrase(
                lang: TtsLang.en,
                spoken: seg.text,
                phonemes: ph,
                pause: PhrasePause.none,
              ),
            );
          }
        }
      }
      if (out.length > first) {
        final SpeechPhrase last = out.removeLast();
        out.add(
          SpeechPhrase(lang: last.lang, spoken: last.spoken, phonemes: last.phonemes, pause: after),
        );
      }
    }
    return out;
  }

  /// Arabic text as it will be said: numbers in words, dictionary spellings, model tashkeel,
  /// and no case endings on the model's words.
  Future<String> diacritizeArabic(String text) async {
    final String normal = normalizeArabic(text, egyptianNumbers: egyptianNumbers);
    final List<DictPiece> pieces = dictionary.apply(normal);
    // The model sees the dictionary spellings as hints, so it diacritizes the words around them
    // in context.
    final String hinted = pieces.map((DictPiece p) => p.text).join();
    String filled;
    try {
      filled = await diacritizer.diacritize(hinted);
    } on Object {
      filled = hinted;
    }
    if (ArabicText.stripMarks(filled) != ArabicText.stripMarks(hinted)) {
      filled = hinted;
    }
    // Walk the pieces again over the model output (same letters, more marks).
    final StringBuffer b = StringBuffer();
    int pos = 0;
    final List<int> runes = filled.runes.toList();
    for (final DictPiece p in pieces) {
      final int letters = _baseCount(p.text);
      int end = pos;
      int seen = 0;
      while (end < runes.length && (seen < letters || _isMarkRune(runes[end]))) {
        if (!_isMarkRune(runes[end])) {
          seen++;
        }
        end++;
      }
      final String chunk = String.fromCharCodes(runes.sublist(pos, end));
      b.write(p.locked ? p.text : _dropCaseEndings(chunk, typed: p.text));
      pos = end;
    }
    return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Digits to words, "د." / "د/" to "دكتور", no tatweel, one space between words.
  static String normalizeArabic(String text, {bool egyptianNumbers = false}) {
    String s = ArabicText.westernDigits(text).replaceAll(ArabicText.tatweel, '');
    s = s.replaceAllMapped(RegExp(r'(^|\s)د\s*[./]\s*'), (Match m) => '${m[1]}دكتور ');
    s = s.replaceAll(RegExp(r'[/_]'), ' ');
    s = ArabicNumbers.spellOut(s, egyptian: egyptianNumbers);
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static bool _isMarkRune(int r) => (r >= 0x064B && r <= 0x0652) || r == 0x0670;

  static int _baseCount(String s) => s.runes.where((int r) => !_isMarkRune(r)).length;

  /// Removes the model's short vowel or tanween on the last letter of each word (keeps a shadda,
  /// and keeps a mark the user typed there on purpose).
  static String _dropCaseEndings(String chunk, {required String typed}) {
    final List<String> typedWords = typed.split(' ');
    final List<String> words = chunk.split(' ');
    for (int w = 0; w < words.length; w++) {
      final String word = words[w];
      final String typedWord = w < typedWords.length ? typedWords[w] : '';
      final List<int> r = word.runes.toList();
      int end = r.length;
      while (end > 0 && _isMarkRune(r[end - 1])) {
        end--;
      }
      if (end == r.length || end == 0) {
        continue;
      }
      final List<int> typedRunes = typedWord.runes.toList();
      if (typedRunes.isNotEmpty && _isMarkRune(typedRunes.last)) {
        continue;
      }
      final List<int> kept = <int>[
        for (final int m in r.sublist(end))
          if (m == 0x0651 || m == 0x0670) m,
      ];
      words[w] = String.fromCharCodes(<int>[...r.sublist(0, end), ...kept]);
    }
    return words.join(' ');
  }

  /// Joins the article to a word ending in a short vowel ("ʕabdi arraħmaːn" → "ʕabdirraħmaːn").
  static String _joinElided(String phonemes) {
    return phonemes.replaceAllMapped(
      RegExp(r'([aiu]) ˈ?a(?=[lbtθdðrzsʃʕɣfqkmnhwjχħ])'),
      (Match m) => m[1]!,
    );
  }
}
