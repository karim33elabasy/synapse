import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/lead_match.dart';
import 'package:synapse/features/patients/domain/usecases/lead_usecases.dart';

class LeadMatchState extends Equatable {
  const LeadMatchState({
    this.onPhone,
    this.candidates = const <LeadMatch>[],
    this.declined = false,
  });

  /// The lead on the phone being typed: linked on save, no question asked.
  final LeadMatch? onPhone;

  /// "Is this the same person?": up to three leads with a similar name (shown after Save).
  final List<LeadMatch> candidates;

  /// The nurse answered "No" to the candidates: save without a link.
  final bool declined;

  bool get asking => candidates.isNotEmpty && !declined;

  @override
  List<Object?> get props => <Object?>[onPhone, candidates, declined];
}

/// The register sheet's lead check (specs/016 US2, T032): the same phone as a lead links them;
/// with no phone match, leads of the last 30 days with a similar name are offered.
class LeadMatchCubit extends Cubit<LeadMatchState> {
  LeadMatchCubit({
    required this.findLeadOnPhoneUsecase,
    required this.similarLeadsUsecase,
    this.debounce = const Duration(milliseconds: 300),
  }) : super(const LeadMatchState());

  final FindLeadOnPhoneUsecase findLeadOnPhoneUsecase;
  final SimilarLeadsUsecase similarLeadsUsecase;
  final Duration debounce;

  Timer? _timer;
  int _request = 0;

  /// Called on every key press of the phone field.
  void phoneChanged(String input) {
    _timer?.cancel();
    _timer = Timer(debounce, () => unawaited(lookUpPhone(input)));
  }

  /// Looks the phone up now (before saving, so a fast typist cannot skip the link).
  Future<LeadMatch?> lookUpPhone(String input) async {
    _timer?.cancel();
    final int request = ++_request;
    final Either<Failure, LeadMatch?> r = await findLeadOnPhoneUsecase(params: input);
    final LeadMatch? lead = r.getOrElse(() => null);
    if (!isClosed && request == _request) {
      emit(LeadMatchState(onPhone: lead, candidates: state.candidates, declined: state.declined));
    }
    return lead;
  }

  /// Finds the leads like [name] (once per sheet unless the name changes); they are offered when
  /// any. Returns them.
  Future<List<LeadMatch>> similar(String name) async {
    final List<LeadMatch> found = (await similarLeadsUsecase(
      params: name,
    )).getOrElse(() => const <LeadMatch>[]);
    if (!isClosed) {
      emit(LeadMatchState(onPhone: state.onPhone, candidates: found));
    }
    return found;
  }

  /// "No, someone else".
  void decline() =>
      emit(LeadMatchState(onPhone: state.onPhone, candidates: state.candidates, declined: true));

  /// The name changed after the question: ask again on the next save.
  void nameChanged() {
    if (state.candidates.isNotEmpty) {
      emit(LeadMatchState(onPhone: state.onPhone));
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
