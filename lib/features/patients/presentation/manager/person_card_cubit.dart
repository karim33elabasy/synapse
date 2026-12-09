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
  PersonCardCubit({required this.source, this.instalments}) : super(const PersonCardState());

  final PersonCardDatasource source;

  /// The person's instalments (overdue, next amount, next day); null where instalments are not on this PC.
  final Stream<({int overdue, int? next, DateTime? on})> Function(String contactId)? instalments;
  StreamSubscription<PersonCardData?>? _sub;
  StreamSubscription<({int overdue, int? next, DateTime? on})>? _inst;
  ({int overdue, int? next, DateTime? on})? _digest;

  PersonCardData? _merge(PersonCardData? d) {
    final ({int overdue, int? next, DateTime? on})? g = _digest;
    return d == null || g == null
        ? d
        : d.withInstalments(overdueMinor: g.overdue, nextMinor: g.next, nextOn: g.on);
  }

  PersonCardData? _raw;
  String? _id;

  void watch(String contactId) {
    if (_id == contactId) {
      return;
    }
    _id = contactId;
    unawaited(_sub?.cancel());
    unawaited(_inst?.cancel());
    _digest = null;
    _raw = null;
    emit(const PersonCardState());
    _inst = instalments?.call(contactId).listen((({int overdue, int? next, DateTime? on}) g) {
      _digest = g;
      if (!isClosed && _raw != null) {
        emit(state.copyWith(data: _merge(_raw)));
      }
    }, onError: (Object _) {});
    _sub = source
        .watch(contactId)
        .listen(
          (PersonCardData? d) {
            _raw = d;
            if (!isClosed) {
              emit(PersonCardState(data: _merge(d), loading: false));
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
    await _inst?.cancel();
    return super.close();
  }
}
