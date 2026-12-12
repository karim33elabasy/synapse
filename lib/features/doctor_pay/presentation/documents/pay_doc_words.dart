import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:synapse/core/strings/counted.dart';

/// The words of a printed slip or statement in a chosen language: the screen's own (through
/// `tr()`) when it is the same, else read from that language's translation file, so a slip can be
/// printed in English from an Arabic screen and the other way round.
class PayDocWords {
  const PayDocWords._(this._table, [this._lang = 'en']);

  /// The screen's language.
  static const PayDocWords screen = PayDocWords._(null);

  final Map<String, dynamic>? _table;
  final String _lang;

  /// [language] (`ar` or `en`) when the screen shows [screenLanguage]. Arabic from an English
  /// screen is the standard Arabic file.
  static Future<PayDocWords> load(String language, {required String screenLanguage}) async {
    if (language == screenLanguage) {
      return screen;
    }
    try {
      final String raw = await rootBundle.loadString(
        'assets/translations/${language == 'ar' ? 'ar' : 'en'}.json',
      );
      final Object? d = jsonDecode(raw);
      return PayDocWords._(d is Map<String, dynamic> ? d : null, language);
    } on Object {
      return screen;
    }
  }

  /// The text of [key] with its `{}` filled from [args] in order.
  String t(String key, {List<String> args = const <String>[]}) {
    final Map<String, dynamic>? table = _table;
    if (table == null) {
      return trCounted(key, args);
    }
    Object? node = table;
    for (final String part in key.split('.')) {
      node = node is Map<String, dynamic> ? node[part] : null;
    }
    final CountedKey? spec = kCountedKeys[key];
    final List<String> given = <String>[
      for (int i = 0; i < args.length; i++)
        spec != null && spec.units.containsKey(i)
            ? _unitWords(table, spec.units[i]!, num.tryParse(args[i]) ?? 0)
            : args[i],
    ];
    if (node is Map<String, dynamic>) {
      final int at = spec?.count ?? 0;
      final num n = at < args.length ? num.tryParse(args[at]) ?? 0 : 0;
      node = node[_pluralForm(n)] ?? node['other'];
    }
    String text = node is String ? node : key;
    for (final String a in given) {
      final int at = text.indexOf('{}');
      if (at < 0) {
        break;
      }
      text = text.replaceRange(at, at + 2, a);
    }
    return text;
  }

  /// The plural form this file's language needs for [n] (English one / other; Arabic six forms).
  String _pluralForm(num n) {
    if (_lang != 'ar') {
      return n == 1 ? 'one' : 'other';
    }
    final int i = n.toInt();
    if (i != n) {
      return 'other';
    }
    final int last100 = i % 100;
    return i == 0
        ? 'zero'
        : i == 1
        ? 'one'
        : i == 2
        ? 'two'
        : (last100 >= 3 && last100 <= 10)
        ? 'few'
        : last100 >= 11
        ? 'many'
        : 'other';
  }

  /// "5 days" / "يومين": the time-unit key [unitKey] of this file's language for [n].
  String _unitWords(Map<String, dynamic> table, String unitKey, num n) {
    Object? node = table;
    for (final String part in unitKey.split('.')) {
      node = node is Map<String, dynamic> ? node[part] : null;
    }
    final Object? form = node is Map<String, dynamic>
        ? (node[_pluralForm(n)] ?? node['other'])
        : null;
    return form is String ? form.replaceFirst('{}', '${n.toInt()}') : '${n.toInt()}';
  }
}
