import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';

/// What the doctor screens may do, and the usecases that do it. The usecases check the permission
/// again; the flags only decide which buttons are shown.
class DoctorActions {
  const DoctorActions({
    required this.canManageDoctors,
    required this.canManagePrices,
    required this.member,
    required this.saveUsecase,
    required this.setActiveUsecase,
    required this.setRuleUsecase,
    required this.setPriceUsecase,
    required this.savePeriodUsecase,
    required this.endPeriodUsecase,
    required this.copyPeriodUsecase,
    required this.saveDatedScheduleUsecase,
    required this.watchSchedulesUsecase,
    required this.watchPeriodsUsecase,
    required this.watchCalendarUsecase,
    required this.watchBranchesUsecase,
  });

  /// doctors.manage: add, edit, turn off, and change the services a doctor offers.
  final bool canManageDoctors;

  /// catalog.manage: set a doctor's own price.
  final bool canManagePrices;
  final CurrentMember? member;
  final SaveDoctorUsecase saveUsecase;
  final SetDoctorActiveUsecase setActiveUsecase;
  final SetServiceRuleUsecase setRuleUsecase;
  final SetDoctorPriceUsecase setPriceUsecase;
  final SavePeriodUsecase savePeriodUsecase;
  final EndPeriodUsecase endPeriodUsecase;
  final CopyPeriodUsecase copyPeriodUsecase;
  final SaveDatedScheduleUsecase saveDatedScheduleUsecase;
  final WatchSchedulesUsecase watchSchedulesUsecase;
  final WatchPeriodsUsecase watchPeriodsUsecase;
  final WatchClinicCalendarUsecase watchCalendarUsecase;
  final WatchBranchesUsecase watchBranchesUsecase;
}
