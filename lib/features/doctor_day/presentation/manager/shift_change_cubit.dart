import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/shift_change.dart';
import 'package:synapse/features/doctor_day/domain/usecases/absence_usecases.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

class ShiftChangeState {
  const ShiftChangeState({
    required this.day,
    this.shiftStarts,
    this.shiftEnds,
    this.startMin,
    this.endsMin,
    this.note = '',
    this.loaded = false,
    this.saving = false,
    this.failure,
    this.saved,
  });

  final DateTime day;

  /// The doctor's scheduled hours that day at the branch; null when he has none.
  final int? shiftStarts;
  final int? shiftEnds;
  final int? startMin;
  final int? endsMin;
  final String note;
  final bool loaded;
  final bool saving;
  final Failure? failure;
  final ShiftSaved? saved;

  bool get hasHours => shiftStarts != null && shiftEnds != null;

  ShiftChange? change(String doctorId, String branchId) => !hasHours
      ? null
      : ShiftChange(
          doctorId: doctorId,
          branchId: branchId,
          date: ScheduleModel.formatDate(day),
          shiftStarts: shiftStarts!,
          shiftEnds: shiftEnds!,
          startMin: startMin,
          endsMin: endsMin,
          note: note,
        );

  ShiftChangeState copyWith({
    DateTime? day,
    int? shiftStarts,
    int? shiftEnds,
    bool clearHours = false,
    int? startMin,
    bool clearStart = false,
    int? endsMin,
    bool clearEnd = false,
    String? note,
    bool? loaded,
    bool? saving,
    Failure? failure,
    bool clearFailure = false,
    ShiftSaved? saved,
  }) => ShiftChangeState(
    day: day ?? this.day,
    shiftStarts: clearHours ? null : (shiftStarts ?? this.shiftStarts),
    shiftEnds: clearHours ? null : (shiftEnds ?? this.shiftEnds),
    startMin: clearStart ? null : (startMin ?? this.startMin),
    endsMin: clearEnd ? null : (endsMin ?? this.endsMin),
    note: note ?? this.note,
    loaded: loaded ?? this.loaded,
    saving: saving ?? this.saving,
    failure: clearFailure ? null : (failure ?? this.failure),
    saved: saved ?? this.saved,
  );
}

/// "Late / leaves early…" for any day from today (specs/011 US4): the day, the new start and/or
/// end inside the doctor's hours that day, then save.
class ShiftChangeCubit extends Cubit<ShiftChangeState> {
  ShiftChangeCubit({required this.actions, required this.doctor, required this.branchId})
    : super(ShiftChangeState(day: ClinicTime.at(actions.clock.now(), ClinicTime.clinicZone).date));

  final AbsenceActions actions;
  final DoctorEntity doctor;
  final String branchId;

  StreamSubscription<Either<Failure, List<PeriodDay>>>? _periods;

  DateTime get today => ClinicTime.at(actions.clock.now(), ClinicTime.clinicZone).date;

  void start() => _watchHours();

  void _watchHours() {
    unawaited(_periods?.cancel());
    _periods = actions
        .periods(params: (doctorId: doctor.id, branchId: branchId, date: state.day))
        .listen((Either<Failure, List<PeriodDay>> r) {
          if (isClosed) {
            return;
          }
          final List<PeriodEntity> ps = <PeriodEntity>[
            for (final PeriodDay p in r.getOrElse(() => const <PeriodDay>[])) p.period,
          ];
          if (ps.isEmpty) {
            emit(state.copyWith(clearHours: true, loaded: true));
            return;
          }
          int starts = ps.first.startsMin;
          int ends = 0;
          for (final PeriodEntity p in ps) {
            final int e = p.endsNextDay ? 24 * 60 : p.endsMin;
            starts = p.startsMin < starts ? p.startsMin : starts;
            ends = e > ends ? e : ends;
          }
          emit(state.copyWith(shiftStarts: starts, shiftEnds: ends, loaded: true));
        });
  }

  void setDay(DateTime? d) {
    if (d == null) {
      return;
    }
    emit(
      state.copyWith(
        day: DateTime(d.year, d.month, d.day),
        loaded: false,
        clearStart: true,
        clearEnd: true,
        clearFailure: true,
      ),
    );
    _watchHours();
  }

  void setStart(int? m) => emit(state.copyWith(startMin: m, clearStart: m == null));

  void setEnd(int? m) => emit(state.copyWith(endsMin: m, clearEnd: m == null));

  void setNote(String t) => emit(state.copyWith(note: t));

  bool get canSave =>
      !state.saving &&
      state.saved == null &&
      actions.saveShift != null &&
      (state.change(doctor.id, branchId)?.isValid ?? false);

  Future<void> save() async {
    final ShiftChange? c = state.change(doctor.id, branchId);
    final SaveShiftChangeUsecase? save = actions.saveShift;
    if (c == null || save == null || !canSave) {
      return;
    }
    emit(state.copyWith(saving: true, clearFailure: true));
    final Either<Failure, ShiftSaved> r = await save(
      params: (member: actions.member, change: c, today: today),
    );
    if (!isClosed) {
      r.fold(
        (Failure f) => emit(state.copyWith(saving: false, failure: f)),
        (ShiftSaved s) => emit(state.copyWith(saving: false, saved: s)),
      );
    }
  }

  @override
  Future<void> close() async {
    await _periods?.cancel();
    return super.close();
  }
}
