import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/call_items/domain/call_items_usecases.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart';

/// What the "Dr X today" sheet may do (specs/011, first slice). The usecases check the permission
/// again; [canManage] only decides which actions are shown.
class DoctorDayActions {
  const DoctorDayActions({
    required this.member,
    required this.canManage,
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
  });

  final CurrentMember? member;

  /// appointments.manage: stop bookings, mark not available, move and cancel patients.
  final bool canManage;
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
}
