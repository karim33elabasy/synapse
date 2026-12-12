import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Class guard (QA2 F71): a key that is a plural map in `assets/translations/en.json` must be read with
/// `.counted(n)` / `trCounted`, never `.tr(...)`: easy_localization hands back the Map where a String is
/// declared and the screen that built the text becomes a grey error panel (not a compile error, so only
/// a scan catches it).
///
/// The scan is deliberately simple and documented: it resolves `Foo.bar` constants declared as
/// `static const String bar = 'a.b.c';` anywhere in lib/, then looks at the receiver of every
/// `.tr(` call (an identifier chain, a string literal, or a parenthesised expression such as a ternary)
/// and at the argument of the global `tr(`. A key held in a local variable cannot be resolved here.
bool _isPlural(Object? v) =>
    v is Map &&
    v.containsKey('other') &&
    v.containsKey('one') &&
    v.values.every((Object? e) => e is String);

void _collect(Object? node, String path, Set<String> out) {
  if (node is Map) {
    if (_isPlural(node)) {
      out.add(path);
      return;
    }
    node.forEach((Object? k, Object? v) => _collect(v, path.isEmpty ? '$k' : '$path.$k', out));
  }
}

/// Index of the `(` that matches the `)` at [close], scanning backwards.
int _matchOpen(String s, int close) {
  int depth = 0;
  for (int i = close; i >= 0; i--) {
    if (s[i] == ')') depth++;
    if (s[i] == '(') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

void main() {
  test('no plural translation key is read with tr() in lib/', () {
    final Set<String> plurals = <String>{};
    _collect(jsonDecode(File('assets/translations/en.json').readAsStringSync()), '', plurals);
    expect(plurals.length, greaterThan(100));

    final List<File> files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((File f) => f.path.endsWith('.dart'))
        .toList();
    final Map<String, String> consts = <String, String>{};
    final RegExp decl = RegExp(r"""static const String (\w+)\s*=\s*['"]([a-z0-9_.]+)['"]\s*;""");
    final Map<String, String> sources = <String, String>{};
    for (final File f in files) {
      final String src = f.readAsStringSync();
      sources[f.path] = src;
      // class name -> constants of that class.
      for (final RegExpMatch cls in RegExp(
        r'(?:abstract |final )?class (\w+)[^{]*\{',
      ).allMatches(src)) {
        final int start = cls.end;
        final int next = src.indexOf(RegExp(r'\n(?:abstract |final )?class '), start);
        final String body = src.substring(start, next < 0 ? src.length : next);
        for (final RegExpMatch m in decl.allMatches(body)) {
          consts['${cls[1]}.${m[1]}'] = m[2]!;
        }
      }
    }
    expect(consts.length, greaterThan(500));

    String? resolve(String expr) {
      final String e = expr.trim();
      final RegExpMatch? lit = RegExp(r"""^['"]([a-z0-9_.]+)['"]$""").firstMatch(e);
      if (lit != null) return lit[1];
      return consts[e];
    }

    final List<String> offenders = <String>[];
    void check(String path, String src, int at, String receiver) {
      final List<String> candidates = <String>[];
      final String r = receiver.trim();
      candidates.add(r);
      // A parenthesised ternary or similar: every constant / literal inside is a candidate.
      for (final RegExpMatch m in RegExp(r"""[A-Z]\w*\.\w+|['"][a-z0-9_.]+['"]""").allMatches(r)) {
        candidates.add(m[0]!);
      }
      for (final String c in candidates) {
        final String? key = resolve(c);
        if (key != null && plurals.contains(key)) {
          final int line = '\n'.allMatches(src.substring(0, at)).length + 1;
          offenders.add('$path:$line  $c -> $key');
        }
      }
    }

    sources.forEach((String path, String src) {
      for (final RegExpMatch m in RegExp(r'\.tr\(').allMatches(src)) {
        int i = m.start - 1;
        while (i >= 0 && RegExp(r'\s').hasMatch(src[i])) {
          i--;
        }
        if (i < 0) continue;
        String receiver;
        if (src[i] == ')') {
          final int open = _matchOpen(src, i);
          if (open < 0) continue;
          receiver = src.substring(open + 1, i);
        } else {
          final int end = i + 1;
          while (i >= 0 && RegExp(r"""[\w.'"]""").hasMatch(src[i])) {
            i--;
          }
          receiver = src.substring(i + 1, end);
        }
        check(path, src, m.start, receiver);
      }
      for (final RegExpMatch m in RegExp(r'(?<![\w.])tr\(\s*([^,)]+)').allMatches(src)) {
        check(path, src, m.start, m[1]!);
      }
    });
    expect(offenders, isEmpty, reason: 'use .counted(n, args: ...) for:\n${offenders.join('\n')}');
  });
}
