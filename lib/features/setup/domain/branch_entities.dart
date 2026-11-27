import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/setup_branches_strings.dart';

/// A PC registered in a branch: its letter, its name and when the server last heard from it.
class BranchDevice extends Equatable {
  const BranchDevice({required this.id, required this.code, required this.name, this.lastSeenAt});

  final String id;

  /// The PC's letter in the branch ("A", "B", …).
  final String code;
  final String name;
  final DateTime? lastSeenAt;

  BranchDevice copyWith({String? code, String? name, DateTime? lastSeenAt}) => BranchDevice(
    id: id,
    code: code ?? this.code,
    name: name ?? this.name,
    lastSeenAt: lastSeenAt ?? this.lastSeenAt,
  );

  @override
  List<Object?> get props => <Object?>[id, code, name, lastSeenAt];
}

/// A branch of the clinic with its PCs and the doctors who work there (setup page 2).
class BranchInfo extends Equatable {
  const BranchInfo({
    required this.id,
    required this.name,
    required this.code,
    required this.isActive,
    this.address = '',
    this.phone = '',
    this.codeLockedAt,
    this.country,
    this.devices = const <BranchDevice>[],
    this.doctorNames = const <String>[],
  });

  final String id;
  final String name;
  final String code;
  final bool isActive;
  final String address;
  final String phone;

  /// ISO country (phase 3): the phone field's default; null = the clinic's country.
  final String? country;

  /// Set once a numbered row (ticket, invoice, payment, patient) exists in the branch.
  final DateTime? codeLockedAt;
  final List<BranchDevice> devices;

  /// Active doctors with working hours in this branch, by name.
  final List<String> doctorNames;

  bool get codeLocked => codeLockedAt != null;

  BranchInfo copyWith({
    String? name,
    String? code,
    bool? isActive,
    String? address,
    String? phone,
    DateTime? codeLockedAt,
    List<BranchDevice>? devices,
    List<String>? doctorNames,
  }) => BranchInfo(
    id: id,
    name: name ?? this.name,
    code: code ?? this.code,
    isActive: isActive ?? this.isActive,
    address: address ?? this.address,
    phone: phone ?? this.phone,
    country: country,
    codeLockedAt: codeLockedAt ?? this.codeLockedAt,
    devices: devices ?? this.devices,
    doctorNames: doctorNames ?? this.doctorNames,
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    name,
    code,
    isActive,
    address,
    phone,
    codeLockedAt,
    devices,
    doctorNames,
  ];
}

enum BranchAction { add, edit, setActive }

/// One `manage_branch` call. For [BranchAction.add] [branchId] is null; for
/// [BranchAction.setActive] only [branchId] and [active] are used.
class ManageBranchParams extends Equatable {
  const ManageBranchParams({
    required this.action,
    this.branchId,
    this.name = '',
    this.code = '',
    this.address = '',
    this.phone = '',
    this.active,
    this.country,
  });

  const ManageBranchParams.setActive({required String this.branchId, required bool this.active})
    : action = BranchAction.setActive,
      name = '',
      code = '',
      address = '',
      phone = '',
      country = null;

  final BranchAction action;
  final String? branchId;
  final String name;
  final String code;
  final String address;
  final String phone;
  final bool? active;

  /// ISO country for the phone field (empty clears it, null leaves it); sent with `set_branch_country`.
  final String? country;

  @override
  List<Object?> get props => <Object?>[
    action,
    branchId,
    name,
    code,
    address,
    phone,
    active,
    country,
  ];
}

/// The licence allows no more active branches. [limit] is the licence's number when the server
/// sent it.
class BranchLimitFailure extends Failure {
  const BranchLimitFailure({this.limit})
    : super(
        errorMessage: 'branch_limit',
        messageKey: limit == null
            ? SetupBranchesStrings.errLimitPlain
            : SetupBranchesStrings.errLimit,
      );

  final int? limit;

  @override
  List<Object?> get props => <Object?>[errorMessage, messageKey, limit];
}
