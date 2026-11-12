import 'package:equatable/equatable.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';

/// Which price applies, and why (specs/003 T110). Order: the doctor's own price, then the branch price,
/// then the clinic price. A doctor's price applies in every branch.
enum PriceReason { doctor, branch, clinic, none }

class AppliedPrice extends Equatable {
  const AppliedPrice({required this.price, required this.reason});

  /// Null when no price is set anywhere.
  final Money? price;
  final PriceReason reason;

  @override
  List<Object?> get props => <Object?>[price, reason];
}

abstract class PriceResolver {
  /// [branchPrices] and [doctorPrices] hold the price overrides of one service, keyed by branch id and by
  /// doctor id. A null [branchId] or [doctorId] means the choice was not made.
  static AppliedPrice resolve(
    ServiceEntity service, {
    required Map<String, Money> branchPrices,
    required Map<String, Money> doctorPrices,
    String? branchId,
    String? doctorId,
  }) {
    if (doctorId != null && doctorPrices[doctorId] != null) {
      return AppliedPrice(price: doctorPrices[doctorId], reason: PriceReason.doctor);
    }
    if (branchId != null && branchPrices[branchId] != null) {
      return AppliedPrice(price: branchPrices[branchId], reason: PriceReason.branch);
    }
    if (service.clinicPrice != null) {
      return AppliedPrice(price: service.clinicPrice, reason: PriceReason.clinic);
    }
    return const AppliedPrice(price: null, reason: PriceReason.none);
  }
}
