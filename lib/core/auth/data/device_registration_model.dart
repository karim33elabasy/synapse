import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/device_registration_cols.dart';

/// Row conversion for the local-only `device_registration` table.
class DeviceRegistrationModel extends DeviceRegistrationEntity {
  const DeviceRegistrationModel({
    required super.orgId,
    required super.branchId,
    required super.branchCode,
    required super.deviceId,
    required super.deviceCode,
    required super.deviceName,
    required super.registeredAt,
    super.orgName,
    super.branchName,
  });

  factory DeviceRegistrationModel.fromRow(DbRow row) {
    return DeviceRegistrationModel(
      orgId: row[DeviceRegistrationCols.orgId]! as String,
      branchId: row[DeviceRegistrationCols.branchId]! as String,
      branchCode: row[DeviceRegistrationCols.branchCode]! as String,
      deviceId: row[DeviceRegistrationCols.deviceId]! as String,
      deviceCode: row[DeviceRegistrationCols.deviceCode]! as String,
      deviceName: row[DeviceRegistrationCols.deviceName]! as String,
      registeredAt: DateTime.parse(row[DeviceRegistrationCols.registeredAt]! as String),
      orgName: (row[DeviceRegistrationCols.orgName] as String?) ?? '',
      branchName: (row[DeviceRegistrationCols.branchName] as String?) ?? '',
    );
  }

  factory DeviceRegistrationModel.fromEntity(DeviceRegistrationEntity e) {
    return DeviceRegistrationModel(
      orgId: e.orgId,
      branchId: e.branchId,
      branchCode: e.branchCode,
      deviceId: e.deviceId,
      deviceCode: e.deviceCode,
      deviceName: e.deviceName,
      registeredAt: e.registeredAt,
      orgName: e.orgName,
      branchName: e.branchName,
    );
  }

  /// The row to store. The row id is the device id (there is only ever one row).
  DbRow toRow() => <String, Object?>{
    CommonCols.id: deviceId,
    DeviceRegistrationCols.orgId: orgId,
    DeviceRegistrationCols.branchId: branchId,
    DeviceRegistrationCols.branchCode: branchCode,
    DeviceRegistrationCols.deviceId: deviceId,
    DeviceRegistrationCols.deviceCode: deviceCode,
    DeviceRegistrationCols.deviceName: deviceName,
    DeviceRegistrationCols.registeredAt: registeredAt.toUtc().toIso8601String(),
    DeviceRegistrationCols.orgName: orgName,
    DeviceRegistrationCols.branchName: branchName,
  };
}
