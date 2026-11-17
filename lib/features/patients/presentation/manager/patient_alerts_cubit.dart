import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/usecases/profile_usecases.dart';

sealed class PatientAlertsState extends Equatable {
  const PatientAlertsState();
  @override
  List<Object?> get props => <Object?>[];
}

class IdlePatientAlertsState extends PatientAlertsState {
  const IdlePatientAlertsState();
}

class SavingPatientAlertsState extends PatientAlertsState {
  const SavingPatientAlertsState();
}

enum AlertChange { added, edited, removed, kept }

class DonePatientAlertsState extends PatientAlertsState {
  const DonePatientAlertsState(this.change);
  final AlertChange change;
  @override
  List<Object?> get props => <Object?>[change];
}

class FailurePatientAlertsState extends PatientAlertsState {
  const FailurePatientAlertsState(this.failure);
  final Failure failure;
  @override
  List<Object?> get props => <Object?>[failure];
}

/// Adds, edits, removes and re-confirms a patient's alerts. The list itself comes from the
/// profile stream, so this cubit only reports how the last write ended.
class PatientAlertsCubit extends Cubit<PatientAlertsState> {
  PatientAlertsCubit({
    required this.addAlertUsecase,
    required this.editAlertUsecase,
    required this.removeAlertUsecase,
    required this.keepPregnancyUsecase,
  }) : super(const IdlePatientAlertsState());

  final AddAlertUsecase addAlertUsecase;
  final EditAlertUsecase editAlertUsecase;
  final RemoveAlertUsecase removeAlertUsecase;
  final KeepPregnancyUsecase keepPregnancyUsecase;

  Future<void> add(AddAlertParams params) =>
      _run(AlertChange.added, () => addAlertUsecase(params: params));

  Future<void> edit(EditAlertParams params) =>
      _run(AlertChange.edited, () => editAlertUsecase(params: params));

  Future<void> remove(String alertId) =>
      _run(AlertChange.removed, () => removeAlertUsecase(params: alertId));

  Future<void> keepPregnancy(KeepPregnancyParams params) =>
      _run(AlertChange.kept, () => keepPregnancyUsecase(params: params));

  Future<void> _run(AlertChange change, Future<Either<Failure, Object>> Function() call) async {
    if (state is SavingPatientAlertsState) {
      return;
    }
    emit(const SavingPatientAlertsState());
    final Either<Failure, Object> result = await call();
    if (isClosed) {
      return;
    }
    emit(
      result.fold(
        (Failure f) => FailurePatientAlertsState(f),
        (_) => DonePatientAlertsState(change),
      ),
    );
  }
}
