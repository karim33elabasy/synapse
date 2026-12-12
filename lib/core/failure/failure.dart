import 'package:equatable/equatable.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/queue_strings.dart';

/// What went wrong, in a form the UI can show safely.
///
/// [errorMessage] is for logs only: exception type and ids, never patient data.
/// [messageKey] is a translation key resolved in the UI with `.tr()`.
class Failure extends Equatable {
  const Failure({required this.errorMessage, required this.messageKey, this.errorTrace = ''});

  final String errorMessage;
  final String messageKey;
  final String errorTrace;

  @override
  List<Object?> get props => <Object?>[errorMessage, messageKey];
}

/// A domain rule failed; nothing was written. The UI focuses [field].
class ValidationFailure extends Failure {
  const ValidationFailure({required this.field, required super.messageKey})
    : super(errorMessage: 'validation');

  final String field;

  @override
  List<Object?> get props => <Object?>[field, messageKey];
}

class NotFoundFailure extends Failure {
  const NotFoundFailure() : super(errorMessage: 'not_found', messageKey: 'errors.not_found');
}

class StorageFailure extends Failure {
  const StorageFailure({super.errorMessage = 'storage', super.errorTrace})
    : super(messageKey: 'errors.storage');
}

/// The database file exists but its key is missing or wrong. Never recreate the file.
class StorageLockedFailure extends Failure {
  const StorageLockedFailure()
    : super(errorMessage: 'storage_locked', messageKey: 'errors.storage_locked');
}

/// An online-only action had no connection, or timed out after 10 seconds.
class NeedsInternetFailure extends Failure {
  const NeedsInternetFailure()
    : super(errorMessage: 'needs_internet', messageKey: 'errors.needs_internet');
}

class WrongCredentialsFailure extends Failure {
  const WrongCredentialsFailure()
    : super(errorMessage: 'wrong_credentials', messageKey: 'auth.errors.wrong_credentials');
}

/// Too many wrong passwords for this account (review D item 9): the server makes it wait [seconds]; [locked]
/// after ten, until the wait ends or the owner unlocks the account.
class SignInThrottledFailure extends Failure {
  const SignInThrottledFailure({required this.seconds, this.locked = false})
    : super(
        errorMessage: 'sign_in_throttled',
        messageKey: locked
            ? 'auth.errors.sign_in_locked'
            : (seconds < 60
                  ? 'auth.errors.sign_in_wait_seconds'
                  : 'auth.errors.sign_in_wait_minutes'),
      );

  final int seconds;
  final bool locked;

  /// The number the message shows: seconds under a minute, else whole minutes (rounded up).
  String get shown => locked || seconds >= 60 ? '${(seconds / 60).ceil()}' : '$seconds';

  @override
  List<Object?> get props => <Object?>[errorMessage, seconds, locked];
}

/// Wrong PINs in a row (review D item 9): wait [seconds] before the next try. Counted in running time, so
/// moving the PC clock does not shorten it.
class PinWaitFailure extends Failure {
  const PinWaitFailure({required this.seconds})
    : super(errorMessage: 'pin_wait', messageKey: 'auth.errors.pin_wait');

  final int seconds;

  @override
  List<Object?> get props => <Object?>[errorMessage, seconds];
}

class AccountDisabledFailure extends Failure {
  const AccountDisabledFailure()
    : super(errorMessage: 'account_disabled', messageKey: 'auth.errors.account_disabled');
}

/// A wrong PIN. The UI shows how many tries are left.
class WrongPinFailure extends Failure {
  const WrongPinFailure({required this.triesLeft})
    : super(errorMessage: 'wrong_pin', messageKey: 'auth.errors.wrong_pin');

  final int triesLeft;

  @override
  List<Object?> get props => <Object?>[errorMessage, messageKey, triesLeft];
}

/// The member has no PIN yet (or it was reset): they must choose one while online.
class PinNotSetFailure extends Failure {
  const PinNotSetFailure()
    : super(errorMessage: 'pin_not_set', messageKey: 'auth.errors.pin_not_set');
}

