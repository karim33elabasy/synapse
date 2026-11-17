import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/features/patients/data/datasources/main_patients_datasource.dart';
import 'package:synapse/features/patients/domain/entities/family_member.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_history_entry_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';

class PatientsRepoImpl with RepoExecutor implements PatientsRepo {
  const PatientsRepoImpl({required this.datasource});

  final MainPatientsDatasource datasource;

  @override
  Stream<Either<Failure, List<PatientSummaryEntity>>> watchPatients({
    required String query,
    int limit = 50,
  }) {
    return executeStream(() => datasource.watchPatients(query: query, limit: limit));
  }

  @override
  Stream<Either<Failure, PatientEntity>> watchPatient({required String id}) {
    return executeStream(() => datasource.watchPatient(id: id));
  }

  @override
  Stream<Either<Failure, List<FamilyMember>>> watchFamilyBalances({required String patientId}) {
    return executeStream(() => datasource.watchFamilyBalances(patientId: patientId));
  }

  @override
  Stream<Either<Failure, List<PatientSummaryEntity>>> watchFamilyMembers({
    required String patientId,
  }) {
    return executeStream(() => datasource.watchFamilyMembers(patientId: patientId));
  }

  @override
  Stream<Either<Failure, List<PatientHistoryEntryEntity>>> watchPatientHistory({
    required String patientId,
  }) {
    return executeStream(() => datasource.watchPatientHistory(patientId: patientId));
  }

  @override
  Future<Either<Failure, List<PatientSummaryEntity>>> findByPhone({
    required PhoneNumber phone,
    String? exceptPatientId,
  }) {
    return execute(() => datasource.findByPhone(phone: phone, exceptPatientId: exceptPatientId));
  }

  @override
  Future<Either<Failure, List<PatientSummaryEntity>>> findByNationalId({
    required String nationalId,
    String? exceptPatientId,
  }) {
    return execute(
      () => datasource.findByNationalId(nationalId: nationalId, exceptPatientId: exceptPatientId),
    );
  }

  @override
  Future<Either<Failure, PatientEntity>> registerPatient({required RegisterPatientParams params}) {
    return execute(() => datasource.registerPatient(params: params));
  }

  @override
  Future<Either<Failure, PatientEntity>> updatePatient({required UpdatePatientParams params}) {
    return execute(() => datasource.updatePatient(params: params));
  }
}
