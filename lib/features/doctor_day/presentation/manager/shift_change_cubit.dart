import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/doctor_day/domain/entities/shift_change.dart';
import 'package:synapse/features/doctor_day/domain/usecases/absence_usecases.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

class ShiftChangeState {
  const ShiftChangeState({
    required this.day,
    this.shiftStarts,
    this.shiftEnds,
    this.savedStart,
    this.savedEnd,
    this.startMin,
    this.endsMin,
    this.note = '',
    this.loaded = false,
    this.saving = false,
    this.failure,
    this.saved,
    this.preview,
    this.crossesMidnight = false,
  });

  final DateTime day;

  /// The doctor's SCHEDULED hours that day at the branch (the day's own change not applied); null
  /// when he has none. An end past midnight is capped at 24:00 (a day row stops at midnight).
  final int? shiftStarts;
  final int? shiftEnds;

  /// What is saved for that day now (null: as scheduled): the sheet opens with them.
  final int? savedStart;
  final int? savedEnd;
  final int? startMin;
  final int? endsMin;
  final String note;
  final bool loaded;
  final bool saving;
  final Failure? failure;
  final ShiftSaved? saved;

  /// Who the change touches (before saving); null while not computed.
  final ShiftPreview? preview;

  /// The schedule runs past midnight: a time after 00:00 cannot be recorded on this day.
  final bool crossesMidnight;

  bool get hasHours => shiftStarts != null && shiftEnds != null;

  bool get hasSaved => savedStart != null || savedEnd != null;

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
          savedStart: savedStart,
          savedEnd: savedEnd,
          note: note,
        );

  ShiftChangeState copyWith({
    DateTime? day,
    int? shiftStarts,
    int? shiftEnds,
    bool clearHours = false,
    int? Function()? savedStart,
    int? Function()? savedEnd,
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
    ShiftPreview? Function()? preview,
    bool? crossesMidnight,
  }) => ShiftChangeState(
    day: day ?? this.day,
    shiftStarts: clearHours ? null : (shiftStarts ?? this.shiftStarts),
    shiftEnds: clearHours ? null : (shiftEnds ?? this.shiftEnds),
    savedStart: savedStart == null ? this.savedStart : savedStart(),
    savedEnd: savedEnd == null ? this.savedEnd : savedEnd(),
    startMin: clearStart ? null : (startMin ?? this.startMin),
    endsMin: clearEnd ? null : (endsMin ?? this.endsMin),
    note: note ?? this.note,
    loaded: loaded ?? this.loaded,
    saving: saving ?? this.saving,
    failure: clearFailure ? null : (failure ?? this.failure),
    saved: saved ?? this.saved,
    preview: preview == null ? this.preview : preview(),
    crossesMidnight: crossesMidnight ?? this.crossesMidnight,
  );
}

/// "Late / leaves early…" for any day from today (specs/011 US4). Review B item 4:
///
/// - the times are checked against the doctor's SCHEDULED hours, never the already-changed day, so
///   a time can be moved later again, back, or to the schedule ("Back to his hours");
/// - the sheet opens with what is saved for the day, so a second save never wipes the first;
/// - closed or full days still show his hours (they are about new bookings, not his presence);
/// - a reason is required (FR-005), and the patients touched are shown before saving; nothing
///   moves by itself (FR-011).
class ShiftChangeCubit extends Cubit<ShiftChangeState> {
  ShiftChangeCubit({required this.actions, required this.doctor, required this.branchId})
    : super(ShiftChangeState(day: ClinicTime.at(actions.clock.now(), ClinicTime.clinicZone).date));

  final AbsenceActions actions;
  final DoctorEntity doctor;
  final String branchId;

  StreamSubscription<dynamic>? _hours;
  Timer? _previewTimer;
  int _previewSeq = 0;

  DateTime get today => ClinicTime.at(actions.clock.now(), ClinicTime.clinicZone).date;

  void start() => _watchHours();

