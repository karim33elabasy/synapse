import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/dev_gallery/domain/test_clinic_result.dart';
import 'package:synapse/features/dev_gallery/domain/usecases/sample_data_usecases.dart';

abstract class SampleDataState {
  const SampleDataState();
}

class IdleSampleDataState extends SampleDataState {
  const IdleSampleDataState();
}

class WorkingSampleDataState extends SampleDataState {
  const WorkingSampleDataState();
}

class LoadedSampleDataState extends SampleDataState {
  const LoadedSampleDataState(this.count);

  final int count;
}

class ClearedSampleDataState extends SampleDataState {
  const ClearedSampleDataState(this.count);

  final int count;
}

class FilledClinicState extends SampleDataState {
  const FilledClinicState(this.result);

  final TestClinicResult result;
}

class FailureSampleDataState extends SampleDataState {
  const FailureSampleDataState(this.failure);

  final Failure failure;
}

class SampleDataCubit extends Cubit<SampleDataState> {
  SampleDataCubit({required this.loadUsecase, required this.clearUsecase, this.fillUsecase})
    : super(const IdleSampleDataState());

  final LoadSamplePatientsUsecase loadUsecase;
  final ClearSamplePatientsUsecase clearUsecase;

  /// "Fill a test clinic"; null where it is not available.
  final FillTestClinicUsecase? fillUsecase;

  Future<void> fillClinic() async {
    final FillTestClinicUsecase? fill = fillUsecase;
    if (fill == null || state is WorkingSampleDataState) {
      return;
    }
    emit(const WorkingSampleDataState());
    final Either<Failure, TestClinicResult> r = await fill(params: const NoParams());
    if (isClosed) {
      return;
    }
    emit(r.fold(FailureSampleDataState.new, FilledClinicState.new));
  }

  Future<void> load(int count) async {
    if (state is WorkingSampleDataState) {
      return;
    }
    emit(const WorkingSampleDataState());
    final Either<Failure, int> r = await loadUsecase(params: count);
    if (isClosed) {
      return;
    }
    emit(r.fold(FailureSampleDataState.new, LoadedSampleDataState.new));
  }

  Future<void> clear() async {
    if (state is WorkingSampleDataState) {
      return;
    }
    emit(const WorkingSampleDataState());
    final Either<Failure, int> r = await clearUsecase(params: const NoParams());
    if (isClosed) {
      return;
    }
    emit(r.fold(FailureSampleDataState.new, ClearedSampleDataState.new));
  }
}
