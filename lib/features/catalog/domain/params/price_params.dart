import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/rules/bulk_plan.dart';

class SetClinicPriceParams extends Equatable {
  const SetClinicPriceParams({required this.itemId, required this.price, this.member, this.note});

  final String itemId;

  /// Null removes the price: the service then needs a price again.
  final Money? price;
  final CurrentMember? member;
  final String? note;

  @override
  List<Object?> get props => <Object?>[itemId, price, note];
}

class ApplyBulkChangeParams extends Equatable {
  const ApplyBulkChangeParams({required this.rows, required this.note, this.member});

  final List<BulkRow> rows;
  final String note;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[rows, note];
}

/// A doctor's own price of one service (specs/003 T087). Null [newMinor] removes it.
/// A branch's own price of one service (specs/003 T112). Null [newMinor] removes it.
class SetBranchPriceParams extends Equatable {
  const SetBranchPriceParams({
    required this.itemId,
    required this.branchId,
    required this.newMinor,
    this.member,
  });

  final String itemId;
  final String branchId;
  final int? newMinor;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[itemId, branchId, newMinor];
}

/// The price of a service as the patient would pay it at a branch and with a doctor.
class ResolvePriceParams extends Equatable {
  const ResolvePriceParams({required this.itemId, this.branchId, this.doctorId});

  final String itemId;
  final String? branchId;
  final String? doctorId;

  @override
  List<Object?> get props => <Object?>[itemId, branchId, doctorId];
}

class SetDoctorPriceParams extends Equatable {
  const SetDoctorPriceParams({
    required this.itemId,
    required this.doctorId,
    required this.newMinor,
    this.member,
  });

  final String itemId;
  final String doctorId;
  final int? newMinor;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[itemId, doctorId, newMinor];
}
