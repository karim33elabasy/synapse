import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/conflicts/domain/conflicts_repository.dart';

/// The four ways to settle a conflict.
enum ConflictFix { nextNumber, move, cancel, keepBoth }

class ConflictState extends Equatable {
  const ConflictState({
    this.conflict,
    this.bookings = const <ConflictBooking>[],
    this.targets = const <PeriodTarget>[],
    this.busy = false,
    this.tellPatientNo,
    this.resolved = false,
    this.failure,
  });

  final BookingConflict? conflict;
  final List<ConflictBooking> bookings;

  /// Other periods of the same doctor that day (for Move).
  final List<PeriodTarget> targets;
  final bool busy;

  /// Set after a renumber or move: the number the receptionist must tell the patient.
  final int? tellPatientNo;
  final bool resolved;
  final Failure? failure;

  bool get loaded => conflict != null;

  ConflictState copyWith({
    BookingConflict? conflict,
    List<ConflictBooking>? bookings,
    List<PeriodTarget>? targets,
    bool? busy,
    int? Function()? tellPatientNo,
    bool? resolved,
    Failure? Function()? failure,
  }) => ConflictState(
    conflict: conflict ?? this.conflict,
    bookings: bookings ?? this.bookings,
    targets: targets ?? this.targets,
    busy: busy ?? this.busy,
    tellPatientNo: tellPatientNo != null ? tellPatientNo() : this.tellPatientNo,
    resolved: resolved ?? this.resolved,
    failure: failure != null ? failure() : this.failure,
  );

  @override
  List<Object?> get props => <Object?>[
    conflict,
    bookings,
    targets,
    busy,
    tellPatientNo,
    resolved,
    failure,
  ];
}

/// One open conflict: who booked what, and the fixes (specs/010 US6).
class ConflictCubit extends Cubit<ConflictState> {
  ConflictCubit({
    required this.conflict,
    required this.member,
    required this.repo,
    required this.cancelUsecase,
  }) : super(const ConflictState());

  final BookingConflict conflict;
  final CurrentMember? member;
  final ConflictsRepository repo;
  final CancelAppointmentUsecase cancelUsecase;

  /// The fix to offer first for this kind of conflict.
  static ConflictFix suggestionFor(ConflictKind kind) => switch (kind) {
    ConflictKind.sameNumber => ConflictFix.nextNumber,
    ConflictKind.overLimit || ConflictKind.periodGone => ConflictFix.move,
    ConflictKind.timeClash => ConflictFix.move,
    ConflictKind.patientTwice => ConflictFix.cancel,
  };

  ConflictFix get suggestion => suggestionFor(conflict.kind);

  /// Whether this member may keep an extra booking without an approval.
  bool get canKeepBoth => member?.can(Permission.appointmentsOverbook) ?? false;

  Future<void> load() async {
    emit(state.copyWith(conflict: conflict, busy: true));
    try {
      final List<ConflictBooking> b = await repo.bookings(conflict.appointmentIds);
      final List<PeriodTarget> t = conflict.periodId == null
          ? const <PeriodTarget>[]
          : await repo.otherPeriods(
              conflict.doctorId,
              conflict.branchId,
              conflict.date,
              conflict.periodId!,
            );
      if (!isClosed) {
        emit(state.copyWith(bookings: b, targets: t, busy: false));
      }
    } on Failure catch (f) {
      _fail(f);
    }
  }

  /// The first period with room, for the suggested move.
  PeriodTarget? get suggestedTarget {
    for (final PeriodTarget t in state.targets) {
      if (t.hasRoom) {
        return t;
      }
    }
    return null;
  }

  Future<void> giveNextNumber(String appointmentId) => _run(() async {
    final int no = await repo.giveNextNumber(appointmentId);
    return no;
  });

  Future<void> move(String appointmentId, String periodId) =>
      _run(() => repo.moveToPeriod(appointmentId, periodId));

  Future<void> keepBoth(
    String appointmentId, {
    required String reasonCode,
    String? reasonText,
    String? approvalId,
  }) {
    if (!canKeepBoth && approvalId == null) {
      _fail(const NotAllowedFailure());
      return Future<void>.value();
    }
    return _run(() async {
      await repo.keepBoth(
        appointmentId,
        reasonCode: reasonCode,
        reasonText: reasonText,
        approvalId: approvalId,
      );
      return null;
    });
  }

  Future<void> cancel(String appointmentId, String reasonCode, {String? reasonText}) async {
    ConflictBooking? b;
    for (final ConflictBooking x in state.bookings) {
      if (x.appointment.id == appointmentId) {
        b = x;
      }
    }
    if (b == null) {
      return;
    }
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, Unit> r = await cancelUsecase(
      params: CancelParams(
        member: member,
        appointment: b.appointment,
        reasonCode: reasonCode,
        reasonText: reasonText,
      ),
    );
    if (isClosed) {
      return;
    }
    r.fold(_fail, (_) => emit(state.copyWith(busy: false, resolved: true)));
  }

  Future<void> _run(Future<int?> Function() fix) async {
    emit(state.copyWith(busy: true, failure: () => null));
    try {
      final int? no = await fix();
      if (!isClosed) {
        emit(state.copyWith(busy: false, resolved: true, tellPatientNo: () => no));
      }
    } on Failure catch (f) {
      _fail(f);
    }
  }

  void _fail(Failure f) {
    if (!isClosed) {
      emit(state.copyWith(busy: false, failure: () => f));
    }
  }
}