  void _watchHours() {
    unawaited(_hours?.cancel());
    final WatchDoctorHoursUsecase? hours = actions.hours;
    if (hours != null) {
      _hours = hours(params: doctor.id).listen((Either<Failure, DoctorHours> r) {
        if (isClosed) {
          return;
        }
        r.fold((_) => emit(state.copyWith(clearHours: true, loaded: true)), _onHours);
      });
      return;
    }
    // Without the schedule source (older wiring): the periods open that day.
    _hours = actions
        .periods(params: (doctorId: doctor.id, branchId: branchId, date: state.day))
        .listen((Either<Failure, List<PeriodDay>> r) {
          if (isClosed) {
            return;
          }
          _onPeriods(<PeriodEntity>[
            for (final PeriodDay p in r.getOrElse(() => const <PeriodDay>[])) p.period,
          ], null);
        });
  }

  void _onHours(DoctorHours h) {
    final String key = ScheduleModel.formatDate(state.day);
    DoctorDayStatus? saved;
    for (final DoctorDayStatus s in h.dayStatuses) {
      if (s.date == key && s.branchId == branchId) {
        saved = s;
      }
    }
    _onPeriods(h.on(state.day, branchId: branchId), saved);
  }

  void _onPeriods(List<PeriodEntity> ps, DoctorDayStatus? saved) {
    if (ps.isEmpty) {
      emit(state.copyWith(clearHours: true, loaded: true));
      return;
    }
    int starts = ps.first.startsMin;
    int ends = 0;
    bool overnight = false;
    for (final PeriodEntity p in ps) {
      final int e = p.endsNextDay ? 24 * 60 : p.endsMin;
      overnight = overnight || p.endsNextDay;
      starts = p.startsMin < starts ? p.startsMin : starts;
      ends = e > ends ? e : ends;
    }
    final bool first = !state.loaded;
    final int? savedStart = saved?.startMin;
    final int? savedEnd = saved?.dayEndMin;
    emit(
      state.copyWith(
        shiftStarts: starts,
        shiftEnds: ends,
        crossesMidnight: overnight,
        savedStart: () => savedStart,
        savedEnd: () => savedEnd,
        // Open with what is saved (never an empty form that would wipe it on save).
        startMin: first ? savedStart : null,
        clearStart: first && savedStart == null,
        endsMin: first ? savedEnd : null,
        clearEnd: first && savedEnd == null,
        loaded: true,
      ),
    );
    if (first) {
      _schedulePreview();
    }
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
        savedStart: () => null,
        savedEnd: () => null,
        preview: () => null,
      ),
    );
    _watchHours();
  }

  void setStart(int? m) {
    emit(state.copyWith(startMin: m, clearStart: m == null));
    _schedulePreview();
  }

  void setEnd(int? m) {
    emit(state.copyWith(endsMin: m, clearEnd: m == null));
    _schedulePreview();
  }

  void setNote(String t) => emit(state.copyWith(note: t));

  /// «رجّع مواعيده الأصلية»: back to the scheduled hours (saving clears the day's change).
  void resetToSchedule() {
    emit(state.copyWith(clearStart: true, clearEnd: true));
    _schedulePreview();
  }

  bool get canSave =>
      !state.saving &&
      state.saved == null &&
      actions.saveShift != null &&
      (state.change(doctor.id, branchId)?.isValid ?? false);

  void _schedulePreview() {
    _previewTimer?.cancel();
    _previewTimer = Timer(const Duration(milliseconds: 250), () => unawaited(refreshPreview()));
  }

  /// Recomputes who the change touches (no write).
  Future<void> refreshPreview() async {
    final PreviewShiftChangeUsecase? u = actions.previewShift;
    final ShiftChange? c = state.change(doctor.id, branchId);
    if (u == null || c == null) {
      return;
    }
    final ShiftProblem? p = c.problem;
    if (p == ShiftProblem.badStart || p == ShiftProblem.badEnd) {
      emit(state.copyWith(preview: () => null));
      return;
    }
    final int seq = ++_previewSeq;
    final Either<Failure, ShiftPreview> r = await u(params: c);
    if (isClosed || seq != _previewSeq) {
      return;
    }
    emit(state.copyWith(preview: () => r.fold((_) => null, (ShiftPreview v) => v)));
  }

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
    _previewTimer?.cancel();
    await _hours?.cancel();
    return super.close();
  }
}
