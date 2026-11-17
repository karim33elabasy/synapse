import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/features/patients/data/models/patient_history_entry_model.dart';
import 'package:synapse/features/patients/data/models/patient_model.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';

/// Where patient data comes from. Implementations throw; the repository maps failures.
abstract class MainPatientsDatasource {
  Stream<List<PatientSummaryModel>> watchPatients({required String query, required int limit});
  Stream<PatientModel> watchPatient({required String id});
  Stream<List<PatientSummaryModel>> watchFamilyMembers({required String patientId});
  Stream<List<FamilyMemberModel>> watchFamilyBalances({required String patientId});
  Stream<List<PatientHistoryEntryModel>> watchPatientHistory({required String patientId});
  Future<List<PatientSummaryModel>> findByPhone({
    required PhoneNumber phone,
    String? exceptPatientId,
  });
  Future<List<PatientSummaryModel>> findByNationalId({
    required String nationalId,
    String? exceptPatientId,
  });
  Future<PatientModel> registerPatient({required RegisterPatientParams params});
  Future<PatientModel> updatePatient({required UpdatePatientParams params});
}
