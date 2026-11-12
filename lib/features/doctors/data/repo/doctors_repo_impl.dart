import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/doctors/data/datasources/local_doctors_datasource.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';

class DoctorsRepoImpl with RepoExecutor implements DoctorsRepo {
  const DoctorsRepoImpl({required this.datasource});

  final LocalDoctorsDatasource datasource;

  @override
  Stream<Either<Failure, List<DoctorEntity>>> watchDoctors({
    String query = '',
    bool includeInactive = false,
  }) {
    return executeStream<List<DoctorEntity>>(
      () => datasource.watchDoctors(query: query, includeInactive: includeInactive),
    );
  }

  @override
  Stream<Either<Failure, DoctorEntity?>> watchDoctor(String id) {
    return executeStream<DoctorEntity?>(() => datasource.watchDoctor(id));
  }

  @override
  Stream<Either<Failure, Map<String, int>>> watchOwnPrices(String doctorId) {
    return executeStream<Map<String, int>>(() => datasource.watchOwnPrices(doctorId));
  }

  @override
  Stream<Either<Failure, List<DoctorServiceRuleEntity>>> watchServiceRules(String doctorId) {
    return executeStream<List<DoctorServiceRuleEntity>>(
      () => datasource.watchServiceRules(doctorId),
    );
  }

  @override
  Future<Either<Failure, String>> saveDoctor({required SaveDoctorParams params}) async {
    final Either<Failure, Object> result = await execute<Object>(
      () => datasource.saveDoctor(params),
    );
    return result.fold(
      (Failure f) => Left<Failure, String>(f),
      (Object v) => v is Failure ? Left<Failure, String>(v) : Right<Failure, String>(v as String),
    );
  }

  @override
  Future<Either<Failure, Unit>> setDoctorActive({required SetDoctorActiveParams params}) {
    return execute<Unit>(() async {
      await datasource.setDoctorActive(id: params.id, active: params.active);
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> setServiceRule({required SetServiceRuleParams params}) {
    return execute<Unit>(() async {
      await datasource.setServiceRule(
        doctorId: params.doctorId,
        itemId: params.itemId,
        rule: OfferRule.fromValue(params.rule),
      );
      return unit;
    });
  }
}
