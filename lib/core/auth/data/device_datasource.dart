import 'package:synapse/core/auth/data/device_registration_model.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';

/// The PC's own record of which clinic, branch and device code it has.
abstract class MainDeviceDatasource {
  Stream<DeviceRegistrationModel?> watchRegistration();

  Future<bool> hasPracticeData();

  /// Drops every synced row and waiting upload and empties the numbering counters, so no
  /// practice data and no placeholder id can reach the server (research R15).
  Future<void> clearPracticeData();

  /// Stores the registration, replacing any earlier one.
  Future<void> storeRegistration(DeviceRegistrationModel registration);

  /// Forgets which clinic this PC belongs to (the clinic was deleted on the server): the PC is
  /// unregistered again and shows only the sign-in screen.
  Future<void> clearRegistration();
}

class LocalDeviceDatasource implements MainDeviceDatasource {
  const LocalDeviceDatasource({required this.db});

  final AppDatabase db;

  @override
  Stream<DeviceRegistrationModel?> watchRegistration() {
    return db.watch('SELECT * FROM ${Tables.deviceRegistration} LIMIT 1').map((List<DbRow> rows) {
      return rows.isEmpty ? null : DeviceRegistrationModel.fromRow(rows.first);
    });
  }

  @override
  Future<bool> hasPracticeData() async {
    final DbRow? row = await db.getOptional('SELECT 1 AS found FROM ${Tables.contacts} LIMIT 1');
    return row != null;
  }

  @override
  Future<void> clearPracticeData() async {
    await db.clearSyncedData();
    await db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM ${Tables.localCounters}');
    });
  }

  @override
  Future<void> storeRegistration(DeviceRegistrationModel registration) {
    final DbRow row = registration.toRow();
    final List<String> cols = row.keys.toList();
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM ${Tables.deviceRegistration}');
      await tx.executeLocal(
        'INSERT INTO ${Tables.deviceRegistration} (${cols.join(', ')}) '
        'VALUES (${List<String>.filled(cols.length, '?').join(', ')})',
        cols.map((String c) => row[c]).toList(),
      );
    });
  }

  @override
  Future<void> clearRegistration() {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM ${Tables.deviceRegistration}');
    });
  }
}
