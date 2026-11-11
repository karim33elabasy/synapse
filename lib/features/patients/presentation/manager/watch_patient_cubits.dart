import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_history_entry_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patient_usecases.dart';

/// One patient, live.
class WatchPatientCubit extends StreamCubit<PatientEntity> {
  WatchPatientCubit({required this.watchPatientUsecase});

  final WatchPatientUsecase watchPatientUsecase;

  void watch(String id) => listenTo(watchPatientUsecase(params: id));
}

/// The other members of a patient's family, live.
class WatchFamilyCubit extends StreamCubit<List<PatientSummaryEntity>> {
  WatchFamilyCubit({required this.watchFamilyMembersUsecase});

  final WatchFamilyMembersUsecase watchFamilyMembersUsecase;

  void watch(String patientId) => listenTo(watchFamilyMembersUsecase(params: patientId));
}

/// A patient's history, newest first, live.
class WatchHistoryCubit extends StreamCubit<List<PatientHistoryEntryEntity>> {
  WatchHistoryCubit({required this.watchPatientHistoryUsecase});

  final WatchPatientHistoryUsecase watchPatientHistoryUsecase;

  void watch(String patientId) => listenTo(watchPatientHistoryUsecase(params: patientId));
}