class PinBlockedFailure extends Failure {
  const PinBlockedFailure()
    : super(errorMessage: 'pin_blocked', messageKey: 'auth.errors.pin_blocked');
}

/// The server ended the member's saved sign-in on this PC (password changed or reset). The PIN is
/// not enough: they sign in with their password once, so their work can reach the clinic again.
class SessionEndedFailure extends Failure {
  const SessionEndedFailure()
    : super(errorMessage: 'session_ended', messageKey: 'auth.errors.session_ended');
}

/// The permission is missing on the PC, or the server said `not_allowed`.
class NotAllowedFailure extends Failure {
  const NotAllowedFailure() : super(errorMessage: 'not_allowed', messageKey: 'errors.not_allowed');
}

/// The licence is read-only: nothing new can be saved (view, print and export still work).
class LicenceReadOnlyFailure extends Failure {
  const LicenceReadOnlyFailure()
    : super(errorMessage: 'licence_read_only', messageKey: 'licence.error.read_only');
}

/// This PC's date and time are wrong, so money, the cash day, approvals and check-in wait (review D item 23).
class ClockWrongFailure extends Failure {
  const ClockWrongFailure() : super(errorMessage: 'clock_wrong', messageKey: 'pc_clock.blocked');
}

/// A phone or WhatsApp link could not be opened on this PC.
class CannotOpenLinkFailure extends Failure {
  const CannotOpenLinkFailure()
    : super(errorMessage: 'cannot_open_link', messageKey: 'licence.renew.cannot_open');
}

class LastOwnerFailure extends Failure {
  const LastOwnerFailure()
    : super(errorMessage: 'last_owner', messageKey: 'staff.errors.last_owner');
}

class SignInNameTakenFailure extends Failure {
  const SignInNameTakenFailure()
    : super(errorMessage: 'sign_in_name_taken', messageKey: 'staff.errors.name_taken');
}

/// Sign-out refused: [count] changes of this member are still unsent.
class WaitingChangesFailure extends Failure {
  const WaitingChangesFailure({required this.count})
    : super(errorMessage: 'waiting_changes', messageKey: 'auth.errors.waiting_changes');

  final int count;

  @override
  List<Object?> get props => <Object?>[errorMessage, messageKey, count];
}

/// "Try again" on a refused change: the clinic still does not accept it.
class ChangeStillRefusedFailure extends Failure {
  const ChangeStillRefusedFailure()
    : super(errorMessage: 'still_refused', messageKey: 'sync.errors.still_refused');
}

/// A receptionist signed in on a PC that has no clinic yet.
class NotRegisteredFailure extends Failure {
  const NotRegisteredFailure()
    : super(errorMessage: 'not_registered', messageKey: 'devices.errors.owner_must_register');
}

/// Exceptions thrown by data sources. Repositories turn them into [Failure]s.
class AppException implements Exception {
  const AppException(this.type);

  /// Exception type only. Never put patient data here.
  final String type;

  @override
  String toString() => 'AppException($type)';
}

class StorageException extends AppException {
  const StorageException(super.type);
}

class StorageLockedException extends AppException {
  const StorageLockedException() : super('StorageLocked');
}

/// A save was refused on this device because the licence is read-only.
class LicenceReadOnlyException extends AppException {
  const LicenceReadOnlyException() : super('LicenceReadOnly');
}

/// A money, cash day, approval or queue save was refused because this PC's clock is wrong (review D item 23).
class ClockWrongException extends AppException {
  const ClockWrongException() : super('ClockWrong');
}

class NotFoundException extends AppException {
  const NotFoundException() : super('NotFound');
}

/// Nobody is unlocked, so there is no author for a write.
class NoActiveMemberException extends AppException {
  const NoActiveMemberException() : super('NoActiveMember');
}

/// An online-only action had no connection or timed out.
class NeedsInternetException extends AppException {
  const NeedsInternetException() : super('NeedsInternet');
}

