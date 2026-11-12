import 'package:equatable/equatable.dart';

/// Which clinic, branch and device code this PC has.
class DeviceRegistrationEntity extends Equatable {
  const DeviceRegistrationEntity({
    required this.orgId,
    required this.branchId,
    required this.branchCode,
    required this.deviceId,
    required this.deviceCode,
    required this.deviceName,
    required this.registeredAt,
    this.orgName = '',
    this.branchName = '',
  });

  final String orgId;
  final String branchId;
  final String branchCode;
  final String deviceId;
  final String deviceCode;
  final String deviceName;
  final DateTime registeredAt;

  /// Names copied at registration (empty if they could not be read then).
  final String orgName;
  final String branchName;

  @override
  List<Object?> get props => <Object?>[
    orgId,
    branchId,
    branchCode,
    deviceId,
    deviceCode,
    deviceName,
    registeredAt,
    orgName,
    branchName,
  ];
}
