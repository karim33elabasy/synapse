import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/data/datasources/local_catalog_datasource.dart';
import 'package:synapse/features/catalog/data/models/service_model.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/domain/rules/bulk_plan.dart';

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

  group('prices (T071)', () {
    Future<String> seedService(String key, {int? price}) async {
      final PresetSpecialty dent = spec('dentistry');
      final PresetService svc = dent.services.firstWhere((PresetService p) => p.key == key);
      await ds.applyPreset(
        specialties: <PresetSpecialty>[dent],
        chosenServiceKeys: <String, Set<String>>{
          'dentistry': <String>{svc.key},
        },
        languageCode: 'ar',
      );
      final List<DbRow> rows = await t.db.getAll(
        'SELECT id FROM catalog_items WHERE preset_key = ?',
        <Object?>[svc.key],
      );
      final String id = rows.single['id']! as String;
      if (price != null) {
        await t.db.writeTransaction((DbTransaction tx) async {
          await tx.update('catalog_items', id, <String, Object?>{'default_price_minor': price});
        });
      }
      return id;
    }

    List<BulkRow> planFor(List<ServiceEntity> services, double percent) => BulkChangePlan.build(
      services: services,
      percent: percent,
      step: RoundingStep.none,
    ).getOrElse(() => fail('plan'));

    Future<ServiceEntity> readService(String id) async {
      final List<DbRow> r = await t.db.getAll('SELECT * FROM catalog_items WHERE id = ?', <Object?>[
        id,
      ]);
      return ServiceModel.fromRow(r.single);
    }

    test('setting the clinic price writes the price and one history row', () async {
      final String id = await seedService('dentistry.scaling');
      await ds.setClinicPrice(itemId: id, newMinor: 25000, note: 'first price');
      final List<DbRow> row = await t.db.getAll(
        'SELECT default_price_minor FROM catalog_items WHERE id = ?',
        <Object?>[id],
      );
      expect(row.single['default_price_minor'], 25000);
      final List<DbRow> history = await t.db.getAll(
        'SELECT * FROM price_changes WHERE item_id = ?',
        <Object?>[id],
      );
      expect(history, hasLength(1));
      expect(history.single['new_minor'], 25000);
      expect(history.single['old_minor'], isNull);
      expect(history.single['note'], 'first price');
    });

    test('a bulk change on three services writes three history rows with one bulk id', () async {
      final List<String> ids = <String>[
        await seedService('dentistry.scaling', price: 20000),
        await seedService('dentistry.examination', price: 10000),
        await seedService('dentistry.xray', price: 5000),
      ];
      final List<BulkRow> rows = <BulkRow>[
        for (final String id in ids) ...planFor(<ServiceEntity>[await readService(id)], 10),
      ];
      await ds.applyBulkChange(rows: rows, note: 'May prices');
      final List<DbRow> history = await t.db.getAll('SELECT bulk_id FROM price_changes');
      expect(history, hasLength(3));
      expect(history.map((DbRow h) => h['bulk_id']).toSet(), hasLength(1));
      expect(history.first['bulk_id'], isNotNull);
    });

    test('a failing write inside a bulk change leaves every price unchanged', () async {
      final String a = await seedService('dentistry.scaling', price: 20000);
      final String b = await seedService('dentistry.examination', price: 10000);
      final List<BulkRow> rows = <BulkRow>[
        ...planFor(<ServiceEntity>[await readService(a)], 10),
        ...planFor(<ServiceEntity>[await readService(b)], 10),
      ];
      // The clock fails on the second row: the first row's price write must be rolled back too.
      final LocalCatalogDatasource failing = LocalCatalogDatasource(
        db: t.db,
        identity: const TemporaryIdentity(),
        clock: _FailOnSecondCall(),
      );
      await expectLater(
        failing.applyBulkChange(rows: rows, note: 'x'),
        throwsA(isA<StorageException>()),
      );
      final List<DbRow> pa = await t.db.getAll(
        'SELECT default_price_minor FROM catalog_items WHERE id = ?',
        <Object?>[a],
      );
      final List<DbRow> pb = await t.db.getAll(
        'SELECT default_price_minor FROM catalog_items WHERE id = ?',
        <Object?>[b],
      );
      expect(pa.single['default_price_minor'], 20000);
      expect(pb.single['default_price_minor'], 10000);
      expect(await t.db.getAll('SELECT id FROM price_changes'), isEmpty);
    });
  });

  group('services and specialties (T077-T078)', () {
    Future<String> makeDept(String name) => ds.saveDepartment(
      params: SaveDepartmentParams(
        name: name,
        nameI18n: <String, String>{'en': name},
        colorIndex: 2,
      ),
    );

    SaveServiceParams svc(String dept, String name, {String? id, bool confirmed = false}) =>
        SaveServiceParams(
          id: id,
          departmentId: dept,
          serviceType: ServiceType.procedure,
          name: name,
          nameI18n: <String, String>{'en': name},
          durationMin: 30,
          confirmedDuplicate: confirmed,
        );

    test(
      'a new service is saved, and a second one with the same name waits for confirmation',
      () async {
        final String dept = await makeDept('Surgery');
        final Object first = await ds.saveService(params: svc(dept, 'Extraction'));
        expect(first, isA<String>());
        final Object dup = await ds.saveService(params: svc(dept, 'EXTRACTION'));
        expect(dup, isA<NameExistsWarning>(), reason: 'the same name in the specialty asks first');
        final Object confirmed = await ds.saveService(
          params: svc(dept, 'EXTRACTION', confirmed: true),
        );
        expect(confirmed, isA<String>());
        expect(
          await t.db.getAll('SELECT id FROM catalog_items WHERE department_id = ?', <Object?>[
            dept,
          ]),
          hasLength(2),
        );
      },
    );

    test('changing a service writes the changed column, and its audit row is queued', () async {
      final String dept = await makeDept('Clinic work');
      final String id = (await ds.saveService(params: svc(dept, 'Check-up'))) as String;
      await ds.saveService(
        params: SaveServiceParams(
          id: id,
          departmentId: dept,
          serviceType: ServiceType.procedure,
          name: 'Check-up',
          nameI18n: const <String, String>{'en': 'Check-up'},
          durationMin: 45,
        ),
      );
      final List<DbRow> rows = await t.db.getAll(
        'SELECT duration_min FROM catalog_items WHERE id = ?',
        <Object?>[id],
      );
      expect(rows.single['duration_min'], 45);
      final List<DbRow> audit = await t.db.getAll(
        "SELECT data FROM ps_crud WHERE data LIKE '%item_changed%' AND data LIKE '%duration_min%'",
      );
      expect(audit, isNotEmpty);
    });

    test(
      'a specialty with a service working in it cannot be turned off; the counts are given',
      () async {
        final String dept = await makeDept('Imaging');
        await ds.saveService(params: svc(dept, 'X-ray'));
        final ({int doctors, int services}) left = await ds.setDepartmentActive(
          id: dept,
          active: false,
        );
        expect(left.services, 1);
        expect(left.doctors, 0);
        final List<DbRow> still = await t.db.getAll(
          'SELECT is_active FROM departments WHERE id = ?',
          <Object?>[dept],
        );
        expect(still.single['is_active'], 1, reason: 'nothing changed');
      },
    );

    test('once its services are turned off the specialty can be turned off', () async {
      final String dept = await makeDept('Lab');
      final String id = (await ds.saveService(params: svc(dept, 'Blood test'))) as String;
      await ds.setServiceActive(id: id, active: false);
      final ({int doctors, int services}) left = await ds.setDepartmentActive(
        id: dept,
        active: false,
      );
      expect(left.services, 0);
      final List<DbRow> row = await t.db.getAll(
        'SELECT is_active FROM departments WHERE id = ?',
        <Object?>[dept],
      );
      expect(row.single['is_active'], 0);
    });

    test('a turned-off specialty can be turned back on', () async {
      final String dept = await makeDept('Physio');
      await ds.setDepartmentActive(id: dept, active: false);
      await ds.setDepartmentActive(id: dept, active: true);
      final List<DbRow> row = await t.db.getAll(
        'SELECT is_active FROM departments WHERE id = ?',
        <Object?>[dept],
      );
      expect(row.single['is_active'], 1);
      final List<Object> departments = await ds.watchDepartments().first;
      expect(departments, hasLength(1), reason: 'turned-off specialties are listed too');
    });

    test('a new service with a price writes a price history row (FR-020)', () async {
      final String dept = await makeDept('Optics');
      final String id =
          (await ds.saveService(
                params: SaveServiceParams(
                  departmentId: dept,
                  serviceType: ServiceType.procedure,
                  name: 'Eye test',
                  nameI18n: const <String, String>{'en': 'Eye test'},
                  durationMin: 20,
                  price: const Money(15000, CurrencyCode('EGP', 2)),
                ),
              ))
              as String;
      final List<DbRow> row = await t.db.getAll(
        'SELECT default_price_minor FROM catalog_items WHERE id = ?',
        <Object?>[id],
      );
      expect(row.single['default_price_minor'], 15000);
      final List<DbRow> history = await t.db.getAll(
        'SELECT * FROM price_changes WHERE item_id = ?',
        <Object?>[id],
      );
      expect(history, hasLength(1));
      expect(history.single['old_minor'], isNull);
      expect(history.single['new_minor'], 15000);
    });

    test('a search with % or _ matches them literally', () async {
      final String dept = await makeDept('Dental');
      await ds.saveService(params: svc(dept, 'Cleaning'));
      expect(await ds.watchServices(query: '%').first, isEmpty);
      expect(await ds.watchServices(query: '_').first, isEmpty);
      expect(await ds.watchServices(query: 'clean').first, hasLength(1));
    });

    test('services of a turned-off specialty are not counted as needing a price', () async {
      final String dept = await makeDept('Skin');
      final String id = (await ds.saveService(params: svc(dept, 'Peel'))) as String;
      expect(await ds.watchNeedingPriceCount().first, 1);
      await ds.setServiceActive(id: id, active: false);
      await ds.setServiceActive(id: id, active: true);
      await t.db.writeTransaction((DbTransaction tx) async {
        await tx.update('departments', dept, <String, Object?>{'is_active': 0});
      });
      expect(await ds.watchNeedingPriceCount().first, 0);
    });

    test('saving a specialty without changes writes no audit row', () async {
      final String dept = await makeDept('ENT');
      final int before = (await t.db.getAll(
        "SELECT 1 FROM ps_crud WHERE data LIKE '%department_changed%'",
      )).length;
      await ds.saveDepartment(
        params: SaveDepartmentParams(
          id: dept,
          name: 'ENT',
          nameI18n: const <String, String>{'en': 'ENT'},
          colorIndex: 2,
        ),
      );
      final int after = (await t.db.getAll(
        "SELECT 1 FROM ps_crud WHERE data LIKE '%department_changed%'",
      )).length;
      expect(after, before);
    });

    test('applying a preset reuses a hand-made specialty with the same name', () async {
      final PresetSpecialty dent = spec('dentistry');
      final String own = await makeDept(dent.names['en']!);
      await ds.setDepartmentActive(id: own, active: false);
      await ds.applyPreset(
        specialties: <PresetSpecialty>[dent],
        chosenServiceKeys: <String, Set<String>>{
          'dentistry': <String>{dent.services.first.key},
        },
        languageCode: 'en',
      );
      final List<DbRow> depts = await t.db.getAll('SELECT id, is_active FROM departments');
      expect(depts, hasLength(1));
      expect(depts.single['id'], own);
      expect(depts.single['is_active'], 1, reason: 'adding services turns it back on');
      final List<DbRow> items = await t.db.getAll('SELECT department_id FROM catalog_items');
      expect(items.single['department_id'], own);
    });
  });
}

class _FailOnSecondCall implements ClockService {
  int _calls = 0;

  @override
  DateTime now() {
    _calls++;
    if (_calls >= 2) {
      throw StateError('the write of the second row failed');
    }
    return DateTime.utc(2026, 11, 12, 9);
  }
}
