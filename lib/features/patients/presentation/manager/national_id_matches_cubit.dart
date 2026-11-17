import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/usecases/find_patients_by_national_id_usecase.dart';

/// People already registered on the national ID being typed. Empty list = nobody (or not a
/// usable ID yet).
class NationalIdMatchesCubit extends Cubit<List<PatientSummaryEntity>> {
  NationalIdMatchesCubit({
    required this.findPatientsByNationalIdUsecase,
    this.exceptPatientId,
    this.debounce = const Duration(milliseconds: 300),
  }) : super(const <PatientSummaryEntity>[]);

  final FindPatientsByNationalIdUsecase findPatientsByNationalIdUsecase;

  /// When editing: the patient being edited is not a match for their own ID.
  final String? exceptPatientId;
  final Duration debounce;

  Timer? _timer;
  int _request = 0;

  /// Called on every key press of the national ID field.
  void idChanged(String input) {
    _timer?.cancel();
    _timer = Timer(debounce, () => lookUp(input));
  }

  /// Looks up now (used before saving, so a fast typist cannot skip the question).
  Future<List<PatientSummaryEntity>> lookUp(String input) async {
    _timer?.cancel();
    final int request = ++_request;
    final Either<Failure, List<PatientSummaryEntity>> result =
        await findPatientsByNationalIdUsecase(
          params: FindByNationalIdParams(nationalId: input, exceptPatientId: exceptPatientId),
        );
    final List<PatientSummaryEntity> matches = result.getOrElse(
      () => const <PatientSummaryEntity>[],
    );
    if (!isClosed && request == _request) {
      emit(matches);
    }
    return matches;
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
