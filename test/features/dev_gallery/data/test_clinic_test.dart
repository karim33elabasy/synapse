import 'dart:convert';
import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/data/server_time_service.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/billing/data/datasources/local_billing_datasource.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/cash/data/datasources/local_cash_datasource.dart';
import 'package:synapse/features/catalog/data/datasources/local_catalog_datasource.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/repo/preset_repo.dart';
import 'package:synapse/features/dev_gallery/data/datasources/test_clinic_datasource.dart';
import 'package:synapse/features/dev_gallery/domain/test_clinic_result.dart';
import 'package:synapse/features/doctors/data/datasources/local_doctors_datasource.dart';
import 'package:synapse/features/queue/data/datasources/local_queue_datasource.dart';

import '../../../helpers/sandbox_clinic.dart';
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
    await markSandboxClinic(t.db);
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
      cash: LocalCashDatasource(
        db: t.db,
        identity: id,
        clock: t.clock,
        serverTime: ServerTimeService(db: t.db),
      ),
    );
    final TestClinicResult r = await fill.fill();
    expect(r.services, greaterThan(0));
    expect(r.doctors, 4);
    expect(r.patients, greaterThan(10));
    expect(r.bookings, greaterThan(10));
    expect(r.tickets, greaterThan(0));
    expect(r.invoices, greaterThan(0));
    // Money in every shape: visits for every doctor, card and wallet, credit, discounts, refunds.
    expect(r.visits, greaterThanOrEqualTo(r.doctors));
    expect(r.diagnoses, greaterThan(0));
    final List<Map<String, Object?>> doctorsWithVisits = await t.db.getAll(
      'SELECT DISTINCT doctor_id FROM visits',
    );
    expect(doctorsWithVisits, hasLength(r.doctors));
    final List<Map<String, Object?>> kinds = await t.db.getAll(
      'SELECT DISTINCT m.kind FROM payments p JOIN payment_methods m ON m.id = p.payment_method_id '
      "WHERE p.kind = 'payment'",
    );
    expect(
      kinds.map((Map<String, Object?> k) => k['kind']),
      containsAll(<String>['cash', 'card', 'wallet']),
    );
    final List<Map<String, Object?>> payKinds = await t.db.getAll(
      'SELECT DISTINCT kind FROM payments',
    );
    expect(
      payKinds.map((Map<String, Object?> k) => k['kind']),
      containsAll(<String>['payment', 'deposit', 'credit_use', 'refund']),
    );
    final List<Map<String, Object?>> discounted = await t.db.getAll(
      'SELECT id FROM invoices WHERE line_discount_minor > 0 OR invoice_discount_minor > 0',
    );
    expect(discounted, isNotEmpty);
    expect(r.transfers, 4);
    final List<Map<String, Object?>> missingPrice = await t.db.getAll(
      "SELECT id FROM catalog_items WHERE kind = 'service' AND default_price_minor IS NULL",
    );
    expect(missingPrice, isEmpty);
    await t.dispose();
  });
}
