import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/features/patients/domain/entities/family_member.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_history_entry_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';
import 'package:synapse/features/patients/domain/usecases/profile_usecases.dart';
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

/// The whole family with balances, live.
class WatchFamilyBalancesCubit extends StreamCubit<List<FamilyMember>> {
  WatchFamilyBalancesCubit({required this.watchFamilyBalancesUsecase});

  final WatchFamilyBalancesUsecase watchFamilyBalancesUsecase;

  void watch(String patientId) => listenTo(watchFamilyBalancesUsecase(params: patientId));
}

/// A patient's history, newest first, live.
class WatchHistoryCubit extends StreamCubit<List<PatientHistoryEntryEntity>> {
  WatchHistoryCubit({required this.watchPatientHistoryUsecase});

  final WatchPatientHistoryUsecase watchPatientHistoryUsecase;

  void watch(String patientId) => listenTo(watchPatientHistoryUsecase(params: patientId));
}

/// The payers a clinic can choose from (active ones), live.
class WatchPayersCubit extends StreamCubit<List<Payer>> {
  WatchPayersCubit({required this.watchPayersUsecase});

  final WatchPayersUsecase watchPayersUsecase;

  void watch() => listenTo(watchPayersUsecase(params: const NoParams()));
}
