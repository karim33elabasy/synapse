import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/call_items/presentation/manager/absence_calls_cubit.dart';
import 'package:synapse/features/doctor_day/domain/usecases/absence_usecases.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';

/// What the absence form and the absence screen may do (specs/011 US1). The use cases check the
/// permission again.
class AbsenceActions {
  const AbsenceActions({
    required this.member,
    required this.clock,
    required this.record,
    required this.watchAbsence,
    required this.watchAffected,
    required this.watchOfDoctor,
    required this.periods,
    required this.watchDoctors,
    required this.decide,
    required this.sameForAll,
    required this.undo,
    required this.substitutes,
    required this.nextPlaces,
    required this.price,
    this.calls,
    this.change,
    this.end,
    this.saveShift,
    this.previewShift,
    this.hours,
    this.paidFor,
    this.settleMoney,
  });

  final CurrentMember? member;
  final ClockService clock;
  final RecordAbsenceUsecase record;
  final WatchAbsenceUsecase watchAbsence;
  final WatchAbsenceAffectedUsecase watchAffected;
  final WatchDoctorAbsencesUsecase watchOfDoctor;

  /// The doctor's periods of a day at a branch (the "part of a day" chips).
  final WatchDoctorPeriodsUsecase periods;

  /// Every doctor of the clinic: the default substitute and the names.
  final WatchDoctorsUsecase watchDoctors;

  /// The choices per patient (US2).
  final DecideAbsenceRowUsecase decide;
  final DecideSameForAllUsecase sameForAll;
  final UndoAbsenceDecisionUsecase undo;
  final SubstituteOptionsUsecase substitutes;

  /// The next free places of a doctor (a new time).
  final NextFreePlacesUsecase nextPlaces;

  /// A service's list price with a doctor (the "300 → 350 EGP" chip).
  final ResolveListPriceUsecase price;

  /// The call list of the absence (US3); null hides it.
  final CallListActions? calls;

  /// "Change dates" and "End absence" (US6); null hides them.
  final ChangeAbsenceUsecase? change;
  final EndAbsenceUsecase? end;

  /// "Late / leaves early…" on any day (US4); null hides it.
  final SaveShiftChangeUsecase? saveShift;

  /// Who a shift change touches, shown before saving; null shows no preview.
  final PreviewShiftChangeUsecase? previewShift;

  /// The doctor's schedule and day rows: the shift sheet compares with the SCHEDULED hours and
  /// opens with what is saved for the day (review B item 4). Null: the open periods are used.
  final WatchDoctorHoursUsecase? hours;

  /// The money of a paid patient after a new time, a cancel or sent home (US5); null hides it.
  final PaidForUsecase? paidFor;
  final SettleMoneyUsecase? settleMoney;

  /// Whether the member may record, change and end an absence (`doctors.absence`).
  bool get canRecord => member?.can(Permission.doctorsAbsence) ?? false;

  /// Whether the member may decide for the patients (`appointments.manage`).
  bool get canDecide => member?.can(Permission.appointmentsManage) ?? false;

  /// Whether the member works in [branchId] (the owner works in all), as the server's
  /// `_member_in_branch`.
  bool reaches(String branchId) {
    final CurrentMember? m = member;
    if (m == null) {
      return false;
    }
    return m.roleKey == RoleKey.owner || m.limits.branches.covers(branchId);
  }
}
