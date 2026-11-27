import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/patients/data/datasources/patient_filter_sql.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/tags/data/local_tags_datasource.dart';
import 'package:synapse/features/tags/domain/entities/computed_tags.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/entities/tag_filter.dart';

import '../../helpers/test_database.dart';
import 'tags_test_seed.dart';

/// Computed tags are worked out from the person's rows (nothing stored), and the patients list
/// filters by "has all / has any / has none" of stored and computed tags (FR-036, Q13).
void main() {
  late TestDatabase t;
  late LocalTagsDatasource tags;

  setUpAll(() async {
    t = await TestDatabase.open();
    tags = LocalTagsDatasource(db: t.db, identity: const TemporaryIdentity(), clock: t.clock);
    final TagsSeed s = TagsSeed(t.db);
    // Leads who wrote on WhatsApp: one from an ad (hot, answers, waiting for us), one direct.
    await s.person('lead1', name: 'Sara', lifecycle: 'lead', temperature: 'hot', firstTouch: 'ad1');
    await s.identity(
      'lead1',
      lastInboundAt: '2026-11-11T08:00:00.000Z',
      waState: 'confirmed',
      engagement: 'engaged',
    );
    await s.waiting('lead1');
    await s.person('lead2', name: 'Omar', lifecycle: 'lead', temperature: 'warm');
    await s.identity(
      'lead2',
      lastInboundAt: '2026-11-01T08:00:00.000Z',
      waState: 'none',
      engagement: 'reads_no_reply',
    );
    // Patients: one not seen for 8 months, one seen last month, one never seen.
    await s.person('pat1', name: 'Mona', temperature: 'cold');
    await s.visit('pat1', '2026-03-01T10:00:00.000Z');
    await s.person('pat2', name: 'Ali');
    await s.visit('pat2', '2026-10-01T10:00:00.000Z');
    await s.person('pat3', name: 'Hana');
    // Stored tags: A on pat2 and pat3, B on pat2, C on lead1, an ended one on pat1.
    await s.tag('A', name: 'Implants');
    await s.tag('B', name: 'Braces');
    await s.tag('C', name: 'Instalments');
    await s.tag('T', name: 'Offer', kind: 'temporary', days: 1);
    await s.onPerson('pat2', 'A');
    await s.onPerson('pat3', 'A');
    await s.onPerson('pat2', 'B');
    await s.onPerson('lead1', 'C');
    await s.onPerson('pat1', 'T', expiresAt: '2026-11-10T09:00:00.000Z');
  });

  tearDownAll(() => t.dispose());

  Future<List<String>> ids(TagFilter f, {PatientSort sort = PatientSort.name}) async {
    final BuiltQuery q = PatientFilterSql.build(
      filter: PatientFilter(tags: f),
      normalizedQuery: '',
      sort: sort,
      limit: 50,
      today: DateTime(2026, 11, 11),
      now: t.clock.now(),
    );
    return <String>[for (final DbRow r in await t.db.getAll(q.sql, q.params)) r['id']! as String];
  }

  Future<Set<String>> computed(String contactId) async => <String>{
    for (final PersonTagEntity x in await tags.personTags(contactId))
      if (x.isComputed) x.tag.ruleKey!,
  };

  test('computed tags follow the person\'s own rows', () async {
    expect(await computed('lead1'), <String>{
      ComputedTags.isLead,
      ComputedTags.wroteOnWhatsapp,
      ComputedTags.cameFromAd,
      ComputedTags.tempHot,
      ComputedTags.engEngaged,
      ComputedTags.hasWhatsapp,
      ComputedTags.waitingForReply,
    });
    // Review A item 14: "wrote on WhatsApp" never shows beside "no WhatsApp".
    expect(await computed('lead2'), <String>{
      ComputedTags.isLead,
      ComputedTags.directMessage,
      ComputedTags.tempWarm,
      ComputedTags.engReadsNoReply,
      ComputedTags.noWhatsapp,
    });
    expect(await computed('pat1'), <String>{
      ComputedTags.isPatient,
      ComputedTags.tempCold,
      ComputedTags.noVisit6m,
    });
    expect(await computed('pat2'), <String>{ComputedTags.isPatient});
    expect(await computed('pat3'), <String>{ComputedTags.isPatient});
    // Nothing was stored for them.
    expect(await t.db.getAll("SELECT id FROM contact_tags WHERE tag_id LIKE 'rule:%'"), isEmpty);
  });

  test('has all, has any, has none of stored tags', () async {
    expect(await ids(const TagFilter(all: <String>{'A', 'B'})), <String>['pat2']);
    expect(await ids(const TagFilter(any: <String>{'A', 'C'})), <String>['pat2', 'pat3', 'lead1']);
    expect(await ids(const TagFilter(none: <String>{'A'})), <String>['pat1', 'lead2', 'lead1']);
    expect(await ids(const TagFilter(all: <String>{'A'}, none: <String>{'B'})), <String>['pat3']);
    // A temporary tag past its end no longer counts, even before the server removes the row.
    expect(await ids(const TagFilter(any: <String>{'T'})), isEmpty);
  });

  test('Q13: has "wrote on WhatsApp", has none of "is patient" lists the leads', () async {
    final TagFilter q13 = TagFilter(
      all: <String>{ComputedTags.idOf(ComputedTags.wroteOnWhatsapp)},
      none: <String>{ComputedTags.idOf(ComputedTags.isPatient)},
    );
    // lead2 wrote, but its number is now "no WhatsApp": the two tags are exclusive (review A item 14).
    expect(await ids(q13), <String>['lead1']);
    expect(
      await ids(TagFilter(any: <String>{'B', ComputedTags.idOf(ComputedTags.noVisit6m)})),
      <String>['pat2', 'pat1'],
    );
  });

  test('Hottest first: hot, warm, cold, then people with no temperature', () async {
    final List<String> order = await ids(TagFilter.empty, sort: PatientSort.hottest);
    expect(order.take(3), <String>['lead1', 'lead2', 'pat1']);
    expect(order, hasLength(5));
  });
}
