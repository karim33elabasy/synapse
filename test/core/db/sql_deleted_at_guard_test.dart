import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart';
import 'package:synapse/core/db/schema.dart';

/// Class guard (QA2 F70): a local query that filters on `deleted_at` of a table with no such column
/// fails at run time with "no such column" and the screen shows a storage error. `invoices` and
/// `payments` are insert-only money tables and have no `deleted_at` locally.
///
/// A pragmatic scan, not an SQL parser: every `SELECT` / `UPDATE` / `DELETE` statement in lib/ (a Dart
/// string up to the next `;`, adjacent string pieces joined, `${Tables.x}` and `${CommonCols.deletedAt}`
/// replaced by their text) is checked. A `alias.deleted_at` must name a table (or alias) of the statement
/// that has the column in lib/core/db/schema.dart; a bare `deleted_at` needs at least one table of its
/// SELECT scope to have it. A table name that is a Dart variable (`FROM $table`) cannot be resolved here
/// and is skipped: such a helper needs its own test on a real database (see local_merge_datasource_test).
void main() {
  test('local SQL filters on deleted_at only for tables that have the column', () {
    final Map<String, bool> hasDeletedAt = <String, bool>{
      for (final Table t in appSchema.tables)
        t.name: t.columns.any((Column c) => c.name == 'deleted_at'),
    };
    expect(hasDeletedAt['contacts'], isTrue);
    expect(hasDeletedAt['invoices'], isFalse);
    expect(hasDeletedAt['payments'], isFalse);

    final Map<String, String> tables = <String, String>{
      for (final RegExpMatch m in RegExp(
        r"static const String (\w+) = '([a-z0-9_]+)';",
      ).allMatches(File('lib/core/db/tables.dart').readAsStringSync()))
        m[1]!: m[2]!,
    };
    expect(tables.length, greaterThan(100));

    const Set<String> notAlias = <String>{
      'WHERE',
      'ON',
      'LEFT',
      'RIGHT',
      'INNER',
      'JOIN',
      'GROUP',
      'ORDER',
      'LIMIT',
      'SET',
      'USING',
      'UNION',
      'AND',
      'OR',
      'CROSS',
      'HAVING',
      'SELECT',
      'FROM',
      'VALUES',
      'AS',
      'OUTER',
    };

    final List<String> offenders = <String>[];
    for (final File f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) {
        continue;
      }
      String src = f.readAsStringSync();
      src = src
          .replaceAllMapped(
            RegExp(r'\$\{Tables\.(\w+)\}'),
            (Match m) => tables[m[1]!] ?? '?${m[1]}',
          )
          .replaceAll(r'${CommonCols.deletedAt}', 'deleted_at')
          .replaceAllMapped(RegExp(r"['\x22]\s*\n\s*['\x22]"), (Match m) => '')
          .replaceAll(RegExp(r"['\x22]\s*\+\s*['\x22]"), '');
      for (final RegExpMatch st in RegExp(
        r'\b(SELECT|UPDATE|DELETE FROM)\b[^;]{0,3000}',
        caseSensitive: true,
      ).allMatches(src)) {
        final String sql = st[0]!;
        if (!sql.contains('deleted_at')) {
          continue;
        }
        // (position, table, alias): an alias is resolved by the nearest declaration before the use,
        // because subqueries reuse short aliases (`p` is a plan in one and a payment in the next).
        final List<(int, String, String?)> decls = <(int, String, String?)>[];
        final List<(int, String)> froms = <(int, String)>[];
        for (final RegExpMatch m in RegExp(
          r'\b(?:FROM|JOIN|UPDATE)\s+([a-z_][a-z0-9_]*)(?:\s+(?:AS\s+)?([a-z_][a-z0-9_]*))?',
          caseSensitive: false,
        ).allMatches(sql)) {
          final String table = m[1]!;
          if (!hasDeletedAt.containsKey(table)) {
            continue;
          }
          froms.add((m.start, table));
          final String? a = m[2];
          decls.add((m.start, table, a != null && !notAlias.contains(a.toUpperCase()) ? a : null));
        }
        for (final RegExpMatch d in RegExp(r'(?:(\w+)\.)?deleted_at\b').allMatches(sql)) {
          final int line = '\n'.allMatches(src.substring(0, st.start + d.start)).length + 1;
          final String? q = d[1];
          if (q != null) {
            String? t;
            for (final (int, String, String?) e in decls) {
              if (e.$1 < d.start && (e.$3 == q || (e.$3 == null && e.$2 == q))) {
                t = e.$2;
              }
            }
            if (t != null && hasDeletedAt[t] == false) {
              offenders.add('${f.path} ~line $line: $q.deleted_at but $t has no deleted_at');
            }
            continue;
          }
          // Bare: the tables from the nearest SELECT before it, until it.
          final String head = sql.substring(0, d.start);
          final int sel = head.toUpperCase().lastIndexOf('SELECT');
          final Iterable<String> scope = froms
              .where(((int, String) e) => e.$1 >= (sel < 0 ? 0 : sel) && e.$1 < d.start)
              .map(((int, String) e) => e.$2);
          final Iterable<String> inScope = scope.isEmpty
              ? froms.map(((int, String) e) => e.$2)
              : scope;
          if (inScope.isNotEmpty && !inScope.any((String t) => hasDeletedAt[t] == true)) {
            offenders.add(
              '${f.path} ~line $line: deleted_at but none of ${inScope.toSet().join(', ')} has it',
            );
          }
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
