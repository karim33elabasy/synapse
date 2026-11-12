import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';

/// The clinic's rules: read from the synced `organizations` row, saved through the server
/// (needs the internet, like the idle-lock setting).
abstract class ClinicRulesRepo {
  Stream<Either<Failure, ClinicRules>> watchClinicRules();

  Future<Either<Failure, Unit>> saveClinicRules({required Map<String, dynamic> patch});
}
