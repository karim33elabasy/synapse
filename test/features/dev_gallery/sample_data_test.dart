import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/features/dev_gallery/data/datasources/sample_data_datasource.dart';

import '../../helpers/patients_harness.dart';

void main() {
  late PatientsHarness h;
  late LocalSampleDataDatasource ds;

  setUp(() async {
    DevTools.debugOverride = true;
    h = await PatientsHarness.open();
    ds = LocalSampleDataDatasource(db: h.t.db);
  });
  tearDown(() async {
    DevTools.debugOverride = null;
    await h.dispose();
  });

  test('loads the requested number with SMP- codes, import source and a search column', () async {
    expect(await ds.load(count: 1200), 1200);
    final List<DbRow> rows = await h.t.db.getAll('SELECT * FROM ${Tables.contacts}');
    expect(rows.length, 1200);
    expect(rows.every((DbRow r) => (r['code']! as String).startsWith('SMP-')), isTrue);
    expect(rows.every((DbRow r) => r['source'] == 'import'), isTrue);
    expect(rows.every((DbRow r) => (r['search_text']! as String).isNotEmpty), isTrue);
    final Set<String> codes = rows.map((DbRow r) => r['code']! as String).toSet();
    expect(codes.length, 1200);
    expect(rows.any((DbRow r) => RegExp('[؀-ۿ]').hasMatch(r['full_name']! as String)), isTrue);
    expect(
      rows.any((DbRow r) => RegExp('^[A-Za-z ]+\$').hasMatch(r['full_name']! as String)),
      isTrue,
    );
  });

  test('clearing removes only sample patients and leaves a real one untouched', () async {
    await h.add('Real Patient', '01012345678');
    await ds.load(count: 300);
    expect(await ds.clear(), 300);
    final List<DbRow> left = await h.t.db.getAll('SELECT full_name FROM ${Tables.contacts}');
    expect(left.single['full_name'], 'Real Patient');
  });

  test('deleting is refused when dev tools are off', () async {
    DevTools.debugOverride = false;
    await expectLater(ds.clear(), throwsA(anything));
  });
}
