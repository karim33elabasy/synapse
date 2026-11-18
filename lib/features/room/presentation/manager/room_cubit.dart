import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/queue/domain/entities/patient_call.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';
import 'package:synapse/features/room/domain/room_repository.dart';
import 'package:synapse/features/room/domain/room_view.dart';

/// What the room screen says after "Next in"; the same words as the Desk.
enum RoomNotice { none, nextIn, changed, queueEmpty, failed }

class RoomState extends Equatable {
  const RoomState({
    this.view,
    this.sending = false,
    this.sentSeq = 0,
    this.failed = false,
    this.moving = false,
    this.notice = RoomNotice.none,
    this.noticeSeq = 0,
    this.sentIn,
    this.sentInSeq = 0,
    this.failure,
  });

  /// `null` until the first local read.
  final RoomView? view;
  final bool sending;

  /// Bumps each time Ready is sent, so the page shows the confirmation again.
  final int sentSeq;
  final bool failed;

  /// "Next in" is being written.
  final bool moving;
  final RoomNotice notice;
  final int noticeSeq;

  /// The patient just called or sent in (here or at reception), for the call bar; [sentInSeq]
  /// bumps with each one.
  final SentIn? sentIn;
  final int sentInSeq;

  /// Why the last "Next in" was refused (shown with [RoomNotice.failed]).
  final Failure? failure;

  RoomState copyWith({
    RoomView? view,
    bool? sending,
    int? sentSeq,
    bool? failed,
    bool? moving,
    RoomNotice? notice,
    int? noticeSeq,
    SentIn? sentIn,
    int? sentInSeq,
    Failure? failure,
  }) => RoomState(
    view: view ?? this.view,
    sending: sending ?? this.sending,
    sentSeq: sentSeq ?? this.sentSeq,
    failed: failed ?? this.failed,
    moving: moving ?? this.moving,
    notice: notice ?? this.notice,
    noticeSeq: noticeSeq ?? this.noticeSeq,
    sentIn: sentIn ?? this.sentIn,
    sentInSeq: sentInSeq ?? this.sentInSeq,
    failure: failure ?? this.failure,
  );

  @override
  List<Object?> get props => <Object?>[
    view,
    sending,
    sentSeq,
    failed,
    moving,
    notice,
    noticeSeq,
    sentIn,
    sentInSeq,
    failure,
  ];
}

/// One doctor's room screen (specs/010 US7).
class RoomCubit extends Cubit<RoomState> {
  RoomCubit({
    required this.doctorId,
    required this.branchId,
    required this.clock,
    required this.repo,
    this.member,
    this.roomStepUsecase,
  }) : super(const RoomState());

  final String doctorId;
  final String branchId;
  final ClockService clock;
  final RoomRepository repo;

  /// The signed-in member: "Next in" is offered only with `queue.manage` (the server refuses it
  /// otherwise); a room-only doctor uses "Ready for next" and reception sends the patient in.
  final CurrentMember? member;

  /// The Desk's and the Queue's room writer; null hides "Next in".
  final RoomStepUsecase? roomStepUsecase;

  StreamSubscription<RoomView>? _sub;

  /// Tickets already on the call bar from this screen (called, or sent in), so a re-read of the
  /// same view does not call them again.
  final Set<String> _seenCalls = <String>{};
  bool _first = true;

  bool get canNextIn => roomStepUsecase != null && (member?.can(Permission.queueManage) ?? false);

  void start() {
    final DateTime day = ClinicTime.at(clock.now(), ClinicTime.clinicZone).date;
    _sub = repo.watch(doctorId, branchId, day).listen((RoomView v) {
      if (!isClosed) {
        emit(state.copyWith(view: v));
        _followCalls(v);
      }
    }, onError: (_) {});
  }

  /// A patient reception just called or sent in shows on the call bar of this PC too, so the
  /// doctor sees who is coming. What is already there when the screen opens is not called again.
  void _followCalls(RoomView v) {
    final List<TicketEntity> now = <TicketEntity>[
      if (v.current?.ticket case final TicketEntity t) t,
      for (final RoomPatient p in v.next)
        if (p.isCalled && p.ticket != null) p.ticket!,
    ];
    final List<TicketEntity> fresh = <TicketEntity>[
      for (final TicketEntity t in now)
        if (!_seenCalls.contains('${t.id}:${t.status.name}')) t,
    ];
    _seenCalls.addAll(<String>[for (final TicketEntity t in now) '${t.id}:${t.status.name}']);
    if (_first) {
      _first = false;
      return;
    }
    // Oldest first, so the newest ends on top of the bar.
    for (final TicketEntity t in fresh.reversed) {
      emit(state.copyWith(sentIn: SentIn(t), sentInSeq: state.sentInSeq + 1));
    }
  }

  /// "Ready for next": tells reception. Safe to press twice.
  Future<void> ready() async {
    if (state.sending) {
      return;
    }
    emit(state.copyWith(sending: true, failed: false));
    try {
      await repo.setReady(doctorId, branchId);
      if (!isClosed) {
        emit(state.copyWith(sending: false, sentSeq: state.sentSeq + 1));
      }
    } catch (_) {
      if (!isClosed) {
        emit(state.copyWith(sending: false, failed: true));
      }
    }
  }

  /// "Next", exactly as on the Desk card: the patient inside goes out and the head of the line is
  /// called (nobody goes in until "Came in ✓"). Not while the doctor is marked away today.
  Future<void> nextIn() async {
    final NextInPlan? plan = state.view?.nextIn;
    if (plan == null || (state.view?.away ?? false)) {
      return;
    }
    await _step(
      RoomStepParams.plan(member: member, plan: plan),
      called: plan.incoming,
    );
  }

  /// "Came in ✓": the doctor confirms the called patient [ticketId] is in the room.
  Future<void> wentIn(String ticketId) async {
    final NextInPlan? plan = state.view?.wentIn[ticketId];
    if (plan == null) {
      return;
    }
    await _step(RoomStepParams.plan(member: member, plan: plan));
  }

  /// "Done": the doctor is finished with the patient inside; nobody is called.
  Future<void> out() async {
    final TicketEntity? t = state.view?.current?.ticket;
    if (t == null) {
      return;
    }
    await _step(RoomStepParams.out(member: member, ticket: t));
  }

  /// Runs one room step; [called] is the patient "Next" calls (shown on the call bar here).
  Future<void> _step(RoomStepParams params, {TicketEntity? called}) async {
    final RoomStepUsecase? step = roomStepUsecase;
    if (step == null || state.moving) {
      return;
    }
    emit(state.copyWith(moving: true));
    final Either<Failure, NextInResult> r = await step(params: params);
    if (isClosed) {
      return;
    }
    final RoomNotice notice = r.fold(
      (_) => RoomNotice.failed,
      (NextInResult x) => switch (x) {
        Done() => RoomNotice.nextIn,
        Changed() => RoomNotice.changed,
        QueueEmpty() => RoomNotice.queueEmpty,
      },
    );
    emit(
      state.copyWith(
        moving: false,
        notice: notice,
        noticeSeq: state.noticeSeq + 1,
        failure: r.fold((Failure f) => f, (_) => null),
      ),
    );
    if (notice == RoomNotice.nextIn && called != null) {
      // Called here: shown at once, and not again when the view catches up.
      _seenCalls.add('${called.id}:${TicketStatus.called.name}');
      final String? undo = r.fold((_) => null, (NextInResult x) => x is Done ? x.undo : null);
      emit(
        state.copyWith(
          sentIn: SentIn(called.copyWith(status: TicketStatus.called), undoToken: undo),
          sentInSeq: state.sentInSeq + 1,
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
