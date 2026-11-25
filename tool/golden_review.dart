// Writes build/golden_review/index.html: every golden picture that differs from the last commit,
// old beside new, grouped by subject (`<subject>_<theme>_<lang>`), with a filter and counts.
// Run after `flutter test --update-goldens test/goldens`:  dart run tool/golden_review.dart
// Optional first argument: another git revision to compare with (default HEAD).
// `--all` also lists the unchanged pictures (the complete set, for the final sign-off of specs/020 T086).
import 'dart:convert';
import 'dart:io';

const String goldenDir = 'test/goldens/images';
const String outDir = 'build/golden_review';

enum Change { changed, added, removed, same }

class Entry {
  Entry(this.name, this.change);
  final String name;
  final Change change;
}

String esc(String s) => const HtmlEscape().convert(s);

/// `button_primary_dark_ar` -> `button_primary`; the theme and language are the last two parts.
String subjectOf(String file) {
  final String base = file.replaceAll(RegExp(r'\.png$'), '');
  final List<String> parts = base.split('_');
  if (parts.length > 2) {
    return parts.sublist(0, parts.length - 2).join('_');
  }
  return base;
}

Future<List<int>?> gitShow(String rev, String path) async {
  final ProcessResult r = await Process.run('git', <String>[
    'show',
    '$rev:$path',
  ], stdoutEncoding: null);
  if (r.exitCode != 0) {
    return null;
  }
  return r.stdout as List<int>;
}

Future<Set<String>> gitFiles(String rev) async {
  final ProcessResult r = await Process.run('git', <String>[
    'ls-tree',
    '--name-only',
    rev,
    '$goldenDir/',
  ]);
  if (r.exitCode != 0) {
    return <String>{};
  }
  return (r.stdout as String)
      .split('\n')
      .where((String l) => l.endsWith('.png'))
      .map((String l) => l.split('/').last)
      .toSet();
}

