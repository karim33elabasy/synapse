import 'package:equatable/equatable.dart';

class RegisterDeviceParams extends Equatable {
  const RegisterDeviceParams({required this.branchId, required this.name});

  final String branchId;
  final String name;

  @override
  List<Object?> get props => <Object?>[branchId, name];
}

/// A registration request made by a member (the Owner who signed in on this PC).
class RegisterDeviceRequest extends Equatable {
  const RegisterDeviceRequest({required this.memberId, required this.params});

  final String memberId;
  final RegisterDeviceParams params;

  @override
  List<Object?> get props => <Object?>[memberId, params];
}