/// The server refused with a short code (`not_allowed`, `last_owner`, ...).
/// Only the code is kept, never a server message.
class ServerCodeException extends AppException {
  const ServerCodeException(this.code) : super('ServerCode');

  final String code;
}

/// A disabled member tried to sign in.
class AccountDisabledException extends AppException {
  const AccountDisabledException() : super('AccountDisabled');
}

/// A specialty cannot be turned off while doctors or services still work in it (specs/003 T078).
class DependencyFailure extends Failure {
  const DependencyFailure({required this.activeDoctors, required this.activeServices})
    : super(errorMessage: 'dependency', messageKey: 'catalog.errors.still_in_use');

  final int activeDoctors;
  final int activeServices;

  @override
  List<Object?> get props => <Object?>[errorMessage, messageKey, activeDoctors, activeServices];
}

/// A service with the same name already exists in the specialty: asked once, then saved if confirmed.
class NameExistsWarning extends Failure {
  const NameExistsWarning()
    : super(errorMessage: 'name_exists', messageKey: 'catalog.validation.name_exists');
}

/// A change to hours already in use needs a reason (specs/003 T100). Its message is the common key.
class ReasonRequiredFailure extends Failure {
  const ReasonRequiredFailure()
    : super(errorMessage: 'reason_required', messageKey: 'common.validation.reason_required');
}

/// Currency cannot change once the clinic has prices (specs/004 R1).
class CurrencyLockedFailure extends Failure {
  const CurrencyLockedFailure()
    : super(errorMessage: 'currency_locked', messageKey: 'settings.region.currency_locked');
}

/// Another live appointment of the doctor already covers this time (specs/004).
class TimeTakenFailure extends Failure {
  const TimeTakenFailure()
    : super(errorMessage: 'time_taken', messageKey: 'booking.errors.time_taken');
}

/// The time is outside the doctor's working hours on that day.
class OutsideHoursFailure extends Failure {
  const OutsideHoursFailure()
    : super(errorMessage: 'outside_hours', messageKey: 'booking.errors.outside_hours');
}

/// The doctor's period has reached the owner's maximum and going over is not allowed.
class PeriodFullFailure extends Failure {
  const PeriodFullFailure()
    : super(errorMessage: 'period_full', messageKey: 'booking.errors.period_full');
}

/// The doctor (or the period running now) books by appointment only: a walk-in is booked instead.
class WalkInBookingsOnlyFailure extends Failure {
  const WalkInBookingsOnlyFailure()
    : super(errorMessage: 'walk_in_bookings_only', messageKey: 'queue.errors.bookings_only');
}

/// The doctor's day is about to end (the walk-in cut-off) or has ended: "Add anyway" adds the walk-in when the
/// doctor agrees. [lastMin] is the last minute walk-ins are taken (clinic minutes).
class WalkInLateFailure extends Failure {
  const WalkInLateFailure({required this.lastMin, this.dayOver = false})
    : super(
        errorMessage: 'walk_in_late',
        messageKey: dayOver ? 'queue.errors.day_over' : 'queue.errors.after_cutoff',
      );

  final int lastMin;
  final bool dayOver;

  @override
  List<Object?> get props => <Object?>[lastMin, dayOver];
}

/// The doctor has working hours but not today: a walk-in needs the owner or a manager and a reason.
class WalkInOffDayFailure extends Failure {
  const WalkInOffDayFailure()
    : super(errorMessage: 'walk_in_off_day', messageKey: QueueStrings.errorsOffDay);
}

/// A booking on a day the doctor does not work (hours exist for other days).
class DoctorOffDayFailure extends Failure {
  const DoctorOffDayFailure()
    : super(errorMessage: 'doctor_off_day', messageKey: BookingStrings.errorsDoctorOffDay);
}

/// A booking for a doctor who has no working hours at all yet.
class DoctorNoHoursFailure extends Failure {
  const DoctorNoHoursFailure()
    : super(errorMessage: 'doctor_no_hours', messageKey: BookingStrings.errorsDoctorNoHours);
}

