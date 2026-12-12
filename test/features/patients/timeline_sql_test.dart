import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/cols/visits_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/patients/data/datasources/local_timeline_datasource.dart';
import 'package:synapse/features/patients/data/datasources/patient_timeline_sql.dart';
import 'package:synapse/features/patients/domain/entities/timeline_entry.dart';

import '../../helpers/patients_harness.dart';

void main() {
  late PatientsHarness h;
  late LocalTimelineDatasource ds;

  setUp(() async {
    h = await PatientsHarness.open();
    ds = LocalTimelineDatasource(db: h.t.db);
  });
  tearDown(() => h.dispose());

  Future<void> visit(String contactId, DateTime at) async {
    await h.t.db.writeTransaction(
      (tx) => tx.insert(Tables.visits, <String, Object?>{
        VisitsCols.contactId: contactId,
        VisitsCols.visitedAt: at.toUtc().toIso8601String(),
      }),
    );
  }

  Future<TimelinePage> page({
    required String id,
    TimelineCursor? cursor,
    Set<TimelineGroup> groups = const <TimelineGroup>{TimelineGroup.visits},
  }) => ds.page(patientId: id, groups: groups, withAudit: false, cursor: cursor);

  test('newest first, second page continues with no repeats', () async {
    final p = await h.add('Amr Hassan', '01000000001');
    final DateTime base = DateTime.utc(2026, 1, 1, 9);
    for (int i = 0; i < PatientTimelineSql.pageSize + 5; i++) {
      await visit(p.id, base.add(Duration(minutes: i)));
    }
    final TimelinePage first = await page(id: p.id);
    expect(first.entries, hasLength(PatientTimelineSql.pageSize));
    expect(first.nextCursor, isNotNull);
    for (int i = 1; i < first.entries.length; i++) {
      expect(first.entries[i].at.isAfter(first.entries[i - 1].at), isFalse);
    }
    final TimelinePage second = await page(id: p.id, cursor: first.nextCursor);
    expect(second.entries, hasLength(5));
    expect(second.nextCursor, isNull);
    final Set<String> ids = <String>{
      ...first.entries.map((TimelineEntry e) => e.id),
      ...second.entries.map((TimelineEntry e) => e.id),
    };
    expect(ids, hasLength(PatientTimelineSql.pageSize + 5));
    expect(second.entries.first.at.isAfter(first.entries.last.at), isFalse);
  });

  test('rows of a merged-in patient show on the survivor', () async {
    final p = await h.add('Mona Said', '01000000002');
    final q = await h.add('Mona S.', '01000000003');
    await visit(p.id, DateTime.utc(2026, 2, 1, 9));
    await visit(q.id, DateTime.utc(2026, 2, 2, 9));
    await h.t.db.writeTransaction(
      (tx) => tx.executeLocal(
        'UPDATE ${Tables.contacts} SET merged_into_id = ? WHERE id = ?',
        <Object?>[p.id, q.id],
      ),
    );
    final TimelinePage survivor = await page(id: p.id);
    expect(survivor.entries, hasLength(2));
    expect(survivor.entries.first.group, TimelineGroup.visits);
    final TimelinePage other = await page(id: 'nobody');
    expect(other.entries, isEmpty);
  });

  test('every group query runs against the real schema', () async {
    final p = await h.add('Sara Adel', '01000000004');
    final TimelinePage all = await ds.page(
      patientId: p.id,
      groups: TimelineGroup.values.toSet(),
      withAudit: true,
    );
    expect(all.entries, isA<List<TimelineEntry>>());
  });

  test('specs/031: messages are one line per conversation and day; plans and notes show', () async {
    final p = await h.add('Hoda Samir', '01000000005');
    Future<void> received(String conv, String at) => h.t.db.writeTransaction(
      (tx) => tx.insert(Tables.events, <String, Object?>{
        'contact_id': p.id,
        'event_type_key': 'message_received',
        'occurred_at': at,
        'data': '{"channel":"whatsapp","conversation_id":"$conv","from_ad":false}',
      }),
    );
    await received('c1', '2026-03-01T09:00:00Z');
    await received('c1', '2026-03-01T10:00:00Z');
    await received('c1', '2026-03-02T10:00:00Z');
    await h.t.db.writeTransaction((tx) async {
      await tx.insert(Tables.events, <String, Object?>{
        'contact_id': p.id,
        'event_type_key': 'note_added',
        'occurred_at': '2026-03-03T10:00:00Z',
        'data': '{"text":"Prefers evenings"}',
      });
      await tx.insert(Tables.treatmentPlans, <String, Object?>{
        'id': 'plan1',
        'contact_id': p.id,
        'title': 'Implants',
        'status': 'declined',
        'proposed_at': '2026-03-04T10:00:00Z',
        'decided_at': '2026-03-05T10:00:00Z',
        'decline_reason': 'price',
      });
    });
    final TimelinePage all = await ds.page(
      patientId: p.id,
      groups: TimelineGroup.values.toSet(),
      withAudit: false,
    );
    final List<String> types = all.entries.map((TimelineEntry e) => e.type).toList();
    expect(types, <String>[
      'plan_declined',
      'plan_proposed',
      'note',
      'messages_day',
      'messages_day',
    ]);
    final TimelineEntry day = all.entries.last;
    expect(day.args['in'], 2);
    expect(day.args['channel'], 'whatsapp');
    expect(all.entries.first.args['reason'], 'price');
  });
}
