import 'package:equatable/equatable.dart';
import 'package:synapse/core/tts/domain/rules/arabic_text.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';

/// A run of text in one language.
class SpeechSegment extends Equatable {
  const SpeechSegment(this.text, this.lang);

  final String text;
  final TtsLang lang;

  @override
  List<Object?> get props => <Object?>[text, lang];

  @override
  String toString() => '${lang.name}:$text';
}

/// Splits mixed text into Arabic and English runs ("Patient شريف فرج, please go in" → en, ar, en),
/// so each run goes to the voice of its language. Digits, spaces and punctuation stay with the run
/// around them; text with neither script takes [fallback].
abstract class LanguageSegmenter {
  static TtsLang? _scriptOf(String word) {
    if (ArabicText.hasArabic(word)) {
      return TtsLang.ar;
    }
    if (ArabicText.hasLatin(word)) {
      return TtsLang.en;
    }
    return null;
  }

  static List<SpeechSegment> split(String text, {TtsLang fallback = TtsLang.ar}) {
    final List<String> tokens = RegExp(r'\S+|\s+')
        .allMatches(text)
        .map((Match m) => m[0]!)
        .toList();
    // Each word's language; neutral words (numbers, dashes) take the language before them, or the
    // one after them at the start.
    final List<TtsLang?> langs = tokens.map(_scriptOf).toList();
    TtsLang? last;
    for (int i = 0; i < langs.length; i++) {
      if (langs[i] != null) {
        last = langs[i];
      } else if (last != null) {
        langs[i] = last;
      }
    }
    final TtsLang first = langs.firstWhere((TtsLang? l) => l != null, orElse: () => fallback)!;
    final List<SpeechSegment> out = <SpeechSegment>[];
    final StringBuffer b = StringBuffer();
    TtsLang? current;
    for (int i = 0; i < tokens.length; i++) {
      final TtsLang l = langs[i] ?? first;
      if (current != null && l != current && tokens[i].trim().isNotEmpty) {
        _push(out, b.toString(), current);
        b.clear();
      }
      if (tokens[i].trim().isNotEmpty || current == l) {
        current = l;
      }
      b.write(tokens[i]);
    }
    if (current != null) {
      _push(out, b.toString(), current);
    }
    return out;
  }

  static void _push(List<SpeechSegment> out, String text, TtsLang lang) {
    final String t = text.trim();
    if (t.isEmpty || !RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(t)) {
      return;
    }
    if (out.isNotEmpty && out.last.lang == lang) {
      out[out.length - 1] = SpeechSegment('${out.last.text} $t', lang);
    } else {
      out.add(SpeechSegment(t, lang));
    }
  }
}
