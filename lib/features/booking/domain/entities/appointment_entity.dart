import 'package:equatable/equatable.dart';
import 'package:synapse/features/booking/domain/rules/booking_numbers.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

enum AppointmentKind {
  newVisit('new'),
  followUp('follow_up'),
  walkIn('walk_in'),
  urgent('urgent');

  const AppointmentKind(this.value);
  final String value;

  static AppointmentKind fromValue(Object? v) => AppointmentKind.values.firstWhere(
    (AppointmentKind k) => k.value == v,
    orElse: () => newVisit,
  );
}

enum AppointmentSource {
  desk('desk'),
  phone('phone'),
  landingPage('landing_page'),
  whatsapp('whatsapp');

  const AppointmentSource(this.value);
  final String value;

  static AppointmentSource fromValue(Object? v) => AppointmentSource.values.firstWhere(
    (AppointmentSource s) => s.value == v,
    orElse: () => desk,
  );
}

enum AppointmentStatus {
  booked('booked'),
  confirmed('confirmed'),
  arrived('arrived'),
  inRoom('in_room'),
  done('done'),
  noShow('no_show'),
  cancelled('cancelled');

  const AppointmentStatus(this.value);
  final String value;

  /// Still holds its time: booked, confirmed or already here.
  bool get isLive => this != noShow && this != cancelled;

  static AppointmentStatus fromValue(Object? v) => AppointmentStatus.values.firstWhere(
    (AppointmentStatus s) => s.value == v,
    orElse: () => booked,
  );
}

/// How one appointment took its place (slice 010). Named apart from the doctor-level `BookingMode`.
enum AppointmentBookingMode {
  fixedTime('fixed_time'),
  period('period'),
  bookingOrder('booking_order'),
  walkIn('walk_in');

  const AppointmentBookingMode(this.value);
  final String value;

  static AppointmentBookingMode fromValue(Object? v) => AppointmentBookingMode.values.firstWhere(
    (AppointmentBookingMode m) => m.value == v,
    orElse: () => fixedTime,
  );
}

enum ConfirmState {
  none('none'),
  confirmed('confirmed'),
  noAnswer('no_answer');

  const ConfirmState(this.value);
  final String value;

  static ConfirmState fromValue(Object? v) =>
      ConfirmState.values.firstWhere((ConfirmState c) => c.value == v, orElse: () => none);
}

/// One appointment (specs/004 data-model §3). Times are the clinic's wall clock, in minutes since
/// midnight; walk-ins have none.
class AppointmentEntity extends Equatable {
  const AppointmentEntity({
    required this.id,
    required this.branchId,
    required this.doctorId,
    required this.contactId,
    required this.kind,
    required this.source,
    required this.date,
    required this.status,
    this.itemId,
    this.startsMin,
    this.endsMin,
    this.cancelReasonCode,
    this.cancelReasonText,
    this.confirmState = ConfirmState.none,
    this.notes,
    this.deviceId,
    this.patientName,
    this.patientPhone,
    this.doctorName,
    this.serviceName,
    this.bookingMode = AppointmentBookingMode.fixedTime,
    this.periodId,
    this.bookingNo,
    this.policySnapshot,
    this.isExtra = false,
    this.extraReasonCode,
    this.extraReasonText,
    this.extraBy,
    this.extraApprovedBy,
    this.extraApprovalId,
    this.periodStartsMin,
  });

  final String id;
  final String branchId;
  final String doctorId;
  final String contactId;
  final String? itemId;
  final AppointmentKind kind;
  final AppointmentSource source;

  /// The clinic day, `YYYY-MM-DD`.
  final String date;
  final int? startsMin;
  final int? endsMin;
  final AppointmentStatus status;
  final String? cancelReasonCode;
  final String? cancelReasonText;
  final ConfirmState confirmState;
  final String? notes;
  final String? deviceId;
  final String? patientName;
  final String? patientPhone;
  final String? doctorName;
  final String? serviceName;
  final AppointmentBookingMode bookingMode;

  /// The patient came without a booking. A walk-in that reception marked as a follow-up is stored
  /// with kind `follow_up` (so checkout charges the follow-up fee) and booking mode `walk_in`.
  bool get isWalkIn =>
      kind == AppointmentKind.walkIn || bookingMode == AppointmentBookingMode.walkIn;
  final String? periodId;
  final int? bookingNo;

  /// The policy values in force when the booking was made (frozen).
  final Map<String, Object?>? policySnapshot;
  final bool isExtra;
  final String? extraReasonCode;
  final String? extraReasonText;
  final String? extraBy;
  final String? extraApprovedBy;
  final String? extraApprovalId;

  /// When the booking's shift starts (period and turn-number bookings have no clock time). Filled
  /// only by queries that join the period.
  final int? periodStartsMin;

  /// When the patient is expected: the booked time, else the start of the shift.
  int? get dueMin => startsMin ?? periodStartsMin;

  /// The light view the numbering and capacity rules read.
  ApptLite toLite() => ApptLite(
    id: id,
    doctorId: doctorId,
    branchId: branchId,
    date: date,
    status: status.value,
    periodId: periodId,
    bookingMode: bookingMode.value,
    bookingNo: bookingNo,
    contactId: contactId,
    isExtra: isExtra,
  );

  /// True when [startsMin, endsMin) overlaps [from, to).
  bool overlaps(int from, int to) =>
      startsMin != null && endsMin != null && startsMin! < to && from < endsMin!;

  @override
  List<Object?> get props => <Object?>[
    id,
    branchId,
    doctorId,
    contactId,
    itemId,
    kind,
    source,
    date,
    startsMin,
    endsMin,
    status,
    cancelReasonCode,
    cancelReasonText,
    confirmState,
    notes,
    deviceId,
    patientName,
    patientPhone,
    doctorName,
    serviceName,
    bookingMode,
    periodId,
    bookingNo,
    policySnapshot,
    isExtra,
    extraReasonCode,
    extraReasonText,
    extraBy,
    extraApprovedBy,
    extraApprovalId,
    periodStartsMin,
  ];
}

/// One period of a doctor's day with the bookings placed in it.
class PeriodDay extends Equatable {
  const PeriodDay({required this.period, required this.appointments});

  final PeriodEntity period;
  final List<AppointmentEntity> appointments;

  List<ApptLite> get lites => <ApptLite>[
    for (final AppointmentEntity a in appointments) a.toLite(),
  ];

  @override
  List<Object?> get props => <Object?>[period, appointments];
}
