import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';

/// The words of a printed slip or statement in a chosen language: the screen's own (through
/// `tr()`) when it is the same, else read from that language's translation file, so a slip can be
/// printed in English from an Arabic screen and the other way round.
class PayDocWords {
  const PayDocWords._(this._table);

  /// The screen's language.
  static const PayDocWords screen = PayDocWords._(null);

  final Map<String, dynamic>? _table;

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
      return PayDocWords._(d is Map<String, dynamic> ? d : null);
    } on Object {
      return screen;
    }
  }

  /// The text of [key] with its `{}` filled from [args] in order.
  String t(String key, {List<String> args = const <String>[]}) {
    final Map<String, dynamic>? table = _table;
    if (table == null) {
      return key.tr(args: args);
    }
    Object? node = table;
    for (final String part in key.split('.')) {
      node = node is Map<String, dynamic> ? node[part] : null;
    }
    String text = node is String ? node : key;
    for (final String a in args) {
      final int at = text.indexOf('{}');
      if (at < 0) {
        break;
      }
      text = text.replaceRange(at, at + 2, a);
    }
    return text;
  }
}
