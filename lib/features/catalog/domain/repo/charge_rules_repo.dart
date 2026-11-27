import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/catalog/domain/entities/visit_charge_rule.dart';

/// The clinic's automatic visit charges (phase 2), on this PC (synced).
abstract class ChargeRulesRepo {
  Stream<Either<Failure, List<VisitChargeRule>>> watchRules();

  /// Sets the rule of [itemId] for a specialty ([departmentId]) or a doctor ([doctorId]). [appliesOn] null with
  /// [off] false removes the rule (a doctor then follows the specialty); [off] true (doctor only) switches the
  /// specialty's rule off for that doctor.
  Future<Either<Failure, Unit>> setRule({
    String? departmentId,
    String? doctorId,
    required String itemId,
    AutoCharge? appliesOn,
    bool off = false,
  });
}
