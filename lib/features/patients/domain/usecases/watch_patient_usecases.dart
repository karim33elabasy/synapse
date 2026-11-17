import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/patients/domain/entities/family_member.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_history_entry_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';

class WatchPatientUsecase extends StreamUsecase<PatientEntity, String> {
  const WatchPatientUsecase({required this.repo});

  final PatientsRepo repo;

  @override
  Stream<Either<Failure, PatientEntity>> call({required String params}) {
    return repo.watchPatient(id: params);
  }
}

class WatchFamilyMembersUsecase extends StreamUsecase<List<PatientSummaryEntity>, String> {
  const WatchFamilyMembersUsecase({required this.repo});

  final PatientsRepo repo;

  @override
  Stream<Either<Failure, List<PatientSummaryEntity>>> call({required String params}) {
    return repo.watchFamilyMembers(patientId: params);
  }
}

/// Everyone in the patient's family with role and balance, live.
class WatchFamilyBalancesUsecase extends StreamUsecase<List<FamilyMember>, String> {
  const WatchFamilyBalancesUsecase({required this.repo});

  final PatientsRepo repo;

  @override
  Stream<Either<Failure, List<FamilyMember>>> call({required String params}) {
    return repo.watchFamilyBalances(patientId: params);
  }
}

class WatchPatientHistoryUsecase extends StreamUsecase<List<PatientHistoryEntryEntity>, String> {
  const WatchPatientHistoryUsecase({required this.repo});

  final PatientsRepo repo;

  @override
  Stream<Either<Failure, List<PatientHistoryEntryEntity>>> call({required String params}) {
    return repo.watchPatientHistory(patientId: params);
  }
}
