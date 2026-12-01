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
  whatsapp('whatsapp'),

  /// A request or booking made on the clinic's website (specs/024).
  website('website');

  const AppointmentSource(this.value);
  final String value;

  static AppointmentSource fromValue(Object? v) => AppointmentSource.values.firstWhere(
    (AppointmentSource s) => s.value == v,
    orElse: () => desk,
  );
}

enum AppointmentStatus {
  /// A website request that holds a place until reception confirms it (→ booked) or declines it, or it
  /// expires (→ cancelled). It is not a booking: never called, queued, reminded or counted as a visit, and it
  /// cannot arrive until confirmed (specs/024 FR-034a). Whether it takes a place is [AppointmentEntity.takesPlace].
  requested('requested'),
  booked('booked'),
  confirmed('confirmed'),
  arrived('arrived'),
  inRoom('in_room'),
  done('done'),
  noShow('no_show'),
  cancelled('cancelled');

  const AppointmentStatus(this.value);
  final String value;

  /// Still holds its time: booked, confirmed or already here, or a website request still waiting.
  bool get isLive => this != noShow && this != cancelled;

  /// A website request waiting for reception (specs/024 FR-034a).
  bool get isRequest => this == requested;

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

/// How a website request's hold counts (specs/024 FR-034a, `appointments.hold_counts`).
enum HoldCounts {
  /// A real place for everyone: free times, capacity, conflicts and the period maximum.
  capacity('capacity'),

  /// Only against the online share.
  onlineShare('online_share'),

  /// Against nothing.
  outside('outside');

  const HoldCounts(this.value);
  final String value;

  /// Null and unknown values read as [capacity], the default.
  static HoldCounts fromValue(Object? v) =>
      HoldCounts.values.firstWhere((HoldCounts h) => h.value == v, orElse: () => capacity);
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
    this.coveredForDoctorId,
    this.coveredForName,
    this.holdCounts = HoldCounts.capacity,
    this.holdExpiresAt,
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

  /// The absent doctor a substitute ([doctorId]) covers for, in place (specs/011 R5); null when the
  /// booking is seen by its own doctor. [coveredForName] is filled by queries that join it.
  final String? coveredForDoctorId;
  final String? coveredForName;

  /// How a website request's hold counts; [HoldCounts.capacity] for every other row.
  final HoldCounts holdCounts;

  /// When a website request's hold ends by itself (UTC ISO), null otherwise.
  final String? holdExpiresAt;

  /// Takes a place in free times, capacity, conflicts and the period maximum: a live booking, or a website
  /// request whose hold counts as a real place (specs/024 FR-034a).
  bool get takesPlace =>
      status.isLive && (status != AppointmentStatus.requested || holdCounts == HoldCounts.capacity);

  /// A confirmed visit-to-be or one already under way: everything but a waiting website request.
  bool get isBooking => status.isLive && status != AppointmentStatus.requested;

  /// The doctor the booking belongs to: the covered doctor, else the one seeing it.
  String get ownerDoctorId => coveredForDoctorId ?? doctorId;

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
    coveredForDoctorId: coveredForDoctorId,
    holdCounts: holdCounts.value,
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
    coveredForDoctorId,
    coveredForName,
    holdCounts,
    holdExpiresAt,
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
