import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/clinic_entity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/settings/domain/params/staff_params.dart';

abstract class ClinicSettingsRepo {
  Stream<Either<Failure, ClinicEntity?>> watchClinic();

  /// Online only; 1 to 30 whole minutes.
  Future<Either<Failure, Unit>> setIdleLockMinutes({required SetIdleLockParams params});
}
