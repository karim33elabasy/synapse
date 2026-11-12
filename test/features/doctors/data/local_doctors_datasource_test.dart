import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/catalog/data/datasources/local_catalog_datasource.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/doctors/data/datasources/local_doctors_datasource.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/test_database.dart';

/// The offline test for doctors (specs/003 T088): no network, a real local database.
void main() {
  late TestDatabase t;
  late LocalDoctorsDatasource doctors;
  late LocalCatalogDatasource catalog;
  late String deptId;
  late String itemId;
  const TemporaryIdentity identity = TemporaryIdentity();

  setUp(() async {
    t = await TestDatabase.open();
    final FakeClockService clock = FakeClockService(DateTime.utc(2026, 11, 12, 9));
    doctors = LocalDoctorsDatasource(db: t.db, identity: identity, clock: clock);
    catalog = LocalCatalogDatasource(db: t.db, identity: identity, clock: clock);
    final PresetCatalog preset = PresetCatalog.fromJson(
      jsonDecode(File('assets/presets/clinic_catalog.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    final PresetSpecialty dent = preset.specialties.firstWhere(
      (PresetSpecialty s) => s.key == 'dentistry',
    );
    final String key = dent.services.first.key;
    await catalog.applyPreset(
      specialties: <PresetSpecialty>[dent],
      chosenServiceKeys: <String, Set<String>>{
        'dentistry': <String>{key},
      },
      languageCode: 'ar',
    );
    deptId = DeterministicId.of(identity.orgId, 'dept:dentistry');
    itemId = DeterministicId.of(identity.orgId, 'svc:$key');
  });
  tearDown(() => t.dispose());

  Future<String> addDoctor({String name = 'Hala Samir', bool confirmed = false}) async {
    final Object r = await doctors.saveDoctor(
      SaveDoctorParams(
        name: name,
        departmentId: deptId,
        offersAllOfSpecialty: true,
        phoneInput: '01012345678',
        confirmedDuplicate: confirmed,
      ),
    );
    return r as String;
  }

  test('saving a new doctor creates exactly one regular schedule', () async {
    final String id = await addDoctor();
    final List<Map<String, Object?>> rows = await t.db.getAll(
      "SELECT id FROM doctor_schedules WHERE doctor_id = ? AND kind = 'regular'",
      <Object?>[id],
    );
    expect(rows, hasLength(1));
    expect(rows.single['id'], DeterministicId.of(identity.orgId, 'regular:$id'));
  });

  test('the phone is stored in E.164 form and the doctor is searchable by name', () async {
    final String id = await addDoctor();
    final DoctorEntity d = (await doctors.watchDoctor(id).first)!;
    expect(d.phone, '+201012345678');
    final List<DoctorEntity> found = await doctors.watchDoctors(query: 'hala').first;
    expect(found.map((DoctorEntity e) => e.id), contains(id));
  });

  test('a second doctor with the same name asks first; confirmed, it is saved', () async {
    await addDoctor();
    final Object warned = await doctors.saveDoctor(
      SaveDoctorParams(name: 'hala samir', departmentId: deptId, offersAllOfSpecialty: true),
    );
    expect(warned, isA<NameExistsWarning>());
    final String second = await addDoctor(confirmed: true);
    expect(second, isNotEmpty);
  });

  test('setting the same service rule twice keeps one row', () async {
    final String id = await addDoctor();
    await doctors.setServiceRule(doctorId: id, itemId: itemId, rule: OfferRule.exclude);
    await doctors.setServiceRule(doctorId: id, itemId: itemId, rule: OfferRule.exclude);
    final List<Map<String, Object?>> rows = await t.db.getAll(
      'SELECT id FROM doctor_services WHERE doctor_id = ? AND deleted_at IS NULL',
      <Object?>[id],
    );
    expect(rows, hasLength(1));
    expect(rows.single['id'], DeterministicId.of(identity.orgId, 'offer:$id:$itemId'));
  });

  test('removing a service rule soft-deletes it and the doctor no longer has it', () async {
    final String id = await addDoctor();
    await doctors.setServiceRule(doctorId: id, itemId: itemId, rule: OfferRule.include);
    await doctors.setServiceRule(doctorId: id, itemId: itemId, rule: null);
    final List<DoctorServiceRuleEntity> rules = await doctors.watchServiceRules(id).first;
    expect(rules, isEmpty);
  });

  test('a doctor price set twice keeps one item_prices row and two history rows', () async {
    final String id = await addDoctor();
    await catalog.setDoctorPrice(itemId: itemId, doctorId: id, newMinor: 15000);
    await catalog.setDoctorPrice(itemId: itemId, doctorId: id, newMinor: 17000);
    final List<Map<String, Object?>> prices = await t.db.getAll(
      'SELECT id, price_minor FROM item_prices WHERE item_id = ? AND doctor_id = ? AND deleted_at IS NULL',
      <Object?>[itemId, id],
    );
    expect(prices, hasLength(1));
    expect(prices.single['price_minor'], 17000);
    final List<Map<String, Object?>> history = await t.db.getAll(
      "SELECT id FROM price_changes WHERE item_id = ? AND scope = 'doctor' AND doctor_id = ?",
      <Object?>[itemId, id],
    );
    expect(history, hasLength(2));
  });

  test('turning a doctor off keeps the row and hides it from the default list', () async {
    final String id = await addDoctor();
    await doctors.setDoctorActive(id: id, active: false);
    expect(await doctors.watchDoctors().first, isEmpty);
    final List<DoctorEntity> all = await doctors.watchDoctors(includeInactive: true).first;
    expect(all.single.isActive, isFalse);
  });

  test('the writes are queued for upload', () async {
    final String id = await addDoctor();
    await doctors.setServiceRule(doctorId: id, itemId: itemId, rule: OfferRule.include);
    final List<Map<String, Object?>> queued = await t.db.getAll(
      'SELECT COUNT(*) AS n FROM ps_crud',
    );
    expect((queued.single['n'] as int) > 0, isTrue);
  });
}
