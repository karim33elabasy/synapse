import 'package:synapse/features/patients/presentation/manager/patient_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/phone_matches_cubit.dart';

/// Creates the cubits a patient sheet needs. Provided at the route (the composition
/// root), so sheets and dialogs never read the service locator themselves.
class PatientsFactory {
  const PatientsFactory({
    required this.createPatientCubit,
    required this.createPhoneMatchesCubit,
  });

  final PatientCubit Function() createPatientCubit;
  final PhoneMatchesCubit Function({String? exceptPatientId})
  createPhoneMatchesCubit;
}
