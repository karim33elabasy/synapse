import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';

abstract class DoctorsRepo {
  /// The clinic's doctors, live; turned-off doctors only when asked.
  Stream<Either<Failure, List<DoctorEntity>>> watchDoctors({
    String query = '',
    bool includeInactive = false,
  });

  Stream<Either<Failure, DoctorEntity?>> watchDoctor(String id);

  /// The doctor's own prices (item id to minor units), live.
  Stream<Either<Failure, Map<String, int>>> watchOwnPrices(String doctorId);

  /// The service exceptions of one doctor, live.
  Stream<Either<Failure, List<DoctorServiceRuleEntity>>> watchServiceRules(String doctorId);

  Future<Either<Failure, String>> saveDoctor({required SaveDoctorParams params});

  Future<Either<Failure, Unit>> setDoctorActive({required SetDoctorActiveParams params});

  Future<Either<Failure, Unit>> setServiceRule({required SetServiceRuleParams params});
}
