import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/features/patients/domain/entities/family_member.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_history_entry_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';

abstract class PatientsRepo {
  /// Live list. Empty [query] = most recently changed first. Otherwise ranked matches
  /// on name, phone or patient number. [query] must already be normalised.
  Stream<Either<Failure, List<PatientSummaryEntity>>> watchPatients({
    required String query,
    int limit = 50,
  });

  /// Live single patient. Emits `Left(NotFoundFailure)` when the id does not exist.
  Stream<Either<Failure, PatientEntity>> watchPatient({required String id});

  /// Other members of the same family, without the patient itself.
  Stream<Either<Failure, List<FamilyMember>>> watchFamilyBalances({required String patientId});

  Stream<Either<Failure, List<PatientSummaryEntity>>> watchFamilyMembers({
    required String patientId,
  });

  /// History of one patient, newest first.
  Stream<Either<Failure, List<PatientHistoryEntryEntity>>> watchPatientHistory({
    required String patientId,
  });

  /// Patients already registered on this number, excluding [exceptPatientId] when editing.
  Future<Either<Failure, List<PatientSummaryEntity>>> findByPhone({
    required PhoneNumber phone,
    String? exceptPatientId,
  });

  /// Live patients that already carry this national ID (as typed; normalised inside).
  Future<Either<Failure, List<PatientSummaryEntity>>> findByNationalId({
    required String nationalId,
    String? exceptPatientId,
  });

  /// Insert the patient, its number, its family link and its event in one transaction.
  /// [params] must already be valid.
  Future<Either<Failure, PatientEntity>> registerPatient({required RegisterPatientParams params});

  /// Update details, family link and event in one transaction. The code never changes.
  /// [params] must already be valid.
  Future<Either<Failure, PatientEntity>> updatePatient({required UpdatePatientParams params});
}
