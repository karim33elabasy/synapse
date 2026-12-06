import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/features/dev_gallery/data/datasources/sample_data_datasource.dart';
import 'package:synapse/features/patients/data/datasources/patient_filter_sql.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/tags/domain/entities/computed_tags.dart';
import 'package:synapse/features/tags/domain/entities/tag_filter.dart';

import '../../helpers/sandbox_clinic.dart';
import '../../helpers/test_database.dart';
import 'tags_test_seed.dart';

/// SC-006: filtering 50,000 people by three tags returns in under one second. The gallery's
/// sample-data tool makes the people; three tags are spread over them (about 1.1 tags each), and
/// each filter is the patients list's own query (first page and the total count).
void main() {
  test('50,000 people x 3 tags: has all / any / none answer in under a second', () async {
    DevTools.debugOverride = true;
    final TestDatabase t = await TestDatabase.open();
    await markSandboxClinic(t.db);
    final Stopwatch load = Stopwatch()..start();
    await LocalSampleDataDatasource(db: t.db).load(count: 50000);
    final TagsSeed s = TagsSeed(t.db);
    for (final String id in <String>['A', 'B', 'C']) {
      await s.tag(id, name: 'Tag $id');
    }
    await t.db.writeTransaction((DbTransaction tx) async {
      // A on every 2nd person, B on every 3rd, C on every 5th; temperatures spread too.
      for (final (String tag, int every) in <(String, int)>[('A', 2), ('B', 3), ('C', 5)]) {
        await tx.executeLocal(
          'INSERT INTO contact_tags (id, contact_id, tag_id, added_by_kind, added_at) '
          "SELECT id || '-$tag', id, '$tag', 'member', '2026-11-01T00:00:00Z' FROM "
          '(SELECT id, ROW_NUMBER() OVER (ORDER BY id) AS n FROM contacts) WHERE n % $every = 0',
        );
      }
    });
    load.stop();
    final int links =
        ((await t.db.getOptional('SELECT COUNT(*) AS n FROM contact_tags'))!['n']! as num).toInt();

    final Map<String, (TagFilter, String, PatientSort)> cases =
        <String, (TagFilter, String, PatientSort)>{
          'has all A,B': (const TagFilter(all: <String>{'A', 'B'}), '', PatientSort.recent),
          'has any A,B,C': (const TagFilter(any: <String>{'A', 'B', 'C'}), '', PatientSort.recent),
          'has none A,B,C': (
            const TagFilter(none: <String>{'A', 'B', 'C'}),
            '',
            PatientSort.recent,
          ),
          'all A + any B,C + none of 3rd': (
            const TagFilter(all: <String>{'A'}, any: <String>{'B', 'C'}, none: <String>{'X'}),
            '',
            PatientSort.recent,
          ),
          'all A,B,C, hottest first': (
            const TagFilter(all: <String>{'A', 'B', 'C'}),
            '',
            PatientSort.hottest,
          ),
          'has A + name "ahmed"': (const TagFilter(all: <String>{'A'}), 'ahmed', PatientSort.name),
          'Q13 computed (wrote, not patient)': (
            TagFilter(
              all: <String>{ComputedTags.idOf(ComputedTags.wroteOnWhatsapp)},
              none: <String>{ComputedTags.idOf(ComputedTags.isPatient)},
            ),
            '',
            PatientSort.recent,
          ),
        };
    int worst = 0;
    for (final MapEntry<String, (TagFilter, String, PatientSort)> c in cases.entries) {
      final BuiltQuery q = PatientFilterSql.build(
        filter: PatientFilter(tags: c.value.$1),
        normalizedQuery: c.value.$2,
        sort: c.value.$3,
        limit: 50,
        today: DateTime(2026, 11, 11),
        now: t.clock.now(),
      );
      final Stopwatch sw = Stopwatch()..start();
      final List<DbRow> rows = await t.db.getAll(q.sql, q.params);
      sw.stop();
      worst = worst < sw.elapsedMilliseconds ? sw.elapsedMilliseconds : worst;
      // ignore: avoid_print
      print(
        '${c.key}: ${sw.elapsedMilliseconds} ms, '
        '${rows.isEmpty ? 0 : rows.first['total']} matches',
      );
    }
    // ignore: avoid_print
    print(
      '50,000 people, $links tag rows, loaded in ${load.elapsedMilliseconds} ms; worst $worst ms',
    );
    expect(links, greaterThan(50000));
    expect(worst, lessThan(1000));
    DevTools.debugOverride = null;
    await t.dispose();
  }, timeout: const Timeout(Duration(minutes: 10)));
}
