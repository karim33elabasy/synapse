/// The one row that says which clinic, branch and device code this PC has.
abstract class DeviceRegistrationCols {
  static const String orgId = 'org_id';
  static const String branchId = 'branch_id';
  static const String branchCode = 'branch_code';
  static const String deviceId = 'device_id';
  static const String deviceCode = 'device_code';
  static const String deviceName = 'device_name';
  static const String registeredAt = 'registered_at';

  /// Names copied at registration so the top bar can show them before the first sync.
  static const String orgName = 'org_name';
  static const String branchName = 'branch_name';
}
