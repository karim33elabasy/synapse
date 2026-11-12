import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart';
import 'package:synapse/core/db/schema.dart';
import 'package:synapse/core/db/tables.dart';

Table _t(String name) => appSchema.tables.firstWhere((Table t) => t.name == name);

void main() {
  test('every table of the slice 002 data model is declared', () {
    final Set<String> names = appSchema.tables.map((Table t) => t.name).toSet();
    expect(names, <String>{
      Tables.contacts,
      Tables.events,
      Tables.auditLog,
      Tables.organizations,
      Tables.branches,
      Tables.roles,
      Tables.members,
      Tables.devices,
      Tables.localCounters,
      Tables.deviceSettings,
      Tables.memberSessions,
      Tables.deviceRegistration,
      Tables.syncIssues,
    });
  });

  test('tables the PC writes and uploads track metadata; audit_log is insert-only', () {
    expect(_t(Tables.contacts).trackMetadata, isTrue);
    expect(_t(Tables.events).trackMetadata, isTrue);
    expect(_t(Tables.auditLog).trackMetadata, isTrue);
    expect(_t(Tables.auditLog).insertOnly, isTrue);
    expect(_t(Tables.contacts).insertOnly, isFalse);
  });

  test('server arrival time is stored on synced patient tables', () {
    for (final String name in <String>[Tables.contacts, Tables.events]) {
      expect(_t(name).columns.map((Column c) => c.name), contains('server_received_at'));
    }
  });

  test('device-only tables never sync', () {
    for (final String name in <String>[
      Tables.localCounters,
      Tables.deviceSettings,
      Tables.memberSessions,
      Tables.deviceRegistration,
      Tables.syncIssues,
    ]) {
      expect(_t(name).localOnly, isTrue, reason: name);
    }
  });

  test('members carries what unlock needs and nothing secret beyond the PIN hash', () {
    final List<String> cols = _t(Tables.members).columns.map((Column c) => c.name).toList();
    expect(
      cols,
      containsAll(<String>['pin_hash', 'is_active', 'must_change_password', 'sign_in_name']),
    );
    expect(cols, isNot(contains('user_id')));
  });
}
