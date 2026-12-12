import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// QA2 F73 class guard: dialogs and side sheets sit on the root navigator, OUTSIDE the shell's providers (the money,
/// cash, pay and patient factories). A widget built inside such a builder that reads a factory with its own context
/// gets null and its button silently does nothing. Read the factory in the caller before opening, or provide it in the
/// builder (RepositoryProvider.value / OpenDayAction.provide).
void main() {
  test('no dialog or sheet body reads a shell factory with its own context', () {
    final RegExp call = RegExp(
      r'\b(showDialog|showAppDialog|showModalBottomSheet|showAppSideSheet|showGeneralDialog)\s*(<[^>(]*>)?\s*\(',
    );
    final RegExp read = RegExp(
      r'read\w*Factory\(\s*context\s*\)|RepositoryProvider\.of<[^>]*>\(\s*context',
    );
    final RegExp openDay = RegExp(r'openCashDay!?\(\s*context\s*\)');
    final List<String> bad = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) {
        continue;
      }
      final String s = e.readAsStringSync();
      for (final RegExpMatch m in call.allMatches(s)) {
        final String body = _balanced(s, m.end - 1);
        final bool provided =
            body.contains('RepositoryProvider<') || body.contains('OpenDayAction.provide');
        for (final RegExpMatch c in RegExp(r'\b(_?[A-Z]\w+)\s*\(').allMatches(body)) {
          final String? cls = _classBody(s, c.group(1)!);
          // "Open the day" with the sheet's own context never finds the cash factory, wrapped or not.
          if (cls != null && (openDay.hasMatch(cls) || (!provided && read.hasMatch(cls)))) {
            bad.add('${e.path}: ${c.group(1)} (opened at char ${m.start})');
          }
        }
      }
    }
    expect(bad.toSet(), isEmpty, reason: 'read the factory in the caller and pass it in');
  });
}

String _balanced(String s, int open) {
  int d = 0;
  for (int i = open; i < s.length; i++) {
    if (s[i] == '(') {
      d++;
    } else if (s[i] == ')') {
      d--;
      if (d == 0) {
        return s.substring(open, i + 1);
      }
    }
  }
  return s.substring(open);
}

String? _classBody(String s, String name) {
  final String? own = _one(s, name);
  if (own == null) {
    return null;
  }
  return own + (_one(s, '_${name.replaceFirst('_', '')}State') ?? '');
}

String? _one(String s, String name) {
  final RegExpMatch? m = RegExp('class\\s+$name\\b[^{]*\\{').firstMatch(s);
  if (m == null) {
    return null;
  }
  int d = 0;
  for (int i = m.end - 1; i < s.length; i++) {
    if (s[i] == '{') {
      d++;
    } else if (s[i] == '}') {
      d--;
      if (d == 0) {
        return s.substring(m.end - 1, i);
      }
    }
  }
  return null;
}
