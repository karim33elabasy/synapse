import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/features/catalog/data/datasources/local_catalog_datasource.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/test_database.dart';

/// The offline test for the catalog (specs/003 T057): no network, a real local database.
PresetCatalog _preset() {
  final String raw = File('assets/presets/clinic_catalog.json').readAsStringSync();
  return PresetCatalog.fromJson((jsonDecode(raw) as Map<String, dynamic>));
}

void main() {
  late TestDatabase t;
  late LocalCatalogDatasource ds;

  setUp(() async {
    t = await TestDatabase.open();
    ds = LocalCatalogDatasource(
      db: t.db,
      identity: const TemporaryIdentity(),
      clock: FakeClockService(DateTime.utc(2026, 11, 12, 9)),
    );
  });
  tearDown(() => t.dispose());

  final PresetCatalog preset = _preset();
  PresetSpecialty spec(String key) =>
      preset.specialties.firstWhere((PresetSpecialty s) => s.key == key);

  test('applying a preset writes the departments and services with their search text', () async {
    final PresetSpecialty dent = spec('dentistry');
    final Set<String> chosen = dent.services.take(5).map((PresetService s) => s.key).toSet();
    await ds.applyPreset(
      specialties: <PresetSpecialty>[dent],
      chosenServiceKeys: <String, Set<String>>{'dentistry': chosen},
      languageCode: 'ar',
    );
    final List<Map<String, Object?>> depts = await t.db.getAll('SELECT * FROM departments');
    final List<Map<String, Object?>> svcs = await t.db.getAll('SELECT * FROM catalog_items');
    expect(depts, hasLength(1));
    expect(svcs, hasLength(5));
    expect(svcs.every((Map<String, Object?> r) => (r['search_text'] as String).isNotEmpty), isTrue);
    expect(
      svcs.every((Map<String, Object?> r) => r['default_price_minor'] == null),
      isTrue,
      reason: 'a service from the preset needs a price',
    );
  });

  test('applying the same preset again adds nothing', () async {
    final PresetSpecialty dent = spec('dentistry');
    final Map<String, Set<String>> chosen = <String, Set<String>>{
      'dentistry': dent.services.map((PresetService s) => s.key).toSet(),
    };
    await ds.applyPreset(
      specialties: <PresetSpecialty>[dent],
      chosenServiceKeys: chosen,
      languageCode: 'ar',
    );
    final int first = (await t.db.getAll('SELECT id FROM catalog_items')).length;
    await ds.applyPreset(
      specialties: <PresetSpecialty>[dent],
      chosenServiceKeys: chosen,
      languageCode: 'ar',
    );
    expect((await t.db.getAll('SELECT id FROM catalog_items')).length, first);
    expect((await t.db.getAll('SELECT id FROM departments')), hasLength(1));
  });

  test('the rows are in the local upload queue, and one audit row records the change', () async {
    final PresetSpecialty derm = spec('dermatology');
    await ds.applyPreset(
      specialties: <PresetSpecialty>[derm],
      chosenServiceKeys: <String, Set<String>>{
        'dermatology': derm.services.take(3).map((PresetService s) => s.key).toSet(),
      },
      languageCode: 'en',
    );
    expect((await t.db.getAll('SELECT 1 FROM ps_crud')).isNotEmpty, isTrue);
    // audit_log is insert-only on the PC: the row is read from the upload queue, not from the table.
    final List<Map<String, Object?>> audit = await t.db.getAll(
      "SELECT data FROM ps_crud WHERE data LIKE '%audit_log%' AND data LIKE '%department_changed%'",
    );
    expect(audit, hasLength(1));
  });

  test('a clinic that already has a service of the same name does not get it twice', () async {
    final PresetSpecialty dent = spec('dentistry');
    await ds.applyPreset(
      specialties: <PresetSpecialty>[dent],
      chosenServiceKeys: <String, Set<String>>{
        'dentistry': <String>{dent.services.first.key},
      },
      languageCode: 'ar',
    );
    // A second preset key with the same Arabic name: the merge sees it and skips it.
    final PresetSpecialty copy = PresetSpecialty(
      key: 'dentistry',
      names: dent.names,
      colorIndex: dent.colorIndex,
      reviewed: false,
      services: <PresetService>[
        PresetService(
          key: 'dentistry.renamed_scaling',
          names: <String, String>{'ar': dent.services.first.names['ar']!},
          serviceType: 'procedure',
          durationMin: 45,
        ),
      ],
    );
    await ds.applyPreset(
      specialties: <PresetSpecialty>[copy],
      chosenServiceKeys: <String, Set<String>>{
        'dentistry': <String>{'dentistry.renamed_scaling'},
      },
      languageCode: 'ar',
    );
    expect(await t.db.getAll('SELECT id FROM catalog_items'), hasLength(1));
  });
}
