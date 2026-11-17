import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/usecases/profile_usecases.dart';

sealed class ProfileExtrasState extends Equatable {
  const ProfileExtrasState();
  @override
  List<Object?> get props => <Object?>[];
}

class IdleProfileExtrasState extends ProfileExtrasState {
  const IdleProfileExtrasState();
}

class SavingProfileExtrasState extends ProfileExtrasState {
  const SavingProfileExtrasState();
}

enum ExtrasChange { payerSet, payerAdded, flagToggled, consentSet }

class DoneProfileExtrasState extends ProfileExtrasState {
  const DoneProfileExtrasState(this.change);
  final ExtrasChange change;
  @override
  List<Object?> get props => <Object?>[change];
}

class FailureProfileExtrasState extends ProfileExtrasState {
  const FailureProfileExtrasState(this.failure);
  final Failure failure;
  @override
  List<Object?> get props => <Object?>[failure];
}

/// Payer, flags and consent of one patient. The data itself comes from the profile stream;
/// this cubit only reports how the last write ended.
class ProfileExtrasCubit extends Cubit<ProfileExtrasState> {
  ProfileExtrasCubit({
    required this.setPayerUsecase,
    required this.savePayerUsecase,
    required this.toggleFlagUsecase,
    required this.setConsentUsecase,
  }) : super(const IdleProfileExtrasState());

  final SetPayerUsecase setPayerUsecase;
  final SavePayerUsecase savePayerUsecase;
  final ToggleFlagUsecase toggleFlagUsecase;
  final SetConsentUsecase setConsentUsecase;

  Future<void> setPayer(SetPayerParams params) =>
      _run(ExtrasChange.payerSet, () => setPayerUsecase(params: params));

  /// Creates the payer, then links the patient to it.
  Future<void> addAndSetPayer({
    required String contactId,
    required SavePayerParams payer,
    String? memberNo,
  }) async {
    if (state is SavingProfileExtrasState) {
      return;
    }
    emit(const SavingProfileExtrasState());
    final result = await savePayerUsecase(params: payer);
    if (isClosed) {
      return;
    }
    await result.fold((Failure f) async => emit(FailureProfileExtrasState(f)), (created) async {
      final Either<Failure, Unit> linked = await setPayerUsecase(
        params: SetPayerParams(contactId: contactId, payerId: created.id, memberNo: memberNo),
      );
      if (isClosed) {
        return;
      }
      emit(
        linked.fold(
          (Failure f) => FailureProfileExtrasState(f),
          (_) => const DoneProfileExtrasState(ExtrasChange.payerAdded),
        ),
      );
    });
  }

  Future<void> toggleFlag(ToggleFlagParams params) =>
      _run(ExtrasChange.flagToggled, () => toggleFlagUsecase(params: params));

  Future<void> setConsent(SetConsentParams params) =>
      _run(ExtrasChange.consentSet, () => setConsentUsecase(params: params));

  Future<void> _run(ExtrasChange change, Future<Either<Failure, Object>> Function() call) async {
    if (state is SavingProfileExtrasState) {
      return;
    }
    emit(const SavingProfileExtrasState());
    final Either<Failure, Object> result = await call();
    if (isClosed) {
      return;
    }
    emit(
      result.fold(
        (Failure f) => FailureProfileExtrasState(f),
        (_) => DoneProfileExtrasState(change),
      ),
    );
  }
}
