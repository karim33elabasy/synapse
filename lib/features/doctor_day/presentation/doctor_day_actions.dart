import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/call_items/domain/call_items_usecases.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart';
import 'package:synapse/features/doctor_day/domain/usecases/money_task_usecases.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';

/// What the "Dr X today" sheet may do (specs/011, first slice). The usecases check the permission
/// again; [canManage] only decides which actions are shown.
class DoctorDayActions {
  const DoctorDayActions({
    required this.member,
    required this.canManage,
    this.canRecordAbsence = false,
    required this.clock,
    required this.watchBoard,
    required this.setStatus,
    required this.watchAffected,
    required this.nextPlaces,
    required this.apply,
    required this.dayChoices,
    this.openCalls,
    this.watchCalls,
    this.recordCall,
    required this.setStatuses,
    required this.paidFor,
    required this.settleMoney,
    required this.listPrice,
    this.watchDoctors,
    this.approvals,
    this.saveMoneyTask,
    this.finishMoneyTask,
    this.absence,
  });

  final CurrentMember? member;

  /// appointments.manage: stop bookings, mark not available, move and cancel patients.
  final bool canManage;

  /// doctors.absence: record, change and end a doctor's absence (specs/011 R13).
  final bool canRecordAbsence;
  final ClockService clock;
  final WatchDayBoardUsecase watchBoard;
  final SetDoctorDayStatusUsecase setStatus;
  final WatchAffectedUsecase watchAffected;
  final NextFreePlacesUsecase nextPlaces;
  final ApplyAbsenceUsecase apply;
  final WatchDayChoicesUsecase dayChoices;

  /// The call list after Apply, kept as call items on every PC ("Do now"). Null keeps the list on
  /// this sheet only (tests).
  final OpenCallItemsUsecase? openCalls;
  final WatchDoctorDayCallItemsUsecase? watchCalls;
  final RecordCallTryUsecase? recordCall;

  /// A longer absence: one override per branch and day.
  final SetDoctorDayStatusesUsecase setStatuses;

  /// What a waiting patient already paid, and what to do with it when he is moved or sent home.
  final PaidForUsecase paidFor;
  final SettleMoneyUsecase settleMoney;
  final ResolveListPriceUsecase listPrice;

  /// Every doctor of the clinic, for "Another doctor, same day" on another day or branch. Null
  /// offers only the doctors working today here.
  final WatchDoctorsUsecase? watchDoctors;

  /// "Ask a manager" for the money of a moved patient when the member may not give money back or
  /// cancel a bill (specs/007 T043). Null: the money buttons fail without the permission.
  final ApprovalAsker? approvals;

  /// A money step sent to a manager is kept as a synced row, so once approved it can be finished
  /// from any PC ("Do now") even after this sheet is closed. Null keeps it on this sheet only.
  final SaveMoneyTaskUsecase? saveMoneyTask;
  final FinishMoneyTaskUsecase? finishMoneyTask;

  /// The absence form and screen (specs/011 US1); null hides "Away…".
  final AbsenceActions? absence;
}
