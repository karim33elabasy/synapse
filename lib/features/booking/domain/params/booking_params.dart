import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/period_capacity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

class BookParams {
  const BookParams({
    required this.member,
    required this.contactId,
    required this.doctorId,
    required this.branchId,
    required this.date,
    required this.startsMin,
    required this.minutes,
    required this.settings,
    this.itemId,
    this.kind = AppointmentKind.newVisit,
    this.source = AppointmentSource.desk,
    this.notes,
    this.sameDayConfirmed = false,
    this.kindSuggested,
    this.followUpOf,
    this.bookingMode = AppointmentBookingMode.fixedTime,
    this.periodId,
    this.bookingNo,
    this.policySnapshot,
    this.isExtra = false,
    this.extraReasonCode,
    this.extraReasonText,
    this.extraApprovedBy,
    this.extraApprovalId,
    this.id,
  });

  final CurrentMember? member;
  final String contactId;
  final String doctorId;
  final String branchId;

  /// The entry service the system chose (the doctor's consultation or follow-up), never typed.
  final String? itemId;

  /// What the system suggested; an audit row is kept when [kind] differs.
  final AppointmentKind? kindSuggested;

  /// The visit a follow-up follows.
  final String? followUpOf;

  /// The clinic day (midnight).
  final DateTime date;
  final int startsMin;
  final int minutes;

  /// The doctor's booking settings in force (the doctor's row over the clinic defaults).
  final BookingSettings settings;
  final AppointmentKind kind;
  final AppointmentSource source;
  final String? notes;

  // Slice 010: how the booking takes its place, and the policy frozen at booking time.
  final AppointmentBookingMode bookingMode;
  final String? periodId;
  final int? bookingNo;
  final Map<String, Object?>? policySnapshot;
  final bool isExtra;
  final String? extraReasonCode;
  final String? extraReasonText;
  final String? extraApprovedBy;
  final String? extraApprovalId;

  /// Pre-made appointment id (an approval's subject is this id before the row exists).
  final String? id;

  /// The receptionist confirmed a second booking of the patient with the doctor that day.
  final bool sameDayConfirmed;
}

class RescheduleParams {
  const RescheduleParams({
    required this.member,
    required this.appointment,
    required this.date,
    required this.startsMin,
    required this.settings,
    this.doctorId,
    this.reason,
  });

  final CurrentMember? member;
  final AppointmentEntity appointment;
  final String? doctorId;
  final DateTime date;
  final int startsMin;
  final BookingSettings settings;

  /// Why it moved (a reason code such as `doctor_absent`), kept on the audit row and the history.
  final String? reason;
}

class CancelParams {
  const CancelParams({
    required this.member,
    required this.appointment,
    required this.reasonCode,
    this.reasonText,
  });

  final CurrentMember? member;
  final AppointmentEntity appointment;
  final String? reasonCode;
  final String? reasonText;
}

/// Reception's answer to a website request that holds a place (specs/024 FR-034a): confirm makes it a
/// booking; decline (with a reason of 3+ characters) frees the place and the person stays a lead.
class AnswerRequestParams {
  const AnswerRequestParams({
    required this.member,
    required this.appointment,
    required this.confirm,
    this.reason,
  });

  final CurrentMember? member;
  final AppointmentEntity appointment;
  final bool confirm;
  final String? reason;
}

enum ConfirmOutcome { confirmed, noAnswer, cancelled }

class ConfirmCallParams {
  const ConfirmCallParams({
    required this.member,
    required this.appointment,
    required this.outcome,
    this.reasonCode,
    this.reasonText,
  });

  final CurrentMember? member;
  final AppointmentEntity appointment;
  final ConfirmOutcome outcome;
  final String? reasonCode;
  final String? reasonText;
}

/// Books into a period (slice 010). The usecase resolves the policy, freezes it and checks the load.
class BookPeriodParams {
  const BookPeriodParams({
    required this.member,
    required this.contactId,
    required this.doctorId,
    required this.branchId,
    required this.date,
    required this.period,
    this.mode = AppointmentBookingMode.period,
    this.itemId,
    this.kind = AppointmentKind.newVisit,
    this.source = AppointmentSource.desk,
    this.notes,
    this.kindSuggested,
    this.followUpOf,
    this.sameDayConfirmed = false,
    this.overbook = false,
    this.extraReasonCode,
    this.extraReasonText,
    this.extraApprovalId,
    this.appointmentId,
  });

  final CurrentMember? member;
  final String contactId;
  final String doctorId;
  final String branchId;
  final DateTime date;
  final PeriodEntity period;

  /// Pre-made id so an overbook approval can name the appointment before it exists.
  final String? appointmentId;

  /// `period` or `booking_order`.
  final AppointmentBookingMode mode;
  final String? itemId;
  final AppointmentKind kind;
  final AppointmentSource source;
  final String? notes;
  final AppointmentKind? kindSuggested;
  final String? followUpOf;
  final bool sameDayConfirmed;

  /// The receptionist chose to book above the limit (after a `full_*` decision).
  final bool overbook;
  final String? extraReasonCode;
  final String? extraReasonText;
  final String? extraApprovalId;
}

/// What `BookPeriod` did: [id] when it booked, otherwise the [decision] the screen must handle.
class BookPeriodOutcome {
  const BookPeriodOutcome({required this.decision, this.id});

  final BookDecision decision;
  final String? id;

  bool get booked => id != null;
}

/// «تسجيل زيارة فاتت» (review B item 5): a visit that happened on an earlier day (the system was down).
class PastVisitParams {
  const PastVisitParams({
    required this.member,
    required this.contactId,
    required this.patientName,
    required this.doctorId,
    required this.branchId,
    required this.date,
    required this.reason,
    this.startsMin,
    this.ownerTaskTitle = '',
    this.ownerTaskNote = '',
  });

  final CurrentMember? member;
  final String contactId;
  final String patientName;
  final String doctorId;
  final String branchId;

  /// The visit's day (clinic date): before today, at most [PastVisitRules.maxDaysBack] days back.
  final DateTime date;

  /// When it happened (clinic minutes); null: not known.
  final int? startsMin;

  /// Why it is recorded late («السيستم كان واقع»): required.
  final String reason;

  /// The owner's task, in the words of the person recording it.
  final String ownerTaskTitle;
  final String ownerTaskNote;
}

/// The limits of a past visit.
abstract final class PastVisitRules {
  static const int maxDaysBack = 30;

  /// Null when [date] may be recorded on [today] (both clinic dates); else why not.
  static String? refusal(DateTime date, DateTime today) {
    final DateTime d = DateTime(date.year, date.month, date.day);
    final DateTime t = DateTime(today.year, today.month, today.day);
    if (!d.isBefore(t)) {
      return 'not_past';
    }
    if (t.difference(d).inDays > maxDaysBack) {
      return 'too_old';
    }
    return null;
  }
}
