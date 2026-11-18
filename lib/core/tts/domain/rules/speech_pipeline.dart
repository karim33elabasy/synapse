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

/// One phrase ready for a voice: the text as it will be said (diacritized for Arabic) and its
/// phonemes.
class SpeechPhrase extends Equatable {
  const SpeechPhrase({required this.lang, required this.spoken, required this.phonemes});

  final TtsLang lang;
  final String spoken;
  final String phonemes;

  @override
  List<Object?> get props => <Object?>[lang, spoken, phonemes];
}

/// Text → phrases for the voices: language runs, numbers as words, the names dictionary, the
/// diacritizer for the rest, case endings dropped (the way Egyptians speak), then phonemes.
/// Commas split a sentence into phrases, so the caller can put a clear pause between them.
class SpeechPipeline {
  SpeechPipeline({
    required this.dictionary,
    required this.diacritizer,
    required this.english,
    this.arabic = const ArabicG2p(),
  });

  final NamesDictionary dictionary;
  final Diacritizer diacritizer;
  final EnglishG2p english;
  final ArabicG2p arabic;

  static final RegExp _phraseBreak = RegExp(r'[،,؛;:\n]+|[.!?؟]+|\s[–—-]\s');

  Future<List<SpeechPhrase>> plan(String text) async {
    final List<SpeechPhrase> out = <SpeechPhrase>[];
    for (final String phrase in text.split(_phraseBreak)) {
      if (phrase.trim().isEmpty) {
        continue;
      }
      for (final SpeechSegment seg in LanguageSegmenter.split(phrase)) {
        if (seg.lang == TtsLang.ar) {
          final String spoken = await diacritizeArabic(seg.text);
          final String ph = arabic.sentence(spoken);
          if (ph.isNotEmpty) {
            out.add(SpeechPhrase(lang: TtsLang.ar, spoken: spoken, phonemes: _joinElided(ph)));
          }
        } else {
          final String ph = english.sentence(seg.text);
          if (ph.isNotEmpty) {
            out.add(SpeechPhrase(lang: TtsLang.en, spoken: seg.text, phonemes: ph));
          }
        }
      }
    }
    return out;
  }

  /// Arabic text as it will be said: numbers in words, dictionary spellings, model tashkeel,
  /// and no case endings on the model's words.
  Future<String> diacritizeArabic(String text) async {
    final String normal = normalizeArabic(text);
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
  static String normalizeArabic(String text) {
    String s = ArabicText.westernDigits(text).replaceAll(ArabicText.tatweel, '');
    s = s.replaceAllMapped(RegExp(r'(^|\s)د\s*[./]\s*'), (Match m) => '${m[1]}دكتور ');
    s = s.replaceAll(RegExp(r'[/_]'), ' ');
    s = ArabicNumbers.spellOut(s);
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
