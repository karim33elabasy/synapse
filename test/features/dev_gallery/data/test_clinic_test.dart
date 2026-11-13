import 'dart:convert';
import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/billing/data/datasources/local_billing_datasource.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/catalog/data/datasources/local_catalog_datasource.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/repo/preset_repo.dart';
import 'package:synapse/features/dev_gallery/data/datasources/test_clinic_datasource.dart';
import 'package:synapse/features/dev_gallery/domain/test_clinic_result.dart';
import 'package:synapse/features/doctors/data/datasources/local_doctors_datasource.dart';
import 'package:synapse/features/queue/data/datasources/local_queue_datasource.dart';

import '../../../helpers/test_database.dart';

class _Presets implements PresetRepo {
  @override
  Future<Either<Failure, PresetCatalog>> loadPreset() async => Right<Failure, PresetCatalog>(
    PresetCatalog.fromJson(
      jsonDecode(File('assets/presets/clinic_catalog.json').readAsStringSync())
          as Map<String, dynamic>,
    ),
  );
}

/// "Fill a test clinic" on a real local database (development tools).
void main() {
  test('fills services, doctors, patients, bookings and a queue', () async {
    final TestDatabase t = await TestDatabase.open();
    const TemporaryIdentity id = TemporaryIdentity();
    final TestClinicDatasource fill = TestClinicDatasource(
      db: t.db,
      identity: id,
      clock: t.clock,
      presets: _Presets(),
      catalog: LocalCatalogDatasource(db: t.db, identity: id, clock: t.clock),
      doctors: LocalDoctorsDatasource(db: t.db, identity: id, clock: t.clock),
      booking: LocalBookingDatasource(db: t.db, identity: id, clock: t.clock),
      queue: LocalQueueDatasource(
        db: t.db,
        identity: id,
        clock: t.clock,
        numbering: NumberingService(db: t.db, identity: id),
      ),
      billing: LocalBillingDatasource(
        db: t.db,
        identity: id,
        clock: t.clock,
        numbering: NumberingService(db: t.db, identity: id),
      ),
    );
    final TestClinicResult r = await fill.fill();
    expect(r.services, greaterThan(0));
    expect(r.doctors, 4);
    expect(r.patients, greaterThan(10));
    expect(r.bookings, greaterThan(10));
    expect(r.tickets, greaterThan(0));
    expect(r.invoices, greaterThan(0));
    final List<Map<String, Object?>> missingPrice = await t.db.getAll(
      "SELECT id FROM catalog_items WHERE kind = 'service' AND default_price_minor IS NULL",
    );
    expect(missingPrice, isEmpty);
    await t.dispose();
  });
}
