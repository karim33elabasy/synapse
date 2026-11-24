import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';
import 'package:synapse/features/inbox/domain/usecases/person_usecases.dart';

class PatientReachState extends Equatable {
  const PatientReachState({this.person, this.busy = false});

  /// The person as the Inbox sees them: temperature, engagement, WhatsApp on the number and the
  /// "Do not message" switch. Null until read.
  final InboxPerson? person;

  /// An online change is on its way.
  final bool busy;

  @override
  List<Object?> get props => <Object?>[person, busy];
}

/// The profile's temperature, WhatsApp state and "Do not message" (specs/016 US4 T040). Reading
/// is local; both changes are online (`set_wa_state`, `set_do_not_message`) and come back through
/// sync.
class PatientReachCubit extends Cubit<PatientReachState> {
  PatientReachCubit({
    required this.watchInboxPersonUsecase,
    required this.setDoNotMessageUsecase,
    required this.setWaStateUsecase,
  }) : super(const PatientReachState());

  final WatchInboxPersonUsecase watchInboxPersonUsecase;
  final SetDoNotMessageUsecase setDoNotMessageUsecase;
  final SetWaStateUsecase setWaStateUsecase;

  StreamSubscription<Either<Failure, InboxPerson?>>? _sub;
  String? _contactId;

  void watch(String contactId) {
    _contactId = contactId;
    unawaited(_sub?.cancel());
    _sub = watchInboxPersonUsecase(params: contactId).listen((Either<Failure, InboxPerson?> r) {
      r.fold((_) {}, (InboxPerson? p) {
        if (!isClosed) {
          emit(PatientReachState(person: p, busy: state.busy));
        }
      });
    });
  }

  Future<Failure?> _run(Future<Either<Failure, Unit>> Function(String id) call) async {
    final String? id = _contactId;
    if (id == null) {
      return const NotFoundFailure();
    }
    emit(PatientReachState(person: state.person, busy: true));
    final Either<Failure, Unit> r = await call(id);
    if (isClosed) {
      return null;
    }
    emit(PatientReachState(person: state.person));
    return r.fold((Failure f) => f, (_) => null);
  }

  Future<Failure?> setDoNotMessage({required bool value, String? reason}) => _run(
    (String id) => setDoNotMessageUsecase(
      params: DoNotMessageParams(contactId: id, value: value, reason: reason),
    ),
  );

  Future<Failure?> setWaState(WaState s) => _run(
    (String id) => setWaStateUsecase(
      params: WaStateParams(contactId: id, state: s),
    ),
  );

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
