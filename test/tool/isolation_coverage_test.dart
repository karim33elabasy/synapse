import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every table in the `powersync` publication (the tables that reach the PCs) must be named in
/// at least one pgTAP isolation test file. A new synced table without a test fails the build
/// (FR-033). The SQL side (row security on, a select policy) is `every_synced_table_has_rls`.
void main() {
  List<String> publishedTables() {
    final List<File> migrations =
        Directory('supabase/migrations')
            .listSync()
            .whereType<File>()
            .where((File f) => f.path.endsWith('.sql'))
            .toList()
          ..sort((File a, File b) => a.path.compareTo(b.path));
    // The latest migration that (re)creates the publication defines it.
    final RegExp create = RegExp(
      r'create publication powersync for table\s+([\s\S]*?);',
      caseSensitive: false,
    );
    List<String>? tables;
    for (final File f in migrations) {
      final RegExpMatch? m = create.firstMatch(f.readAsStringSync());
      if (m != null) {
        tables = m
            .group(1)!
            .split(',')
            .map((String t) => t.trim().replaceFirst('public.', ''))
            .where((String t) => t.isNotEmpty)
            .toList();
      }
    }
    expect(tables, isNotNull, reason: 'a migration must create the powersync publication');
    return tables!;
  }

  test('every synced table is named in an isolation test file', () {
    final String isolation = Directory('supabase/tests')
        .listSync()
        .whereType<File>()
        .where((File f) => f.path.contains('isolation') && f.path.endsWith('.test.sql'))
        .map((File f) => f.readAsStringSync())
        .join('\n');
    final List<String> missing = publishedTables()
        .where((String t) => !RegExp('public\\.$t\\b').hasMatch(isolation))
        .toList();
    expect(missing, isEmpty, reason: 'add an isolation test for: $missing');
  });

  test('the publication lists exactly the seven synced tables of slice 002', () {
    expect(publishedTables().toSet(), <String>{
      'organizations',
      'branches',
      'roles',
      'members',
      'devices',
      'contacts',
      'events',
    });
  });

  test('server-only tables never join the publication', () {
    final List<String> tables = publishedTables();
    for (final String t in <String>['member_devices', 'platform_admins', 'audit_log']) {
      expect(tables, isNot(contains(t)));
    }
  });
}
