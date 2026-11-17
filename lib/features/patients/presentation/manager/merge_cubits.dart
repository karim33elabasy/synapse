import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/merge_preview.dart';
import 'package:synapse/features/patients/domain/entities/merge_request.dart';
import 'package:synapse/features/patients/domain/usecases/merge_usecases.dart';

sealed class MergePreviewState extends Equatable {
  const MergePreviewState();
  @override
  List<Object?> get props => <Object?>[];
}

class IdleMergePreviewState extends MergePreviewState {
  const IdleMergePreviewState();
}

class LoadingMergePreviewState extends MergePreviewState {
  const LoadingMergePreviewState();
}

class LoadedMergePreviewState extends MergePreviewState {
  const LoadedMergePreviewState(this.preview);
  final MergePreview preview;
  @override
  List<Object?> get props => <Object?>[preview];
}

class FailureMergePreviewState extends MergePreviewState {
  const FailureMergePreviewState(this.failure);
  final Failure failure;
  @override
  List<Object?> get props => <Object?>[failure];
}

/// Loads what a merge of two patients would do, without changing anything.
class MergePreviewCubit extends Cubit<MergePreviewState> {
  MergePreviewCubit({required this.previewMergeUsecase}) : super(const IdleMergePreviewState());

  final PreviewMergeUsecase previewMergeUsecase;
  int _token = 0;

  Future<void> load({required String a, required String b}) async {
    final int mine = ++_token;
    emit(const LoadingMergePreviewState());
    final Either<Failure, MergePreview> r = await previewMergeUsecase(
      params: PreviewMergeParams(a: a, b: b),
    );
    if (isClosed || mine != _token) {
      return;
    }
    emit(r.fold(FailureMergePreviewState.new, LoadedMergePreviewState.new));
  }

  void reset() {
    _token++;
    emit(const IdleMergePreviewState());
  }
}

sealed class MergeState extends Equatable {
  const MergeState();
  @override
  List<Object?> get props => <Object?>[];
}

class IdleMergeState extends MergeState {
  const IdleMergeState();
}

class SavingMergeState extends MergeState {
  const SavingMergeState();
}

class DoneMergeState extends MergeState {
  const DoneMergeState();
}

class FailureMergeState extends MergeState {
  const FailureMergeState(this.failure);
  final Failure failure;
  @override
  List<Object?> get props => <Object?>[failure];
}

/// Runs the merge. One submit at a time.
class MergeCubit extends Cubit<MergeState> {
  MergeCubit({required this.mergePatientsUsecase}) : super(const IdleMergeState());

  final MergePatientsUsecase mergePatientsUsecase;

  Future<void> merge({
    required String a,
    required String b,
    required Map<String, MergeSide> choices,
    required DateTime deviceTs,
    String? reason,
  }) async {
    if (state is SavingMergeState) {
      return;
    }
    emit(const SavingMergeState());
    final Either<Failure, Unit> r = await mergePatientsUsecase(
      params: MergePatientsParams(a: a, b: b, choices: choices, reason: reason, deviceTs: deviceTs),
    );
    if (isClosed) {
      return;
    }
    emit(r.fold(FailureMergeState.new, (_) => const DoneMergeState()));
  }
}
