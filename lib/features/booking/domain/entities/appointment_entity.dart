import 'package:equatable/equatable.dart';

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
  ];
}
