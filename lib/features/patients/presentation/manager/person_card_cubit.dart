import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_mapper.dart';
import 'package:synapse/features/patients/data/datasources/person_card_datasource.dart';
import 'package:synapse/features/patients/domain/entities/person_card.dart';

class PersonCardState {
  const PersonCardState({this.data, this.loading = true, this.failure, this.busy = false});

  final PersonCardData? data;
  final bool loading;
  final Failure? failure;

  /// A note / task / call is being saved.
  final bool busy;

  PersonCardState copyWith({PersonCardData? data, bool? loading, Failure? failure, bool? busy}) =>
      PersonCardState(
        data: data ?? this.data,
        loading: loading ?? this.loading,
        failure: failure,
        busy: busy ?? this.busy,
      );
}

/// The 360° card of one person (specs/031 section 7), live from this PC, with its quick writes. Each write
/// answers its failure, or null when it went through.
class PersonCardCubit extends Cubit<PersonCardState> {
  PersonCardCubit({required this.source}) : super(const PersonCardState());

  final PersonCardDatasource source;
  StreamSubscription<PersonCardData?>? _sub;
  String? _id;

  void watch(String contactId) {
    if (_id == contactId) {
      return;
    }
    _id = contactId;
    unawaited(_sub?.cancel());
    emit(const PersonCardState());
    _sub = source
        .watch(contactId)
        .listen(
          (PersonCardData? d) {
            if (!isClosed) {
              emit(PersonCardState(data: d, loading: false));
            }
          },
          onError: (Object e, StackTrace t) {
            if (!isClosed) {
              emit(state.copyWith(loading: false, failure: FailureMapper.map(e, t)));
            }
          },
        );
  }

  Future<Failure?> _run(Future<void> Function(String id) call) async {
    final String? id = _id;
    if (id == null) {
      return null;
    }
    emit(state.copyWith(busy: true));
    try {
      await call(id);
      return null;
    } on Object catch (e, t) {
      return FailureMapper.map(e, t);
    } finally {
      if (!isClosed) {
        emit(state.copyWith(busy: false));
      }
    }
  }

  Future<Failure?> addNote(String text) => _run((String id) => source.addNote(id, text));

  Future<Failure?> logCall(String outcome, {String? note}) =>
      _run((String id) => source.logCall(id, outcome: outcome, note: note));

  Future<Failure?> addTask(String title, {required DateTime due, String? note}) =>
      _run((String id) => source.addTask(id, title: title, due: due, note: note));

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
