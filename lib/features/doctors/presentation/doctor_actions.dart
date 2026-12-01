import 'package:flutter/widgets.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/region/online_preset_remote.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/usecases/charge_rules_usecases.dart';
import 'package:synapse/features/doctor_day/presentation/doctor_day_actions.dart';
import 'package:synapse/features/doctors/domain/usecases/day_week_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';

/// What the doctor screens may do, and the usecases that do it. The usecases check the permission
/// again; the flags only decide which buttons are shown.
class DoctorActions {
  const DoctorActions({
    required this.canManageDoctors,
    required this.canManagePrices,
    required this.member,
    this.addSpecialty,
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
    required this.watchTodayUsecase,
    required this.watchBranchWeekUsecase,
    required this.watchSyncStatusUsecase,
    this.setFollowUpUsecase,
    this.dayActions,
    this.canBookingSettings = false,
    this.canOnlineSettings = false,
    this.onlinePresets,
    this.canSeePay = false,
    this.policies,
    this.clinicFollowUp,
    this.watchChargeRules,
    this.setChargeRule,
  });

  /// The automatic visit charges (phase 2): the doctor's own beside the specialty's, per service.
  final WatchChargeRulesUsecase? watchChargeRules;
  final SetChargeRuleUsecase? setChargeRule;

  /// Changes the doctor's booking rules on «الحجز والمتابعة» (`booking.settings`); others read them.
  final bool canBookingSettings;

  /// Changes the doctor's online booking (`booking.online_settings`); others read it.
  final bool canOnlineSettings;

  /// Applies an online-booking preset; null leaves the preset cards inert.
  final OnlinePresetRemote? onlinePresets;

  /// Opens the doctor's pay plan («الحساب»).
  final bool canSeePay;

  /// The booking policy rows and their writes; null hides «الحجز والمتابعة».
  final PolicyRepository? policies;

  /// The clinic's follow-up rule (what a doctor and specialty without their own follow).
  final FollowUpPolicy Function()? clinicFollowUp;

  /// "Dr X today" from the Today view (specs/011); null hides it.
  final DoctorDayActions? dayActions;

  /// Saves the doctor's own follow-up rule; null hides the "Follow-up rule" button.
  final SetDoctorFollowUpUsecase? setFollowUpUsecase;

  /// doctors.manage: add, edit, turn off, and change the services a doctor offers.
  final bool canManageDoctors;

  /// catalog.manage: set a doctor's own price.
  final bool canManagePrices;
  final CurrentMember? member;

  /// Opens "new specialty" and returns its id (the doctor form offers it when set).
  final Future<DepartmentEntity?> Function(BuildContext context)? addSpecialty;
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
  final WatchTodayUsecase watchTodayUsecase;
  final WatchBranchWeekUsecase watchBranchWeekUsecase;

  /// The sync status, for the "brought up to date" line; null hides the line.
  final WatchSyncStatusUsecase? watchSyncStatusUsecase;
}