/// The doctor sees patients in order of arrival ("walk-in only"): nobody is booked ahead.
class WalkInOnlyFailure extends Failure {
  const WalkInOnlyFailure()
    : super(errorMessage: 'walk_in_only', messageKey: 'booking.errors.walk_in_only');
}

/// Reception closed the doctor's bookings for the day, or marked the doctor not available (specs/011).
class DoctorDayClosedFailure extends Failure {
  const DoctorDayClosedFailure()
    : super(errorMessage: 'doctor_day_closed', messageKey: 'booking.errors.doctor_day_closed');
}

/// The doctor is away at that time (specs/011 US1): "Dr X is away on Tuesday. Next working day:
/// Thursday 21 Nov". [nextWorkingDate] is null when none was found in the next 60 days.
class DoctorAwayFailure extends Failure {
  const DoctorAwayFailure({this.doctorName = '', this.date, this.nextWorkingDate})
    : super(errorMessage: 'doctor_away', messageKey: 'booking.errors.doctor_away');

  final String doctorName;
  final DateTime? date;
  final DateTime? nextWorkingDate;

  @override
  List<Object?> get props => <Object?>[...super.props, doctorName, date, nextWorkingDate];
}

/// The time is before a late doctor's new start (specs/011).
class DoctorStartsLateFailure extends Failure {
  const DoctorStartsLateFailure()
    : super(errorMessage: 'doctor_starts_late', messageKey: 'booking.errors.doctor_starts_late');
}

/// The doctor's bookings are closed today and the clinic takes no new arrivals then
/// (`settings.when_closed`): a booked patient cannot be marked "Arrived".
class DoctorNoArrivalsFailure extends Failure {
  const DoctorNoArrivalsFailure()
    : super(errorMessage: 'doctor_no_arrivals', messageKey: 'booking.errors.doctor_no_arrivals');
}

/// The doctor's maximum for the day is reached (specs/011).
class DoctorDayFullFailure extends Failure {
  const DoctorDayFullFailure()
    : super(errorMessage: 'doctor_day_full', messageKey: 'booking.errors.doctor_day_full');
}

/// The time is after the doctor leaves today (specs/011).
class DoctorLeavesEarlyFailure extends Failure {
  const DoctorLeavesEarlyFailure()
    : super(errorMessage: 'doctor_leaves_early', messageKey: 'booking.errors.doctor_leaves_early');
}

/// The patient already has a booking with this doctor on that day: asked once, then booked if
/// confirmed.
class SameDayBookingWarning extends Failure {
  const SameDayBookingWarning()
    : super(errorMessage: 'same_day_booking', messageKey: 'booking.errors.same_day');
}

/// The ticket is not at the stage this action needs (for example undo after the call).
class NotCallableFailure extends Failure {
  const NotCallableFailure()
    : super(errorMessage: 'not_callable', messageKey: 'queue.errors.not_callable');
}

/// "Undo last step" would put a patient in the room while another one is inside (queue flow review).
class RoomTakenFailure extends Failure {
  const RoomTakenFailure()
    : super(errorMessage: 'room_taken', messageKey: 'queue.errors.room_taken');
}

/// Undoing an arrival whose visit has money paid and not refunded: the refund (with its approval
/// when needed) comes first; money is never removed silently. The server refuses it too.
class MoneyOnVisitFailure extends Failure {
  const MoneyOnVisitFailure()
    : super(errorMessage: 'money_on_visit', messageKey: 'queue.errors.money_on_visit');
}

/// The ticket changed (on this PC or another) after the screen showed its last step.
class StepChangedFailure extends Failure {
  const StepChangedFailure()
    : super(errorMessage: 'step_changed', messageKey: 'desk.already_changed');
}

/// Cash was about to be taken while this PC has no open cash day (slice 006). Billing raises it; the cash
/// feature owns the dialog that opens the day.
class CashDayNotOpenFailure extends Failure {
  const CashDayNotOpenFailure()
    : super(errorMessage: 'cash_day_not_open', messageKey: 'cash.errors.day_not_open');
}
