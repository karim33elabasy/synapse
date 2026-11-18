import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/call_settings.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/queue/domain/entities/patient_call.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/usecases/call_usecases.dart';

class CallBarState extends Equatable {
  const CallBarState({this.calls = const <PatientCall>[], this.settings = const CallSettings()});

  /// Newest first, at most [CallBarCubit.maxCalls].
  final List<PatientCall> calls;
  final CallSettings settings;

  CallBarState copyWith({List<PatientCall>? calls, CallSettings? settings}) =>
      CallBarState(calls: calls ?? this.calls, settings: settings ?? this.settings);

  @override
  List<Object?> get props => <Object?>[calls, settings];
}

/// The call bar on this PC: who reception has just sent in and has to call aloud. Provided above
/// the Desk and the Queue, so a call made on one shows on the other. Local only: nothing is
/// written, and it works offline.
class CallBarCubit extends Cubit<CallBarState> {
  CallBarCubit({
    required this.clock,
    required this.loadCallInfoUsecase,
    required this.watchClinicRulesUsecase,
  }) : super(const CallBarState());

  static const int maxCalls = 3;

  final ClockService clock;
  final LoadCallInfoUsecase loadCallInfoUsecase;
  final WatchClinicRulesUsecase watchClinicRulesUsecase;

  StreamSubscription<Either<Failure, ClinicRules>>? _rules;
  final Map<int, Timer> _timers = <int, Timer>{};
  int _seq = 0;

  void start() {
    _rules = watchClinicRulesUsecase(params: const NoParams()).listen((
      Either<Failure, ClinicRules> r,
    ) {
      r.fold((_) {}, (ClinicRules c) {
        if (!isClosed && c.calling != state.settings) {
          emit(state.copyWith(settings: c.calling));
        }
      });
    });
  }

  /// A patient was sent in (or called): show the call on top. The same patient again counts as
  /// another call.
  Future<void> announce(TicketEntity ticket, {String? undoToken}) async {
    final Either<Failure, CallInfo> r = await loadCallInfoUsecase(params: ticket);
    if (isClosed) {
      return;
    }
    final CallInfo info = r.fold(
      (_) => CallInfo(
        ticketId: ticket.id,
        ticketNo: ticket.ticketNo,
        doctorId: ticket.doctorId,
        patientName: ticket.patientName ?? '',
        doctorName: '',
      ),
      (CallInfo i) => i,
    );
    final PatientCall? old = state.calls
        .where((PatientCall c) => c.info.ticketId == ticket.id)
        .firstOrNull;
    final PatientCall call = PatientCall(
      id: ++_seq,
      info: info,
      calledAt: clock.now(),
      undoToken: undoToken ?? old?.undoToken,
      count: (old?.count ?? 0) + 1,
      pinned: old?.pinned ?? false,
    );
    if (old != null) {
      _timers.remove(old.id)?.cancel();
    }
    final List<PatientCall> rest = state.calls.where((PatientCall c) => c.id != old?.id).toList();
    final List<PatientCall> next = <PatientCall>[call, ...rest];
    for (final PatientCall dropped in next.skip(maxCalls)) {
      _timers.remove(dropped.id)?.cancel();
    }
    emit(state.copyWith(calls: next.take(maxCalls).toList()));
    _arm(call);
  }

  /// "Call again": the call goes back on top, counts one more and shows its full time again.
  void again(int id) {
    final PatientCall? c = _find(id);
    if (c == null) {
      return;
    }
    final PatientCall up = c.copyWith(count: c.count + 1, calledAt: clock.now());
    emit(
      state.copyWith(calls: <PatientCall>[up, ...state.calls.where((PatientCall x) => x.id != id)]),
    );
    _arm(up);
  }

  /// Keeps a call on screen until it is closed (or lets it hide again).
  void togglePin(int id) {
    final PatientCall? c = _find(id);
    if (c == null) {
      return;
    }
    final PatientCall p = c.copyWith(pinned: !c.pinned);
    emit(
      state.copyWith(
        calls: <PatientCall>[for (final PatientCall x in state.calls) x.id == id ? p : x],
      ),
    );
    _arm(p);
  }

  void dismiss(int id) {
    _timers.remove(id)?.cancel();
    emit(state.copyWith(calls: state.calls.where((PatientCall c) => c.id != id).toList()));
  }

  PatientCall? _find(int id) => state.calls.where((PatientCall c) => c.id == id).firstOrNull;

  void _arm(PatientCall c) {
    _timers.remove(c.id)?.cancel();
    final int secs = state.settings.hideAfterSec;
    if (c.pinned || secs <= 0) {
      return;
    }
    _timers[c.id] = Timer(Duration(seconds: secs), () {
      _timers.remove(c.id);
      if (!isClosed) {
        dismiss(c.id);
      }
    });
  }

  @override
  Future<void> close() async {
    for (final Timer t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    await _rules?.cancel();
    return super.close();
  }
}
