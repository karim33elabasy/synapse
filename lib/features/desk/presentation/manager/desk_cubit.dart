import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/domain/desk_repository.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/domain/next_in.dart';
import 'package:synapse/features/desk/domain/to_pay.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';

/// What the page should tell the receptionist after an action.
enum DeskNotice { none, done, changed, queueEmpty }

/// Result of pressing [Arrived].
enum ArrivedOutcome { arrived, needsProfile, failed }

class DeskState extends Equatable {
  const DeskState({
    this.snapshot,
    this.doNow = const <DoNowItem>[],
    this.toPay = const <ToPayRow>[],
    this.branchSettings = const BookingSettings(),
    this.notice = DeskNotice.none,
    this.undoToken,
    this.noticeSeq = 0,
    this.failure,
  });

  /// `null` until the first read of local data (the page shows a skeleton).
  final DeskSnapshot? snapshot;
  final List<DoNowItem> doNow;
  final List<ToPayRow> toPay;
  final BookingSettings branchSettings;
  final DeskNotice notice;

  /// Present only while the 5-second Undo is offered.
  final String? undoToken;

  /// Bumps on every notice so the page shows the same notice twice.
  final int noticeSeq;
  final Failure? failure;

  bool get loaded => snapshot != null;

  DeskState copyWith({
    DeskSnapshot? snapshot,
    List<DoNowItem>? doNow,
    List<ToPayRow>? toPay,
    BookingSettings? branchSettings,
    DeskNotice? notice,
    String? Function()? undoToken,
    int? noticeSeq,
    Failure? Function()? failure,
  }) => DeskState(
    snapshot: snapshot ?? this.snapshot,
    doNow: doNow ?? this.doNow,
    toPay: toPay ?? this.toPay,
    branchSettings: branchSettings ?? this.branchSettings,
    notice: notice ?? this.notice,
    undoToken: undoToken != null ? undoToken() : this.undoToken,
    noticeSeq: noticeSeq ?? this.noticeSeq,
    failure: failure != null ? failure() : this.failure,
  );

  @override
  List<Object?> get props => <Object?>[
    snapshot,
    doNow,
    toPay,
    branchSettings,
    notice,
    undoToken,
    noticeSeq,
    failure,
  ];
}

/// The Desk: one screen of doctor cards, what to do now and what to collect (specs/010 US4).
class DeskCubit extends Cubit<DeskState> {
  DeskCubit({
    required this.branchId,
    required this.member,
    required this.clock,
    required this.repo,
    required this.policy,
    required this.arriveUsecase,
  }) : super(const DeskState());

  final String branchId;
  final CurrentMember? member;
  final ClockService clock;
  final DeskRepository repo;
  final PolicyRepository policy;
  final ArriveUsecase arriveUsecase;

  StreamSubscription<DeskSnapshot>? _snap;
  StreamSubscription<BookingSettings>? _settings;
  Timer? _undoTimer;

  void start() {
    final DateTime day = ClinicTime.at(clock.now(), ClinicTime.clinicZone).date;
    _settings = policy.watchFor(branchId: branchId, doctorId: '').listen((BookingSettings s) {
      if (!isClosed) {
        emit(state.copyWith(branchSettings: s));
        _rebuild();
      }
    }, onError: (_) {});
    _snap = repo.watch(branchId, day).listen((DeskSnapshot s) {
      if (!isClosed) {
        emit(state.copyWith(snapshot: s));
        _rebuild();
      }
    }, onError: (_) {});
  }

  void _rebuild() {
    final DeskSnapshot? s = state.snapshot;
    if (s != null) {
      emit(state.copyWith(doNow: doNow(s, state.branchSettings), toPay: toPay(s)));
    }
  }

  void _notice(DeskNotice n, {String? undo}) {
    _undoTimer?.cancel();
    emit(state.copyWith(notice: n, undoToken: () => undo, noticeSeq: state.noticeSeq + 1));
    if (undo != null) {
      _undoTimer = Timer(const Duration(seconds: 5), () {
        if (!isClosed && state.undoToken == undo) {
          emit(state.copyWith(undoToken: () => null));
        }
      });
    }
  }

  void _applyResult(NextInResult r) {
    switch (r) {
      case Done(:final String undo):
        _notice(DeskNotice.done, undo: undo);
      case Changed():
        _notice(DeskNotice.changed);
      case QueueEmpty():
        _notice(DeskNotice.queueEmpty);
    }
  }

  /// "Next in" for one doctor: the card's in-room ticket goes out, the head of the queue goes in.
  Future<void> nextIn(String doctorId) async {
    final DeskSnapshot? s = state.snapshot;
    if (s == null) {
      return;
    }
    final String? shown = s.inRoomOf(doctorId)?.id;
    final NextInPlan plan = planNextIn(s, doctorId, shown, rule: state.branchSettings.queueRule);
    _applyResult(await repo.applyNextIn(plan));
  }

  /// "Out": the patient in the room is done and nobody goes in.
  Future<void> out(String doctorId) async {
    final String? shown = state.snapshot?.inRoomOf(doctorId)?.id;
    if (shown == null) {
      _notice(DeskNotice.changed);
      return;
    }
    _applyResult(await repo.out(doctorId, shown));
  }

  /// Undo within the 5-second window. Returns whether the move was reversed.
  Future<bool> undo() async {
    final String? token = state.undoToken;
    if (token == null) {
      return false;
    }
    _undoTimer?.cancel();
    emit(state.copyWith(undoToken: () => null));
    final bool ok = await repo.undo(token);
    if (!ok) {
      _notice(DeskNotice.changed);
    }
    return ok;
  }

  /// [Arrived] for a booked patient. A phone-booked contact must complete their profile first.
  Future<ArrivedOutcome> arrived(String appointmentId) async {
    final DeskSnapshot? s = state.snapshot;
    if (s == null) {
      return ArrivedOutcome.failed;
    }
    AppointmentEntity? a;
    for (final AppointmentEntity x in s.appts) {
      if (x.id == appointmentId) {
        a = x;
      }
    }
    if (a == null) {
      return ArrivedOutcome.failed;
    }
    if (s.needsCompletion.contains(a.contactId)) {
      return ArrivedOutcome.needsProfile;
    }
    final Either<Failure, TicketEntity> r = await arriveUsecase(
      params: ArriveParams(member: member, appointment: a, settings: state.branchSettings),
    );
    return r.fold((Failure f) {
      emit(state.copyWith(failure: () => f));
      return ArrivedOutcome.failed;
    }, (_) => ArrivedOutcome.arrived);
  }

  /// Runs the one primary action of a list item. Returns the item when the page must open
  /// something (a profile form, the conflict, the approval, the cash drawer…); `null` when done here.
  Future<DoNowItem?> act(DoNowItem item) async {
    switch (item.action) {
      case DoNowAction.nextIn:
        await nextIn(
          item.kind == DoNowKind.doctorReady || item.kind == DoNowKind.roomEmpty
              ? item.subjectId
              : '',
        );
        return null;
      case DoNowAction.arrived:
        final ArrivedOutcome o = await arrived(item.subjectId);
        return o == ArrivedOutcome.needsProfile ? item : null;
      case DoNowAction.collect:
      case DoNowAction.call:
      case DoNowAction.completeProfile:
      case DoNowAction.openConflict:
      case DoNowAction.openApproval:
      case DoNowAction.confirm:
      case DoNowAction.openSyncIssue:
      case DoNowAction.openCash:
        return item;
    }
  }

  @override
  Future<void> close() async {
    _undoTimer?.cancel();
    await _snap?.cancel();
    await _settings?.cancel();
    return super.close();
  }
}