Future<void> main(List<String> args) async {
  final bool all = args.contains('--all');
  final List<String> rest = args.where((String a) => a != '--all').toList();
  final String rev = rest.isNotEmpty ? rest.first : 'HEAD';
  final Directory current = Directory(goldenDir);
  final Set<String> now = current.existsSync()
      ? current
            .listSync()
            .whereType<File>()
            .map((File f) => f.uri.pathSegments.last)
            .where((String n) => n.endsWith('.png'))
            .toSet()
      : <String>{};
  final Set<String> before = await gitFiles(rev);
  final List<Entry> entries = <Entry>[];
  final Directory out = Directory(outDir);
  if (out.existsSync()) {
    out.deleteSync(recursive: true);
  }
  Directory('$outDir/old').createSync(recursive: true);
  Directory('$outDir/new').createSync(recursive: true);

  for (final String name in (now.union(before).toList()..sort())) {
    final bool inNow = now.contains(name);
    final bool inBefore = before.contains(name);
    if (inNow && inBefore) {
      final List<int>? old = await gitShow(rev, '$goldenDir/$name');
      final List<int> cur = File('$goldenDir/$name').readAsBytesSync();
      if (old != null && _same(old, cur)) {
        if (all) {
          File('$outDir/new/$name').writeAsBytesSync(cur);
          entries.add(Entry(name, Change.same));
        }
        continue;
      }
      File('$outDir/old/$name').writeAsBytesSync(old ?? <int>[]);
      File('$outDir/new/$name').writeAsBytesSync(cur);
      entries.add(Entry(name, Change.changed));
    } else if (inNow) {
      File('$goldenDir/$name').copySync('$outDir/new/$name');
      entries.add(Entry(name, Change.added));
    } else {
      final List<int>? old = await gitShow(rev, '$goldenDir/$name');
      if (old != null) {
        File('$outDir/old/$name').writeAsBytesSync(old);
      }
      entries.add(Entry(name, Change.removed));
    }
  }

  final Map<String, List<Entry>> bySubject = <String, List<Entry>>{};
  for (final Entry e in entries) {
    bySubject.putIfAbsent(subjectOf(e.name), () => <Entry>[]).add(e);
  }
  int count(Change c) => entries.where((Entry e) => e.change == c).length;

  final StringBuffer html = StringBuffer()
    ..writeln('<!doctype html><html lang="en"><head><meta charset="utf-8">')
    ..writeln(
      '<title>Golden review</title><meta name="viewport" content="width=device-width,initial-scale=1">',
    )
    ..writeln('''<style>
body{font:14px system-ui,sans-serif;margin:0;padding:16px 24px;background:#f4f4f7;color:#111}
h1{margin:0 0 4px}.sum{margin:0 0 12px;color:#444}
input{padding:8px 10px;font-size:14px;width:min(420px,100%);margin-bottom:16px}
section{background:#fff;border:1px solid #ddd;border-radius:10px;padding:12px 16px;margin-bottom:16px}
h2{margin:0 0 8px;font-size:16px}
.row{display:grid;grid-template-columns:1fr 1fr;gap:12px;margin-bottom:14px}
.cell{overflow:auto;border:1px solid #e5e5e5;border-radius:6px;padding:6px;background:#fafafa}
.cell img{max-width:100%;display:block}.lbl{font-size:12px;color:#555;margin-bottom:4px}
.tag{display:inline-block;font-size:11px;padding:1px 6px;border-radius:9px;background:#eee;margin-inline-start:6px}
.added{background:#d9f5e3}.removed{background:#fde1e1}
</style>''')
    ..writeln('</head><body><h1>Golden review</h1>')
    ..writeln(
      '<p class="sum">Compared with <code>${esc(rev)}</code>: ${count(Change.changed)} changed, '
      '${count(Change.added)} new, ${count(Change.removed)} removed, ${count(Change.same)} unchanged '
      '(${bySubject.length} subjects).</p>',
    )
    ..writeln(
      '<input id="f" placeholder="Filter by subject, theme or language (for example dark_ar)">',
    )
    ..writeln('<div id="list">');
  for (final MapEntry<String, List<Entry>> s in bySubject.entries) {
    html.writeln('<section data-k="${esc(s.key)}"><h2>${esc(s.key)}</h2>');
    for (final Entry e in s.value) {
      final String label = switch (e.change) {
        Change.changed => 'changed',
        Change.added => 'new',
        Change.removed => 'removed',
        Change.same => 'unchanged',
      };
      final String cls = e.change == Change.changed ? '' : label.replaceAll('new', 'added');
      html.writeln('<div class="row" data-k="${esc(e.name)}">');
      html.writeln(
        e.change == Change.added
            ? '<div class="cell"><div class="lbl">old: none</div></div>'
            : e.change == Change.same
            ? '<div class="cell"><div class="lbl">same as $rev</div></div>'
            : '<div class="cell"><div class="lbl">old · ${esc(e.name)}</div><img loading="lazy" src="old/${esc(e.name)}"></div>',
      );
      html.writeln(
        e.change == Change.removed
            ? '<div class="cell"><div class="lbl">new: removed</div></div>'
            : '<div class="cell"><div class="lbl">new · ${esc(e.name)}<span class="tag $cls">$label</span></div><img loading="lazy" src="new/${esc(e.name)}"></div>',
      );
      html.writeln('</div>');
    }
    html.writeln('</section>');
  }
  html.writeln('''</div><script>
const f=document.getElementById('f');
f.addEventListener('input',()=>{const q=f.value.trim().toLowerCase();
document.querySelectorAll('#list section').forEach(s=>{let any=false;
s.querySelectorAll('.row').forEach(r=>{const hit=!q||(s.dataset.k+' '+r.dataset.k).toLowerCase().includes(q);r.style.display=hit?'':'none';any=any||hit;});
s.style.display=any?'':'none';});});
</script></body></html>''');
  File('$outDir/index.html').writeAsStringSync(html.toString());
  stdout.writeln(
    'Golden review: ${count(Change.changed)} changed, ${count(Change.added)} new, '
    '${count(Change.removed)} removed, ${count(Change.same)} unchanged -> $outDir/index.html',
  );
}

bool _same(List<int> a, List<int> b) {
  if (a.length != b.length) {
    return false;
  }
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
