import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/features/patients/domain/entities/patient_profile.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patient_profile_usecase.dart';

/// A patient's profile extras (alerts, flags, payer, consents), live.
class PatientProfileCubit extends StreamCubit<PatientProfile> {
  PatientProfileCubit({required this.watchPatientProfileUsecase});

  final WatchPatientProfileUsecase watchPatientProfileUsecase;

  void watch(String patientId) => listenTo(watchPatientProfileUsecase(params: patientId));
}
