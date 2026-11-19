import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/doctor_day/domain/usecases/absence_usecases.dart';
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
