import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/team_clinic.dart';
import 'package:synapse/core/auth/domain/usecases/team_enter_usecases.dart';
import 'package:synapse/core/failure/failure.dart';

enum TeamEnterStep { credentials, clinics }

class TeamEnterState extends Equatable {
  const TeamEnterState({
    this.step = TeamEnterStep.credentials,
    this.busy = false,
    this.failure,
    this.clinics = const <TeamClinic>[],
    this.query = '',
  });

  final TeamEnterStep step;
  final bool busy;

  /// Why the last action did not work, in plain words (wrong passcode, locked, offline...).
  final Failure? failure;
  final List<TeamClinic> clinics;
  final String query;

  /// The clinics whose name holds [query] (any case).
  List<TeamClinic> get shown {
    final String q = query.trim().toLowerCase();
    return q.isEmpty
        ? clinics
        : clinics.where((TeamClinic c) => c.name.toLowerCase().contains(q)).toList();
  }

  TeamEnterState copyWith({
    TeamEnterStep? step,
    bool? busy,
    Failure? failure,
    bool clearFailure = false,
    List<TeamClinic>? clinics,
    String? query,
  }) => TeamEnterState(
    step: step ?? this.step,
    busy: busy ?? this.busy,
    failure: clearFailure ? null : (failure ?? this.failure),
    clinics: clinics ?? this.clinics,
    query: query ?? this.query,
  );

  @override
  List<Object?> get props => <Object?>[step, busy, failure, clinics, query];
}

/// The "Synapse team" dialog: e-mail and passcode, then the clinic. On entry it hands the member
/// to [onEntered] (the lock screen sends `Unlocked`); the session stays in memory only.
class TeamEnterCubit extends Cubit<TeamEnterState> {
  TeamEnterCubit({required this.listClinicsUsecase, required this.enterUsecase})
    : super(const TeamEnterState());

  final ListTeamClinicsUsecase listClinicsUsecase;
  final EnterClinicAsTeamUsecase enterUsecase;

  /// Kept only while the dialog is open, to enter the clinic chosen next.
  TeamCredentials? _credentials;

  void _emit(TeamEnterState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  Future<void> showClinics(TeamCredentials credentials) async {
    if (state.busy || !credentials.complete) {
      return;
    }
    _emit(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, List<TeamClinic>> r = await listClinicsUsecase(params: credentials);
    r.fold((Failure f) => _emit(state.copyWith(busy: false, failure: f)), (List<TeamClinic> list) {
      _credentials = credentials;
      _emit(state.copyWith(step: TeamEnterStep.clinics, busy: false, clinics: list, query: ''));
    });
  }

  void search(String query) => _emit(state.copyWith(query: query));

  /// Back to the e-mail and passcode.
  void back() {
    _credentials = null;
    _emit(const TeamEnterState());
  }

  /// Enters [clinic]. Returns the member to unlock with, or null when it did not work.
  Future<CurrentMember?> enter(TeamClinic clinic) async {
    final TeamCredentials? c = _credentials;
    if (c == null || state.busy) {
      return null;
    }
    _emit(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, CurrentMember> r = await enterUsecase(
      params: TeamEnterParams(credentials: c, clinicId: clinic.id),
    );
    return r.fold(
      (Failure f) {
        _emit(state.copyWith(busy: false, failure: f));
        return null;
      },
      (CurrentMember m) {
        _credentials = null;
        _emit(state.copyWith(busy: false));
        return m;
      },
    );
  }
}
