import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

final DateTime t0 = DateTime.utc(2026, 11, 17, 10);

TicketEntity ticket(
  String id, {
  String doctor = 'd1',
  TicketStatus status = TicketStatus.waiting,
  double key = 600,
  DateTime? arrived,
  String contact = 'c1',
}) => TicketEntity(
  id: id,
  appointmentId: 'a-$id',
  branchId: 'b1',
  doctorId: doctor,
  contactId: contact,
  date: '2026-11-17',
  ticketNo: 'A-${id.replaceAll(RegExp(r'\D'), '')}',
  dueKey: key,
  status: status,
  arrivedAt: arrived ?? t0,
  patientName: 'P $id',
);

AppointmentEntity appt(
  String id, {
  int? start,
  AppointmentStatus status = AppointmentStatus.booked,
  String date = '2026-11-17',
  String? name,
  String? phone,
}) => AppointmentEntity(
  id: id,
  branchId: 'b1',
  doctorId: 'd1',
  contactId: 'c-$id',
  kind: AppointmentKind.newVisit,
  source: AppointmentSource.desk,
  date: date,
  status: status,
  startsMin: start,
  patientName: name,
  patientPhone: phone,
  doctorName: 'Dr Hany',
);

DeskSnapshot snap({
  int minute = 600,
  List<TicketEntity> tickets = const <TicketEntity>[],
  List<AppointmentEntity> appts = const <AppointmentEntity>[],
  List<UnpaidVisit> unpaid = const <UnpaidVisit>[],
  List<RoomSignalLite> signals = const <RoomSignalLite>[],
  List<ApprovalLite> approvals = const <ApprovalLite>[],
  Set<String> needs = const <String>{},
  List<String> tomorrow = const <String>[],
  List<AppointmentEntity> tomorrowAppts = const <AppointmentEntity>[],
  bool cashClosed = false,
  bool feeDue = false,
}) => DeskSnapshot(
  now: t0.add(const Duration(minutes: 60)),
  clinicMinute: minute,
  doctors: const <DoctorLite>[DoctorLite(id: 'd1', name: 'Dr Hany')],
  tickets: tickets,
  appts: appts,
  unpaidVisits: unpaid,
  roomSignals: signals,
  approvals: approvals,
  needsCompletion: needs,
  unconfirmedTomorrow: tomorrow,
  tomorrowAppts: tomorrowAppts,
  cashNotOpened: cashClosed,
  feeDue: feeDue,
);
